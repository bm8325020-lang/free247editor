"""Mundo 'livre': cenários montados por peças, para qualquer premissa de sobrevivência.
Lugar (estrada, floresta, deserto, neve, praia, cidade, campo, montanha, lago) + abrigo (motorhome, carro,
cabana, barraca, bunker, casa, barco, torre, ônibus, caminhão) + perigo (zumbis, lobos, urso, saqueadores,
tempestade, fogo) + interiores + mapa. Reaproveita personagens, cartões e efeitos dos outros mundos."""
import math
import cairo
import numpy as np
from engine import *
import scenes_farol as F
import scenes_apoc as A
import fx as FX

HEROI = dict(coat='#3E6E8E', coat2='#2E5670', pants='#3A3A44', skin='#D9A273', hat='hair', hatc='#3A2A20')
OUT = {
    'heroi': HEROI,
    'heroina': dict(coat='#B8455A', coat2='#933447', pants='#2E3448', skin='#E2B08A', hat='bun', hatc='#4A2E1E'),
    'mulher': dict(coat='#6A8E4E', coat2='#53723C', pants='#3A3A48', skin='#C98E62', hat='bun', hatc='#1E1612'),
    'idoso': dict(coat='#8A7A5A', coat2='#6E6046', pants='#3A3A3A', skin='#E4B898', hat='cap', hatc='#4A4A52', beard=True, glasses=True),
    'idosa': dict(coat='#7A4E8A', coat2='#5E3A6E', pants='#3A3A48', skin='#E4B898', hat='bun', hatc='#B8B8B8', glasses=True),
    'crianca': A.TEO,
    'amigo': dict(coat='#D88A2A', coat2='#B8701E', pants='#2A3A5A', skin='#8E5E3E', hat='beanie', hatc='#2A2A35'),
    'estranho': dict(coat='#2A2A30', coat2='#1A1A20', pants='#222228', skin='#C9A080', hat='hood', hatc='#1A1A20'),
    'zumbi': A.ZOMBIES[0],
}
SKYA = dict(A.SKYA, snow=('#9AA6B4', '#E4E8EE'))
DK = dict(A.DK, snow=0.1)

def dk_of(tod):
    return DK.get(tod, 0.1)

def mixhex(a, b, t):
    r = lerp_hex(a, b, t)
    return '#%02x%02x%02x' % tuple(int(round(clamp(v) * 255)) for v in r[:3])

def tone(h, tod, k=1.0):
    return lerp_hex(h, '#0A0C14', dk_of(tod) * k)

def fill_tone(c, h, tod, k=1.0):
    c.set_source_rgba(*tone(h, tod, k))

# ------------------------------------------------------------------ céu e chão
def ceu(c, tod, horizon, gt):
    a, b = SKYA.get(tod, SKYA['day'])
    vgrad(c, 0, 0, W, horizon, [(0, a), (1, b)])
    if tod == 'night':
        for x, y, br in STARS[:80]:
            circle(c, x * W, y * horizon * 0.75, 1 + br); col(c, '#FFFFFF', 0.3 * br); c.fill()
        circle(c, 1500, 160, 46); col(c, '#F2EED8', 0.9); c.fill()
    elif tod in ('dusk', 'dawn'):
        glow(c, 1400 if tod == 'dawn' else 520, horizon - 30, 460, '#FF9A50', 0.6)
        circle(c, 1400 if tod == 'dawn' else 520, horizon - 20, 70); col(c, '#FFC27A', 0.9); c.fill()
    elif tod == 'day':
        glow(c, 1560, 150, 200, '#FFF4C8', 0.6); circle(c, 1560, 150, 52); col(c, '#FFF6D8'); c.fill()
    if tod in ('storm', 'rainy', 'snow'):
        F.clouds(c, gt, {'storm': '#22252C', 'rainy': '#5A626C', 'snow': '#B4BCC6'}[tod], 0.75, heavy=True)
    else:
        F.clouds(c, gt, '#FFFFFF' if tod == 'day' else '#3A3A4A', 0.35)

def morros(c, tod, horizon, cor, amp, seed, fase=0.0):
    r = np.random.default_rng(seed)
    pts = [(-20, H)]
    ks = r.random(5) * 2 + 1; ph = r.random(5) * 6
    for x in range(-20, W + 41, 40):
        y = horizon - amp * (0.5 + 0.5 * sum(math.sin(x / W * k * 3 + p + fase) / (i + 1) for i, (k, p) in enumerate(zip(ks, ph))) / 2)
        pts.append((x, y))
    pts.append((W + 40, H))
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path(); fill_tone(c, cor, tod); c.fill()

def pinheiro(c, x, y, s, tod, neve=False, cor='#2E5A3A'):
    c.save(); c.translate(x, y); c.scale(s, s)
    c.rectangle(-8, -30, 16, 30); fill_tone(c, '#5A3A22', tod); c.fill()
    for k in range(3):
        w = 70 - k * 16; yy = -30 - k * 48
        poly(c, [(-w, yy), (w, yy), (0, yy - 90)], '#000', 0)
        c.move_to(-w, yy); c.line_to(w, yy); c.line_to(0, yy - 90); c.close_path(); fill_tone(c, cor, tod); c.fill()
        if neve:
            c.move_to(-w * 0.45, yy - 50); c.line_to(w * 0.45, yy - 50); c.line_to(0, yy - 90); c.close_path(); col(c, '#F4F6FA', 0.9); c.fill()
    c.restore()

def cacto(c, x, y, s, tod):
    c.save(); c.translate(x, y); c.scale(s, s)
    for (bx, by, bw, bh) in ((-14, -150, 28, 150), (-50, -100, 20, 50), (30, -120, 20, 60)):
        rrect(c, bx, by, bw, bh, 10); fill_tone(c, '#4E8A4A', tod); c.fill()
    rrect(c, -50, -60, 40, 18, 9); fill_tone(c, '#4E8A4A', tod); c.fill()
    rrect(c, 10, -70, 40, 18, 9); fill_tone(c, '#4E8A4A', tod); c.fill()
    c.restore()

