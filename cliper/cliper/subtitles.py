"""Caption events for a plan (lyrics, source dialogue or custom) and ASS output with word-level karaoke."""
from __future__ import annotations

import sqlite3
from pathlib import Path

from .db import jload
from .montage import Plan


def _fmt(t: float) -> str:
    t = max(0.0, t)
    cs = int(round(t * 100))
    h, cs = divmod(cs, 360000)
    m, cs = divmod(cs, 6000)
    s, cs = divmod(cs, 100)
    return f"{h}:{m:02d}:{s:02d}.{cs:02d}"


def _esc(text: str) -> str:
    return text.replace("\\", "/").replace("{", "(").replace("}", ")").replace("\n", " ").strip()


def _shift_segment(seg: dict, lo: float, hi: float, offset: float, scale: float = 1.0) -> dict | None:
    """Map a segment in source time [lo,hi] → output time: (t - lo)/scale + offset, clipped."""
    if seg["end"] <= lo or seg["start"] >= hi:
        return None
    f = lambda t: (min(max(t, lo), hi) - lo) / scale + offset
    words = [[f(a), f(b), w] for a, b, w in seg.get("words", []) if b > lo and a < hi]
    s, e = f(seg["start"]), f(seg["end"])
    if e - s < 0.15:
        return None
    return {"start": s, "end": e, "text": seg["text"], "words": words}


def plan_events(con: sqlite3.Connection, plan: Plan, settings: dict) -> list[dict]:
    mode = settings.get("subtitles", "none")
    if mode == "custom":
        return [{"start": float(x["start"]), "end": float(x["end"]), "text": str(x["text"]), "words": []}
                for x in settings.get("custom_subs", []) if float(x["end"]) > float(x["start"])]
    events: list[dict] = []
    if mode == "track" and plan.track_id:
        lo, hi = plan.music_start, plan.music_start + plan.duration
        for r in con.execute("SELECT * FROM transcripts WHERE owner_kind='track' AND owner_id=? AND end>? AND start<?"
                             " ORDER BY start", (plan.track_id, lo, hi)):
            ev = _shift_segment({**dict(r), "words": jload(r["words"], [])}, lo, hi, 0.0)
            if ev:
                events.append(ev)
    elif mode == "source":
        for c in plan.clips:
            lo, hi = c.src_start, c.src_start + c.src_len
            for r in con.execute("SELECT * FROM transcripts WHERE owner_kind='source' AND owner_id=? AND end>? AND"
                                 " start<? ORDER BY start", (c.source_id, lo, hi)):
                ev = _shift_segment({**dict(r), "words": jload(r["words"], [])}, lo, hi, c.out_start, c.speed)
                if ev:
                    events.append(ev)
    return events


def chunk_lines(events: list[dict], max_chars: int, max_dur: float = 2.8) -> list[dict]:
    lines: list[dict] = []
    for ev in events:
        words = ev["words"] or []
        if not words:
            toks = ev["text"].split()
            if not toks:
                continue
            step = (ev["end"] - ev["start"]) / len(toks)
            words = [[ev["start"] + i * step, ev["start"] + (i + 1) * step, w] for i, w in enumerate(toks)]
        cur: list = []
        for w in words:
            text = " ".join(x[2] for x in cur + [w])
            if cur and (len(text) > max_chars or w[1] - cur[0][0] > max_dur):
                lines.append({"start": cur[0][0], "end": cur[-1][1], "words": cur})
                cur = []
            cur.append(w)
        if cur:
            lines.append({"start": cur[0][0], "end": cur[-1][1], "words": cur})
    lines.sort(key=lambda x: x["start"])
    for a, b in zip(lines, lines[1:]):        # no overlap; keep short lines on screen a bit longer
        a["end"] = min(max(a["end"], a["start"] + 0.6), b["start"])
    return [l for l in lines if l["end"] - l["start"] > 0.05]


def write_ass(lines: list[dict], path: Path, width: int, height: int, font: str) -> Path:
    vertical = height > width
    size, outline, margin_v, margin_h = (78, 5, 560, 80) if vertical else (58, 4, 70, 120)
    head = f"""[Script Info]
ScriptType: v4.00+
PlayResX: {width}
PlayResY: {height}
WrapStyle: 0
ScaledBorderAndShadow: yes

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Cap,{font},{size},&H0000E5FF,&H00FFFFFF,&H00000000,&H90000000,-1,0,0,0,100,100,0,0,1,{outline},2,2,{margin_h},{margin_h},{margin_v},1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""
    out = [head]
    for ln in lines:
        parts = ["{\\fad(70,50)}"]
        lead = ln["words"][0][0] - ln["start"]
        if lead > 0.01:
            parts.append(f"{{\\k{int(round(lead * 100))}}}")
        ws = ln["words"]
        for i, (a, b, w) in enumerate(ws):
            nxt = ws[i + 1][0] if i + 1 < len(ws) else b
            parts.append(f"{{\\kf{max(1, int(round((nxt - a) * 100)))}}}{_esc(w)}" + (" " if i + 1 < len(ws) else ""))
        out.append(f"Dialogue: 0,{_fmt(ln['start'])},{_fmt(ln['end'])},Cap,,0,0,0,,{''.join(parts)}\n")
    path.write_text("".join(out), encoding="utf-8")
    return path
