"""Linha do tempo + render de um projeto (pasta com roteiro.json).
  python3 studio/render.py <projeto> preview [i1,i2,...]  -> <projeto>/build/preview/*.png
  python3 studio/render.py <projeto> video                -> <projeto>/build/video.mp4 (sem áudio)"""
import sys, os, json, math, subprocess
from multiprocessing import Pool
import cairo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import *
import worlds
import fx

FPS = 24
LEAD = 0.8       # respiro antes da fala em plano de cena nova
GAP = 0.30       # respiro após cada fala (a referência fala quase sem pausa)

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
    clock = 0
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
        novo = hud[0] != prev[0] or i == 0
        if novo:   # relógio do HUD: cada dia começa de manhã e anda com a narração
            clock = (5 * 60 + 52 + 17 * int(hud[0])) % 60 + 5 * 60
        else:
            clock += int(round(vd * 3))
        s.update(i=i, start=t, lead=lead, vdur=vd, dur=lead + vd + GAP + extra, hud=hud, hud_prev=prev,
                 newday=novo, meta=R, clock=clock % 1440)
        shots.append(s); t += s['dur']
    return shots, t

_QUEBRADOS = set()

def novo_ctx(c):
    """contexto limpo na mesma superfície (um plano que quebrou pode ter deixado save/restore pela metade)"""
    x = getattr(c, 'x', None)          # celular: canvas 2D por baixo
    if x is not None:
        try:
            x.reset()
        except Exception:
            for _ in range(64):
                x.restore()
            x.setTransform(1, 0, 0, 1, 0, 0)
    return cairo.Context(c.get_target())

def draw_safe(c, shots, gt, world, overlays=True):
    """desenha o quadro; se o plano quebrar, troca por um close de rosto e o vídeo segue. Devolve (contexto, plano)."""
    try:
        return c, draw_frame(c, shots, gt, world, overlays)
    except Exception as e:
        i = max([j for j, s in enumerate(shots) if s['start'] <= gt] or [0])
        if i not in _QUEBRADOS:
            _QUEBRADOS.add(i)
            print(f'aviso: plano {i + 1} ({shots[i].get("k")}) com erro, trocado por close: {type(e).__name__}: {e}', flush=True)
        c = novo_ctx(c)
        sh = shots[i]
        troca = {k: sh[k] for k in ('t', 'i', 'start', 'lead', 'vdur', 'dur', 'hud', 'hud_prev', 'newday', 'meta', 'clock') if k in sh}
        shots2 = list(shots); shots2[i] = dict(troca, k='face', expr='neutral')
        try:
            return c, draw_frame(c, shots2, gt, world, overlays)
        except Exception:
            c = novo_ctx(c); c.set_source_rgb(0.05, 0.05, 0.08); c.paint()
            return c, sh

def draw_frame(c, shots, gt, world, overlays=True):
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
    fx.camera(c, sh, lt)
    fn = world.SHOTS.get(sh['k']) or world.SHOTS['face']
    fn(c, sh, lt, d, gt)
    c.restore()
    vignette(c)
    fx.filtro(c, sh)
    if overlays and sh['k'] not in world.NO_HUD:
        k = ease(lt / 0.8)
        h0, h1 = sh['hud_prev'], sh['hud']
        vals = [h1[0]] + [round(lerp(h0[j], h1[j], k)) for j in (1, 2, 3)]
        if sh['meta'].get('mostrar_hud'):   # quadro de contagem no canto: desligado por padrão (pedido do usuário)
            hud(c, vals, sh['meta'].get('hud'), clock=sh.get('clock'))
        if sh['newday'] and sh['k'] not in ('card_math', 'card_list', 'diary'):
            day_stamp(c, h1[0], lt)
    if overlays:
        fx.decor(c, sh, lt, d)
        if fx.on(sh['meta']):
            fx.caption(c, sh['t'], lt - sh['lead'], sh['vdur'])
        else:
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

# ---------- formato vertical (Shorts 1080x1920) ----------
VW, VH = 1080, 1920
SC = 0.8                 # escala da cena 16:9 dentro do quadro vertical
SY = 560                 # topo da faixa da cena
SH = int(H * SC)         # altura da faixa (864)

def wrap(txt, maxc):
    out, cur = [], ''
    for w in txt.split():
        if cur and len(cur) + 1 + len(w) > maxc:
            out.append(cur); cur = w
        else:
            cur = (cur + ' ' + w).strip()
    if cur:
        out.append(cur)
    return out

def banner(c, lines, y0, size, hcol='#FFFFFF', a=1.0, sc=1.0, cols=None):
    c.save(); c.translate(VW / 2, y0); c.scale(sc, sc)
    for i, ln in enumerate(lines):
        w_ = text_w(c, ln, size)
        h_ = cols[i] if cols else (hcol if i % 2 == 0 else '#FFD54A')
        text(c, ln, -w_ / 2, i * size * 1.12, size, h_, 'Inter Black', a=a, stroke=12, stroke_h='#111118')
    c.restore()