def montanhas(c, tod, horizon, neve=True):
    for (x, w, h, cor) in ((200, 520, 380, '#5A6A80'), (760, 640, 470, '#4A5A70'), (1400, 560, 400, '#56667C')):
        c.move_to(x - w / 2, horizon); c.line_to(x, horizon - h); c.line_to(x + w / 2, horizon); c.close_path(); fill_tone(c, cor, tod); c.fill()
        if neve:
            c.move_to(x - w * 0.14, horizon - h * 0.72); c.line_to(x, horizon - h); c.line_to(x + w * 0.14, horizon - h * 0.72)
            c.line_to(x + w * 0.05, horizon - h * 0.76); c.line_to(x - w * 0.04, horizon - h * 0.7); c.close_path(); col(c, '#F0F2F6', 0.95 - dk_of(tod) * 0.5); c.fill()

CHAO = {'estrada': '#6E7A4A', 'floresta': '#4A5E34', 'deserto': '#D8B070', 'neve': '#E8ECF2', 'praia': '#E2CC92',
        'cidade': '#4A4A50', 'campo': '#7A9A4A', 'montanha': '#6A7060', 'lago': '#5E7A44'}

def fundo(c, lugar, tod, gt, horizon=620, perspectiva=False, rola=0.0):
    """desenha céu + paisagem; devolve y do chão onde ficam abrigo e personagens"""
    ceu(c, tod, horizon, gt)
    chao = CHAO.get(lugar, CHAO['campo'])
    if lugar == 'cidade':
        A.skyline(c, tod if tod in A.DK else 'day', horizon, gt)
    elif lugar in ('montanha', 'neve'):
        montanhas(c, tod, horizon)
    elif lugar == 'praia':
        sea(c, tod if tod in A.DK else 'day', gt, horizon)
    else:
        morros(c, tod, horizon + 10, {'deserto': '#C89A5A', 'floresta': '#3A5A3A'}.get(lugar, '#6A8A5A'), 90, 3)
    if lugar == 'praia':
        vgrad(c, 0, horizon + 120, W, H - horizon - 120, [(0, tone(chao, tod)), (1, tone('#C8B07A', tod))])
    else:
        top = tone(chao, tod); bot = tone(mixhex(chao, '#000000', 0.3), tod)
        c.rectangle(0, horizon, W, H - horizon)
        g = cairo.LinearGradient(0, horizon, 0, H); g.add_color_stop_rgba(0, *top); g.add_color_stop_rgba(1, *bot); c.set_source(g); c.fill()
    if lugar == 'lago':
        ellipse(c, 1300, horizon + 70, 520, 50); fill_tone(c, '#4A7AA0', tod); c.fill()
        for k in range(6):
            c.rectangle(900 + k * 120 + math.sin(gt + k) * 10, horizon + 60 + (k % 3) * 18, 60, 3); col(c, '#FFFFFF', 0.25); c.fill()
    if lugar in ('estrada', 'deserto', 'cidade') and not perspectiva:
        # estrada vista de lado (mesmo ângulo dos veículos): faixa horizontal com o veículo em cima
        y0, y1 = 838, 958
        c.rectangle(0, y0 - 10, W, 10); fill_tone(c, '#8A7A5A' if lugar == 'deserto' else '#5A5A50', tod); c.fill()   # acostamento
        c.rectangle(0, y0, W, y1 - y0); fill_tone(c, '#3E3E44', tod); c.fill()
        c.rectangle(0, y0 + 4, W, 4); col(c, '#D8D8D0', 0.5 * (1 - dk_of(tod) * 0.5)); c.fill()
        c.rectangle(0, y1 - 8, W, 4); col(c, '#D8D8D0', 0.5 * (1 - dk_of(tod) * 0.5)); c.fill()
        off = (rola * 900) % 220
        for k in range(-1, 10):
            c.rectangle(k * 220 - off, (y0 + y1) / 2 - 3, 120, 7); col(c, '#E8D070', 0.85 * (1 - dk_of(tod) * 0.6)); c.fill()
        if lugar == 'estrada':
            for k in range(6):
                x = 120 + k * 340 - (rola * 300) % 340
                c.rectangle(x, horizon + 40, 8, 150); fill_tone(c, '#5A4A3A', tod); c.fill()
                c.rectangle(x - 26, horizon + 52, 60, 6); fill_tone(c, '#5A4A3A', tod); c.fill()
            c.move_to(0, horizon + 58)
            for k in range(6):
                x = 120 + k * 340 - (rola * 300) % 340
                c.line_to(x + 4, horizon + 58)
            c.set_line_width(1.5); col(c, '#2A2A2A', 0.5); c.stroke()
    elif lugar in ('estrada', 'deserto', 'cidade'):
        cx = W / 2
        c.move_to(cx - 60, horizon); c.line_to(cx + 60, horizon); c.line_to(cx + 900, H); c.line_to(cx - 900, H); c.close_path()
        fill_tone(c, '#3E3E44', tod); c.fill()
        for k in range(8):
            p = ((k / 8 + gt * 0.0) % 1); y0 = horizon + (H - horizon) * p ** 2; y1 = horizon + (H - horizon) * (p + 0.06) ** 2
            c.move_to(cx - 3 - p * 10, y0); c.line_to(cx + 3 + p * 10, y0); c.line_to(cx + 4 + (p + .06) * 10, y1); c.line_to(cx - 4 - (p + .06) * 10, y1); c.close_path()
            col(c, '#E8D070', 0.8 * (1 - dk_of(tod) * 0.6)); c.fill()
        if lugar == 'estrada':
            for k in range(5):
                x = 180 + k * 70; y = horizon + 14 + k * 4
                c.rectangle(x, y - 90 - k * 8, 6, 90 + k * 8); fill_tone(c, '#5A4A3A', tod); c.fill()
    if lugar == 'floresta':
        for k, (x, s) in enumerate(((120, 1.3), (330, 1.0), (1580, 1.2), (1800, 1.5), (560, 0.7), (1380, 0.8))):
            pinheiro(c, x, horizon + 140 + s * 40, s, tod)
    elif lugar == 'neve':
        for x, s in ((150, 1.2), (1750, 1.4), (420, 0.7), (1450, 0.8)):
            pinheiro(c, x, horizon + 120 + s * 40, s, tod, neve=True)
    elif lugar == 'deserto':
        for x, s in ((260, 1.0), (1700, 1.2)):
            cacto(c, x, horizon + 180, s, tod)
    elif lugar == 'campo':
        for k in range(0, W, 90):
            c.rectangle(k, horizon + 90, 8, 60); fill_tone(c, '#7A5A3A', tod); c.fill()
        c.rectangle(0, horizon + 100, W, 6); fill_tone(c, '#7A5A3A', tod); c.fill()
    return 930

