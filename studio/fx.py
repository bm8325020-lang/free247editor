"""Pacote 'dopamina': legenda estilo referência, cortes de câmera por frase, objetos que aparecem na fala,
onomatopeia, etiqueta de lugar/hora, flashback sépia, flash/tremor de impacto e os efeitos sonoros.
Ativado com "estilo": "dopamina" no roteiro.json."""
import math
import cairo
import numpy as np
from engine import *

FONT = 'Oswald'
NO_PUNCH = {'card_math', 'card_list', 'itens', 'diary', 'title', 'end_card', 'tv'}

def on(meta):
    return (meta or {}).get('estilo') == 'dopamina'

# ------------------------------------------------------------------ texto
def otext(c, s, x, y, size, h='#FFFFFF', a=1.0, stroke=0, align='left', spacing=0.0, weight=1):
    if spacing:
        c.select_font_face(FONT, cairo.FONT_SLANT_NORMAL, weight); c.set_font_size(size)
        ws = [c.text_extents(ch).x_advance + spacing for ch in s]
        tot = sum(ws) - spacing
        if align == 'center':
            x -= tot / 2
        elif align == 'right':
            x -= tot
        for ch, w in zip(s, ws):
            text(c, ch, x, y, size, h, FONT, a=a, stroke=stroke, weight=weight); x += w
        return tot
    return text(c, s, x, y, size, h, FONT, align=align, a=a, stroke=stroke, weight=weight)

def ow(c, s, size, weight=1):
    return text_w(c, s, size, FONT, weight)

# ------------------------------------------------------------------ legenda
def chunk_at(txt, lt, vdur, maxc=26):
    """(índice, tempo dentro da fatia, palavras) da fatia de legenda ativa em lt (segundos de voz) ou None."""
    if lt < 0 or lt > vdur + 0.15:
        return None
    cs = chunks(txt, maxc)
    lens = [sum(len(w) + 1 for w in ch) + 4 for ch in cs]
    tot = sum(lens); acc = 0
    for i, (ch, ln) in enumerate(zip(cs, lens)):
        st = acc / tot * vdur; en = (acc + ln) / tot * vdur; acc += ln
        if st <= lt < en or i == len(cs) - 1 and lt >= st:
            return i, lt - st, ch
    return None

def caption(c, txt, lt, vdur, y=980, size=70):
    r = chunk_at(txt, lt, vdur)
    if not r:
        return
    i, k, ch = r
    sc = 0.9 + 0.1 * back_out(k / 0.14)
    ws = [ow(c, w.upper() + ' ', size) for w in ch]
    x = -sum(ws) / 2
    c.save(); c.translate(W / 2, y); c.scale(sc, sc)
    for w, wd in zip(ch, ws):
        bare = w.strip('.,:;!?').lower()
        hc = '#FFD54A' if (bare in NUMWORDS or any(d.isdigit() for d in bare)) else '#FFFFFF'
        otext(c, w.upper(), x, 0, size, hc, stroke=11)
        x += wd
    c.restore()

# ------------------------------------------------------------------ câmera: corte seco a cada frase
def camera(c, sh, lt):
    meta = sh.get('meta')
    if not on(meta) or sh['k'] in NO_PUNCH:
        return
    v = lt - sh['lead']
    cx, cy = W / 2, H / 2
    z, ox, oy = 1.0, 0.0, 0.0
    r = chunk_at(sh['t'], v, sh['vdur'])
    if r:
        i, k, _ = r
        kk = min(1.0, k / 2.5)
        if i % 2 == 0:
            z = 1.0 + 0.035 * kk
        else:
            z = 1.11 + 0.035 * kk
            ox = (-1 if i % 4 == 1 else 1) * 34
    # impacto: tremor curto no começo da fala
    if sh.get('impacto') and 0 <= v < 0.5:
        a = (1 - v / 0.5) * 22
        ox += math.sin(v * 90) * a; oy += math.cos(v * 77) * a
    c.translate(cx + ox, cy + oy); c.scale(z, z); c.translate(-cx, -cy)

# ------------------------------------------------------------------ filtros
def filtro(c, sh):
    f = sh.get('filtro')
    if not f or not on(sh.get('meta')):
        return
    if f == 'sepia':
        c.save()
        c.set_operator(cairo.OPERATOR_HSL_SATURATION); c.set_source_rgb(0.5, 0.5, 0.5); c.paint()
        c.set_operator(cairo.OPERATOR_MULTIPLY); c.set_source_rgb(1.0, 0.86, 0.58); c.paint()
        c.set_operator(cairo.OPERATOR_OVER)
        g = cairo.RadialGradient(W / 2, H / 2, H * 0.25, W / 2, H / 2, W * 0.65)
        g.add_color_stop_rgba(0, 0.95, 0.85, 0.4, 0.35); g.add_color_stop_rgba(1, 0.1, 0.06, 0.0, 0.55)
        c.set_source(g); c.paint(); c.restore()
    elif f == 'frio':
        c.save(); c.set_operator(cairo.OPERATOR_MULTIPLY); c.set_source_rgb(0.7, 0.82, 1.0); c.paint(); c.restore()
    elif f == 'vermelho':
        c.save(); c.set_operator(cairo.OPERATOR_MULTIPLY); c.set_source_rgb(1.0, 0.62, 0.6); c.paint(); c.restore()