def hook_lines(txt, maxc=17):
    """1ª frase branca, 2ª amarela"""
    import re
    sents = [x for x in re.split(r'(?<=[.?!])\s+', txt.strip()) if x]
    lines, cols = [], []
    for j, se in enumerate(sents):
        for ln in wrap(se, maxc):
            lines.append(ln); cols.append('#FFFFFF' if j % 2 == 0 else '#FFD54A')
    return lines, cols

class Vertical:
    def __init__(self):
        self.off = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H)
        self.oc = cairo.Context(self.off)
        self.surf = cairo.ImageSurface(cairo.FORMAT_RGB24, VW, VH)
        self.c = cairo.Context(self.surf)

    def draw(self, shots, gt, world, total):
        self.oc, sh = draw_safe(self.oc, shots, gt, world, overlays=False)
        self.off.flush()
        c = self.c; meta = sh['meta']
        g = cairo.LinearGradient(0, 0, 0, VH)
        g.add_color_stop_rgb(0, .07, .06, .09); g.add_color_stop_rgb(1, .03, .03, .04)
        c.set_source(g); c.paint()
        # cena (recorte central)
        cx = sh.get('vx') or (world.vx(sh) if hasattr(world, 'vx') else W / 2)
        c.save()
        c.rectangle(0, SY, VW, SH); c.clip()
        c.translate(VW / 2, SY); c.scale(SC, SC); c.translate(-cx, 0)
        c.set_source_surface(self.off, 0, 0); c.paint()
        c.restore()
        lt = gt - sh['start']
        # HUD + dia dentro da faixa da cena
        if sh['k'] not in world.NO_HUD:
            k = ease(lt / 0.8)
            h0, h1 = sh['hud_prev'], sh['hud']
            vals = [h1[0]] + [round(lerp(h0[j], h1[j], k)) for j in (1, 2, 3)]
            if meta.get('mostrar_hud'):
                c.save(); c.translate(0, SY - 6); hud(c, vals, meta.get('hud'), clock=sh.get('clock')); c.restore()
            if sh['newday'] and sh['k'] not in ('card_math', 'card_list', 'diary'):
                c.save(); c.translate(-20, SY - 40); day_stamp(c, h1[0], lt); c.restore()
        # gancho no topo / chamada no fim
        last = sh is shots[-1]
        if not last:
            ls, cs = hook_lines(meta.get('hook', ''))
            size = 80 if len(ls) <= 3 else 70
            banner(c, ls, SY - 40 - (len(ls) - 1) * size * 1.12, size, cols=cs)
        else:
            p = 1 + 0.04 * math.sin(gt * 6)
            k = ease(lt / 0.4)
            banner(c, ['VÍDEO COMPLETO', 'NO MEU CANAL'], 270, 88, a=k, sc=p)
            text(c, '▼  link aqui embaixo  ▼', VW / 2 - text_w(c, '▼  link aqui embaixo  ▼', 40, 'Inter', 1) / 2,
                 SY + SH + 330, 40, '#FFFFFF', 'Inter', a=k * (0.6 + 0.4 * math.sin(gt * 5)), weight=1)
        # legenda grande abaixo da cena
        caption(c, sh['t'], lt - sh['lead'], sh['vdur'], y=SY + SH + 150, cx=VW / 2, size=76, maxc=17)
        # barra de progresso fina (retém atenção)
        c.rectangle(0, VH - 10, VW * gt / total, 10); col(c, '#FFD54A'); c.fill()
        return sh

def render_range_v(args):
    project, f0, f1, path = args
    shots, total = timeline(project)
    world = worlds.get(shots[0]['meta'].get('world', 'farol'))
    V = Vertical()
    p = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'bgr0', '-s', f'{VW}x{VH}',
                          '-r', str(FPS), '-i', '-', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '19',
                          '-pix_fmt', 'yuv420p', path], stdin=subprocess.PIPE)
    for f in range(f0, f1):
        V.draw(shots, f / FPS, world, total)
        V.surf.flush()
        p.stdin.write(V.surf.get_data())
    p.stdin.close(); p.wait()
    return path

def is_vertical(project):
    return load(project).get('formato') == 'vertical'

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
        c, _ = draw_safe(c, shots, f / FPS, world)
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
    vert = is_vertical(project)
    if vert:
        V = Vertical(); surf = V.surf
    else:
        surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); c = cairo.Context(surf)
    if idx is None:
        idx = list(range(0, len(shots), max(1, len(shots) // 12)))
    files = []
    for i in idx:
        sh = shots[i]
        tt = sh['start'] + sh['lead'] + sh['vdur'] * 0.6
        if vert:
            V.draw(shots, tt, world, total)
        else:
            c, _ = draw_safe(c, shots, tt, world)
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
        for _ in pool.imap_unordered(render_range_v if is_vertical(project) else render_range, jobs):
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
