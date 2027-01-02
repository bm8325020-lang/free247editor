"""Command line: serve | worker | scan | index | analyze | transcribe | auto | render | plan."""
from __future__ import annotations

import argparse
import json
import logging
import sys
from pathlib import Path

from .config import get_settings
from .db import connect, init_db, jdump


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="cliper", description="CLIPER — montagem automatizada de clipes")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sv = sub.add_parser("serve", help="API + interface web + workers")
    sv.add_argument("--host")
    sv.add_argument("--port", type=int)
    sub.add_parser("worker", help="só os workers da fila (sem API)")
    sc = sub.add_parser("scan", help="registra acervo e enfileira indexação")
    sc.add_argument("--run", action="store_true", help="processa a fila até esvaziar")
    ix = sub.add_parser("index", help="indexa um arquivo de vídeo agora")
    ix.add_argument("path", type=Path)
    an = sub.add_parser("analyze", help="analisa uma faixa de música agora")
    an.add_argument("path", type=Path)
    tr = sub.add_parser("transcribe", help="transcreve source ou track")
    tr.add_argument("kind", choices=["source", "track"])
    tr.add_argument("id", type=int)
    tr.add_argument("--language")
    au = sub.add_parser("auto", help="cria projeto automático e renderiza")
    au.add_argument("--track", type=int)
    au.add_argument("--duration", type=float, default=30)
    au.add_argument("--aspect", action="append", choices=["9:16", "16:9"])
    au.add_argument("--query", default="", help="FTS nos diálogos, ex.: Akaza")
    au.add_argument("--sources", default="", help="ids separados por vírgula")
    au.add_argument("--subtitles", default="none", choices=["none", "track", "source"])
    au.add_argument("--seed", type=int, default=1)
    au.add_argument("--name", default="auto")
    rd = sub.add_parser("render", help="renderiza projeto existente agora")
    rd.add_argument("project_id", type=int)
    rd.add_argument("--aspect", action="append", choices=["9:16", "16:9"])
    pl = sub.add_parser("plan", help="mostra o plano de corte de um projeto")
    pl.add_argument("project_id", type=int)
    args = ap.parse_args(argv)

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
    init_db()
    s = get_settings()

    if args.cmd == "serve":
        import uvicorn
        from .api import create_app
        uvicorn.run(create_app(), host=args.host or s.host, port=args.port or s.port)
        return 0
    if args.cmd == "worker":
        import time
        from .jobs import start_workers
        ws, stop = start_workers()
        try:
            while True:
                time.sleep(3600)
        except KeyboardInterrupt:
            stop.set()
        return 0

    from .jobs import drain, enqueue
    from .library import add_track, add_video, scan
    con = connect()
    pr = lambda f, m: print(f"\r{m:<18} {f * 100:5.1f}%", end="", file=sys.stderr, flush=True)

    if args.cmd == "scan":
        out = scan(con)
        print(json.dumps(out))
        if args.run:
            print(f"jobs executados: {drain(con)}")
    elif args.cmd == "index":
        from .ingest import index_source
        r = add_video(con, args.path, force=True)
        print(json.dumps(index_source(con, r["source_id"], pr)))
        con.execute("UPDATE jobs SET status='done' WHERE id=?", (r["job_id"],))
    elif args.cmd == "analyze":
        from .audio import analyze_track
        r = add_track(con, args.path, force=True)
        print(json.dumps(analyze_track(con, r["track_id"], pr)))
        con.execute("UPDATE jobs SET status='done' WHERE id=?", (r["job_id"],))
    elif args.cmd == "transcribe":
        from .transcribe import transcribe_owner
        print(json.dumps(transcribe_owner(con, args.kind, args.id, args.language, pr)))
    elif args.cmd == "auto":
        from .montage import build_plan, merged_settings
        aspects = args.aspect or ["9:16", "16:9"]
        st = merged_settings({"mode": "auto", "duration": args.duration, "aspects": aspects, "query": args.query,
                              "subtitles": args.subtitles, "seed": args.seed,
                              "source_ids": [int(x) for x in args.sources.split(",") if x.strip()]})
        pid = con.execute("INSERT INTO projects(name, track_id, settings) VALUES (?,?,?)",
                          (args.name, args.track, jdump(st))).lastrowid
        plan = build_plan(con, pid)
        print(f"projeto {pid}: {len(plan.clips)} clipes, {plan.duration:.3f}s", file=sys.stderr)
        for a in aspects:
            enqueue(con, "render", {"project_id": pid, "aspect": a})
        drain(con)
        _print_renders(con, pid)
    elif args.cmd == "render":
        from .montage import merged_settings
        from .db import jload
        p = con.execute("SELECT settings FROM projects WHERE id=?", (args.project_id,)).fetchone()
        for a in args.aspect or merged_settings(jload(p["settings"], {}))["aspects"]:
            enqueue(con, "render", {"project_id": args.project_id, "aspect": a})
        drain(con)
        _print_renders(con, args.project_id)
    elif args.cmd == "plan":
        from .montage import build_plan
        print(json.dumps(build_plan(con, args.project_id).to_dict(), indent=2, ensure_ascii=False))
    con.close()
    return 0


def _print_renders(con, pid: int) -> None:
    for j in con.execute("SELECT id, status, error, result FROM jobs WHERE kind='render' AND payload LIKE ?"
                         " ORDER BY id DESC LIMIT 4", (f'%"project_id":{pid},%',)):
        print(j["id"], j["status"], j["result"] or (j["error"] or "")[:400])


if __name__ == "__main__":
    raise SystemExit(main())