# ------------------------------------------------------------------ abrigos
def janela_luz(c, x, y, w, h, tod, luz):
    rrect(c, x, y, w, h, 6)
    if luz:
        col(c, '#FFD27A', 0.95); c.fill(); glow(c, x + w / 2, y + h / 2, max(w, h) * 1.4, '#FFB040', 0.35 + 0.4 * dk_of(tod))
    else:
        fill_tone(c, '#2A3440', tod); c.fill()

def roda(c, x, y, r, gt=0, gira=0.0):
    circle(c, x, y, r); col(c, '#151515'); c.fill(); circle(c, x, y, r * 0.45); col(c, '#7A7A7A'); c.fill()
    for k in range(3):
        a = gira + k * 2.09
        line(c, [(x, y), (x + math.cos(a) * r * 0.4, y + math.sin(a) * r * 0.4)], 3, '#3A3A3A')

def motorhome(c, x, y, s, tod, gt, luz=False, dano=0.0, toldo=True, anda=0.0):
    c.save(); c.translate(x, y); c.scale(s, s)
    bob = math.sin(gt * 9) * 2 * anda
    c.translate(0, bob)
    # corpo
    rrect(c, -330, -300, 600, 250, 26); fill_tone(c, '#F0EBDD', tod); c.fill()
    rrect(c, 230, -230, 130, 180, 22); fill_tone(c, '#F0EBDD', tod); c.fill()          # cabine
    rrect(c, -300, -330, 470, 50, 16); fill_tone(c, '#E4DCC8', tod); c.fill()           # teto alto
    c.rectangle(-330, -170, 690, 26); fill_tone(c, '#C0503A', tod); c.fill()            # faixa
    c.rectangle(-330, -138, 690, 10); fill_tone(c, '#E8A040', tod); c.fill()
    # para-brisa e janelas
    c.move_to(270, -220); c.line_to(345, -220); c.line_to(355, -140); c.line_to(270, -140); c.close_path(); fill_tone(c, '#5A7A96', tod); c.fill()
    for wx in (-280, -140):
        janela_luz(c, wx, -270, 110, 70, tod, luz)
    rrect(c, 20, -280, 70, 200, 8); fill_tone(c, '#D8D0BC', tod); c.fill()             # porta
    circle(c, 78, -180, 5); col(c, '#555'); c.fill()
    janela_luz(c, 30, -265, 50, 50, tod, luz)
    if toldo:
        c.move_to(-320, -300); c.line_to(0, -300); c.line_to(20, -250); c.line_to(-340, -250); c.close_path(); fill_tone(c, '#3E8A7A', tod); c.fill()
        for k in range(9):
            c.rectangle(-336 + k * 40, -250, 20, 10); fill_tone(c, '#F0EBDD', tod); c.fill()
    # para-choque, farol
    rrect(c, 340, -90, 30, 30, 6); fill_tone(c, '#888', tod); c.fill()
    if luz or dk_of(tod) > 0.4:
        glow(c, 366, -110, 120, '#FFF0B0', 0.5)
    circle(c, 358, -112, 10); col(c, '#FFF6D0'); c.fill()
    for wx in (-200, 230):
        roda(c, wx, -40, 48, gt, gt * 6 * anda)
    if dano > 0:
        for k in range(int(dano * 6)):
            line(c, [(-250 + k * 90, -250), (-230 + k * 90, -210), (-245 + k * 90, -180)], 3, '#2A2A2A', 0.7)
        c.rectangle(-150, -170, 80, 26); col(c, '#6A4A2A', 0.8); c.fill()
    c.restore()

def caminhao(c, x, y, s, tod, gt, luz=False, onibus=False):
    c.save(); c.translate(x, y); c.scale(s, s)
    cor = '#E4B030' if onibus else '#5A7A9A'
    rrect(c, -380, -320, 620, 280, 16); fill_tone(c, cor, tod); c.fill()
    if onibus:
        for k in range(6):
            janela_luz(c, -360 + k * 100, -290, 80, 80, tod, luz)
    else:
        rrect(c, 250, -230, 150, 190, 18); fill_tone(c, '#C04A3A', tod); c.fill()
        janela_luz(c, 300, -210, 80, 70, tod, False)
    for wx in (-280, 120, 320 if not onibus else 140):
        roda(c, wx, -40, 46)
    c.restore()

def cabana(c, x, y, s, tod, gt, luz=False, fumaca=True, neve=False):
    c.save(); c.translate(x, y); c.scale(s, s)
    for k in range(7):
        rrect(c, -300, -40 - k * 40, 600, 36, 16); fill_tone(c, '#8A5A32' if k % 2 else '#7A4E2A', tod); c.fill()
    c.move_to(-360, -300); c.line_to(0, -520); c.line_to(360, -300); c.close_path(); fill_tone(c, '#5A3A2A', tod); c.fill()
    if neve:
        c.move_to(-360, -300); c.line_to(0, -520); c.line_to(360, -300); c.line_to(330, -320); c.line_to(0, -500); c.line_to(-330, -320); c.close_path(); col(c, '#F4F6FA'); c.fill()
    c.rectangle(170, -560, 60, 140); fill_tone(c, '#6A6A6A', tod); c.fill()
    if fumaca:
        A.smoke(c, 200, -580, gt, h=300, a=0.25)
    rrect(c, -60, -200, 120, 200, 8); fill_tone(c, '#4A2E1A', tod); c.fill()
    janela_luz(c, -240, -220, 110, 90, tod, luz); janela_luz(c, 130, -220, 110, 90, tod, luz)
    c.restore()

def barraca(c, x, y, s, tod, gt, luz=False):
    c.save(); c.translate(x, y); c.scale(s, s)
    sw = math.sin(gt * 1.5) * 4
    c.move_to(-260, 0); c.line_to(sw, -280); c.line_to(260, 0); c.close_path(); fill_tone(c, '#D8703A', tod); c.fill()
    c.move_to(-60, 0); c.line_to(sw, -280); c.line_to(60, 0); c.close_path(); col(c, '#FFD27A' if luz else '#3A2A20', 0.9 if luz else 1); c.fill()
    if luz:
        glow(c, 0, -80, 200, '#FFB040', 0.4)
    line(c, [(-260, 0), (-340, 30)], 3, '#555'); line(c, [(260, 0), (340, 30)], 3, '#555')
    c.restore()

