"""Ingestion and indexing: probe, scene cut detection, per-scene visual/audio analysis, thumbnails."""
from __future__ import annotations

import bisect
import re
import sqlite3
import time
from dataclasses import dataclass, field
from pathlib import Path

import cv2
import numpy as np

from .config import VIDEO_EXT, get_settings
from .db import jdump, tx
from .media import ProgressFn, extract_audio, probe_video

ANALYSIS_W = 192          # analysis width in px
SAMPLES_PER_SEC = 6       # visual samples per second of footage
MIN_SCENE_SEC = 0.30


# ---------------------------------------------------------------- naming

_JUNK = re.compile(r"(?i)\b(?:\d{3,4}p|x26[45]|h\.?26[45]|hevc|avc|aac\d*(?:\.\d)?|flac|opus|10bit|8bit|"
                   r"bd(?:rip)?|web(?:-?dl|rip)?|blu-?ray|dual[- ]audio|multi[- ]?subs?|uncensored)\b")


def parse_name(path: Path) -> tuple[str, str | None, int | None]:
    stem = path.stem
    s = re.sub(r"\[[^\]]*\]|\([^)]*\)|\{[^}]*\}", " ", stem)
    s = re.sub(r"[._]+", " ", s)
    s = _JUNK.sub(" ", s)
    s = re.sub(r"\s+", " ", s).strip(" -")
    m = re.search(r"(?i)\bS(\d{1,2})\s*E(\d{1,4})\b", s)
    if m:
        series = s[: m.start()].strip(" -") or None
        return s or stem, series, int(m.group(2))
    m = re.search(r"(?i)(?:^|\s)(?:-\s*)?(?:ep(?:isode)?\.?\s*|#|第)?(\d{1,4})(?:v\d)?(?:話)?\s*(?:-.*)?$", s)
    if m:
        series = s[: m.start()].strip(" -") or None
        if series:
            return s, series, int(m.group(1))
    return s or stem, s or None, None


def discover(roots: list[Path], exts: set[str]) -> list[Path]:
    out: list[Path] = []
    for root in roots:
        if root.is_file() and root.suffix.lower() in exts:
            out.append(root.resolve())
            continue
        if not root.exists():
            continue
        for p in root.rglob("*"):
            if p.is_file() and p.suffix.lower() in exts and not p.name.startswith("."):
                out.append(p.resolve())
    return sorted(set(out))


def register_source(con: sqlite3.Connection, path: Path) -> tuple[int, bool]:
    """Insert or refresh a source row. Returns (id, needs_indexing)."""
    st = path.stat()
    title, series, ep = parse_name(path)
    r = con.execute("SELECT id, size_bytes, mtime, status FROM sources WHERE path=?", (str(path),)).fetchone()
    if r is None:
        cur = con.execute(
            "INSERT INTO sources(path, title, series, episode, size_bytes, mtime) VALUES (?,?,?,?,?,?)",
            (str(path), title, series, ep, st.st_size, st.st_mtime))
        return int(cur.lastrowid), True
    changed = r["size_bytes"] != st.st_size or abs((r["mtime"] or 0) - st.st_mtime) > 1e-3
    if changed:
        con.execute("UPDATE sources SET size_bytes=?, mtime=?, status='pending', error=NULL WHERE id=?",
                    (st.st_size, st.st_mtime, r["id"]))
    return int(r["id"]), changed or r["status"] in ("pending", "error")


# ---------------------------------------------------------------- scene detection

def detect_cuts(path: Path, fps: float, duration: float, progress: ProgressFn | None = None) -> list[tuple[float, float]]:
    from scenedetect import SceneManager, open_video
    from scenedetect.detectors import AdaptiveDetector, ContentDetector

    s = get_settings()
    min_len = max(2, int(round(fps * MIN_SCENE_SEC)))
    if s.detector == "content":
        det = ContentDetector(threshold=s.detector_threshold or 27.0, min_scene_len=min_len)
    else:
        det = AdaptiveDetector(adaptive_threshold=s.detector_threshold or 3.0, min_scene_len=min_len,
                               min_content_val=15.0)
    video = open_video(str(path), backend="opencv")
    sm = SceneManager()
    sm.auto_downscale = True
    sm.add_detector(det)
    chunk = 30.0
    end = chunk
    while True:
        n = sm.detect_scenes(video, end_time=min(end, duration + 1.0))
        if progress and duration:
            progress(min(1.0, end / duration), "cortes")
        if n == 0 or end >= duration + 1.0:
            break
        end += chunk
    scenes = sm.get_scene_list(start_in_scene=True)
    secs = lambda tc: float(tc.seconds) if hasattr(type(tc), "seconds") else tc.get_seconds()
    out = [(secs(a), secs(b)) for a, b in scenes]
    if not out:
        out = [(0.0, duration)]
    return out


# ---------------------------------------------------------------- visual analysis

