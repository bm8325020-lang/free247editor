from __future__ import annotations

import json
import sqlite3
from contextlib import contextmanager
from pathlib import Path
from typing import Any, Iterator

from .config import get_settings

SCHEMA = (Path(__file__).with_name("schema.sql")).read_text(encoding="utf-8")


def connect(path: Path | str | None = None) -> sqlite3.Connection:
    con = sqlite3.connect(str(path or get_settings().db_path), timeout=30,
                          isolation_level=None, check_same_thread=False)
    con.row_factory = sqlite3.Row
    con.execute("PRAGMA journal_mode=WAL")
    con.execute("PRAGMA synchronous=NORMAL")
    con.execute("PRAGMA foreign_keys=ON")
    con.execute("PRAGMA busy_timeout=30000")
    return con


def init_db(path: Path | str | None = None) -> None:
    con = connect(path)
    try:
        con.executescript(SCHEMA)
    finally:
        con.close()


@contextmanager
def tx(con: sqlite3.Connection) -> Iterator[sqlite3.Connection]:
    con.execute("BEGIN IMMEDIATE")
    try:
        yield con
    except BaseException:
        con.execute("ROLLBACK")
        raise
    else:
        con.execute("COMMIT")


def row(r: sqlite3.Row | None) -> dict[str, Any] | None:
    return dict(r) if r is not None else None


def rows(cur: sqlite3.Cursor | list) -> list[dict[str, Any]]:
    return [dict(r) for r in cur]


def jdump(v: Any) -> str:
    return json.dumps(v, separators=(",", ":"), ensure_ascii=False)


def jload(v: str | None, default: Any = None) -> Any:
    if v is None or v == "":
        return default
    return json.loads(v)
