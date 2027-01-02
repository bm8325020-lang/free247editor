"""Render a Plan: per-clip frame-exact segments → concat → subtitles + music mix → final MP4."""
from __future__ import annotations

import shutil
import sqlite3
from fractions import Fraction
from pathlib import Path

from .config import ASPECTS, get_settings
from .media import ProgressFn, probe_video, run_ffmpeg
from .montage import Plan
from .reframe import crop_fraction, crop_path, video_filter
from .subtitles import chunk_lines, plan_events, write_ass


def _atempo(speed: float) -> str:
    parts, s = [], speed
    while s < 0.5:
        parts.append("atempo=0.5")
        s /= 0.5
    while s > 2.0:
        parts.append("atempo=2.0")
        s /= 2.0
    if abs(s - 1.0) > 1e-4:
        parts.append(f"atempo={s:.6f}")
    return ",".join(parts) or "anull"


def render_clip(clip, i: int, aspect: str, fps: Fraction, mode: str, work: Path) -> Path:
    s = get_settings()
    out_w, out_h = ASPECTS[aspect]
    dur = clip.frames / fps
    path = crop_path(clip.samples, clip.src_start, clip.src_len, crop_fraction(clip.src_w, clip.src_h, clip.sar, aspect)) \
        if mode == "smart" else []
    chain = video_filter(aspect, out_w, out_h, clip.src_w, clip.src_h, clip.sar, mode, path)
    fps_s = f"{fps.numerator}/{fps.denominator}"
    vf = (f"[0:v]setpts=PTS-STARTPTS,{chain},setpts=(PTS-STARTPTS)/{clip.speed:.6f},fps={fps_s},"
          f"tpad=stop_mode=clone:stop_duration=2,format=yuv420p,setsar=1[v]")
    args = ["-ss", f"{clip.src_start:.6f}", "-t", f"{clip.src_len + 0.5:.6f}", "-i", clip.path]
    if clip.has_audio:
        af = (f"[0:a:0]asetpts=PTS-STARTPTS,aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,"
              f"{_atempo(clip.speed)},apad,atrim=0:{float(dur):.6f}[a]")
    else:
        args += ["-f", "lavfi", "-i", "anullsrc=r=48000:cl=stereo"]
        af = f"[1:a]atrim=0:{float(dur):.6f}[a]"
    out = work / f"clip_{i:04d}.mkv"
    args += ["-filter_complex", f"{vf};{af}", "-map", "[v]", "-map", "[a]", "-frames:v", str(clip.frames),
             "-r", fps_s, "-c:v", "libx264", "-preset", "veryfast", "-crf", "12", "-g", str(max(1, clip.frames)),
             "-pix_fmt", "yuv420p", "-c:a", "pcm_s16le", "-ar", "48000", str(out)]
    run_ffmpeg(args, label=f"clip {i}")
    return out


def render_plan(con: sqlite3.Connection, plan: Plan, settings: dict, aspect: str, out_path: Path,
                work: Path, progress: ProgressFn | None = None) -> dict:
    s = get_settings()
    if aspect not in ASPECTS:
        raise ValueError(f"aspecto inválido: {aspect}")
    out_w, out_h = ASPECTS[aspect]
    fps = Fraction(plan.fps)
    fps_s = f"{fps.numerator}/{fps.denominator}"
    mode = settings.get("reframe", "smart")
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    n = len(plan.clips)
    parts = []
    for i, c in enumerate(plan.clips):
        parts.append(render_clip(c, i, aspect, fps, mode, work))
        if progress:
            progress(0.8 * (i + 1) / n, f"clipe {i + 1}/{n}")
    (work / "list.txt").write_text("".join(f"file '{p.name}'\n" for p in parts), encoding="utf-8")
    run_ffmpeg(["-f", "concat", "-safe", "0", "-i", str(work / "list.txt"), "-c", "copy", str(work / "concat.mkv")],
               label="concat")

    dur = plan.total_frames / fps
    durf = float(dur)
    lines = chunk_lines(plan_events(con, plan, settings), 22 if out_h > out_w else 42)
    vchain = "null"
    if lines:
        write_ass(lines, work / "subs.ass", out_w, out_h, s.font)
        vchain = "subtitles=filename=subs.ass"
    args = ["-i", "concat.mkv"]
    mg, sg = float(settings.get("music_gain", 1.0)), float(settings.get("source_gain", 0.0))
    fade = min(float(settings.get("fade_out", 0.8)), durf / 4)
    if plan.track_path:
        args += ["-ss", f"{plan.music_start:.6f}", "-t", f"{durf + 0.5:.6f}", "-i", plan.track_path]
        music = (f"[1:a]aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo,atrim=0:{durf:.6f},"
                 f"asetpts=PTS-STARTPTS,afade=t=in:st=0:d=0.02,afade=t=out:st={durf - fade:.6f}:d={fade:.6f},"
                 f"volume={mg}")
        if sg > 0:
            achain = f"{music}[m];[0:a]volume={sg}[s];[m][s]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.97[a]"
        else:
            achain = f"{music},alimiter=limit=0.97[a]"
    else:
        achain = f"[0:a]volume={sg if sg > 0 else 1.0},atrim=0:{durf:.6f}[a]"
    fc = f"[0:v]{vchain}[v];{achain}"
    args += ["-filter_complex", fc, "-map", "[v]", "-map", "[a]", "-frames:v", str(plan.total_frames), "-r", fps_s,
             "-c:v", "libx264", "-preset", s.x264_preset, "-crf", str(s.crf), "-pix_fmt", "yuv420p",
             "-profile:v", "high", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart",
             "final.mp4"]

    def fin(f: float, msg: str) -> None:
        if progress:
            progress(0.8 + 0.2 * f, "final")

    run_ffmpeg(args, duration=durf, progress=fin, label="final", cwd=work)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(work / "final.mp4"), out_path)
    shutil.rmtree(work, ignore_errors=True)
    meta = probe_video(out_path)
    return {"path": str(out_path), "duration": meta["duration"], "width": meta["width"], "height": meta["height"],
            "subtitle_lines": len(lines)}
