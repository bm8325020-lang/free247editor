"""SQLite-backed job queue and worker threads (index, analyze, transcribe, render)."""
from __future__ import annotations

import logging
import re
import sqlite3
import threading
import time
import traceback
from pathlib import Path
from typing import Callable

from .config import get_settings
from .db import connect, jdump, jload, tx

log = logging.getLogger("cliper.jobs")


class Canceled(Exception):
    pass


def enqueue(con: sqlite3.Connection, kind: str, payload: dict, dedupe_key: str | None = None, priority: int = 0) -> int:
    if dedupe_key:
        r = con.execute("SELECT id FROM jobs WHERE dedupe_key=? AND status IN ('queued','running')", (dedupe_key,)).fetchone()
        if r:
            return int(r["id"])
    cur = con.execute("INSERT INTO jobs(kind, payload, dedupe_key, priority) VALUES (?,?,?,?)",
                      (kind, jdump(payload), dedupe_key, priority))
    return int(cur.lastrowid)


def claim(con: sqlite3.Connection) -> sqlite3.Row | None:
    with tx(con):
        r = con.execute("SELECT id FROM jobs WHERE status='queued' ORDER BY priority DESC, id LIMIT 1").fetchone()
        if r is None:
            return None
        con.execute("UPDATE jobs SET status='running', started_at=datetime('now'), attempts=attempts+1,"
                    " progress=0, message='' WHERE id=?", (r["id"],))
        return con.execute("SELECT * FROM jobs WHERE id=?", (r["id"],)).fetchone()


def recover(con: sqlite3.Connection) -> int:
    """Requeue jobs left running by a crashed process."""
    return con.execute("UPDATE jobs SET status='queued' WHERE status='running'").rowcount


def cancel(con: sqlite3.Connection, job_id: int) -> str:
    r = con.execute("SELECT status FROM jobs WHERE id=?", (job_id,)).fetchone()
    if r is None:
        raise KeyError(job_id)
    if r["status"] == "queued":
        con.execute("UPDATE jobs SET status='canceled', finished_at=datetime('now') WHERE id=?", (job_id,))
        return "canceled"
    if r["status"] == "running":
        con.execute("UPDATE jobs SET cancel=1 WHERE id=?", (job_id,))
        return "cancel_requested"
    return r["status"]


# ---------------------------------------------------------------- handlers

def _h_index(con, payload, progress):
    from .ingest import index_source
    return index_source(con, int(payload["source_id"]), progress)


def _h_analyze(con, payload, progress):
    from .audio import analyze_track
    return analyze_track(con, int(payload["track_id"]), progress)


def _h_transcribe(con, payload, progress):
    from .transcribe import transcribe_owner
    return transcribe_owner(con, payload["kind"], int(payload["owner_id"]), payload.get("language"), progress)


def _slug(s: str) -> str:
    return re.sub(r"[^A-Za-z0-9_-]+", "-", s).strip("-")[:48] or "clip"


def _h_render(con, payload, progress, job_id):
    from .montage import build_plan, merged_settings
    from .render import render_plan
    s = get_settings()
    pid = int(payload["project_id"])
    aspect = payload["aspect"]
    proj = con.execute("SELECT * FROM projects WHERE id=?", (pid,)).fetchone()
    if proj is None:
        raise KeyError(f"projeto {pid} não existe")
    st = merged_settings(jload(proj["settings"], {}))
    plan = build_plan(con, pid)
    name = f"{_slug(proj['name'])}_p{pid}_j{job_id}_{aspect.replace(':', 'x')}.mp4"
    out = s.renders / name
    res = render_plan(con, plan, st, aspect, out, s.work / f"job_{job_id}", progress)
    con.execute("INSERT INTO renders(project_id, job_id, aspect, path, duration, width, height, plan) VALUES (?,?,?,?,?,?,?,?)",
                (pid, job_id, aspect, res["path"], res["duration"], res["width"], res["height"], jdump(plan.to_dict())))
    res["url"] = f"/renders/{name}"
    res["warnings"] = plan.warnings
    return res


HANDLERS: dict[str, Callable] = {"index_source": _h_index, "analyze_track": _h_analyze,
                                 "transcribe": _h_transcribe, "render": _h_render}


def run_job(con: sqlite3.Connection, job: sqlite3.Row) -> None:
    job_id = int(job["id"])
    last = [0.0]

    def progress(frac: float, msg: str = "") -> None:
        now = time.monotonic()
        if now - last[0] < 0.3 and frac < 1.0:
            return
        last[0] = now
        r = con.execute("UPDATE jobs SET progress=?, message=? WHERE id=? RETURNING cancel",
                        (round(float(frac), 4), msg, job_id)).fetchone()
        if r and r["cancel"]:
            raise Canceled()

    payload = jload(job["payload"], {})
    try:
        h = HANDLERS[job["kind"]]
        result = h(con, payload, progress, job_id) if job["kind"] == "render" else h(con, payload, progress)
        con.execute("UPDATE jobs SET status='done', progress=1, message='ok', result=?, finished_at=datetime('now')"
                    " WHERE id=?", (jdump(result), job_id))
    except Canceled:
        con.execute("UPDATE jobs SET status='canceled', finished_at=datetime('now') WHERE id=?", (job_id,))
    except Exception as e:  # noqa: BLE001 - job boundary: record and continue
        log.exception("job %s falhou", job_id)
        con.execute("UPDATE jobs SET status='error', error=?, finished_at=datetime('now') WHERE id=?",
                    (f"{type(e).__name__}: {e}\n{traceback.format_exc()[-2000:]}", job_id))
        if job["kind"] == "index_source":
            con.execute("UPDATE sources SET status='error', error=? WHERE id=?", (str(e), payload.get("source_id")))
        elif job["kind"] == "analyze_track":
            con.execute("UPDATE tracks SET status='error', error=? WHERE id=?", (str(e), payload.get("track_id")))


def drain(con: sqlite3.Connection | None = None) -> int:
    """Run queued jobs synchronously until the queue is empty. Returns number of jobs run."""
    own = con is None
    con = con or connect()
    n = 0
    try:
        while (job := claim(con)) is not None:
            run_job(con, job)
            n += 1
    finally:
        if own:
            con.close()
    return n


class Worker(threading.Thread):
    def __init__(self, idx: int, stop: threading.Event):
        super().__init__(name=f"cliper-worker-{idx}", daemon=True)
        self.stop = stop

    def run(self) -> None:
        con = connect()
        try:
            while not self.stop.is_set():
                job = claim(con)
                if job is None:
                    self.stop.wait(0.5)
                    continue
                run_job(con, job)
        finally:
            con.close()


def start_workers(n: int | None = None) -> tuple[list[Worker], threading.Event]:
    stop = threading.Event()
    con = connect()
    try:
        recover(con)
    finally:
        con.close()
    ws = [Worker(i, stop) for i in range(n or get_settings().workers)]
    for w in ws:
        w.start()
    return ws, stop