def spectral_residual(gray: np.ndarray) -> np.ndarray:
    """Hou & Zhang spectral residual saliency on a small grayscale image (float32, 0..1)."""
    h, w = gray.shape
    small = cv2.resize(gray, (64, max(8, int(round(64 * h / w)))), interpolation=cv2.INTER_AREA)
    f = np.fft.fft2(small)
    log_amp = np.log(np.abs(f) + 1e-6).astype(np.float32)
    phase = np.angle(f)
    residual = log_amp - cv2.blur(log_amp, (3, 3))
    sal = np.abs(np.fft.ifft2(np.exp(residual + 1j * phase))) ** 2
    sal = cv2.GaussianBlur(sal.astype(np.float32), (0, 0), 2.5)
    sal = cv2.resize(sal, (w, h), interpolation=cv2.INTER_LINEAR)
    mx = float(sal.max())
    return sal / mx if mx > 0 else sal


def focus_center(gray: np.ndarray, prev: np.ndarray | None, crop_frac: float) -> tuple[float, float]:
    """Return (x_center 0..1 of best crop window, motion 0..1)."""
    h, w = gray.shape
    sal = spectral_residual(gray)
    motion = 0.0
    if prev is not None:
        diff = cv2.absdiff(gray, prev)
        motion = float(diff.mean())
        mot = cv2.GaussianBlur(diff, (0, 0), 3)
        mm = float(mot.max())
        interest = 0.6 * sal + 0.4 * (mot / mm if mm > 0 else mot)
    else:
        interest = sal
    xs = (np.arange(w, dtype=np.float32) + 0.5) / w
    prior = 0.35 + 0.65 * np.exp(-((xs - 0.5) ** 2) / (2 * 0.3 ** 2))
    profile = interest.sum(axis=0) * prior
    if crop_frac >= 0.999:
        return 0.5, motion
    win = max(1, int(round(crop_frac * w)))
    cs = np.concatenate([[0.0], np.cumsum(profile)])
    sums = cs[win:] - cs[:-win]
    best = int(np.argmax(sums))
    return (best + win / 2) / w, motion


@dataclass
class SceneAcc:
    start: float
    end: float
    start_f: int
    end_f: int
    samples: list = field(default_factory=list)   # [t, x, motion]
    bright: list = field(default_factory=list)
    thumb_done: bool = False


def analyze_frames(path: Path, scenes: list[SceneAcc], fps: float, width: int, height: int, sar: float,
                   thumb_dir: Path, progress: ProgressFn | None = None) -> None:
    crop_frac = min(1.0, (height * 9 / 16) / (width * sar))
    stride = max(1, int(round(fps / SAMPLES_PER_SEC)))
    gap = max(1, int(round(fps / 8)))          # anime animates on 2s/3s: compare ~3 frames apart
    starts = [s.start_f for s in scenes]

    wanted: dict[int, str] = {}                # frame -> role ('s' sample, 'p' prev, 't' thumb+sample)
    for sc in scenes:
        first = min(sc.start_f + 1, sc.end_f - 1)
        mid = (sc.start_f + sc.end_f) // 2
        for f in range(first, sc.end_f, stride):
            wanted[f] = "s"
            if f - gap >= sc.start_f:
                wanted.setdefault(f - gap, "p")
        wanted[mid] = "t"
        if mid - gap >= sc.start_f:
            wanted.setdefault(mid - gap, "p")
    if not wanted:
        return
    last_needed = max(wanted)
    total = max(1, last_needed)
    prev_cache: dict[int, np.ndarray] = {}

    cap = cv2.VideoCapture(str(path))
    if not cap.isOpened():
        raise RuntimeError(f"OpenCV não abriu {path}")
    ah = max(2, int(round(ANALYSIS_W * height / (width * sar))))
    thumb_dir.mkdir(parents=True, exist_ok=True)
    f = -1
    last_report = time.monotonic()
    try:
        while f < last_needed:
            if not cap.grab():
                break
            f += 1
            role = wanted.get(f)
            if role is None:
                continue
            ok, frame = cap.retrieve()
            if not ok:
                continue
            small = cv2.resize(frame, (ANALYSIS_W, ah), interpolation=cv2.INTER_AREA)
            gray = cv2.cvtColor(small, cv2.COLOR_BGR2GRAY).astype(np.float32) / 255.0
            prev_cache[f] = gray
            if role == "p":
                continue
            i = bisect.bisect_right(starts, f) - 1
            if i < 0:
                continue
            sc = scenes[i]
            prev = prev_cache.get(f - gap)
            x, m = focus_center(gray, prev, crop_frac)
            t = f / fps
            sc.samples.append([round(t, 3), round(x, 4), round(m, 5)])
            sc.bright.append(float(gray.mean()))
            if role == "t" and not sc.thumb_done:
                tw = 320
                th = int(round(tw * height / (width * sar))) // 2 * 2
                cv2.imwrite(str(thumb_dir / f"{i:05d}.jpg"), cv2.resize(frame, (tw, th), interpolation=cv2.INTER_AREA),
                            [cv2.IMWRITE_JPEG_QUALITY, 82])
                sc.thumb_done = True
            # drop stale prev frames
            if len(prev_cache) > 64:
                for k in [k for k in prev_cache if k < f - 4 * gap]:
                    prev_cache.pop(k, None)
            if progress and time.monotonic() - last_report > 0.5:
                progress(f / total, "análise visual")
                last_report = time.monotonic()
    finally:
        cap.release()