def casa(c, x, y, s, tod, gt, luz=False, tabuas=False):
    c.save(); c.translate(x, y); c.scale(s, s)
    c.rectangle(-320, -340, 640, 340); fill_tone(c, '#C8B49A', tod); c.fill()
    c.move_to(-370, -330); c.line_to(0, -560); c.line_to(370, -330); c.close_path(); fill_tone(c, '#8A3A2E', tod); c.fill()
    rrect(c, -60, -210, 120, 210, 6); fill_tone(c, '#5A3A2A', tod); c.fill()
    for wx in (-260, 140):
        janela_luz(c, wx, -260, 120, 110, tod, luz)
        if tabuas:
            for k in range(3):
                c.save(); c.translate(wx + 60, -205 + (k - 1) * 30); c.rotate(0.15 * (k - 1)); c.rectangle(-75, -10, 150, 20); fill_tone(c, '#8A6A42', tod); c.fill(); c.restore()
    c.restore()

def bunker(c, x, y, s, tod, gt, luz=False, aberto=False):
    c.save(); c.translate(x, y); c.scale(s, s)
    c.move_to(-420, 0); c.curve_to(-380, -260, 380, -260, 420, 0); c.close_path(); fill_tone(c, '#6A6E66', tod); c.fill()
    c.move_to(-420, 0); c.curve_to(-380, -260, 380, -260, 420, 0); c.set_line_width(8); c.set_source_rgba(*tone('#4A4E48', tod)); c.stroke()
    rrect(c, -110, -190, 220, 190, 10); fill_tone(c, '#3A3E3A', tod); c.fill()
    rrect(c, -90, -170, 180, 170, 6); col(c, '#FFD27A' if aberto and luz else '#4E5650'); c.fill()
    circle(c, 0, -90, 34); c.set_line_width(7); col(c, '#2A2E2A'); c.stroke()
    text(c, "B-7", -40, -205, 34, '#E8C040', 'Inter Black')
    c.restore()

def torre(c, x, y, s, tod, gt, luz=False):
    c.save(); c.translate(x, y); c.scale(s, s)
    for sx in (-120, 120):
        line(c, [(sx, 0), (sx * 0.5, -460)], 14, '#6A4A2E')
    for k in range(4):
        line(c, [(-120 + k * 15, -k * 110), (120 - k * 15, -k * 110 - 100)], 6, '#5A3E26')
    rrect(c, -110, -560, 220, 110, 8); fill_tone(c, '#7A5A3A', tod); c.fill()
    c.move_to(-140, -560); c.line_to(0, -640); c.line_to(140, -560); c.close_path(); fill_tone(c, '#5A3A2A', tod); c.fill()
    janela_luz(c, -80, -540, 160, 60, tod, luz)
    c.restore()

def barco(c, x, y, s, tod, gt, luz=False):
    c.save(); c.translate(x, y + math.sin(gt * 1.6) * 6); c.rotate(math.sin(gt * 1.2) * 0.03); c.scale(s, s)
    c.move_to(-340, -120); c.line_to(340, -120); c.line_to(260, 0); c.line_to(-280, 0); c.close_path(); fill_tone(c, '#E8E4DA', tod); c.fill()
    c.rectangle(-340, -80, 680, 18); fill_tone(c, '#2E5A8A', tod); c.fill()
    rrect(c, -120, -260, 260, 140, 12); fill_tone(c, '#D8D2C4', tod); c.fill()
    janela_luz(c, -90, -230, 90, 60, tod, luz); janela_luz(c, 20, -230, 90, 60, tod, luz)
    c.restore()

def abrigo(c, tipo, x, base, s, tod, gt, sh):
    luz = sh.get('luz', dk_of(tod) > 0.3)
    if tipo == 'motorhome':
        motorhome(c, x, base, s, tod, gt, luz=luz, dano=sh.get('dano', 0), toldo=sh.get('toldo', True), anda=1.0 if sh.get('anda') else 0.0)
    elif tipo == 'carro':
        A.car(c, x, base, s * 1.3, tod if tod in A.DK else 'day', gt, alarm=sh.get('alarme', False), hue='#8A3A3A')
    elif tipo in ('caminhao', 'onibus'):
        caminhao(c, x, base, s, tod, gt, luz=luz, onibus=tipo == 'onibus')
    elif tipo == 'cabana':
        cabana(c, x, base, s, tod, gt, luz=luz, neve=sh.get('lugar') == 'neve')
    elif tipo == 'barraca':
        barraca(c, x, base, s, tod, gt, luz=luz)
    elif tipo == 'casa':
        casa(c, x, base, s, tod, gt, luz=luz, tabuas=sh.get('tabuas', False))
    elif tipo == 'bunker':
        bunker(c, x, base, s, tod, gt, luz=luz, aberto=sh.get('aberto', False))
    elif tipo == 'torre':
        torre(c, x, base, s, tod, gt, luz=luz)
    elif tipo == 'barco':
        barco(c, x, base - 40, s, tod, gt, luz=luz)

# ------------------------------------------------------------------ perigos, fogueira, cachorro
def lobo(c, x, y, s, gt, ph=0.0, olhos=True, facing=1):
    c.save(); c.translate(x, y); c.scale(s * facing, s)
    trot = math.sin(gt * 6 + ph) * 8
    pelo = '#7A7A88'
    ellipse(c, 0, -60, 80, 32); col(c, pelo); c.fill()
    c.move_to(60, -80); c.line_to(130, -100); c.line_to(150, -70); c.line_to(100, -50); c.close_path(); col(c, pelo); c.fill()
    c.move_to(110, -96); c.line_to(118, -128); c.line_to(128, -98); c.close_path(); c.fill()
    c.move_to(-75, -70); c.curve_to(-130, -90, -150, -40, -120, -30); c.set_line_width(14); col(c, pelo); c.stroke()
    for lx, sg in ((-50, 1), (-30, -1), (40, 1), (60, -1)):
        line(c, [(lx, -40), (lx + sg * trot * 0.6, 0)], 10, pelo)
    ellipse(c, 10, -48, 50, 12); col(c, '#B8B8C4', 0.6); c.fill()
    if olhos:
        glow(c, 128, -88, 26, '#FFE070', 0.7); circle(c, 128, -88, 6); col(c, '#FFF2A0'); c.fill()
    c.restore()

