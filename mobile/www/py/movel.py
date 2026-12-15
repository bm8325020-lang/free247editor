"""Ponte entre o app do celular (JavaScript) e o motor do estúdio (o mesmo Python do PC).
Roda dentro do Pyodide, num Web Worker. Projetos ficam em /data/projects (persistente, IndexedDB)."""
import json, os, sys, wave, re
import numpy as np

STUDIO = '/app/py/studio'
sys.path.insert(0, STUDIO)
PROJ = '/data/projects'
os.makedirs(PROJ, exist_ok=True)

import cairo, engine, worlds, render, fx, sonoteca, roteirista

# sons da biblioteca: no celular não tem ffmpeg, os .wav já vêm prontos (44.1k mono 16 bits)
def _decode(path):
    with wave.open(path) as w:
        sr = w.getframerate(); ch = w.getnchannels()
        x = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768
    if ch > 1:
        x = x.reshape(-1, ch).mean(axis=1)
    if sr != sonoteca.SR:
        t = np.arange(int(len(x) * sonoteca.SR / sr)) / sonoteca.SR
        x = np.interp(t, np.arange(len(x)) / sr, x).astype(np.float32)
    return x
sonoteca.decode = _decode


def pdir(slug):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]*', slug or ''):
        raise ValueError('projeto inválido')
    return os.path.join(PROJ, slug)


def load(slug):
    return json.load(open(os.path.join(pdir(slug), 'roteiro.json'), encoding='utf-8'))


def save(slug, d):
    if not isinstance(d.get('script'), list) or not d['script']:
        raise ValueError('roteiro sem falas')
    os.makedirs(pdir(slug), exist_ok=True)
    json.dump(d, open(os.path.join(pdir(slug), 'roteiro.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    return True


def projects():
    out = []
    for s in sorted(os.listdir(PROJ)):
        p = os.path.join(PROJ, s, 'roteiro.json')
        if os.path.exists(p):
            d = json.load(open(p, encoding='utf-8'))
            out.append({'slug': s, 'title': d.get('title', s), 'world': d.get('world'), 'falas': len(d.get('script', [])),
                        'vertical': d.get('formato') == 'vertical'})
    return json.dumps(out, ensure_ascii=False)


def worlds_list():
    return json.dumps([{'id': k, 'guide': worlds.get(k).GUIDE} for k in worlds.WORLDS], ensure_ascii=False)


def catalog():
    return json.dumps(sonoteca.catalogo(), ensure_ascii=False)


def new_slug(name):
    s = roteirista.slugify(name)
    base, n = s, 2
    while os.path.exists(os.path.join(PROJ, s, 'roteiro.json')):
        s = f'{base}-{n}'; n += 1
    return s


# ---------- roteiro com IA: o Python monta o pedido, o JavaScript chama a API ----------
def ai_request(world, premise, minutes):
    W = worlds.get(world)
    words = int(minutes * 140)
    user = (f"Guia do mundo disponível (só estes cenários existem):\n{W.GUIDE}\n\n{sonoteca.guia()}\n\n"
            f"Ícones do HUD disponíveis: water, food, can, battery, heart. Unidades curtas (L, dias, %).\n\n"
            f"Premissa: {premise}\n\n"
            f"Duração alvo: {minutes} minutos, cerca de {words} palavras de narração no total "
            f"(uns {words // 15} a {words // 12} falas).")
    sch = roteirista.schema(sorted(W.SHOTS))
    return json.dumps({'model': roteirista.MODEL, 'system': roteirista.SYSTEM, 'user': user,
                       'user_json': user + roteirista.instrucao_json(sch), 'schema': sch}, ensure_ascii=False)


def ai_save(slug, world, text, voz):
    d = roteirista.normalize(roteirista.extrair_json(text), world)
    if voz:
        d['voz'] = voz
    save(slug, d)
    return len(d['script'])


# ---------- narração ----------
def falas(slug):
    return json.dumps([s['t'] for s in load(slug)['script']], ensure_ascii=False)


def _vo_idx(slug):
    p = os.path.join(pdir(slug), 'build', 'vo_textos.json')
    return p, (json.load(open(p, encoding='utf-8')) if os.path.exists(p) else {})


def vo_ok(slug, i, texto, voz):
    """a fala i já foi gravada com este texto e esta voz?"""
    p, d = _vo_idx(slug)
    w = os.path.join(pdir(slug), 'build', f'vo_{i:03d}.wav')
    return d.get(str(i)) == [texto, voz] and os.path.exists(w)


def vo_mark(slug, i, texto, voz):
    p, d = _vo_idx(slug)
    d[str(i)] = [texto, voz]
    json.dump(d, open(p, 'w', encoding='utf-8'), ensure_ascii=False)


def vo_done(slug):
    b = os.path.join(pdir(slug), 'build'); meta = []
    for i in range(len(load(slug)['script'])):
        p = os.path.join(b, f'vo_{i:03d}.wav')
        with wave.open(p) as w:
            meta.append({'i': i, 'wav': p, 'dur': w.getnframes() / w.getframerate()})
    json.dump(meta, open(os.path.join(b, 'vo.json'), 'w'), indent=1)
    return sum(m['dur'] for m in meta)


def mix(slug):
    import mix as M
    return M.run(pdir(slug))


# ---------- desenho ----------
_R = {}

def begin(slug, escala=1.0):
    """prepara a linha do tempo e a superfície; devolve [quadros, largura, altura, fps, duração]
    escala: 1.0 = 1080p, 2/3 = 720p (modo rápido)"""
    cairo.SCALE = float(escala)
    project = pdir(slug)
    shots, total = render.timeline(project)
    world = worlds.get(shots[0]['meta'].get('world', 'farol'))
    vert = render.is_vertical(project)
    if vert:
        V = render.Vertical(); surf = V.surf
    else:
        V = None; surf = cairo.ImageSurface(cairo.FORMAT_RGB24, engine.W, engine.H)
    _R.update(shots=shots, total=total, world=world, V=V, surf=surf, ctx=None if V else cairo.Context(surf))
    return [int(total * render.FPS), surf.cv.width, surf.cv.height, render.FPS, total]


def canvas():
    return _R['surf'].cv


def draw_at(t):
    if _R['V']:
        _R['V'].draw(_R['shots'], t, _R['world'], _R['total'])
    else:
        _R['ctx'], _ = render.draw_safe(_R['ctx'], _R['shots'], t, _R['world'])


def frame(f):
    draw_at(f / render.FPS)


def preview_times():
    shots = _R['shots']
    idx = list(range(0, len(shots), max(1, len(shots) // 12)))
    return json.dumps([[i, shots[i]['start'] + shots[i]['lead'] + shots[i]['vdur'] * 0.6] for i in idx])
