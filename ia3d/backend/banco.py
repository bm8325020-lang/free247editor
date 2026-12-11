"""Registro de todas as geracoes (SQLite em database/geracoes.db)."""
import json
import sqlite3
import time
from pathlib import Path

ARQ = Path(__file__).resolve().parent.parent / "database" / "geracoes.db"


def _con():
    ARQ.parent.mkdir(exist_ok=True)
    c = sqlite3.connect(ARQ)
    c.row_factory = sqlite3.Row
    c.execute("""create table if not exists geracoes (
        id integer primary key autoincrement, criado real, texto text, spec text,
        motor text, status text, segundos real, faces integer, vertices integer,
        arquivo text, miniatura text, imagem text, erro text, nota integer, comentario text)""")
    return c


def criar(texto: str, spec: dict, motor: str) -> int:
    with _con() as c:
        return c.execute("insert into geracoes (criado, texto, spec, motor, status) values (?,?,?,?,?)",
                         (time.time(), texto, json.dumps(spec, ensure_ascii=False), motor, "na fila")).lastrowid


def atualizar(id_: int, **campos) -> None:
    if not campos:
        return
    sets = ", ".join(f"{k}=?" for k in campos)
    with _con() as c:
        c.execute(f"update geracoes set {sets} where id=?", (*campos.values(), id_))


def listar(limite: int = 100) -> list[dict]:
    with _con() as c:
        return [dict(r) for r in c.execute("select * from geracoes order by id desc limit ?", (limite,))]


def obter(id_: int) -> dict | None:
    with _con() as c:
        r = c.execute("select * from geracoes where id=?", (id_,)).fetchone()
        return dict(r) if r else None