def urso(c, x, y, s, gt):
    c.save(); c.translate(x, y); c.scale(s, s)
    sway = math.sin(gt * 2) * 4
    ellipse(c, 0, -110, 150, 95); col(c, '#4A3222'); c.fill()
    circle(c, 150 + sway, -150, 56); c.fill()
    circle(c, 130 + sway, -200, 18); c.fill(); circle(c, 178 + sway, -196, 18); c.fill()
    ellipse(c, 196 + sway, -140, 24, 16); col(c, '#6A4A32'); c.fill()
    circle(c, 160 + sway, -160, 5); col(c, '#000'); c.fill()
    for lx in (-90, -40, 60, 110):
        rrect(c, lx - 22, -60, 44, 60, 14); col(c, '#4A3222'); c.fill()
    c.restore()

def saqueadores(c, n, gt, base, tod):
    r = np.random.default_rng(11)
    for k in range(n):
        x = 1250 + k * 150 + r.random() * 60; s = 0.62 + r.random() * 0.15
        person(c, x, base - 40, s, gt + k, 'walk', 'angry', OUT['estranho'], facing=-1)
        if dk_of(tod) > 0.3:
            c.save(); c.translate(x - 30 * s, base - 120 * s)
            g = cairo.LinearGradient(0, 0, -500, 0); g.add_color_stop_rgba(0, 1, 0.95, 0.7, 0.45); g.add_color_stop_rgba(1, 1, 0.95, 0.7, 0)
            c.move_to(0, 0); c.line_to(-500, -90); c.line_to(-500, 90); c.close_path(); c.set_source(g); c.fill(); c.restore()

def fogueira(c, x, y, s, gt):
    c.save(); c.translate(x, y); c.scale(s, s)
    glow(c, 0, -60, 360, '#FF8A30', 0.45 + 0.08 * math.sin(gt * 13))
    for a in (-0.5, 0.5):
        c.save(); c.rotate(a); rrect(c, -80, -14, 160, 28, 12); col(c, '#5A3A22'); c.fill(); c.restore()
    for k, (cor, w, h) in enumerate((('#E8502A', 60, 150), ('#F5A623', 42, 110), ('#FFE08A', 24, 66))):
        f = 1 + 0.12 * math.sin(gt * (11 + k * 3) + k)
        c.move_to(-w, -10); c.curve_to(-w, -h * 0.6 * f, -w * 0.2, -h * 0.7 * f, 0, -h * f)
        c.curve_to(w * 0.2, -h * 0.7 * f, w, -h * 0.6 * f, w, -10); c.close_path(); col(c, cor); c.fill()
    for k in range(6):
        p = (gt * 0.7 + k / 6) % 1
        circle(c, math.sin(k * 3 + p * 6) * 40, -100 - p * 260, 4 * (1 - p)); col(c, '#FFC060', 1 - p); c.fill()
    c.restore()

def cachorro(c, x, y, s, gt, facing=1):
    c.save(); c.translate(x, y); c.scale(s * facing, s)
    wag = math.sin(gt * 12) * 0.5
    ellipse(c, 0, -60, 70, 30); col(c, '#B8803A'); c.fill()
    circle(c, 70, -90, 30); c.fill()
    ellipse(c, 96, -82, 18, 12); col(c, '#9A6A30'); c.fill()
    circle(c, 108, -84, 5); col(c, '#1A1A1A'); c.fill()
    ellipse(c, 58, -112, 10, 22); col(c, '#7A5020'); c.fill()
    circle(c, 78, -96, 4); col(c, '#1A1A1A'); c.fill()
    c.save(); c.translate(-64, -70); c.rotate(-0.8 + wag); rrect(c, -4, -50, 8, 50, 4); col(c, '#B8803A'); c.fill(); c.restore()
    for lx in (-40, -20, 30, 50):
        rrect(c, lx - 6, -40, 12, 40, 5); col(c, '#B8803A'); c.fill()
    c.restore()

