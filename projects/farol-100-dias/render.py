"""Monta a linha do tempo e renderiza.
  python3 render.py preview i1,i2,...   -> PNGs de prévia em build/<mod>/preview
  python3 render.py video [mod]         -> build/<mod>/video.mp4 (sem áudio)"""
import sys, os, json, math, importlib, subprocess
from multiprocessing import Pool
import cairo
from engine import *
from scenes import SHOTS, NO_HUD

FPS = 24
LEAD = 0.55      # respiro antes da fala em plano de cena nova
GAP = 0.32       # respiro após cada fala

def timeline(mod='roteiro'):
    R = importlib.import_module(mod)
    vo_path = os.path.join('build', mod, 'vo.json')
    vo = json.load(open(vo_path)) if os.path.exists(vo_path) else None
    shots, t = [], 0.0
    hud = (1, 900, 200, 40); prev = hud
    for i, s in enumerate(R.SCRIPT):
        s = dict(s)
        if 'k' not in s:
            s['k'] = shots[-1]['k']
        vd = vo[i]['dur'] if vo else max(1.5, len(s['t']) / 15)
        lead = LEAD if 'scene' in s else 0.0
        extra = 1.0 if s['k'] in ('title', 'end_card') else 0.0
        prev = hud
        if 'h' in s:
            hud = s['h']
        s.update(i=i, start=t, lead=lead, vdur=vd, dur=lead + vd + GAP + extra, hud=hud, hud_prev=prev,
                 newday=hud[0] != prev[0] or i == 0)
        shots.append(s); t += s['dur']
    return shots, t

def draw_frame(c, shots, gt):
    # find shot
    lo, hi = 0, len(shots) - 1
    while lo < hi:
        m = (lo + hi + 1) // 2
        if shots[m]['start'] <= gt:
            lo = m
        else:
            hi = m - 1
    sh = shots[lo]
    lt = gt - sh['start']; d = sh['dur']
    c.set_source_rgb(0, 0, 0); c.paint()
    c.save()
    SHOTS[sh['k']](c, sh, lt, d, gt)
    c.restore()
    vignette(c)
    if sh['k'] not in NO_HUD:
        k = ease(lt / 0.8)
        h0, h1 = sh['hud_prev'], sh['hud']
        vals = [h1[0]] + [round(lerp(h0[j], h1[j], k)) for j in (1, 2, 3)]
        hud(c, *vals)
        if sh['newday'] and sh['k'] not in ('card_math', 'card_list', 'diary'):
            day_stamp(c, h1[0], lt)
    caption(c, sh['t'], lt - sh['lead'], sh['vdur'])
    # fades at scene boundaries
    a = 0
    if 'scene' in sh:
        a = max(a, 1 - ease(lt / 0.4))
    nxt = shots[lo + 1] if lo + 1 < len(shots) else None
    if (nxt is None or 'scene' in nxt) and d - lt < 0.3:
        a = max(a, ease(1 - (d - lt) / 0.3))
    if a > 0:
        c.rectangle(0, 0, W, H); c.set_source_rgba(0, 0, 0, a); c.fill()
    return sh

def render_range(args):
    mod, f0, f1, path = args
    shots, total = timeline(mod)
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    c = cairo.Context(surf)
    p = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'bgr0', '-s', f'{W}x{H}',
                          '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '19',
                          '-pix_fmt', 'yuv420p', path], stdin=subprocess.PIPE)
    for f in range(f0, f1):
        draw_frame(c, shots, f / FPS)
        surf.flush()
        p.stdin.write(surf.get_data())
    p.stdin.close(); p.wait()
    return path

if __name__ == '__main__':
    cmd = sys.argv[1]
    if cmd == 'preview':
        mod = sys.argv[3] if len(sys.argv) > 3 else 'roteiro'
        shots, total = timeline(mod)
        out = os.path.join('build', mod, 'preview'); os.makedirs(out, exist_ok=True)
        surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); c = cairo.Context(surf)
        for i in [int(x) for x in sys.argv[2].split(',')]:
            sh = shots[i]
            gt = sh['start'] + sh['lead'] + sh['vdur'] * 0.6
            draw_frame(c, shots, gt)
            surf.write_to_png(os.path.join(out, f'shot_{i:03d}.png'))
        print('total', round(total, 1), 's')
    elif cmd == 'video':
        mod = sys.argv[2] if len(sys.argv) > 2 else 'roteiro'
        shots, total = timeline(mod)
        n = int(total * FPS)
        out = os.path.join('build', mod); os.makedirs(out, exist_ok=True)
        workers = os.cpu_count() or 4
        parts = 16
        step = math.ceil(n / parts)
        jobs = [(mod, k * step, min(n, (k + 1) * step), os.path.join(out, f'part_{k:02d}.mp4')) for k in range(parts)]
        with Pool(workers) as pool:
            for p in pool.imap(render_range, jobs):
                print('ok', p, flush=True)
        with open(os.path.join(out, 'parts.txt'), 'w') as f:
            for j in jobs:
                f.write(f"file '{os.path.basename(j[3])}'\n")
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', os.path.join(out, 'parts.txt'),
                        '-c', 'copy', os.path.join(out, 'video.mp4')], check=True)
        json.dump({'total': total, 'shots': [{k: s[k] for k in ('i', 'start', 'lead', 'vdur', 'dur')} for s in shots]},
                  open(os.path.join(out, 'timeline.json'), 'w'), indent=1)
        print('video ok', total)
