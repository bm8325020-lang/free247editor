"""Montage planning: beat-synced cut grid quantized to output frames, clip assignment (manual or automatic)."""
from __future__ import annotations

import random
import sqlite3
from dataclasses import asdict, dataclass, field
from fractions import Fraction
from pathlib import Path

import numpy as np

from .audio import best_start, energy_at, load_track
from .db import jload

DEFAULT_SETTINGS: dict = {
    "mode": "manual",            # manual: project items in order | auto: pick scenes from catalog
    "aspects": ["9:16", "16:9"],
    "fps": "30",                 # output frame rate (rational string ok: "24000/1001")
    "duration": None,            # seconds; None → items length (manual) or 30 s (auto)
    "music_start": "auto",       # seconds into the track, or "auto" (highest-energy window on a downbeat)
    "pace": "auto",              # beats per cut: "auto" (energy-driven) | 1 | 2 | 4 | 8
    "min_cut": 0.35,             # seconds
    "max_slowdown": 1.5,         # allow stretching a short shot up to this factor
    "reframe": "smart",          # smart | center | blur
    "subtitles": "none",         # none | track | source | custom
    "custom_subs": [],           # [{start, end, text}] in output time
    "music_gain": 1.0,
    "source_gain": 0.0,          # source audio (dialogue/sfx) under the music
    "fade_out": 0.8,
    "source_ids": [],            # auto: restrict to these sources ([] = all)
    "min_motion": 0.0,           # auto: minimum motion percentile
    "min_brightness": 0.06,      # auto: skip black frames
    "query": "",                 # auto: only scenes near transcript lines matching this FTS query
    "tags": "",                  # auto: only scenes whose tags contain all of these (comma separated)
    "seed": 1,
}


@dataclass
class Clip:
    source_id: int
    path: str
    scene_id: int | None
    src_start: float
    src_len: float          # seconds of source consumed
    frames: int             # output frames
    speed: float            # src_len / out_len (≤1 means slow motion)
    out_start: float
    src_w: int
    src_h: int
    sar: float
    src_fps: float
    has_audio: bool
    samples: list = field(default_factory=list)


@dataclass
class Plan:
    fps: str
    total_frames: int
    duration: float
    track_id: int | None
    track_path: str | None
    music_start: float
    cuts: list[float]
    clips: list[Clip]
    warnings: list[str] = field(default_factory=list)

    def to_dict(self) -> dict:
        d = asdict(self)
        for c in d["clips"]:
            c.pop("samples", None)
        return d


def merged_settings(raw: dict | None) -> dict:
    s = dict(DEFAULT_SETTINGS)
    s.update({k: v for k, v in (raw or {}).items() if v is not None or k == "duration"})
    return s


# ---------------------------------------------------------------- cut grid

def cut_grid(track: dict | None, music_start: float, duration: float, fps: Fraction, pace, min_cut: float) -> list[int]:
    """Frame indices of cut boundaries [0, ..., total]. Cuts land on beats, rounded to the nearest output frame."""
    total = int(round(duration * fps))
    if track is None:
        return [0, total]
    beats = [b - music_start for b in track["beats"] if music_start + 1e-3 < b < music_start + duration]
    if len(beats) < 2:
        step = 60.0 / (track.get("tempo") or 120.0)
        beats = list(np.arange(step, duration, step))
    interval = float(np.median(np.diff(beats))) if len(beats) > 1 else 0.5
    bounds = [0.0]
    while True:
        t = bounds[-1]
        if pace == "auto":
            e = energy_at(track, music_start + t)
            n = 1 if e > 0.72 else 2 if e > 0.38 else 4
        else:
            n = max(1, int(pace))
        while n * interval < min_cut:
            n *= 2
        j = next((k for k, b in enumerate(beats) if b > t + 1e-3), None)
        if j is None or j + n - 1 >= len(beats):
            break
        nb = beats[j + n - 1]
        if duration - nb < min_cut:
            break
        bounds.append(nb)
    frames = sorted({int(round(b * fps)) for b in bounds} | {total})
    return [f for f in frames if 0 <= f <= total]


# ---------------------------------------------------------------- helpers

def _source_meta(con: sqlite3.Connection, source_id: int) -> sqlite3.Row:
    r = con.execute("SELECT * FROM sources WHERE id=?", (source_id,)).fetchone()
    if r is None:
        raise KeyError(f"source {source_id} não existe")
    if r["status"] != "ready":
        raise RuntimeError(f"source {source_id} não indexada (status={r['status']})")
    return r