# ------------------------------------------------------------------ decoração: tag, onomatopeia, flash
def decor(c, sh, lt, d):
    if not on(sh.get('meta')):
        return
    lead = sh['lead']
    tag = sh.get('tag')
    if tag and lt < 4.2:
        a = ease(lt / 0.4) * (1 - ease((lt - 3.6) / 0.6))
        otext(c, tag.upper(), W - 70, 118, 50, '#E8DDBA', a=a, stroke=6, align='right', spacing=8)
    sfx = sh.get('sfx')
    if sfx:
        t0 = lead + 0.3 * sh['vdur']; k = lt - t0
        if 0 <= k < 1.8:
            a = ease(k / 0.12) * (1 - ease((k - 1.4) / 0.4))
            sc = back_out(k / 0.25)
            x = sh.get('sfx_x', 1250); y = sh.get('sfx_y', 430)
            sh_x = math.sin(k * 60) * 5 * (1 - k / 1.8)
            c.save(); c.translate(x + sh_x, y); c.scale(sc, sc); c.rotate(-0.05)
            w_ = ow(c, sfx, 110)
            for j in range(3):
                pulse = (k * 1.6 + j * 0.18) % 1.0
                c.set_line_width(9); col(c, '#FFFFFF', a * (1 - pulse) * 0.9)
                r_ = 70 + j * 42 + pulse * 26
                c.new_sub_path(); c.arc(-30, 10, r_, math.pi * 0.72, math.pi * 1.28); c.stroke()
            otext(c, sfx, 30, 40, 110, '#FFFFFF', a=a, stroke=12)
            c.restore()
    if sh.get('impacto'):
        k = lt - lead
        if 0 <= k < 0.18:
            c.rectangle(0, 0, W, H); c.set_source_rgba(1, 1, 1, 0.75 * (1 - k / 0.18)); c.fill()

# ------------------------------------------------------------------ plano 'itens': objetos que aparecem na fala
def reveal_time(sh, i, n):
    return sh['lead'] + sh['vdur'] * (0.10 + 0.74 * i / max(1, n))

def ico(c, kind, x, y, s):
    c.save(); c.translate(x, y); c.scale(s, s)
    if kind == 'roupa':
        rrect(c, -80, -50, 160, 100, 16); col(c, '#5B86B5'); c.fill()
        rrect(c, -60, -34, 120, 68, 10); col(c, '#3F6794'); c.fill()
    elif kind == 'lanterna':
        rrect(c, -22, -20, 44, 110, 10); col(c, '#33384A'); c.fill()
        circle(c, 0, -34, 34); col(c, '#FFD23C'); c.fill(); glow(c, 0, -34, 90, '#FFD23C', 0.35)
    elif kind == 'celular':
        rrect(c, -48, -90, 96, 180, 14); col(c, '#15171F'); c.fill()
        rrect(c, -40, -78, 80, 150, 8); col(c, '#1D2740'); c.fill()
        text(c, 'SEM SINAL', 0, 0, 17, '#E8453C', FONT, align='center', weight=1)
    elif kind == 'foto':
        c.rotate(0.07)
        rrect(c, -90, -100, 180, 200, 6); col(c, '#F4EFE4'); c.fill()
        rrect(c, -76, -86, 152, 140, 4); col(c, '#C99A6E'); c.fill()
        circle(c, 0, -36, 28); col(c, '#6B4430'); c.fill()
        rrect(c, -34, -2, 68, 46, 20); col(c, '#C9566A'); c.fill()
    elif kind == 'agua':
        rrect(c, -26, -80, 52, 150, 22); col(c, '#6FB6E8'); c.fill()
        rrect(c, -16, -100, 32, 28, 6); col(c, '#E8F4FA'); c.fill()
    elif kind in ('comida', 'lata'):
        rrect(c, -44, -60, 88, 120, 10); col(c, '#D9A441'); c.fill()
        rrect(c, -44, -30, 88, 50, 0); col(c, '#B8452F'); c.fill()
    elif kind == 'pilha':
        for i, xx in enumerate((-50, 0, 50)):
            rrect(c, xx - 18, -60, 36, 120, 8); col(c, '#2F3340'); c.fill()
            rrect(c, xx - 18, -60, 36, 36, 8); col(c, '#E6A82E'); c.fill()
    elif kind == 'radio':
        rrect(c, -90, -50, 180, 100, 14); col(c, '#3A3F4E'); c.fill()
        circle(c, -40, 0, 28); col(c, '#A8AEC0'); c.fill()
        for j in range(4):
            c.rectangle(20, -30 + j * 16, 54, 6); col(c, '#A8AEC0'); c.fill()
        c.set_line_width(5); col(c, '#A8AEC0'); line(c, [(60, -50), (110, -120)], 5, '#A8AEC0')
    elif kind == 'chave':
        circle(c, -40, 0, 30); col(c, '#E3B93C'); c.fill()
        circle(c, -40, 0, 12); col(c, '#6B4F1E'); c.fill()
        c.rectangle(-12, -8, 100, 16); col(c, '#E3B93C'); c.fill()
        c.rectangle(60, 8, 12, 28); c.fill()
    elif kind == 'remedio':
        rrect(c, -70, -50, 140, 100, 12); col(c, '#F2F2F2'); c.fill()
        c.rectangle(-8, -36, 16, 72); col(c, '#D9453C'); c.fill()
        c.rectangle(-36, -8, 72, 16); c.fill()
    elif kind == 'carne':
        ellipse(c, 0, 0, 80, 52); col(c, '#C2463C'); c.fill()
        ellipse(c, -14, -8, 36, 22); col(c, '#E58B7E'); c.fill()
    else:   # item que não tem desenho: caixa de suprimentos
        c.rectangle(-80, -60, 160, 120); col(c, '#B88A50'); c.fill()
        c.rectangle(-80, -60, 160, 26); col(c, '#A07440'); c.fill()
        c.rectangle(-12, -60, 24, 120); col(c, '#D8B070', 0.8); c.fill()
    c.restore()

