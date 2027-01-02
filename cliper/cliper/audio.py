"""Music track analysis: tempo, beats, downbeats, energy envelope."""
from __future__ import annotations

import sqlite3
from pathlib import Path

import numpy as np

from .config import AUDIO_EXT
from .db import jdump, jload, tx
from .media import ProgressFn

SR = 22050
HOP = 512
ENERGY_HOP = 0.05


def register_track(con: sqlite3.Connection, path: Path) -> tuple[int, bool]:
    st = path.stat()
    r = con.execute("SELECT id, size_bytes, mtime, status FROM tracks WHERE path=?", (str(path),)).fetchone()
    if r is None:
        cur = con.execute("INSERT INTO tracks(path, title, size_bytes, mtime) VALUES (?,?,?,?)",
                          (str(path), path.stem, st.st_size, st.st_mtime))
        return int(cur.lastrowid), True
    changed = r["size_bytes"] != st.st_size or abs((r["mtime"] or 0) - st.st_mtime) > 1e-3
    if changed:
        con.execute("UPDATE tracks SET size_bytes=?, mtime=?, status='pending' WHERE id=?",
                    (st.st_size, st.st_mtime, r["id"]))
    return int(r["id"]), changed or r["status"] in ("pending", "error")


def analyze_file(path: Path, progress: ProgressFn | None = None) -> dict:
    import librosa

    if progress:
        progress(0.05, "decodificando")
    y, sr = librosa.load(str(path), sr=SR, mono=True)
    duration = len(y) / sr
    if progress:
        progress(0.3, "onsets")
    onset_env = librosa.onset.onset_strength(y=y, sr=sr, hop_length=HOP)
    if progress:
        progress(0.5, "batidas")
    tempo, beat_frames = librosa.beat.beat_track(onset_envelope=onset_env, sr=sr, hop_length=HOP,
                                                 units="frames", trim=False)
    tempo = float(np.atleast_1d(tempo)[0])
    beat_frames = np.asarray(beat_frames, dtype=int)
    beat_times = librosa.frames_to_time(beat_frames, sr=sr, hop_length=HOP)

    # Refine each beat to the strongest onset within ±40 ms (tightens cut sync).
    win = max(1, int(round(0.04 * sr / HOP)))
    refined = []
    for bf in beat_frames:
        lo, hi = max(0, bf - win), min(len(onset_env), bf + win + 1)
        refined.append(lo + int(np.argmax(onset_env[lo:hi])) if hi > lo else bf)
    beat_times = librosa.frames_to_time(np.asarray(refined), sr=sr, hop_length=HOP)
    beat_times = np.unique(np.round(beat_times, 4))

    # Downbeats: phase (mod 4) with the strongest mean onset + low-band energy.
    downbeats = beat_times[::4]
    if len(beat_times) >= 8:
        S = np.abs(librosa.stft(y, hop_length=HOP, n_fft=2048))
        freqs = librosa.fft_frequencies(sr=sr, n_fft=2048)
        low = S[freqs < 150].sum(axis=0)
        bfr = librosa.time_to_frames(beat_times, sr=sr, hop_length=HOP).clip(0, len(low) - 1)
        strength = onset_env[bfr.clip(0, len(onset_env) - 1)] / (onset_env.max() + 1e-9) + low[bfr] / (low.max() + 1e-9)
        phase = int(np.argmax([strength[p::4].mean() for p in range(4)]))
        downbeats = beat_times[phase::4]

    if progress:
        progress(0.8, "energia")
    rms = librosa.feature.rms(y=y, hop_length=HOP)[0]
    t_rms = librosa.frames_to_time(np.arange(len(rms)), sr=sr, hop_length=HOP)
    grid = np.arange(0.0, duration, ENERGY_HOP)
    e = np.interp(grid, t_rms, rms)
    k = max(1, int(round(0.5 / ENERGY_HOP)))
    e = np.convolve(e, np.ones(k) / k, mode="same")
    ref = float(np.percentile(e, 97)) if len(e) else 1.0
    e = np.clip(e / (ref + 1e-9), 0, 1)
    return {
        "duration": round(duration, 4),
        "tempo": round(tempo, 3),
        "beats": [round(float(t), 4) for t in beat_times],
        "downbeats": [round(float(t), 4) for t in downbeats],
        "energy": [round(float(v), 3) for v in e],
        "energy_hop": ENERGY_HOP,
    }


def analyze_track(con: sqlite3.Connection, track_id: int, progress: ProgressFn | None = None) -> dict:
    r = con.execute("SELECT * FROM tracks WHERE id=?", (track_id,)).fetchone()
    if r is None:
        raise KeyError(f"track {track_id} não existe")
    con.execute("UPDATE tracks SET status='analyzing', error=NULL WHERE id=?", (track_id,))
    a = analyze_file(Path(r["path"]), progress)
    with tx(con):
        con.execute("UPDATE tracks SET duration=?, tempo=?, beats=?, downbeats=?, energy=?, energy_hop=?,"
                    " status='ready', analyzed_at=datetime('now') WHERE id=?",
                    (a["duration"], a["tempo"], jdump(a["beats"]), jdump(a["downbeats"]), jdump(a["energy"]),
                     a["energy_hop"], track_id))
    return {"track_id": track_id, "tempo": a["tempo"], "beats": len(a["beats"])}


def load_track(con: sqlite3.Connection, track_id: int) -> dict:
    r = con.execute("SELECT * FROM tracks WHERE id=?", (track_id,)).fetchone()
    if r is None:
        raise KeyError(f"track {track_id} não existe")
    if r["status"] != "ready":
        raise RuntimeError(f"track {track_id} ainda não analisada (status={r['status']})")
    d = dict(r)
    for k in ("beats", "downbeats", "energy"):
        d[k] = jload(d[k], [])
    return d


def energy_at(track: dict, t: float) -> float:
    e = track["energy"]
    if not e:
        return 0.5
    i = int(t / track["energy_hop"])
    return float(e[max(0, min(len(e) - 1, i))])


def best_start(track: dict, duration: float) -> float:
    """Start of the window with the highest mean energy, snapped to a downbeat."""
    e = np.asarray(track["energy"], dtype=np.float64)
    hop = track["energy_hop"]
    n = int(round(duration / hop))
    candidates = track["downbeats"] or track["beats"] or [0.0]
    if n <= 0 or n >= len(e):
        return float(candidates[0]) if candidates[0] + duration <= track["duration"] else 0.0
    cs = np.concatenate([[0.0], np.cumsum(e)])
    best_t, best_v = 0.0, -1.0
    for t in candidates:
        i = int(t / hop)
        if i + n > len(e):
            break
        v = (cs[i + n] - cs[i]) / n
        if v > best_v:
            best_t, best_v = float(t), v
    return best_t


__all__ = ["AUDIO_EXT", "register_track", "analyze_track", "analyze_file", "load_track", "energy_at", "best_start"]