def tempo(c, tod, gt, sh):
    clima = sh.get('clima') or ('chuva' if tod in ('storm', 'rainy') else 'neve' if tod == 'snow' else None)
    if clima == 'chuva':
        F.rain(c, gt, sh.get('rain', 0.9))
    elif clima == 'neve':
        for x, y, s in RAIN[:220]:
            yy = (y * H + gt * (40 + s * 60)) % H; xx = (x * W + math.sin(gt + y * 9) * 30) % W
            circle(c, xx, yy, 2 + s * 3); col(c, '#FFFFFF', 0.85); c.fill()
    elif clima == 'neblina':
        for k in range(4):
            ellipse(c, (k * 600 + gt * 30) % (W + 800) - 400, 720 + k * 50, 600, 90); col(c, '#D8DCE0', 0.22); c.fill()
    if tod == 'storm' and sh.get('raio', True):
        lightning(c, gt, gt % 7, seed=int(gt // 7))

def personagens(c, sh, gt, base, x0=760):
    who = sh.get('who') or []
    if isinstance(who, str):
        who = [who]
    pose = sh.get('pose', 'stand'); expr = sh.get('expr', 'neutral')
    if sh.get('heroi', True):
        o = OUT.get(sh.get('quem', 'heroi'), HEROI)
        person(c, x0, base, 1.1, gt, pose, expr, o, facing=sh.get('olha', 1))
    for i, w in enumerate(w for w in who if isinstance(w, str)):
        if w == 'cachorro':
            cachorro(c, x0 + 170, base, 1.1, gt)
        else:
            person(c, x0 - 210 - i * 190, base, 1.02 if w != 'crianca' else 0.75, gt + i, sh.get('pose2', 'stand'), sh.get('expr2', expr), OUT.get(w, OUT['amigo']))

# ------------------------------------------------------------------ planos
TODS = {'manha': 'day', 'manhã': 'day', 'morning': 'day', 'noon': 'day', 'afternoon': 'day', 'tarde': 'day', 'evening': 'dusk',
        'sunset': 'dusk', 'sunrise': 'dawn', 'noite': 'night', 'madrugada': 'night', 'rain': 'rainy', 'chuva': 'rainy',
        'tempestade': 'storm', 'neve': 'snow', 'fog': 'day', 'neblina': 'day'}

def tod_ok(t):
    t = str(t or 'day').lower()
    return t if t in SKYA else TODS.get(t, 'day')

def shot_cena(c, sh, lt, d, gt):
    tod = tod_ok(sh.get('tod')); lugar = sh.get('lugar', 'estrada'); tipo = sh.get('abrigo', 'motorhome')
    sh = dict(sh, lugar=lugar)
    c.save(); F.cam_push(c, lt, d, 0.045)
    hx_ = sh.get('x', 700)
    if sh.get('cam') == 'perto' and not sh.get('anda'):   # plano fechado no herói (com o abrigo atrás)
        fx_ = min(max(hx_ + 260, 620), 1300)
        c.translate(fx_, 470); c.scale(1.7, 1.7); c.translate(-fx_, -760)   # rosto do herói (~y 760) vai pra ~y 470
    base = fundo(c, lugar, tod, gt, rola=0.0)
    ax = {'motorhome': 1180, 'carro': 1250, 'cabana': 1220, 'barraca': 1250, 'casa': 1230, 'bunker': 1200, 'torre': 1300,
          'barco': 1200, 'onibus': 1180, 'caminhao': 1180}.get(tipo, 1200)
    if sh.get('anda') and tipo in ('motorhome', 'carro', 'onibus', 'caminhao'):
        ax = lerp(-500, 1300, ease(lt / max(d, 0.1)))
    if tipo != 'nenhum':
        abrigo(c, tipo, ax, base - 20, sh.get('escala', 0.95), tod, gt, sh)
    if sh.get('fogueira'):
        fogueira(c, 560, base + 30, 0.8, gt)
    if not sh.get('anda') and sh.get('heroi', True) is not False:
        personagens(c, sh, gt, base + 30, x0=sh.get('x', 700))
    perigo, n = sh.get('perigo'), int(sh.get('n', 6))
    if perigo == 'zumbis':
        A.zombie_crowd(c, min(n, 30), gt, y0=base + 40, x0=1300, x1=1850, lt=lt, d=d)
    elif perigo == 'lobos':
        for k in range(min(n, 7)):
            lobo(c, 1250 + k * 95 + math.sin(k) * 30, base + 40 + (k % 3) * 26, 1.0, gt, k, facing=-1)
    elif perigo == 'urso':
        urso(c, lerp(2100, 1550, ease(lt / max(d, 0.1))), base + 40, 1.1, gt)
    elif perigo == 'saqueadores':
        saqueadores(c, min(n, 4), gt, base + 40, tod)
    elif perigo == 'horda':
        A.zombie_crowd(c, min(n, 40), gt, y0=base + 60, x0=100, x1=1850, lt=lt, d=d)
    elif perigo == 'fogo':
        for k in range(5):
            fogueira(c, 1300 + k * 140, base - 140 + (k % 2) * 30, 1.6, gt + k)
    tempo(c, tod, gt, sh)
    c.restore()
    if dk_of(tod) > 0.4:
        c.rectangle(0, 0, W, H); col(c, '#05081A', 0.2); c.fill()

def vx(sh):
    """centro do recorte vertical (Shorts): com perigo, puxa pra direita pra mostrar herói E ameaça"""
    if sh.get('k') == 'horda' or (sh.get('k') == 'cena' and sh.get('perigo') and sh.get('cam') != 'perto'):
        return 1130
    return W / 2

# --- interiores
def prop(c, nome, x, y, s, gt, tod):
    c.save(); c.translate(x, y); c.scale(s, s)
    if nome == 'galao':
        rrect(c, -40, -110, 80, 110, 10); col(c, '#2E6EB0'); c.fill(); rrect(c, -14, -130, 28, 24, 4); col(c, '#1E4E80'); c.fill()
    elif nome == 'caixas':
        for k, (bx, by) in enumerate(((-90, -80), (0, -80), (-45, -160))):
            c.rectangle(bx, by, 86, 78); col(c, '#B88A50' if k % 2 == 0 else '#A87A42'); c.fill(); c.rectangle(bx, by + 30, 86, 8); col(c, '#8A6030'); c.fill()
    elif nome == 'enlatados':
        for k in range(6):
            rrect(c, -90 + (k % 3) * 60, -70 - (k // 3) * 70, 50, 64, 6); col(c, ['#C84A3A', '#3A8A5A', '#D8A030'][k % 3]); c.fill()
    elif nome == 'radio':
        rrect(c, -80, -90, 160, 90, 10); col(c, '#3A3A40'); c.fill(); circle(c, -35, -45, 26); col(c, '#1A1A1E'); c.fill()
        rrect(c, 15, -70, 50, 24, 4); col(c, '#9AD08A', 0.6 + 0.4 * math.sin(gt * 6)); c.fill(); line(c, [(50, -90), (90, -190)], 4, '#888')
    elif nome == 'gerador':
        rrect(c, -110, -120, 220, 120, 12); col(c, '#D8A020'); c.fill(); rrect(c, -80, -100, 100, 70, 6); col(c, '#3A3A3A'); c.fill()
        A.smoke(c, 90, -130, gt, h=120, a=0.15)
    elif nome == 'bateria':
        rrect(c, -60, -80, 120, 80, 8); col(c, '#2A2A30'); c.fill(); c.rectangle(-40, -92, 20, 12); c.rectangle(20, -92, 20, 12); col(c, '#C84A3A'); c.fill()
    elif nome == 'kit_medico':
        rrect(c, -70, -80, 140, 80, 10); col(c, '#F0F0F0'); c.fill(); c.rectangle(-10, -66, 20, 52); c.rectangle(-26, -50, 52, 20); col(c, '#D83A3A'); c.fill()
    elif nome == 'ferramentas':
        rrect(c, -90, -50, 180, 50, 8); col(c, '#C84A3A'); c.fill(); line(c, [(-60, -50), (-20, -120)], 8, '#888'); line(c, [(20, -50), (70, -110)], 8, '#5A3A22')
    elif nome == 'planta':
        rrect(c, -50, -70, 100, 70, 10); col(c, '#9A5A3A'); c.fill()
        for k in range(5):
            ellipse(c, -40 + k * 20, -100 - (k % 2) * 30, 14, 34); col(c, '#4E9A4A'); c.fill()
    elif nome == 'mapa':
        c.rectangle(-110, -150, 220, 150); col(c, '#E8DCB8'); c.fill()
        line(c, [(-90, -40), (-30, -90), (20, -60), (80, -120)], 5, '#C84A3A')
        circle(c, 80, -120, 10); col(c, '#C84A3A'); c.fill()
    elif nome == 'lanterna':
        rrect(c, -60, -40, 90, 40, 8); col(c, '#3A3A40'); c.fill(); glow(c, 50, -20, 120, '#FFF2C0', 0.6)
    elif nome == 'painel_solar':
        c.save(); c.rotate(-0.25); rrect(c, -110, -130, 220, 130, 6); col(c, '#2A3E6A'); c.fill()
        for k in range(1, 4):
            c.rectangle(-110 + k * 55, -130, 3, 130); col(c, '#8AA0CA'); c.fill()
        c.restore()
    elif nome == 'agua_filtro':
        rrect(c, -50, -160, 100, 160, 14); col(c, '#9ACAE8', 0.8); c.fill(); c.rectangle(-50, -60, 100, 60); col(c, '#3A7AB0', 0.6); c.fill()
    c.restore()

INT = {
    'motorhome': ('#E8E0CC', '#B89A70', 'janelas'), 'cabana': ('#8A5A32', '#6A4224', 'tabuas'), 'bunker': ('#7A7E76', '#4E524C', 'concreto'),
    'casa': ('#C8B49A', '#7A5A3A', 'papel'), 'caverna': ('#5A5048', '#3A342E', 'pedra'), 'barco': ('#D8D2C4', '#8A6A4A', 'janelas'),
    'loja': ('#D8D8D0', '#8A8A84', 'papel'), 'carro': ('#3A3A40', '#2A2A30', 'carro'), 'onibus': ('#D8D0C0', '#7A6A50', 'janelas'),
}

def shot_dentro(c, sh, lt, d, gt):
    tipo = sh.get('tipo', 'motorhome'); tod = tod_ok(sh.get('tod', 'night')); power = sh.get('power', 'on')
    parede, piso, estilo = INT.get(tipo, INT['motorhome'])
    escuro = 0.15 if power == 'on' else 0.7
    c.save(); F.cam_push(c, lt, d, 0.04)
    if estilo == 'carro':
        fundo(c, sh.get('lugar', 'estrada'), tod, gt, horizon=560, perspectiva=True)
        c.rectangle(0, 0, W, 140); col(c, '#1E1E22'); c.fill()
        c.move_to(0, 140); c.line_to(260, 140); c.line_to(120, 760); c.line_to(0, 760); c.close_path(); col(c, '#1E1E22'); c.fill()
        c.move_to(W, 140); c.line_to(W - 260, 140); c.line_to(W - 120, 760); c.line_to(W, 760); c.close_path(); c.fill()
        rrect(c, -40, 720, W + 80, 420, 60); col(c, '#2A2A30'); c.fill()
        circle(c, 620, 880, 180); c.set_line_width(26); col(c, '#151518'); c.stroke()
        rrect(c, 1100, 780, 260, 90, 10); col(c, '#4AD08A', 0.3 + 0.2 * math.sin(gt * 2)); c.fill()
        c.restore()
        return
    vgrad(c, 0, 0, W, 760, [(0, mixhex(parede, '#000', escuro)), (1, mixhex(parede, '#000', escuro + 0.15))])
    if estilo == 'tabuas':
        for y in range(0, 760, 48):
            c.rectangle(0, y, W, 3); col(c, '#000', 0.25); c.fill()
    elif estilo == 'concreto':
        for x in range(0, W, 320):
            c.rectangle(x, 0, 4, 760); col(c, '#000', 0.2); c.fill()
        line(c, [(0, 120), (W, 120)], 18, mixhex('#8A6A4A', '#000', escuro))
    elif estilo == 'pedra':
        r = np.random.default_rng(2)
        for _ in range(40):
            ellipse(c, r.random() * W, r.random() * 760, 60 + r.random() * 80, 30 + r.random() * 40); col(c, '#000', 0.12); c.fill()
    elif estilo == 'janelas':
        c.move_to(0, 0); c.curve_to(W * 0.3, 60, W * 0.7, 60, W, 0); c.line_to(W, 0); col(c, '#000', 0.2); c.fill()
        for wx in (220, 820, 1420):
            rrect(c, wx, 200, 300, 200, 30)
            lux = {'day': '#9AC0E0', 'dusk': '#E88A5A', 'dawn': '#E8A07A'}.get(tod, '#141A2E')
            col(c, lux); c.fill()
            if tod == 'night':
                for k in range(4):
                    circle(c, wx + 40 + k * 70, 240 + (k % 2) * 40, 2); col(c, '#FFF', 0.6); c.fill()
            if sh.get('perigo') == 'zumbis' and wx == 1420:
                A.zombie_crowd(c, 2, gt, y0=470, x0=wx + 40, x1=wx + 260, scale=0.5)
            rrect(c, wx, 200, 300, 200, 30); c.set_line_width(14); col(c, mixhex(piso, '#000', escuro)); c.stroke()
    c.rectangle(0, 760, W, H - 760); col(c, mixhex(piso, '#000', escuro)); c.fill()
    for x in range(0, W, 140):
        c.rectangle(x, 760, 3, H - 760); col(c, '#000', 0.15); c.fill()
    if tipo == 'cabana':
        rrect(c, 120, 420, 300, 340, 10); col(c, '#6A6A6A'); c.fill(); rrect(c, 170, 540, 200, 220, 80); col(c, '#1A1A1A'); c.fill()
        if sh.get('fogo', True):
            fogueira(c, 270, 750, 0.6, gt)
    if tipo == 'motorhome':
        rrect(c, 1450, 600, 420, 160, 16); col(c, mixhex('#8A5A3A', '#000', escuro)); c.fill()   # bancada
        rrect(c, 80, 620, 380, 140, 20); col(c, mixhex('#3E6E8E', '#000', escuro)); c.fill()    # sofá-cama
    props = sh.get('props') or []
    for i, p in enumerate(props[:6]):
        prop(c, p, 520 + i * 190 + (i % 2) * 20, 800 + (i % 2) * 30, 0.9, gt, tod)
    personagens(c, sh, gt, 930, x0=sh.get('x', 960))
    luz = sh.get('lanterna') or power == 'off'
    if luz and power == 'off':
        c.restore()
        c.save()
        g = cairo.RadialGradient(960 + math.sin(gt * 0.8) * 200, 560, 60, 960, 560, 700)
        g.add_color_stop_rgba(0, 0, 0, 0, 0); g.add_color_stop_rgba(1, 0, 0, 0.02, 0.78)
        c.rectangle(0, 0, W, H); c.set_source(g); c.fill()
    c.restore()

def shot_mapa(c, sh, lt, d, gt):
    vgrad(c, 0, 0, W, H, [(0, '#E8DCB8'), (1, '#D8C8A0')])
    r = np.random.default_rng(7)
    for _ in range(14):
        ellipse(c, r.random() * W, r.random() * H, 120 + r.random() * 200, 60 + r.random() * 120); col(c, '#9AB878', 0.35); c.fill()
    for _ in range(3):
        y = r.random() * H
        c.move_to(0, y); c.curve_to(W * .3, y + 80, W * .6, y - 60, W, y + 30); c.set_line_width(26); col(c, '#7AA8C8', 0.6); c.stroke()
    pts = sh.get('pontos') or [['INÍCIO', 300, 800], ['?', 1500, 300]]
    pts = [(str(p[0]), float(p[1]), float(p[2])) for p in pts if len(p) >= 3]
    prog = clamp(ease(lt / max(d * 0.8, 0.1)) * sh.get('ate', 1.0))
    if len(pts) >= 2:
        tot = len(pts) - 1; seg = prog * tot
        c.set_dash([24, 18]); c.set_line_width(10); col(c, '#C83A2E')
        c.move_to(pts[0][1], pts[0][2])
        for i in range(1, len(pts)):
            f = clamp(seg - (i - 1))
            if f <= 0:
                break
            c.line_to(lerp(pts[i - 1][1], pts[i][1], f), lerp(pts[i - 1][2], pts[i][2], f))
        c.stroke(); c.set_dash([])
    for i, (nm, x, y) in enumerate(pts):
        circle(c, x, y, 20); col(c, '#C83A2E'); c.fill(); circle(c, x, y, 8); col(c, '#FFF'); c.fill()
        FX.otext(c, nm.upper(), x, y - 40, 44, '#2A2018', align='center', stroke=0)
    c.rectangle(0, 0, W, H); col(c, '#5A3A1A', 0.06); c.fill()

OUT_FACE = dict(OUT, hero=HEROI)

def shot_face(c, sh, lt, d, gt):
    sh = dict(sh)
    who = sh.get('who') or 'heroi'
    if isinstance(who, list):
        who = who[0] if who else 'heroi'
    if who == 'zumbi':
        sh['expr'] = 'zombie'
    sh['_outfits'] = {**OUT_FACE, None: HEROI}
    sh['who'] = who if who in OUT else 'heroi'
    F.shot_face(c, sh, lt, d, gt)

def cenario_base(sh):
    """lugar/abrigo do primeiro plano 'cena' do roteiro: título e cartão final combinam com a história"""
    for s in (sh.get('meta') or {}).get('script', []):
        if s.get('k') == 'cena':
            return s.get('lugar', 'estrada'), s.get('abrigo', 'motorhome')
    return 'estrada', 'motorhome'

def shot_title(c, sh, lt, d, gt):
    lg, ab = cenario_base(sh)
    shot_cena(c, dict(tod='dusk', lugar=sh.get('lugar', lg), abrigo=sh.get('abrigo', ab), heroi=False), lt, d, gt)
    F.title_overlay(c, sh, lt)

def shot_end_card(c, sh, lt, d, gt):
    lg, ab = cenario_base(sh)
    shot_cena(c, dict(tod='night', lugar=sh.get('lugar', lg), abrigo=sh.get('abrigo', ab), fogueira=True, heroi=False), lt, d, gt)
    F.end_overlay(c, sh, lt)

SHOTS = {
    'cena': shot_cena, 'dentro': shot_dentro, 'mapa': shot_mapa, 'face': shot_face,
    'horda': lambda c, sh, lt, d, gt: A.shot_horda(c, dict(sh, tod=sh.get('tod') if sh.get('tod') in A.DK else 'night'), lt, d, gt), 'itens': FX.shot_itens, 'tv': FX.shot_tv,
    'card_math': F.shot_card_math, 'card_list': F.shot_card_list, 'diary': F.shot_diary,
    'title': shot_title, 'end_card': shot_end_card,
}
NO_HUD = {'title', 'end_card', 'itens', 'tv', 'mapa'}

GUIDE = """Mundo 'livre' (QUALQUER premissa de sobrevivência: o cenário é montado por peças).
Planos (k) e parâmetros:
- cena: exterior. lugar (estrada|floresta|deserto|neve|praia|cidade|campo|montanha|lago), tod (day|dawn|dusk|night|storm|rainy|snow),
  abrigo (motorhome|carro|onibus|caminhao|cabana|barraca|casa|bunker|torre|barco|nenhum), luz (bool, janelas acesas), anda (bool, veículo andando pela estrada),
  dano (0-1, veículo amassado), tabuas (bool, janelas da casa tapadas), aberto (bool, porta do bunker aberta), fogueira (bool),
  perigo (zumbis|horda|lobos|urso|saqueadores|fogo|nenhum), n (quantidade), clima (chuva|neve|neblina),
  quem (heroi|heroina: protagonista), who (lista de acompanhantes: mulher, idoso, idosa, crianca, amigo, estranho, cachorro), pose, expr, x (posição 300-1500)
- dentro: interior. tipo (motorhome|cabana|bunker|casa|caverna|barco|loja|carro|onibus), tod, power (on|off: off = escuro com lanterna),
  props (lista até 6: galao, caixas, enlatados, radio, gerador, bateria, kit_medico, ferramentas, planta, mapa, lanterna, painel_solar, agua_filtro),
  perigo (zumbis = vultos na janela), quem, who, pose, expr, lugar (só para tipo carro: paisagem no para-brisa)
- mapa: mapa de papel com rota tracejada. pontos = [[NOME, x 100-1800, y 100-1000], ...] (2 a 5 pontos), ate (0-1 quanto da rota já foi feita)
- face: close no rosto. who (heroi|heroina|mulher|idoso|idosa|crianca|amigo|estranho|zumbi), expr, mood (day|dusk|night|storm|dawn|rainy)
- card_math: lines = [[texto, blue|orange|cream], ...] (3 linhas: valor, operação, resultado)
- card_list: items = [[water|food|battery|can|heart, RÓTULO, VALOR], ...]
- diary: title, lines (texto manuscrito), keep (quantas já aparecem), highlight (índice)
- horda: multidão de silhuetas com olhos brilhando (tod, n 40-150)
- title: cartão de título (lugar, abrigo). end_card: pergunta final (lugar, abrigo)
Use SEMPRE os mesmos lugar/abrigo enquanto a história estiver no mesmo lugar; troque quando o herói se mover (use 'mapa' para mostrar a viagem).
Poses: stand, walk, run, push, wave, sit, lie, hold, point, build, clean, hug, cry
Expressões: neutral, happy, worried, scared, sad, determined, surprised, sick, cry, angry
"""
GUIDE = GUIDE + '\n' + FX.GUIDE_FX