def shot_itens(c, sh, lt, d, gt):
    items = [it if isinstance(it, dict) else {'ico': str(it[0]) if isinstance(it, (list, tuple)) and it else '?', 'nome': str(it[-1]) if isinstance(it, (list, tuple)) and it else str(it)}
             for it in (sh.get('itens') or [])][:6]
    n = len(items)
    bg = sh.get('fundo', 'madeira')
    if bg == 'madeira':
        c.rectangle(0, 0, W, H); col(c, '#8B5A2E'); c.fill()
        for i in range(0, H, 54):
            c.rectangle(0, i, W, 3); col(c, '#6B431F', 0.8); c.fill()
        g = cairo.RadialGradient(W / 2, H / 2, 200, W / 2, H / 2, 1200)
        g.add_color_stop_rgba(0, 0, 0, 0, 0); g.add_color_stop_rgba(1, 0, 0, 0, 0.45)
        c.set_source(g); c.paint()
    else:
        vgrad(c, 0, 0, W, H, [(0, '#1B2038'), (1, '#0C0F1C')])
    if not n:
        return
    gap = min(380, 1500 / n)
    x0 = W / 2 - gap * (n - 1) / 2
    for i, it in enumerate(items):
        t0 = reveal_time(sh, i, n)
        if lt < t0:
            continue
        k = lt - t0
        sc = back_out(k / 0.35)
        x = x0 + i * gap; y = 430 + math.sin(gt * 1.3 + i) * 3
        c.save(); c.translate(x, y); c.scale(sc, sc)
        ico(c, it.get('ico', '?'), 0, 0, 1.5)
        nm = str(it.get('nome', '')).upper()
        w_ = ow(c, nm, 34) + 36
        rrect(c, -w_ / 2, 150, w_, 56, 10); col(c, '#0E0E12', 0.92); c.fill()
        otext(c, nm, 0, 192, 34, '#F4EFE4', align='center')
        c.restore()

# ------------------------------------------------------------------ plano 'tv': tela chiando
def shot_tv(c, sh, lt, d, gt):
    vgrad(c, 0, 0, W, H, [(0, '#2A2018'), (1, '#120C08')])
    rrect(c, 640, 190, 920, 560, 40); col(c, '#3A2D1E'); c.fill()
    c.rectangle(680, 230, 840, 480); col(c, '#D7B878'); c.fill()
    rng = np.random.default_rng(int(gt * 14))
    for _ in range(520):
        x = 680 + rng.random() * 820; y = 230 + rng.random() * 476
        c.rectangle(x, y, 8 + rng.random() * 14, 4)
        col(c, '#6B5230' if rng.random() < 0.5 else '#F8E7B4', 0.9); c.fill()
    glow(c, 1100, 470, 700, '#E6C777', 0.18)

# ------------------------------------------------------------------ efeitos sonoros
def chunk_times(txt, vdur, maxc=26):
    cs = chunks(txt, maxc)
    lens = [sum(len(w) + 1 for w in ch) + 4 for ch in cs]
    tot = sum(lens); acc = 0; out = []
    for ln in lens:
        out.append(acc / tot * vdur); acc += ln
    return out

