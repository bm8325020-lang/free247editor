"""Linha do tempo + render de um projeto (pasta com roteiro.json).
  python3 studio/render.py <projeto> preview [i1,i2,...]  -> <projeto>/build/preview/*.png
  python3 studio/render.py <projeto> video                -> <projeto>/build/video.mp4 (sem áudio)"""
import sys, os, json, math, subprocess
from multiprocessing import Pool
import cairo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import *
import worlds

FPS = 24
LEAD = 0.8       # respiro antes da fala em plano de cena nova
GAP = 0.45       # respiro após cada fala

def load(project):
    return json.load(open(os.path.join(project, 'roteiro.json'), encoding='utf-8'))

def timeline(project):
    R = load(project)
    vo_path = os.path.join(project, 'build', 'vo.json')
    vo = json.load(open(vo_path)) if os.path.exists(vo_path) else None
    if vo and len(vo) != len(R['script']):
        vo = None
    shots, t = [], 0.0
    first_h = next((s['h'] for s in R['script'] if 'h' in s), [1, 0, 0, 0])
    hud = tuple(first_h); prev = hud
    for i, s in enumerate(R['script']):
        s = dict(s)
        if 'k' not in s:
            s['k'] = shots[-1]['k'] if shots else 'face'
        vd = vo[i]['dur'] if vo else max(1.5, len(s['t']) / 15)
        lead = LEAD if 'scene' in s else 0.0
        extra = 2.0 if s['k'] in ('title', 'end_card') else 0.0
        prev = hud
        if 'h' in s:
            hud = tuple(s['h'])
        s.update(i=i, start=t, lead=lead, vdur=vd, dur=lead + vd + GAP + extra, hud=hud, hud_prev=prev,
                 newday=hud[0] != prev[0] or i == 0, meta=R)
        shots.append(s); t += s['dur']
    return shots, t

def draw_frame(c, shots, gt, world):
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
    fn = world.SHOTS.get(sh['k']) or world.SHOTS['face']
    fn(c, sh, lt, d, gt)
    c.restore()
    vignette(c)
    if sh['k'] not in world.NO_HUD:
        k = ease(lt / 0.8)
        h0, h1 = sh['hud_prev'], sh['hud']
        vals = [h1[0]] + [round(lerp(h0[j], h1[j], k)) for j in (1, 2, 3)]
        hud(c, vals, sh['meta'].get('hud'))
        if sh['newday'] and sh['k'] not in ('card_math', 'card_list', 'diary'):
            day_stamp(c, h1[0], lt)
    caption(c, sh['t'], lt - sh['lead'], sh['vdur'])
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
    project, f0, f1, path = args
    shots, total = timeline(project)
    world = worlds.get(shots[0]['meta'].get('world', 'farol'))
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
    c = cairo.Context(surf)
    p = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'bgr0', '-s', f'{W}x{H}',
                          '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '19',
                          '-pix_fmt', 'yuv420p', path], stdin=subprocess.PIPE)
    for f in range(f0, f1):
        draw_frame(c, shots, f / FPS, world)
        surf.flush()
        p.stdin.write(surf.get_data())
    p.stdin.close(); p.wait()
    return path

def preview(project, idx=None, out=None):
    shots, total = timeline(project)
    world = worlds.get(shots[0]['meta'].get('world', 'farol'))
    out = out or os.path.join(project, 'build', 'preview'); os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        if f.endswith('.png'):
            os.remove(os.path.join(out, f))
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); c = cairo.Context(surf)
    if idx is None:
        idx = list(range(0, len(shots), max(1, len(shots) // 12)))
    files = []
    for i in idx:
        sh = shots[i]
        draw_frame(c, shots, sh['start'] + sh['lead'] + sh['vdur'] * 0.6, world)
        p = os.path.join(out, f'shot_{i:03d}.png'); surf.write_to_png(p); files.append(p)
    return files, total

def video(project, progress=None):
    shots, total = timeline(project)
    n = int(total * FPS)
    out = os.path.join(project, 'build'); os.makedirs(out, exist_ok=True)
    parts = 16
    step = math.ceil(n / parts)
    jobs = [(project, k * step, min(n, (k + 1) * step), os.path.join(out, f'part_{k:02d}.mp4')) for k in range(parts)]
    done = 0
    with Pool(os.cpu_count() or 4) as pool:
        for _ in pool.imap_unordered(render_range, jobs):
            done += 1
            if progress:
                progress(done / parts)
    with open(os.path.join(out, 'parts.txt'), 'w') as f:
        for j in jobs:
            f.write(f"file '{os.path.basename(j[3])}'\n")
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'concat', '-safe', '0', '-i', os.path.join(out, 'parts.txt'),
                    '-c', 'copy', os.path.join(out, 'video.mp4')], check=True)
    for j in jobs:
        os.remove(j[3])
    return os.path.join(out, 'video.mp4'), total

if __name__ == '__main__':
    project, cmd = sys.argv[1], sys.argv[2]
    if cmd == 'preview':
        idx = [int(x) for x in sys.argv[3].split(',')] if len(sys.argv) > 3 else None
        files, total = preview(project, idx)
        print('total', round(total, 1), 's', len(files), 'imagens')
    elif cmd == 'video':
        p, total = video(project, lambda f: print(f'{int(f * 100)}%', flush=True))
        print('video ok', p, round(total, 1))
