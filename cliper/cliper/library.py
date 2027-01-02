"""Library scanning: register files and enqueue indexing / analysis."""
from __future__ import annotations

import sqlite3
from pathlib import Path

from .audio import register_track
from .config import AUDIO_EXT, VIDEO_EXT, get_settings
from .ingest import discover, register_source
from .jobs import enqueue


def add_video(con: sqlite3.Connection, path: Path, force: bool = False) -> dict:
    sid, needs = register_source(con, path.resolve())
    job = enqueue(con, "index_source", {"source_id": sid}, dedupe_key=f"index:{sid}") if (needs or force) else None
    return {"source_id": sid, "job_id": job}


def add_track(con: sqlite3.Connection, path: Path, force: bool = False) -> dict:
    tid, needs = register_track(con, path.resolve())
    job = enqueue(con, "analyze_track", {"track_id": tid}, dedupe_key=f"analyze:{tid}", priority=1) if (needs or force) else None
    return {"track_id": tid, "job_id": job}


def scan(con: sqlite3.Connection, video_roots: list[Path] | None = None, music_roots: list[Path] | None = None) -> dict:
    s = get_settings()
    vids = discover(video_roots or s.library, VIDEO_EXT)
    mus = discover(music_roots or s.music, AUDIO_EXT)
    v = [add_video(con, p) for p in vids]
    m = [add_track(con, p) for p in mus]
    return {"videos": len(vids), "tracks": len(mus),
            "jobs": [x["job_id"] for x in v + m if x["job_id"]]}