def sfx_events(shots):
    """[(tempo, tipo, ganho)] — usado pelo mix.py"""
    ev = []
    rng = np.random.default_rng(11)
    for s in shots:
        if not on(s.get('meta')):
            continue
        t0 = s['start']; lead = s['lead']; k = s['k']; d = s['dur']
        if 'scene' in s:
            ev.append((t0, 'whoosh', 0.55))
        elif k not in NO_PUNCH:
            ev.append((t0, 'swish', 0.3))          # troca de plano
        # ambiente automático do mundo livre (só se a cena não trouxe som próprio)
        if k in ('cena', 'horda') and not s.get('sons') and d > 1.2:
            amb = None
            pg = s.get('perigo'); tod = s.get('tod')
            if s.get('anda') and s.get('abrigo', 'motorhome') in ('motorhome', 'carro', 'onibus', 'caminhao'):
                amb = 'motor'
            elif pg == 'lobos':
                amb = 'uivo'
            elif pg == 'fogo' or s.get('fogueira'):
                amb = 'fogo'
            elif tod in ('storm',):
                amb = 'lib:chuva_trovao'
            elif tod == 'rainy' or s.get('clima') == 'chuva':
                amb = 'lib:chuva'
            elif s.get('lugar') in ('deserto', 'neve', 'montanha') or tod == 'snow':
                amb = 'vento'
            if amb:
                ev.append((t0 + 0.1, amb, 0.35))
        if s.get('impacto'):
            ev.append((t0 + lead - 0.35, 'riser', 0.5))
            ev.append((t0 + lead, 'thump', 0.95))
        if s.get('sfx'):
            ev.append((t0 + lead + 0.3 * s['vdur'], 'pop', 0.7))
        if k == 'itens':
            n = len(s.get('itens') or [])
            for i in range(n):
                ev.append((t0 + reveal_time(s, i, n), 'pop', 0.65))
        elif k not in ('title', 'end_card'):
            # tique suave a cada fatia de legenda
            for i, ct in enumerate(chunk_times(s['t'], s['vdur'])):
                if i > 0:
                    ev.append((t0 + lead + ct, 'tick', 0.16))
        if s['hud'] != s['hud_prev'] and s['hud'][0] == s['hud_prev'][0]:
            ev.append((t0 + 0.2, 'ding', 0.4))
        if k in ('card_math',):
            ev.append((t0 + lead + 0.1, 'pop', 0.5)); ev.append((t0 + lead + 0.9, 'ding', 0.45))
        # ambiente por tipo de plano
        if k == 'backdoor':
            t = t0 + 0.4
            while t < t0 + d - 0.5:
                ev.append((t, 'knock', 0.55)); t += 0.55 + rng.random() * 0.9
        if k == 'street':
            if s.get('alarm'):
                ev.append((t0 + 0.3, 'alarm', 0.5))
            if (s.get('zombies', 6) or 0) >= 8:
                for _ in range(max(1, int(d / 3.5))):
                    ev.append((t0 + rng.random() * d * 0.9, 'growl', 0.5))
            if s.get('heli'):
                ev.append((t0, 'heli', 0.6))
        if k == 'horda':
            for _ in range(max(2, int(d / 2.0))):
                ev.append((t0 + rng.random() * d * 0.9, 'growl', 0.55))
        if k == 'roof' and s.get('heli'):
            ev.append((t0, 'heli', 0.6))
        if k == 'tv':
            ev.append((t0, 'static', 0.5))
        if k == 'end_card':
            ev.append((t0 + 0.2, 'ding', 0.5))
        # sons escolhidos no roteiro (biblioteca)
        for so in s.get('sons') or []:
            if isinstance(so, dict) and so.get('som'):
                try:
                    em = float(so.get('em', 0.0)); vol = float(so.get('vol', 0.8))
                except (TypeError, ValueError):
                    em, vol = 0.0, 0.8
                som = som_id(so['som'])
                kind = som if som in AMBIENTES else 'lib:' + som
                ev.append((t0 + lead + max(0.0, min(1.0, em)) * s['vdur'], kind, max(0.0, min(1.2, vol))))
    return [e for e in ev if e[0] >= 0]

# sons que a IA costuma pedir com outro nome -> id da biblioteca ou som sintetizado
AMBIENTES = {'vento', 'fogo', 'motor', 'uivo', 'gotas'}
ALIAS = {
    'wind': 'vento', 'ventania': 'vento', 'tempestade_areia': 'vento', 'brisa': 'vento',
    'fire': 'fogo', 'fogueira': 'fogo', 'chamas': 'fogo', 'crepitar': 'fogo', 'incendio': 'fogo',
    'engine': 'motor', 'motor_ligando': 'motor', 'carro': 'motor', 'caminhao': 'motor', 'motorhome': 'motor', 'gerador': 'maquina',
    'lobo': 'uivo', 'lobos': 'uivo', 'howl': 'uivo', 'uivos': 'uivo', 'cachorro': 'uivo',
    'agua': 'gotas', 'agua_gotejando': 'gotas', 'gotejando': 'gotas', 'pingos': 'gotas', 'goteira': 'gotas', 'drip': 'gotas',
    'rain': 'chuva', 'chuva_forte': 'chuva_trovao', 'trovao': 'chuva_trovao', 'thunder': 'chuva_trovao', 'raio': 'chuva_trovao',
    'porta': 'porta_batida', 'batida_porta': 'porta_batida', 'knock': 'porta_batida', 'door': 'porta_abrindo',
    'heartbeat': 'coracao', 'batimento': 'coracao', 'coracao_batendo': 'coracao',
    'footsteps': 'passos', 'passo': 'passos', 'zumbi': 'zumbi_rosnado', 'zumbis': 'zumbi_rosnado', 'rosnado': 'zumbi_rosnado',
    'urso': 'criatura', 'monstro': 'criatura', 'grito_distante': 'grito', 'scream': 'grito', 'radio': 'estatica', 'chiado': 'estatica',
    'explosão': 'explosao', 'explosion': 'explosao', 'vidro': 'vidro_quebrando', 'glass': 'vidro_quebrando', 'metal': 'metal_batida',
    'buzzer': 'erro', 'bip': 'erro', 'lanterna': 'interruptor', 'clique': 'interruptor', 'click': 'interruptor',
    'risada': 'trombone', 'fracasso': 'trombone', 'sucesso': 'tada', 'vitoria': 'tada', 'silencio': 'grilos',
    'suspiro': 'tosse', 'respiracao': 'tosse', 'bui': 'trombone', 'boo': 'trombone', 'tensao': 'suspense',
    'madeira': 'madeira_quebrando', 'alarm': 'alarme', 'siren': 'sirene', 'helicopter': 'helicoptero', 'crowd': 'multidao',
}