def _samples_in(con: sqlite3.Connection, source_id: int, start: float, end: float) -> list:
    out: list = []
    for r in con.execute("SELECT samples FROM scenes WHERE source_id=? AND end>? AND start<? ORDER BY start",
                         (source_id, start, end)):
        out.extend(jload(r["samples"], []))
    return out


def _best_window(samples: list, lo: float, hi: float, length: float) -> float:
    """Start in [lo, hi-length] maximizing summed motion of samples inside the window."""
    if hi - lo <= length + 1e-6:
        return lo
    pts = [(s[0], s[2]) for s in samples if lo <= s[0] <= hi]
    if not pts:
        return lo + (hi - lo - length) / 2
    starts = np.arange(lo, hi - length + 1e-6, 0.1)
    t = np.array([p[0] for p in pts])
    m = np.array([p[1] for p in pts])
    scores = [m[(t >= s) & (t < s + length)].sum() for s in starts]
    return float(starts[int(np.argmax(scores))])


def _clip(src: sqlite3.Row, scene_id, start, src_len, frames, fps, out_start, samples) -> Clip:
    out_len = frames / fps
    return Clip(source_id=src["id"], path=src["path"], scene_id=scene_id, src_start=round(start, 5),
                src_len=round(float(src_len), 5), frames=int(frames), speed=round(float(src_len / out_len), 5),
                out_start=round(float(out_start), 5), src_w=src["width"], src_h=src["height"], sar=src["sar"] or 1.0,
                src_fps=src["fps"], has_audio=bool(src["has_audio"]), samples=samples)


# ---------------------------------------------------------------- planning

def build_plan(con: sqlite3.Connection, project_id: int) -> Plan:
    p = con.execute("SELECT * FROM projects WHERE id=?", (project_id,)).fetchone()
    if p is None:
        raise KeyError(f"projeto {project_id} não existe")
    st = merged_settings(jload(p["settings"], {}))
    fps = Fraction(str(st["fps"]))
    track = load_track(con, p["track_id"]) if p["track_id"] else None
    items = [dict(r) for r in con.execute(
        "SELECT * FROM project_items WHERE project_id=? ORDER BY position, id", (project_id,))]
    if st["mode"] == "auto":
        return _plan_auto(con, st, fps, track)
    if not items:
        raise ValueError("projeto manual sem itens")
    return _plan_manual(con, st, fps, track, items)


def _resolve_window(st: dict, track: dict | None, wanted: float) -> tuple[float, float]:
    if track is None:
        return 0.0, wanted
    dur = min(wanted, track["duration"])
    ms = st["music_start"]
    start = best_start(track, dur) if ms in (None, "auto", "") else float(ms)
    start = max(0.0, min(start, track["duration"] - dur))
    return start, dur


def _plan_manual(con, st, fps, track, items) -> Plan:
    warnings: list[str] = []
    item_total = sum(i["end"] - i["start"] for i in items)
    wanted = float(st["duration"]) if st["duration"] else item_total
    music_start, duration = _resolve_window(st, track, wanted)
    grid = cut_grid(track, music_start, duration, fps, st["pace"], float(st["min_cut"]))
    slots = [b - a for a, b in zip(grid[:-1], grid[1:])]
    clips: list[Clip] = []
    out_f = 0
    si = 0
    maxslow = float(st["max_slowdown"])
    for it in items:
        src = _source_meta(con, it["source_id"])
        d = it["end"] - it["start"]
        if track is None:
            frames = int(round(d * fps))
            if frames < 1:
                continue
            clips.append(_clip(src, it["scene_id"], it["start"], d, frames, fps, out_f / fps,
                               _samples_in(con, src["id"], it["start"], it["end"])))
            out_f += frames
            continue
        if si >= len(slots):
            warnings.append(f"item {it['id']} descartado: a música acabou")
            continue
        k, acc = 0, 0
        while si + k < len(slots) and (acc + slots[si + k]) / fps <= d + 0.5 / float(fps):
            acc += slots[si + k]
            k += 1
        if k == 0:
            if d * maxslow >= slots[si] / fps:
                acc, k = slots[si], 1
            else:
                warnings.append(f"item {it['id']} ({d:.2f}s) curto demais para {slots[si] / fps:.2f}s; ignorado")
                continue
        out_len = acc / fps
        src_len = min(d, float(out_len))
        clips.append(_clip(src, it["scene_id"], it["start"], src_len, acc, fps, out_f / fps,
                           _samples_in(con, src["id"], it["start"], it["start"] + src_len)))
        out_f += acc
        si += k
    if not clips:
        raise ValueError("nenhum clipe coube no plano")
    total = out_f
    return Plan(fps=f"{fps.numerator}/{fps.denominator}", total_frames=total, duration=round(float(total / fps), 5),
                track_id=track["id"] if track else None, track_path=track["path"] if track else None,
                music_start=round(music_start, 4), cuts=[round(float(c.out_start), 4) for c in clips],
                clips=clips, warnings=warnings)


