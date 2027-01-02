"""FastAPI app: catalog, marks, projects, render queue, media streaming, static UI."""
from __future__ import annotations

import mimetypes
import re
import shutil
import sqlite3
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Iterator, Literal

from fastapi import Depends, FastAPI, File, HTTPException, Query, Request, UploadFile
from fastapi.responses import FileResponse, StreamingResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field

from . import __version__
from .config import ASPECTS, AUDIO_EXT, VIDEO_EXT, WEB_DIR, get_settings
from .db import connect, init_db, jdump, jload, row, rows, tx
from .jobs import cancel, enqueue, start_workers
from .library import add_track, add_video, scan
from .montage import DEFAULT_SETTINGS, build_plan, merged_settings


def get_con() -> Iterator[sqlite3.Connection]:
    con = connect()
    try:
        yield con
    finally:
        con.close()


# ------------------------------------------------------------ models
class ScanIn(BaseModel):
    video_paths: list[str] = []
    music_paths: list[str] = []

class ScenePatch(BaseModel):
    tags: str | None = None
    rating: int | None = Field(None, ge=-1, le=5)

class MarkIn(BaseModel):
    source_id: int
    start: float = Field(ge=0)
    end: float = Field(gt=0)
    label: str = ""

class ItemIn(BaseModel):
    source_id: int
    start: float = Field(ge=0)
    end: float = Field(gt=0)
    scene_id: int | None = None
    mark_id: int | None = None

class ProjectIn(BaseModel):
    name: str = "Sem título"
    track_id: int | None = None
    settings: dict = {}
    items: list[ItemIn] | None = None

class RenderIn(BaseModel):
    aspects: list[Literal["9:16", "16:9"]] | None = None

class TranscribeIn(BaseModel):
    kind: Literal["source", "track"]
    owner_id: int
    language: str | None = None

class AutoIn(BaseModel):
    name: str = "Auto"
    track_id: int | None = None
    duration: float = Field(30.0, gt=1, le=600)
    aspects: list[Literal["9:16", "16:9"]] = ["9:16", "16:9"]
    settings: dict = {}
    render: bool = True