def som_id(nome):
    n = str(nome).strip().lower().replace(' ', '_').replace('-', '_')
    n = n.replace('ã', 'a').replace('á', 'a').replace('ç', 'c').replace('é', 'e').replace('ê', 'e').replace('í', 'i').replace('ó', 'o').replace('õ', 'o').replace('ú', 'u')
    return ALIAS.get(n, n)

def synth_ambiente(kind, sr, rng):
    """vento, fogo, motor, uivo e gotas sintetizados (não há arquivo CC0 na biblioteca)"""
    from scipy.signal import butter, lfilter
    L = int((3.0 if kind != 'gotas' else 2.0) * sr); tt = np.arange(L) / sr
    env = np.minimum(1, tt / 0.4) * np.minimum(1, (tt[-1] - tt) / 0.8)
    if kind == 'vento':
        n = rng.standard_normal(L)
        b, a = butter(2, [250 / (sr / 2), 1400 / (sr / 2)], 'band')
        y = lfilter(b, a, n) * (0.55 + 0.45 * np.sin(2 * np.pi * 0.35 * tt + 1) ** 2)
    elif kind == 'fogo':
        b, a = butter(2, 300 / (sr / 2)); y = lfilter(b, a, rng.standard_normal(L)) * 0.6
        for _ in range(int(3.0 * 18)):
            i = rng.integers(0, L - 400); k = rng.integers(60, 300)
            y[i:i + k] += rng.standard_normal(k) * np.exp(-np.arange(k) / (k / 5)) * rng.uniform(0.6, 2.2)
    elif kind == 'motor':
        f = 42 + 4 * np.sin(2 * np.pi * 0.7 * tt)
        ph = 2 * np.pi * np.cumsum(f) / sr
        y = sum(np.sin(ph * h) / h for h in range(1, 9)) * (1 + 0.25 * np.sin(2 * np.pi * 9 * tt))
        b, a = butter(2, 120 / (sr / 2), 'high'); y = y + lfilter(b, a, rng.standard_normal(L)) * 0.08
    elif kind == 'uivo':
        L = int(2.6 * sr); tt = np.arange(L) / sr
        f = 420 + 300 * np.sin(np.pi * np.minimum(tt / 2.2, 1)) ** 0.7 + 8 * np.sin(2 * np.pi * 5.5 * tt)
        y = np.sin(2 * np.pi * np.cumsum(f) / sr) + 0.25 * np.sin(4 * np.pi * np.cumsum(f) / sr)
        env = np.minimum(1, tt / 0.35) * np.minimum(1, (tt[-1] - tt) / 0.6)
    else:  # gotas
        y = np.zeros(L)
        for _ in range(9):
            i = rng.integers(0, L - 3000); f = rng.uniform(900, 1600); k = np.arange(2400)
            y[i:i + 2400] += np.sin(2 * np.pi * (f + 900 * np.exp(-k / 300)) * k / sr) * np.exp(-k / 500)
    y = y * env
    return (y / (np.abs(y).max() + 1e-9) * 0.7).astype(np.float32)

def _lp(x, a):
    from scipy.signal import lfilter
    return lfilter([a], [1, a - 1], x)

# efeitos de "vídeo de meme": sintetizados por código (originais, sem direito autoral)
MEME = {
    'estouro':  'batida grave com eco, aquela que cai quando vem a piada ou o susto (use no soco da frase)',
    'violino':  'violino triste, duas notas descendo (solidão, "foi mal, mãe", fim de namoro)',
    'trombone': 'trombone triste "uó-uó-uó-uóóó" (fracasso, vexame)',
    'buzina':   'buzina de ar alta e curta (exagero, hype, "TÁ ON")',
    'disco':    'freada de disco de vinil (a cena para: "peraí...")',
    'grilos':   'grilos de noite (silêncio constrangedor, ninguém respondeu)',
    'bateria':  'ba-dum-tss de bateria (fim de piada)',
    'caixa':    'caixa registradora ka-ching (dinheiro, ganhou)',
    'erro':     'buzzer de erro (resposta errada, proibido)',
    'tada':     'fanfarra curta "tã-dã!" (revelação, vitória)',
    'bonk':     'pancada boba tipo "bonk" (castigo, cabeçada)',
    'suspense': 'nota longa e grave de suspense subindo (algo vai acontecer)',
}