def candidate_scenes(con: sqlite3.Connection, st: dict) -> list[dict]:
    sql = ("SELECT sc.*, s.path, s.width, s.height, s.sar, s.fps AS src_fps, s.has_audio FROM scenes sc "
           "JOIN sources s ON s.id = sc.source_id WHERE s.status='ready' AND sc.motion_pct >= ? AND sc.brightness >= ?")
    args: list = [float(st["min_motion"]), float(st["min_brightness"])]
    if st["source_ids"]:
        sql += f" AND sc.source_id IN ({','.join('?' * len(st['source_ids']))})"
        args += [int(x) for x in st["source_ids"]]
    for tag in [t.strip().lower() for t in str(st["tags"] or "").split(",") if t.strip()]:
        sql += " AND (',' || lower(sc.tags) || ',') LIKE ?"
        args.append(f"%,{tag},%")
    rows = [dict(r) for r in con.execute(sql, args)]
    q = str(st["query"] or "").strip()
    if q:
        hits = [dict(r) for r in con.execute(
            "SELECT t.owner_id, t.start, t.end FROM transcripts_fts f JOIN transcripts t ON t.id = f.rowid "
            "WHERE transcripts_fts MATCH ? AND t.owner_kind='source'", (q,))]
        pad = 4.0
        rows = [r for r in rows if any(h["owner_id"] == r["source_id"] and r["start"] < h["end"] + pad
                                       and r["end"] > h["start"] - pad for h in hits)]
    return rows


def _plan_auto(con, st, fps, track) -> Plan:
    rng = random.Random(int(st["seed"]))
    cands = candidate_scenes(con, st)
    if not cands:
        raise ValueError("nenhuma cena candidata com esses filtros")
    wanted = float(st["duration"] or 30.0)
    music_start, duration = _resolve_window(st, track, wanted)
    grid = cut_grid(track, music_start, duration, fps, st["pace"], float(st["min_cut"]))
    if track is None:  # no music: regular 1.5 s cuts
        step = int(round(1.5 * fps))
        total = int(round(duration * fps))
        grid = list(range(0, total, step)) + [total]
        if total - grid[-2] < step // 2 and len(grid) > 2:
            grid.pop(-2)
    maxslow = float(st["max_slowdown"])
    used: set[int] = set()
    clips: list[Clip] = []
    prev_src = None
    for a, b in zip(grid[:-1], grid[1:]):
        frames = b - a
        L = frames / fps
        e = energy_at(track, music_start + a / fps) if track else 0.6
        best, best_cost = None, 1e9
        for c in cands:
            margin = 2.0 / c["src_fps"]
            usable = c["duration"] - 2 * margin
            if usable * maxslow < L or c["id"] in used:
                continue
            cost = abs(c["motion_pct"] - e) + (0.3 if c["source_id"] == prev_src else 0) \
                + (0.15 if usable < L else 0) - 0.05 * c["rating"] + rng.random() * 0.25
            if cost < best_cost:
                best, best_cost = c, cost
        if best is None:
            if used:
                used.clear()
                best = min((c for c in cands if (c["duration"] - 4.0 / c["src_fps"]) * maxslow >= L),
                           key=lambda c: abs(c["motion_pct"] - e) + rng.random() * 0.25, default=None)
            if best is None:
                raise ValueError(f"nenhuma cena com duração ≥ {L / maxslow:.2f}s")
        used.add(best["id"])
        prev_src = best["source_id"]
        margin = 2.0 / best["src_fps"]
        lo, hi = best["start"] + margin, best["end"] - margin
        samples = jload(best["samples"], [])
        if hi - lo >= L:
            s0, src_len = _best_window(samples, lo, hi, float(L)), float(L)
        else:
            s0, src_len = lo, hi - lo
        src_row = {"id": best["source_id"], "path": best["path"], "width": best["width"], "height": best["height"],
                   "sar": best["sar"], "fps": best["src_fps"], "has_audio": best["has_audio"]}
        clips.append(_clip(src_row, best["id"], s0, src_len, frames, fps, a / fps, samples))
    total = grid[-1]
    return Plan(fps=f"{fps.numerator}/{fps.denominator}", total_frames=total, duration=round(float(total / fps), 5),
                track_id=track["id"] if track else None, track_path=track["path"] if track else None,
                music_start=round(music_start, 4), cuts=[round(float(c.out_start), 4) for c in clips],
                clips=clips)
