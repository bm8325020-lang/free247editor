"""Speech / lyrics transcription with faster-whisper, stored in SQLite (+FTS5)."""
from __future__ import annotations

import sqlite3
import threading
from pathlib import Path

from .config import get_settings
from .db import jdump, tx
from .media import ProgressFn, extract_audio

_model = None
_model_lock = threading.Lock()


def get_model():
    global _model
    with _model_lock:
        if _model is None:
            from faster_whisper import WhisperModel
            s = get_settings()
            compute = s.whisper_compute
            if compute == "default":
                compute = "int8" if s.whisper_device in ("cpu", "auto") else "float16"
            _model = WhisperModel(s.whisper_model, device=s.whisper_device, compute_type=compute)
        return _model


def transcribe_file(wav: Path, duration: float, language: str | None = None, lyrics: bool = False,
                    progress: ProgressFn | None = None) -> tuple[list[dict], str | None]:
    model = get_model()
    segments, info = model.transcribe(
        str(wav), language=language, word_timestamps=True, vad_filter=not lyrics, beam_size=5,
        condition_on_previous_text=not lyrics)
    out: list[dict] = []
    for seg in segments:
        words = [[round(w.start, 3), round(w.end, 3), w.word.strip()] for w in (seg.words or []) if w.word.strip()]
        text = seg.text.strip()
        if text:
            out.append({"start": round(seg.start, 3), "end": round(seg.end, 3), "text": text, "words": words})
        if progress and duration:
            progress(min(0.99, seg.end / duration), "transcrevendo")
    return out, getattr(info, "language", None)


def transcribe_owner(con: sqlite3.Connection, kind: str, owner_id: int, language: str | None = None,
                     progress: ProgressFn | None = None) -> dict:
    s = get_settings()
    if kind == "source":
        r = con.execute("SELECT path, duration FROM sources WHERE id=?", (owner_id,)).fetchone()
        wav = s.cache / "audio" / f"src_{owner_id}.wav"
    elif kind == "track":
        r = con.execute("SELECT path, duration FROM tracks WHERE id=?", (owner_id,)).fetchone()
        wav = s.cache / "audio" / f"trk_{owner_id}.wav"
    else:
        raise ValueError(kind)
    if r is None:
        raise KeyError(f"{kind} {owner_id} não existe")
    if not wav.exists():
        extract_audio(r["path"], wav)
    segs, lang = transcribe_file(wav, r["duration"] or 0, language, lyrics=(kind == "track"), progress=progress)
    with tx(con):
        con.execute("DELETE FROM transcripts WHERE owner_kind=? AND owner_id=?", (kind, owner_id))
        con.executemany(
            "INSERT INTO transcripts(owner_kind, owner_id, start, end, text, words, lang) VALUES (?,?,?,?,?,?,?)",
            [(kind, owner_id, g["start"], g["end"], g["text"], jdump(g["words"]), lang) for g in segs])
    return {"kind": kind, "owner_id": owner_id, "segments": len(segs), "lang": lang}