def _tone(f, L, sr, kind='saw', vib=0.0, vibf=5.5):
    tt = np.arange(L) / sr
    ph = 2 * np.pi * np.cumsum(f * (1 + vib * np.sin(2 * np.pi * vibf * tt))) / sr if np.ndim(f) else 2 * np.pi * f * (tt + vib * np.sin(2 * np.pi * vibf * tt) / (2 * np.pi * vibf))
    if kind == 'saw':
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if kind == 'sq':
        return np.sign(np.sin(ph))
    return np.sin(ph)

def synth_meme(kind, sr, rng):
    t = lambda L: np.arange(L) / sr
    if kind == 'estouro':
        L = int(1.6 * sr); tt = t(L)
        f = 150 * np.exp(-tt * 6) + 38
        y = np.sin(2 * np.pi * np.cumsum(f) / sr) * np.exp(-tt * 2.6)
        y += rng.standard_normal(L) * np.exp(-tt * 45) * 0.5
        y += 0.35 * np.sin(2 * np.pi * np.cumsum(f * 2.01) / sr) * np.exp(-tt * 7)
        return np.tanh(y * 1.8).astype(np.float32) * 0.95
    if kind == 'violino':
        notes = [(392.0, 1.1), (370.0, 1.6)]; out = []
        for fr, d in notes:
            L = int(d * sr); y = _tone(fr, L, sr, 'saw', 0.012, 5.2)
            y = _lp(y, 0.12); y = _lp(y, 0.2) * 3
            tt = t(L); env = np.minimum(1, tt / 0.18) * np.exp(-np.maximum(0, tt - d * 0.55) * 2.4)
            out.append(y * env)
        y = np.concatenate(out); return (y / (np.abs(y).max() + 1e-9) * 0.55).astype(np.float32)
    if kind == 'trombone':
        notes = [(233.0, 0.38), (220.0, 0.38), (208.0, 0.38), (196.0, 1.1)]; out = []
        for i, (fr, d) in enumerate(notes):
            L = int(d * sr); tt = t(L)
            f = fr * (1 - 0.06 * (tt / d) ** 2) if i == 3 else fr
            y = _tone(f, L, sr, 'saw', 0.03 if i == 3 else 0.0, 6.0)
            y = _lp(_lp(y, 0.09), 0.14) * 4
            env = np.minimum(1, tt / 0.03) * np.minimum(1, (d - tt) / 0.06 + 0.2)
            out.append(y * env)
        y = np.concatenate(out); return (y / (np.abs(y).max() + 1e-9) * 0.6).astype(np.float32)
    if kind == 'buzina':
        L = int(0.9 * sr); tt = t(L)
        y = sum(_tone(f, L, sr, 'sq') for f in (415.0, 523.0, 622.0)) / 3
        y = _lp(y, 0.5) * np.minimum(1, tt / 0.01) * np.minimum(1, (0.9 - tt) / 0.08)
        return (y / (np.abs(y).max() + 1e-9) * 0.7).astype(np.float32)
    if kind == 'disco':
        L = int(0.7 * sr); tt = t(L)
        n = rng.standard_normal(L)
        f = 3500 - 3200 * (tt / 0.7)
        y = _lp(n, 0.3) * np.sin(2 * np.pi * np.cumsum(f) / sr * 0.1 + 0.0) * 0 + (n - _lp(n, 0.25)) * (1 - tt / 0.7)
        y += np.sin(2 * np.pi * np.cumsum(900 * np.exp(-tt * 3.5)) / sr) * 0.25 * (1 - tt / 0.7)
        y *= np.minimum(1, tt / 0.01)
        return (y / (np.abs(y).max() + 1e-9) * 0.65).astype(np.float32)
    if kind == 'grilos':
        L = int(3.0 * sr); tt = t(L); y = np.zeros(L)
        for base in (4300.0, 4650.0):
            gate = ((tt * (5.0 if base < 4500 else 4.6)) % 1.0) < 0.42
            burst = (np.sin(2 * np.pi * ((tt * 48) % 1.0) * 0.5 * np.pi) ** 2)
            y += np.sin(2 * np.pi * base * tt) * gate * burst * 0.5
        y *= np.minimum(1, tt / 0.3) * np.minimum(1, (3.0 - tt) / 0.4)
        return (y / (np.abs(y).max() + 1e-9) * 0.35).astype(np.float32)
    if kind == 'bateria':
        L = int(1.6 * sr); y = np.zeros(L); tt = t(L)
        def kick(at):
            i = int(at * sr); l = int(0.25 * sr); q = np.arange(l) / sr
            y[i:i + l] += np.sin(2 * np.pi * np.cumsum(140 * np.exp(-q * 25) + 45) / sr) * np.exp(-q * 14)
        def snare(at):
            i = int(at * sr); l = int(0.2 * sr); q = np.arange(l) / sr
            n = rng.standard_normal(l); y[i:i + l] += ((n - _lp(n, 0.2)) * 0.7 + np.sin(2 * np.pi * 190 * q) * 0.5) * np.exp(-q * 22)
        kick(0.0); snare(0.28)
        i = int(0.55 * sr); l = int(1.0 * sr); q = np.arange(l) / sr; n = rng.standard_normal(l)
        y[i:i + l] += (n - _lp(n, 0.5)) * np.exp(-q * 4.5) * 0.7
        kick(0.55)
        return (np.tanh(y * 1.2) / (np.abs(np.tanh(y * 1.2)).max() + 1e-9) * 0.8).astype(np.float32)
    if kind == 'caixa':
        L = int(1.2 * sr); tt = t(L)
        y = (np.sin(2 * np.pi * 2093 * tt) + 0.6 * np.sin(2 * np.pi * 3136 * tt) + 0.4 * np.sin(2 * np.pi * 4186 * tt)) * np.exp(-tt * 4.2)
        i = int(0.15 * sr); l = L - i
        y[i:] += (np.sin(2 * np.pi * 2637 * tt[:l]) + 0.5 * np.sin(2 * np.pi * 3951 * tt[:l])) * np.exp(-tt[:l] * 4.0) * 0.8
        n = rng.standard_normal(int(0.05 * sr)); y[:len(n)] += (n - _lp(n, 0.4)) * 0.6
        return (y / (np.abs(y).max() + 1e-9) * 0.6).astype(np.float32)
    if kind == 'erro':
        L = int(0.55 * sr); tt = t(L)
        y = _tone(150.0, L, sr, 'sq') * 0.6 + _tone(159.0, L, sr, 'sq') * 0.4
        y = _lp(y, 0.4) * np.minimum(1, (0.55 - tt) / 0.05)
        return (y / (np.abs(y).max() + 1e-9) * 0.55).astype(np.float32)
    if kind == 'tada':
        out = np.zeros(int(1.6 * sr))
        for at, fs, d in ((0.0, (523.0, 659.0), 0.18), (0.2, (784.0, 988.0), 1.2)):
            L = int(d * sr); tt = t(L)
            y = sum(_tone(f, L, sr, 'saw') for f in fs) / len(fs)
            y = _lp(y, 0.35) * np.minimum(1, tt / 0.01) * np.exp(-tt * (2.0 if d > 1 else 6))
            i = int(at * sr); out[i:i + L] += y
        return (out / (np.abs(out).max() + 1e-9) * 0.6).astype(np.float32)
    if kind == 'bonk':
        L = int(0.35 * sr); tt = t(L)
        f = 520 * np.exp(-tt * 18) + 140
        y = np.sin(2 * np.pi * np.cumsum(f) / sr) * np.exp(-tt * 13)
        y += rng.standard_normal(L) * np.exp(-tt * 90) * 0.3
        return (y / (np.abs(y).max() + 1e-9) * 0.85).astype(np.float32)
    if kind == 'suspense':
        L = int(3.0 * sr); tt = t(L)
        y = sum(_tone(f * (1 + 0.04 * tt / 3.0), L, sr, 'saw', 0.004, 0.7) for f in (55.0, 55.4, 82.5)) / 3
        y = _lp(_lp(y, 0.05), 0.08) * 6 * (tt / 3.0) ** 1.5 * np.minimum(1, (3.0 - tt) / 0.3)
        return (y / (np.abs(y).max() + 1e-9) * 0.7).astype(np.float32)
    return np.zeros(1, np.float32)