def create_app(workers: bool = True) -> FastAPI:
    @asynccontextmanager
    async def lifespan(app: FastAPI):
        init_db()
        stop = None
        if workers:
            _, stop = start_workers()
        yield
        if stop:
            stop.set()

    s = get_settings()
    app = FastAPI(title="CLIPER", version=__version__, lifespan=lifespan)
    init_db()

    # ------------------------------------------------------------ helpers
    def _404(what: str):
        raise HTTPException(404, f"{what} não encontrado")

    def _source(con, sid: int) -> dict:
        r = row(con.execute("SELECT * FROM sources WHERE id=?", (sid,)).fetchone())
        if r is None:
            _404("source")
        return r

    def _scene_out(r: dict) -> dict:
        r = dict(r)
        r.pop("samples", None)
        r["thumb_url"] = f"/thumbs/{r['thumb']}" if r.get("thumb") else None
        return r

    def _project(con, pid: int) -> dict:
        p = row(con.execute("SELECT * FROM projects WHERE id=?", (pid,)).fetchone())
        if p is None:
            _404("projeto")
        p["settings"] = merged_settings(jload(p["settings"], {}))
        p["items"] = rows(con.execute(
            "SELECT i.*, s.title AS source_title, sc.thumb FROM project_items i JOIN sources s ON s.id=i.source_id "
            "LEFT JOIN scenes sc ON sc.id=COALESCE(i.scene_id, (SELECT x.id FROM scenes x WHERE x.source_id=i.source_id"
            " AND x.start<=i.start ORDER BY x.start DESC LIMIT 1)) WHERE project_id=? ORDER BY position, i.id", (pid,)))
        for it in p["items"]:
            it["thumb_url"] = f"/thumbs/{it['thumb']}" if it.get("thumb") else None
        return p

    def _replace_items(con, pid: int, items: list[ItemIn]) -> None:
        con.execute("DELETE FROM project_items WHERE project_id=?", (pid,))
        for pos, it in enumerate(items):
            if it.end <= it.start:
                raise HTTPException(422, f"item {pos}: end <= start")
            con.execute("INSERT INTO project_items(project_id, position, source_id, scene_id, mark_id, start, end)"
                        " VALUES (?,?,?,?,?,?,?)", (pid, pos, it.source_id, it.scene_id, it.mark_id, it.start, it.end))

    def _enqueue_renders(con, pid: int, aspects: list[str]) -> list[int]:
        return [enqueue(con, "render", {"project_id": pid, "aspect": a}) for a in aspects]

    # ------------------------------------------------------------ system
    @app.get("/api/health")
    def health(con=Depends(get_con)):
        q = {r["status"]: r["n"] for r in con.execute("SELECT status, COUNT(*) n FROM jobs GROUP BY status")}
        return {"ok": True, "version": __version__, "library": [str(p) for p in s.library],
                "music": [str(p) for p in s.music], "jobs": q, "defaults": DEFAULT_SETTINGS}

    @app.post("/api/library/scan")
    def library_scan(body: ScanIn | None = None, con=Depends(get_con)):
        vr = [Path(p) for p in (body.video_paths if body else [])] or None
        mr = [Path(p) for p in (body.music_paths if body else [])] or None
        return scan(con, vr, mr)

    @app.post("/api/upload/{kind}")
    async def upload(kind: Literal["video", "music"], file: UploadFile = File(...), con=Depends(get_con)):
        ext = Path(file.filename or "").suffix.lower()
        allowed = VIDEO_EXT if kind == "video" else AUDIO_EXT
        if ext not in allowed:
            raise HTTPException(415, f"extensão não suportada: {ext}")
        root = (s.library if kind == "video" else s.music)[0]
        name = re.sub(r"[/\\\x00]", "_", Path(file.filename).name)
        dst = root / name
        with dst.open("wb") as f:
            shutil.copyfileobj(file.file, f, length=4 << 20)
        return add_video(con, dst) if kind == "video" else add_track(con, dst)

    # ------------------------------------------------------------ sources & scenes
    @app.get("/api/sources")
    def list_sources(con=Depends(get_con)):
        return rows(con.execute(
            "SELECT s.*, (SELECT COUNT(*) FROM scenes WHERE source_id=s.id) AS scene_count,"
            " (SELECT COUNT(*) FROM transcripts WHERE owner_kind='source' AND owner_id=s.id) AS transcript_lines"
            " FROM sources s ORDER BY series, episode, title"))

    @app.get("/api/sources/{sid}")
    def get_source(sid: int, con=Depends(get_con)):
        return _source(con, sid)

    @app.post("/api/sources/{sid}/reindex")
    def reindex(sid: int, con=Depends(get_con)):
        _source(con, sid)
        return {"job_id": enqueue(con, "index_source", {"source_id": sid}, dedupe_key=f"index:{sid}")}

    @app.delete("/api/sources/{sid}")
    def delete_source(sid: int, con=Depends(get_con)):
        _source(con, sid)
        con.execute("DELETE FROM transcripts WHERE owner_kind='source' AND owner_id=?", (sid,))
        con.execute("DELETE FROM sources WHERE id=?", (sid,))
        shutil.rmtree(s.thumbs / str(sid), ignore_errors=True)
        return {"deleted": sid}

    @app.get("/api/scenes")
    def list_scenes(source_id: int | None = None, min_motion: float = 0.0, min_duration: float = 0.0,
                    tag: str | None = None, q: str | None = None, order: Literal["time", "motion", "rating"] = "time",
                    limit: int = Query(200, le=2000), offset: int = 0, con=Depends(get_con)):
        sql = ("SELECT sc.*, s.title AS source_title FROM scenes sc JOIN sources s ON s.id=sc.source_id"
               " WHERE sc.motion_pct >= ? AND sc.duration >= ?")
        args: list = [min_motion, min_duration]
        if source_id is not None:
            sql += " AND sc.source_id=?"
            args.append(source_id)
        if tag:
            sql += " AND (',' || lower(sc.tags) || ',') LIKE ?"
            args.append(f"%,{tag.strip().lower()},%")
        if q:
            sql += (" AND EXISTS (SELECT 1 FROM transcripts_fts f JOIN transcripts t ON t.id=f.rowid"
                    " WHERE transcripts_fts MATCH ? AND t.owner_kind='source' AND t.owner_id=sc.source_id"
                    " AND t.start < sc.end + 2 AND t.end > sc.start - 2)")
            args.append(q)
        sql += {"time": " ORDER BY s.series, s.episode, sc.source_id, sc.start",
                "motion": " ORDER BY sc.motion DESC", "rating": " ORDER BY sc.rating DESC, sc.motion DESC"}[order]
        sql += " LIMIT ? OFFSET ?"
        args += [limit, offset]
        try:
            return [_scene_out(r) for r in rows(con.execute(sql, args))]
        except sqlite3.OperationalError as e:
            raise HTTPException(400, f"consulta inválida: {e}")

    @app.patch("/api/scenes/{scene_id}")
    def patch_scene(scene_id: int, body: ScenePatch, con=Depends(get_con)):
        if body.tags is not None:
            tags = ",".join(t.strip() for t in body.tags.split(",") if t.strip())
            con.execute("UPDATE scenes SET tags=? WHERE id=?", (tags, scene_id))
        if body.rating is not None:
            con.execute("UPDATE scenes SET rating=? WHERE id=?", (body.rating, scene_id))
        r = row(con.execute("SELECT * FROM scenes WHERE id=?", (scene_id,)).fetchone())
        if r is None:
            _404("cena")
        return _scene_out(r)

    @app.get("/api/search")
    def search(q: str, limit: int = 100, con=Depends(get_con)):
        try:
            return rows(con.execute(
                "SELECT t.id, t.owner_kind, t.owner_id, t.start, t.end, t.text,"
                " snippet(transcripts_fts, 0, '[', ']', '…', 12) AS snippet FROM transcripts_fts f"
                " JOIN transcripts t ON t.id=f.rowid WHERE transcripts_fts MATCH ? ORDER BY rank LIMIT ?", (q, limit)))
        except sqlite3.OperationalError as e:
            raise HTTPException(400, f"consulta inválida: {e}")

    @app.get("/api/transcripts")
    def transcripts(kind: Literal["source", "track"], owner_id: int, con=Depends(get_con)):
        out = rows(con.execute("SELECT * FROM transcripts WHERE owner_kind=? AND owner_id=? ORDER BY start",
                               (kind, owner_id)))
        for r in out:
            r["words"] = jload(r["words"], [])
        return out

    @app.post("/api/transcribe")
    def transcribe(body: TranscribeIn, con=Depends(get_con)):
        return {"job_id": enqueue(con, "transcribe", body.model_dump(),
                                  dedupe_key=f"transcribe:{body.kind}:{body.owner_id}")}

    @app.get("/api/media/{sid}")
    def media(sid: int, request: Request, con=Depends(get_con)):
        return _ranged(Path(_source(con, sid)["path"]), request)

    # ------------------------------------------------------------ tracks
    @app.get("/api/tracks")
    def list_tracks(con=Depends(get_con)):
        return rows(con.execute("SELECT id, path, title, duration, tempo, status, error,"
                                " json_array_length(beats) AS beat_count FROM tracks ORDER BY title"))

    @app.get("/api/tracks/{tid}")
    def get_track(tid: int, con=Depends(get_con)):
        r = row(con.execute("SELECT * FROM tracks WHERE id=?", (tid,)).fetchone())
        if r is None:
            _404("faixa")
        for k in ("beats", "downbeats", "energy"):
            r[k] = jload(r[k], [])
        return r

    @app.get("/api/tracks/{tid}/audio")
    def track_audio(tid: int, request: Request, con=Depends(get_con)):
        r = con.execute("SELECT path FROM tracks WHERE id=?", (tid,)).fetchone()
        if r is None:
            _404("faixa")
        return _ranged(Path(r["path"]), request)

    @app.post("/api/tracks/{tid}/analyze")
    def analyze(tid: int, con=Depends(get_con)):
        return {"job_id": enqueue(con, "analyze_track", {"track_id": tid}, dedupe_key=f"analyze:{tid}", priority=1)}

    # ------------------------------------------------------------ marks
    @app.get("/api/marks")
    def list_marks(source_id: int | None = None, con=Depends(get_con)):
        if source_id is None:
            return rows(con.execute("SELECT m.*, s.title AS source_title FROM marks m JOIN sources s ON s.id=m.source_id"
                                    " ORDER BY m.id DESC"))
        return rows(con.execute("SELECT * FROM marks WHERE source_id=? ORDER BY start", (source_id,)))

    @app.post("/api/marks")
    def create_mark(body: MarkIn, con=Depends(get_con)):
        src = _source(con, body.source_id)
        if body.end <= body.start or (src["duration"] and body.end > src["duration"] + 0.05):
            raise HTTPException(422, "intervalo inválido")
        cur = con.execute("INSERT INTO marks(source_id, start, end, label) VALUES (?,?,?,?)",
                          (body.source_id, body.start, body.end, body.label))
        return row(con.execute("SELECT * FROM marks WHERE id=?", (cur.lastrowid,)).fetchone())

    @app.delete("/api/marks/{mid}")
    def delete_mark(mid: int, con=Depends(get_con)):
        con.execute("DELETE FROM marks WHERE id=?", (mid,))
        return {"deleted": mid}

    # ------------------------------------------------------------ projects
    @app.get("/api/projects")
    def list_projects(con=Depends(get_con)):
        return rows(con.execute("SELECT p.*, (SELECT COUNT(*) FROM project_items WHERE project_id=p.id) AS item_count"
                                " FROM projects p ORDER BY updated_at DESC"))

    @app.post("/api/projects")
    def create_project(body: ProjectIn, con=Depends(get_con)):
        with tx(con):
            cur = con.execute("INSERT INTO projects(name, track_id, settings) VALUES (?,?,?)",
                              (body.name, body.track_id, jdump(merged_settings(body.settings))))
            pid = int(cur.lastrowid)
            if body.items:
                _replace_items(con, pid, body.items)
        return _project(con, pid)

    @app.get("/api/projects/{pid}")
    def get_project(pid: int, con=Depends(get_con)):
        return _project(con, pid)

    @app.put("/api/projects/{pid}")
    def update_project(pid: int, body: ProjectIn, con=Depends(get_con)):
        cur = _project(con, pid)
        with tx(con):
            st = {**cur["settings"], **body.settings}
            con.execute("UPDATE projects SET name=?, track_id=?, settings=?, updated_at=datetime('now') WHERE id=?",
                        (body.name, body.track_id, jdump(merged_settings(st)), pid))
            if body.items is not None:
                _replace_items(con, pid, body.items)
        return _project(con, pid)

    @app.post("/api/projects/{pid}/items")
    def append_item(pid: int, body: ItemIn, con=Depends(get_con)):
        _project(con, pid)
        pos = con.execute("SELECT COALESCE(MAX(position), -1) + 1 FROM project_items WHERE project_id=?", (pid,)).fetchone()[0]
        con.execute("INSERT INTO project_items(project_id, position, source_id, scene_id, mark_id, start, end)"
                    " VALUES (?,?,?,?,?,?,?)", (pid, pos, body.source_id, body.scene_id, body.mark_id, body.start, body.end))
        con.execute("UPDATE projects SET updated_at=datetime('now') WHERE id=?", (pid,))
        return _project(con, pid)

    @app.delete("/api/projects/{pid}")
    def delete_project(pid: int, con=Depends(get_con)):
        con.execute("DELETE FROM projects WHERE id=?", (pid,))
        return {"deleted": pid}

    @app.get("/api/projects/{pid}/plan")
    def preview_plan(pid: int, con=Depends(get_con)):
        _project(con, pid)
        try:
            return build_plan(con, pid).to_dict()
        except (ValueError, RuntimeError, KeyError) as e:
            raise HTTPException(422, str(e))

    @app.post("/api/projects/{pid}/render")
    def render(pid: int, body: RenderIn | None = None, con=Depends(get_con)):
        p = _project(con, pid)
        aspects = (body.aspects if body and body.aspects else None) or p["settings"]["aspects"]
        try:
            build_plan(con, pid)
        except (ValueError, RuntimeError, KeyError) as e:
            raise HTTPException(422, str(e))
        return {"job_ids": _enqueue_renders(con, pid, aspects)}

    @app.post("/api/auto")
    def auto(body: AutoIn, con=Depends(get_con)):
        st = merged_settings({**body.settings, "mode": "auto", "duration": body.duration, "aspects": body.aspects})
        cur = con.execute("INSERT INTO projects(name, track_id, settings) VALUES (?,?,?)",
                          (body.name, body.track_id, jdump(st)))
        pid = int(cur.lastrowid)
        try:
            plan = build_plan(con, pid).to_dict()
        except (ValueError, RuntimeError, KeyError) as e:
            con.execute("DELETE FROM projects WHERE id=?", (pid,))
            raise HTTPException(422, str(e))
        jobs = _enqueue_renders(con, pid, body.aspects) if body.render else []
        return {"project_id": pid, "job_ids": jobs, "plan": plan}

    # ------------------------------------------------------------ jobs & renders
    @app.get("/api/jobs")
    def list_jobs(status: str | None = None, limit: int = 100, con=Depends(get_con)):
        sql = "SELECT * FROM jobs" + (" WHERE status=?" if status else "") + " ORDER BY id DESC LIMIT ?"
        out = rows(con.execute(sql, ((status, limit) if status else (limit,))))
        for j in out:
            j["payload"] = jload(j["payload"], {})
            j["result"] = jload(j["result"], None)
        return out

    @app.get("/api/jobs/{jid}")
    def get_job(jid: int, con=Depends(get_con)):
        j = row(con.execute("SELECT * FROM jobs WHERE id=?", (jid,)).fetchone())
        if j is None:
            _404("job")
        j["payload"] = jload(j["payload"], {})
        j["result"] = jload(j["result"], None)
        return j

    @app.post("/api/jobs/{jid}/cancel")
    def cancel_job(jid: int, con=Depends(get_con)):
        try:
            return {"status": cancel(con, jid)}
        except KeyError:
            _404("job")

    @app.get("/api/renders")
    def list_renders(con=Depends(get_con)):
        out = rows(con.execute("SELECT id, project_id, job_id, aspect, path, duration, width, height, created_at"
                               " FROM renders ORDER BY id DESC"))
        for r in out:
            r["url"] = f"/renders/{Path(r['path']).name}"
        return out

    app.mount("/thumbs", StaticFiles(directory=s.thumbs), name="thumbs")
    app.mount("/renders", StaticFiles(directory=s.renders), name="renders")
    app.mount("/", StaticFiles(directory=WEB_DIR, html=True), name="web")
    return app


