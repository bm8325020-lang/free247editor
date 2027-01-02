"""ffprobe / ffmpeg helpers with progress reporting and cancellation."""
from __future__ import annotations

import json
import shutil
import subprocess
import threading
from collections import deque
from fractions import Fraction
from pathlib import Path
from typing import Callable

ProgressFn = Callable[[float, str], None]


class FFmpegError(RuntimeError):
    pass


def require_binaries() -> None:
    for b in ("ffmpeg", "ffprobe"):
        if shutil.which(b) is None:
            raise FFmpegError(f"{b} não encontrado no PATH")


def ffprobe(path: Path | str) -> dict:
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", str(path)],
        capture_output=True, text=True)
    if out.returncode != 0:
        raise FFmpegError(f"ffprobe falhou em {path}: {out.stderr.strip()[-500:]}")
    return json.loads(out.stdout)


def _fraction(s: str | None) -> Fraction | None:
    if not s or s in ("0/0", "N/A"):
        return None
    try:
        f = Fraction(s)
    except (ValueError, ZeroDivisionError):
        return None
    return f if f > 0 else None


def probe_video(path: Path | str) -> dict:
    info = ffprobe(path)
    v = next((s for s in info["streams"] if s.get("codec_type") == "video"
              and not s.get("disposition", {}).get("attached_pic")), None)
    if v is None:
        raise FFmpegError(f"sem stream de vídeo: {path}")
    a = next((s for s in info["streams"] if s.get("codec_type") == "audio"), None)
    fps = _fraction(v.get("avg_frame_rate")) or _fraction(v.get("r_frame_rate")) or Fraction(24000, 1001)
    # Normalize NTSC-ish rates to their exact rationals.
    for exact in (Fraction(24000, 1001), Fraction(30000, 1001), Fraction(60000, 1001)):
        if abs(float(fps) - float(exact)) < 0.01:
            fps = exact
    sar = _fraction(v.get("sample_aspect_ratio")) or Fraction(1)
    dur = float(v.get("duration") or info["format"].get("duration") or 0)
    w, h = int(v["width"]), int(v["height"])
    rot = 0
    for sd in v.get("side_data_list", []) or []:
        if "rotation" in sd:
            rot = int(sd["rotation"])
    if abs(rot) in (90, 270):
        w, h = h, w
    return {
        "duration": dur, "fps": float(fps), "fps_str": f"{fps.numerator}/{fps.denominator}",
        "width": w, "height": h, "sar": float(sar), "has_audio": a is not None,
    }


def probe_audio_duration(path: Path | str) -> float:
    info = ffprobe(path)
    return float(info["format"].get("duration") or 0)


def run_ffmpeg(args: list[str], duration: float | None = None, progress: ProgressFn | None = None,
               label: str = "ffmpeg", cwd: Path | str | None = None) -> None:
    """Run ffmpeg; report progress in [0,1] from -progress output. progress() may raise to cancel."""
    cmd = ["ffmpeg", "-hide_banner", "-nostdin", "-y", "-loglevel", "error", "-progress", "pipe:1", "-nostats", *args]
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, bufsize=1, cwd=cwd)
    err_tail: deque[str] = deque(maxlen=40)

    def _drain() -> None:
        assert proc.stderr is not None
        for line in proc.stderr:
            err_tail.append(line.rstrip())

    t = threading.Thread(target=_drain, daemon=True)
    t.start()
    try:
        assert proc.stdout is not None
        for line in proc.stdout:
            if progress and duration and line.startswith("out_time_us="):
                try:
                    us = int(line.split("=", 1)[1])
                except ValueError:
                    continue
                progress(max(0.0, min(1.0, us / 1e6 / duration)), label)
        rc = proc.wait()
    except BaseException:
        proc.kill()
        proc.wait()
        raise
    t.join(timeout=2)
    if rc != 0:
        raise FFmpegError(f"{label} falhou (rc={rc}): " + "\n".join(err_tail))


def extract_audio(src: Path | str, dst: Path | str, sr: int = 16000) -> Path:
    dst = Path(dst)
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp = dst.with_suffix(".tmp.wav")
    run_ffmpeg(["-i", str(src), "-vn", "-map", "0:a:0", "-ac", "1", "-ar", str(sr), "-c:a", "pcm_s16le", str(tmp)],
               label="extract_audio")
    tmp.replace(dst)
    return dst