def synth(kind, sr, rng):
    if kind in MEME:
        return synth_meme(kind, sr, rng)
    if kind in AMBIENTES:
        return synth_ambiente(kind, sr, rng)
    t = lambda L: np.arange(L) / sr
    if kind == 'whoosh':
        L = int(0.5 * sr); tt = t(L)
        n = rng.standard_normal(L); env = np.sin(np.pi * tt / 0.5) ** 2
        y = _lp(n, 0.05) * (1 - tt / 0.5) + (n - _lp(n, 0.4)) * (tt / 0.5) * 0.5
        return (y / (np.abs(y).max() + 1e-9) * env * 0.6).astype(np.float32)
    if kind == 'swish':
        L = int(0.16 * sr); tt = t(L)
        n = rng.standard_normal(L); y = (n - _lp(n, 0.3)) * np.sin(np.pi * tt / 0.16)
        return (y / (np.abs(y).max() + 1e-9) * 0.4).astype(np.float32)
    if kind == 'tick':
        L = int(0.05 * sr); tt = t(L)
        return (np.sin(2 * np.pi * 1700 * tt) * np.exp(-tt * 120) * 0.6).astype(np.float32)
    if kind == 'pop':
        L = int(0.14 * sr); tt = t(L)
        f = 900 - 5200 * tt
        return (np.sin(2 * np.pi * np.cumsum(f) / sr) * np.exp(-tt * 34) * 0.85).astype(np.float32)
    if kind == 'thump':
        L = int(0.8 * sr); tt = t(L)
        f = 95 * np.exp(-tt * 5) + 32
        y = np.sin(2 * np.pi * np.cumsum(f) / sr) * np.exp(-tt * 5.5)
        y += rng.standard_normal(L) * np.exp(-tt * 38) * 0.4
        return (y * 0.95).astype(np.float32)
    if kind == 'riser':
        L = int(0.35 * sr); tt = t(L)
        n = rng.standard_normal(L); y = (n - _lp(n, 0.2)) * (tt / 0.35) ** 2
        return (y / (np.abs(y).max() + 1e-9) * 0.5).astype(np.float32)
    if kind == 'ding':
        L = int(0.7 * sr); tt = t(L)
        y = (np.sin(2 * np.pi * 1320 * tt) + 0.5 * np.sin(2 * np.pi * 1980 * tt)) * np.exp(-tt * 6.5)
        return (y * 0.45).astype(np.float32)
    if kind == 'knock':
        L = int(0.28 * sr); tt = t(L)
        y = np.sin(2 * np.pi * 150 * tt) * np.exp(-tt * 28) + 0.5 * np.sin(2 * np.pi * 310 * tt) * np.exp(-tt * 45)
        y += rng.standard_normal(L) * np.exp(-tt * 90) * 0.3
        return (y * 0.8).astype(np.float32)
    if kind == 'beep':
        L = int(0.22 * sr); tt = t(L)
        y = np.sign(np.sin(2 * np.pi * 1050 * tt)) * 0.4 + np.sign(np.sin(2 * np.pi * 1400 * tt)) * 0.25
        y *= np.minimum(1, np.minimum(tt / 0.005, (0.22 - tt) / 0.01))
        return (_lp(y, 0.6) * 0.8).astype(np.float32)
    if kind == 'growl':
        L = int(1.1 * sr); tt = t(L)
        f0 = 62 + 18 * np.sin(2 * np.pi * 5.5 * tt) + 14 * rng.random()
        ph = 2 * np.pi * np.cumsum(f0) / sr
        y = sum(np.sin(h * ph) / h for h in range(1, 8)) * (0.6 + 0.4 * np.sin(2 * np.pi * 19 * tt))
        y = _lp(y, 0.12) * np.sin(np.pi * tt / 1.1) ** 1.5
        return (y / (np.abs(y).max() + 1e-9) * 0.7).astype(np.float32)
    if kind == 'rotor':
        L = int(0.12 * sr); tt = t(L)
        y = _lp(rng.standard_normal(L), 0.04) * np.exp(-tt * 30)
        return (y / (np.abs(y).max() + 1e-9) * 0.6).astype(np.float32)
    if kind == 'alarm':
        b = synth('beep', sr, rng); L = int(4 * sr); y = np.zeros(L, np.float32)
        for i in range(0, L - len(b), int(0.5 * sr)):
            y[i:i + len(b)] += b
        return y
    if kind == 'heli':
        r = synth('rotor', sr, rng); L = int(5 * sr); y = np.zeros(L, np.float32)
        for i in range(0, L - len(r), int(0.18 * sr)):
            y[i:i + len(r)] += r * min(1, i / sr, (L - i) / sr)
        return y
    if kind == 'static':
        L = int(2.0 * sr); n = rng.standard_normal(L)
        y = (n - _lp(n, 0.5)) * np.minimum(1, t(L) * 20) * np.minimum(1, (2.0 - t(L)) * 5)
        return (y / (np.abs(y).max() + 1e-9) * 0.45).astype(np.float32)
    return np.zeros(1, np.float32)

