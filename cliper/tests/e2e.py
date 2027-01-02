"""End-to-end test: synthetic footage + synthetic 120 BPM track → index → analyze → plan → render 9:16 & 16:9.

Run:  python tests/e2e.py [--whisper]   (uses a temporary CLIPER_HOME; leaves nothing behind unless --keep)
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import wave
from fractions import Fraction
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent


def make_video(path: Path) -> list[float]:
    """~20 s, 1280x720 @ 24000/1001, 6 hard cuts, a subject parked off-center in each shot."""
    srcs = [
        "testsrc2=s=1280x720:r=24000/1001",
        "mandelbrot=s=1280x720:r=24000/1001",
        "smptehdbars=s=1280x720:r=24000/1001",
        "color=c=0x203060:s=1280x720:r=24000/1001",
        "life=s=1280x720:r=24000/1001:mold=10:ratio=0.3:death_color=#102010:life_color=#60ff60",
        "color=c=0x602020:s=1280x720:r=24000/1001",
    ]
    lens = [3.5, 3.0, 2.5, 4.0, 3.0, 4.0]
    args = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y"]
    for s, d in zip(srcs, lens):
        args += ["-f", "lavfi", "-t", str(d), "-i", s]
    args += ["-f", "lavfi", "-t", str(sum(lens)), "-i", "sine=f=330:sample_rate=48000"]
    fc = []
    for i in range(len(srcs)):
        x = "900+60*sin(t*3)" if i % 2 else "180+60*sin(t*3)"
        fc.append(f"[{i}:v]drawbox=x='{x}':y=260:w=200:h=200:color=yellow@1:t=fill,format=yuv420p,setsar=1[v{i}]")
    fc.append("".join(f"[v{i}]" for i in range(len(srcs))) + f"concat=n={len(srcs)}:v=1:a=0[v]")
    args += ["-filter_complex", ";".join(fc), "-map", "[v]", "-map", f"{len(srcs)}:a", "-c:v", "libx264",
             "-g", "48", "-crf", "20", "-preset", "veryfast", "-c:a", "aac", "-shortest", str(path)]
    subprocess.run(args, check=True)
    return list(np.cumsum(lens)[:-1])


def make_track(path: Path, bpm: float = 120.0, dur: float = 40.0, sr: int = 44100) -> None:
    n = int(dur * sr)
    y = np.zeros(n, dtype=np.float64)
    beat = 60.0 / bpm
    t = np.arange(int(0.25 * sr)) / sr
    kick = np.sin(2 * np.pi * (50 + 90 * np.exp(-t * 30)) * t) * np.exp(-t * 14)
    hat = np.random.default_rng(0).standard_normal(int(0.03 * sr)) * np.exp(-np.arange(int(0.03 * sr)) / sr * 120)
    k = 0
    while k * beat < dur - 0.3:
        i = int(k * beat * sr)
        amp = 0.35 if k * beat < dur / 2 else 0.9        # quiet first half, loud second half
        y[i:i + len(kick)] += amp * kick[: n - i]
        j = int((k + 0.5) * beat * sr)
        if j + len(hat) < n:
            y[j:j + len(hat)] += amp * 0.25 * hat
        k += 1
    pad = 0.15 * np.sin(2 * np.pi * 220 * np.arange(n) / sr) * np.linspace(0.3, 1.0, n)
    y = np.clip(y + pad, -1, 1)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((y * 32000).astype("<i2").tobytes())


def probe(path: Path) -> dict:
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-count_frames", "-show_entries",
                          "stream=width,height,nb_read_frames,r_frame_rate:format=duration", "-of", "json", str(path)],
                         capture_output=True, text=True, check=True).stdout
    import json
    d = json.loads(out)
    st = d["streams"][0]
    return {"w": st["width"], "h": st["height"], "frames": int(st["nb_read_frames"]),
            "fps": Fraction(st["r_frame_rate"]), "duration": float(d["format"]["duration"])}


def detected_cuts(path: Path) -> list[float]:
    from scenedetect import ContentDetector, SceneManager, open_video
    v = open_video(str(path))
    sm = SceneManager()
    sm.add_detector(ContentDetector(threshold=20, min_scene_len=3))
    sm.detect_scenes(v)
    return [float(a.seconds) if hasattr(type(a), "seconds") else a.get_seconds() for a, _ in sm.get_scene_list()[1:]]


def check(cond: bool, msg: str) -> None:
    print(("  ok   " if cond else "  FAIL ") + msg)
    if not cond:
        raise SystemExit(1)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--whisper", action="store_true", help="also transcribe (downloads the whisper model)")
    ap.add_argument("--keep", action="store_true")
    a = ap.parse_args()

    tmp = Path(tempfile.mkdtemp(prefix="cliper_e2e_"))
    os.environ.update(CLIPER_HOME=str(tmp / "data"), CLIPER_LIBRARY=str(tmp / "video"), CLIPER_MUSIC=str(tmp / "music"),
                      CLIPER_X264_PRESET="veryfast", CLIPER_WHISPER_MODEL=os.environ.get("CLIPER_WHISPER_MODEL", "tiny"))
    sys.path.insert(0, str(ROOT))
    from cliper.config import get_settings
    get_settings.cache_clear()
    s = get_settings()
    from fastapi.testclient import TestClient
    from cliper.api import create_app
    from cliper.db import connect
    from cliper.jobs import drain

    print(f"[1] mídia sintética em {tmp}")
    true_cuts = make_video(s.library[0] / "[Fansub] Teste Show - 01 [1080p].mkv")
    make_track(s.music[0] / "beat120.wav")

    client = TestClient(create_app(workers=False))
    con = connect()
    print("[2] scan + indexação + análise")
    r = client.post("/api/library/scan").json()
    check(r["videos"] == 1 and r["tracks"] == 1, f"scan encontrou {r}")
    drain(con)
    jobs = client.get("/api/jobs").json()
    check(all(j["status"] == "done" for j in jobs), "todos os jobs concluídos: " +
          "; ".join(f"{j['kind']}={j['status']} {(j['error'] or '')[:300]}" for j in jobs))
    src = client.get("/api/sources").json()[0]
    check(src["series"] == "Teste Show" and src["episode"] == 1, f"nome parseado: {src['series']!r} ep {src['episode']}")
    scenes = client.get("/api/scenes", params={"source_id": src["id"]}).json()
    found = [sc["start"] for sc in scenes[1:]]
    hit = sum(any(abs(f - c) <= 1.5 / src["fps"] for f in found) for c in true_cuts)
    check(hit == len(true_cuts), f"cortes detectados {hit}/{len(true_cuts)} (cenas={len(scenes)})")
    check(all(sc["thumb_url"] for sc in scenes), "miniaturas geradas")
    left = [sc for sc in scenes if sc["idx"] % 2 == 0]
    check(np.mean([sc["focus_x"] for sc in left]) < 0.45, "foco detectado à esquerda nas cenas pares")
    trk = client.get("/api/tracks/1").json()
    tempo = trk["tempo"]
    check(any(abs(tempo * m - 120) < 3 for m in (0.5, 1, 2)), f"tempo {tempo:.1f} BPM")
    rng = client.get(f"/api/media/{src['id']}", headers={"Range": "bytes=0-1023"})
    check(rng.status_code == 206 and len(rng.content) == 1024, "streaming com Range")

    print("[3] projeto automático com música (9:16 + 16:9)")
    r = client.post("/api/auto", json={"name": "e2e auto", "track_id": trk["id"], "duration": 12,
                                       "aspects": ["9:16", "16:9"], "settings": {"pace": 2, "seed": 3,
                                       "min_brightness": 0, "subtitles": "custom",
                                       "custom_subs": [{"start": 0.5, "end": 3.0, "text": "legenda queimada teste"}]}})
    check(r.status_code == 200, f"auto: {r.text[:300]}")
    plan = r.json()["plan"]
    fps = Fraction(plan["fps"])
    beats = [b - plan["music_start"] for b in trk["beats"]]
    off = [min(abs(c - b) for b in beats) for c in plan["cuts"][1:]]
    check(max(off) <= 0.5 / float(fps) + 1e-6, f"cortes no beat (erro máx {max(off) * 1000:.1f} ms)")
    check(sum(c["frames"] for c in plan["clips"]) == plan["total_frames"], "soma de quadros exata")
    drain(con)
    rend = client.get("/api/renders").json()
    check(len(rend) == 2, f"2 renders ({[j['error'] for j in client.get('/api/jobs').json() if j['error']]})")
    for rr in rend:
        p = probe(Path(rr["path"]))
        W, H = (1080, 1920) if rr["aspect"] == "9:16" else (1920, 1080)
        check((p["w"], p["h"]) == (W, H), f"{rr['aspect']} dimensões {p['w']}x{p['h']}")
        check(p["frames"] == plan["total_frames"], f"{rr['aspect']} quadros {p['frames']} == {plan['total_frames']}")
        det = detected_cuts(Path(rr["path"]))
        want = plan["cuts"][1:]
        same_scene = [i for i in range(1, len(plan["clips"])) if plan["clips"][i]["scene_id"] ==
                      plan["clips"][i - 1]["scene_id"]]
        want = [c for i, c in enumerate(want, 1) if i not in same_scene]
        ok = sum(any(abs(d - w) <= 1.01 / float(fps) for d in det) for w in want)
        check(ok >= len(want) - 1, f"{rr['aspect']} cortes no render {ok}/{len(want)} dentro de 1 quadro")
        check(client.get(rr["url"]).status_code == 200, f"{rr['aspect']} servido em {rr['url']}")
    jr = [j for j in client.get("/api/jobs").json() if j["kind"] == "render"][0]
    check(jr["result"]["subtitle_lines"] >= 1, "legenda queimada (linhas ASS)")

    print("[4] projeto manual com marcação de trecho")
    m = client.post("/api/marks", json={"source_id": src["id"], "start": 3.6, "end": 6.4, "label": "trecho"}).json()
    items = [{"source_id": src["id"], "start": m["start"], "end": m["end"], "mark_id": m["id"]},
             {"source_id": src["id"], "scene_id": scenes[3]["id"], "start": scenes[3]["start"], "end": scenes[3]["end"]}]
    p = client.post("/api/projects", json={"name": "e2e manual", "track_id": trk["id"], "items": items,
                                           "settings": {"mode": "manual", "aspects": ["9:16"], "music_start": 0}}).json()
    plan = client.get(f"/api/projects/{p['id']}/plan").json()
    check(len(plan["clips"]) == 2, f"plano manual com {len(plan['clips'])} clipes, {plan['duration']:.2f}s")
    check(client.post(f"/api/projects/{p['id']}/render").status_code == 200, "render enfileirado")
    drain(con)
    last = client.get("/api/renders").json()[0]
    pr = probe(Path(last["path"]))
    check(pr["frames"] == plan["total_frames"] and pr["h"] == 1920, f"manual 9:16 {pr['frames']} quadros")

    if a.whisper:
        print("[5] transcrição (faster-whisper)")
        client.post("/api/transcribe", json={"kind": "source", "owner_id": src["id"]})
        drain(con)
        j = client.get("/api/jobs").json()[0]
        check(j["status"] == "done", f"transcrição: {j['status']} {(j['error'] or '')[:200]}")

    con.close()
    print(f"\nE2E OK  ({tmp})" if a.keep else "\nE2E OK")
    if not a.keep:
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