def scene_audio_db(wav: Path, scenes: list[SceneAcc]) -> list[float | None]:
    import soundfile as sf
    y, sr = sf.read(str(wav), dtype="float32", always_2d=False)
    if y.ndim > 1:
        y = y.mean(axis=1)
    out: list[float | None] = []
    for sc in scenes:
        seg = y[int(sc.start * sr): int(sc.end * sr)]
        if seg.size == 0:
            out.append(None)
            continue
        rms = float(np.sqrt(np.mean(seg.astype(np.float64) ** 2)))
        out.append(round(20 * np.log10(max(rms, 1e-6)), 2))
    return out


# ---------------------------------------------------------------- entry point

def index_source(con: sqlite3.Connection, source_id: int, progress: ProgressFn | None = None) -> dict:
    s = get_settings()
    src = con.execute("SELECT * FROM sources WHERE id=?", (source_id,)).fetchone()
    if src is None:
        raise KeyError(f"source {source_id} não existe")
    path = Path(src["path"])
    if not path.exists():
        raise FileNotFoundError(path)

    def p(frac: float, msg: str, lo: float, hi: float) -> None:
        if progress:
            progress(lo + (hi - lo) * frac, msg)

    con.execute("UPDATE sources SET status='indexing', error=NULL WHERE id=?", (source_id,))
    meta = probe_video(path)
    con.execute("UPDATE sources SET duration=?, fps=?, fps_str=?, width=?, height=?, sar=?, has_audio=? WHERE id=?",
                (meta["duration"], meta["fps"], meta["fps_str"], meta["width"], meta["height"], meta["sar"],
                 int(meta["has_audio"]), source_id))
    fps = meta["fps"]

    cuts = detect_cuts(path, fps, meta["duration"], lambda f, m: p(f, m, 0.0, 0.45))
    scenes: list[SceneAcc] = []
    for a, b in cuts:
        fa, fb = int(round(a * fps)), int(round(b * fps))
        if fb - fa < 1:
            continue
        scenes.append(SceneAcc(start=fa / fps, end=fb / fps, start_f=fa, end_f=fb))

    thumb_dir = s.thumbs / str(source_id)
    for old in thumb_dir.glob("*.jpg") if thumb_dir.exists() else []:
        old.unlink()
    analyze_frames(path, scenes, fps, meta["width"], meta["height"], meta["sar"], thumb_dir,
                   lambda f, m: p(f, m, 0.45, 0.9))

    audio_db: list[float | None] = [None] * len(scenes)
    if meta["has_audio"]:
        p(0, "áudio", 0.9, 1.0)
        wav = s.cache / "audio" / f"src_{source_id}.wav"
        extract_audio(path, wav)
        audio_db = scene_audio_db(wav, scenes)

    motions = np.array([np.mean([x[2] for x in sc.samples[1:]]) if len(sc.samples) > 1 else
                        (sc.samples[0][2] if sc.samples else 0.0) for sc in scenes], dtype=np.float64)
    order = motions.argsort().argsort() if len(motions) else np.array([])
    denom = max(1, len(motions) - 1)

    with tx(con):
        con.execute("DELETE FROM scenes WHERE source_id=?", (source_id,))
        for i, sc in enumerate(scenes):
            xs = [x[1] for x in sc.samples]
            thumb = f"{source_id}/{i:05d}.jpg" if sc.thumb_done else None
            con.execute(
                "INSERT INTO scenes(source_id, idx, start_frame, end_frame, start, end, duration, motion, motion_pct,"
                " brightness, audio_db, focus_x, samples, thumb) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (source_id, i, sc.start_f, sc.end_f, round(sc.start, 4), round(sc.end, 4),
                 round(sc.end - sc.start, 4), round(float(motions[i]), 5), round(float(order[i]) / denom, 4),
                 round(float(np.mean(sc.bright)) if sc.bright else 0.0, 4), audio_db[i],
                 round(float(np.median(xs)) if xs else 0.5, 4), jdump(sc.samples), thumb))
        con.execute("UPDATE sources SET status='ready', indexed_at=datetime('now') WHERE id=?", (source_id,))
    if progress:
        progress(1.0, "pronto")
    return {"source_id": source_id, "scenes": len(scenes)}