GUIDE_FX = """Efeitos 'dopamina' (qualquer plano aceita, dentro de params):
- tag: texto curto de lugar/hora no canto ("ONTEM À NOITE", "DIA 1 · 10:30"), some em 4 s
- filtro: "sepia" (flashback/lembrança), "frio", "vermelho"
- sfx: onomatopeia que aparece com ondas na tela ("BIIII!", "BUM!", "TOC TOC"); sfx_x, sfx_y opcionais
- sons: lista de sons tocados durante a fala (biblioteca de sons E efeitos de meme, veja as listas; também existem: vento, fogo, motor, uivo, gotas)
- musica: clima da trilha de fundo a partir deste plano: "tenso", "triste", "esperanca", "acao", "leve", "misterio" ou "nenhuma" (silêncio). Vale até o próximo plano com musica. Troque o clima quando a história mudar (ex.: leve no começo, tenso no perigo, triste na perda, esperanca no resgate)
- impacto: true = flash branco + tremor + batida grave quando a fala começa (use pouco, 1 ou 2 vezes por dia)
Planos extras:
- itens: objetos que aparecem um a um conforme a fala os cita. params.itens = [{"ico": roupa|lanterna|celular|foto|agua|comida|pilha|radio|chave|remedio|carne, "nome": "ROUPA"}, ...] (3 a 5 itens; a fala deve citá-los na mesma ordem)
- tv: televisão chiando (cena de aparelho ligado sem sinal)
Regra de ritmo: cada fala = UMA imagem nova. Prefira falas curtas (8 a 16 palavras) e troque de plano a cada fala."""