_RANGE = re.compile(r"bytes=(\d*)-(\d*)")


def _ranged(path: Path, request: Request):
    if not path.exists():
        raise HTTPException(404, "arquivo não encontrado")
    size = path.stat().st_size
    ctype = mimetypes.guess_type(path.name)[0] or "application/octet-stream"
    if path.suffix.lower() == ".mkv":
        ctype = "video/webm"  # Chromium plays most MKV (H.264/VP9/AV1 + AAC/Opus) under this type
    rng = request.headers.get("range")
    m = _RANGE.fullmatch(rng.strip()) if rng else None
    if not m:
        return FileResponse(path, media_type=ctype, headers={"Accept-Ranges": "bytes"})
    a, b = m.groups()
    if a == "":
        start, end = max(0, size - int(b)), size - 1
    else:
        start, end = int(a), min(int(b) if b else size - 1, size - 1)
    if start >= size or start > end:
        raise HTTPException(416, headers={"Content-Range": f"bytes */{size}"})
    length = end - start + 1

    def body() -> Iterator[bytes]:
        with path.open("rb") as f:
            f.seek(start)
            left = length
            while left > 0:
                chunk = f.read(min(1 << 20, left))
                if not chunk:
                    break
                left -= len(chunk)
                yield chunk

    return StreamingResponse(body(), status_code=206, media_type=ctype, headers={
        "Content-Range": f"bytes {start}-{end}/{size}", "Accept-Ranges": "bytes", "Content-Length": str(length)})


app = None  # created by cli / uvicorn factory: `uvicorn cliper.api:create_app --factory`
