"""Mundo 'apocalipse': cidade abandonada, supermercado, telhado, zumbis."""
import math
import cairo
from engine import *
import scenes_farol as F
import fx as FX
import numpy as np

HERO = dict(coat='#E8E4DA', coat2='#C9C3B6', pants='#2D3550', skin='#D9A273', hat='hair', hatc='#3A2A20', apron='#2F8A5A')
LURDES = dict(coat='#7A4E8A', coat2='#5E3A6E', pants='#3A3A48', skin='#E4B898', hat='bun', hatc='#B8B8B8', glasses=True)
TEO = dict(coat='#D8463A', coat2='#B8362C', pants='#2A3A5A', skin='#B9825A', hat='hood', hatc='#B8362C')
ZOMBIES = [
    dict(coat='#5A6A5A', coat2='#3E4A3E', pants='#3A3A40', skin='#8FA287', hat='hair', hatc='#2A2620', torn=True),
    dict(coat='#7A5A4A', coat2='#5A4034', pants='#2E2E36', skin='#9AAA8A', hat=None, hatc='#000', torn=True),
    dict(coat='#4A5A7A', coat2='#36425A', pants='#3A3A3A', skin='#86998A', hat='hair', hatc='#5A4A30', torn=True),
    dict(coat='#8A7A5A', coat2='#6A5A40', pants='#34343C', skin='#93A58E', hat=None, hatc='#000', torn=True),
]
OUTFITS = {'hero': HERO, 'lurdes': LURDES, 'teo': TEO, 'zombie': ZOMBIES[0]}

SKYA = {
    'day':   ('#8A9AA6', '#C9C2B0'),
    'dawn':  ('#3A3352', '#E89A6A'),
    'dusk':  ('#2A1A2A', '#D8703A'),
    'night': ('#06080F', '#1A1F30'),
    'storm': ('#14161C', '#3A3E46'),
    'rainy': ('#3E4650', '#7A828C'),
}
DK = {'day': 0.05, 'dawn': 0.2, 'dusk': 0.3, 'night': 0.6, 'storm': 0.5, 'rainy': 0.25}

def sky_apoc(c, tod, horizon, gt):
    a, b = SKYA.get(tod, SKYA['day'])
    vgrad(c, 0, 0, W, horizon, [(0, a), (1, b)])
    if tod == 'night':
        for x, y, br in STARS[:60]:
            circle(c, x * W, y * horizon * 0.7, 1 + br); col(c, '#FFFFFF', 0.25 * br); c.fill()
    if tod in ('dusk', 'dawn'):
        glow(c, 1400 if tod == 'dawn' else 500, horizon - 40, 420, '#FF9A50', 0.55)
    if tod in ('storm', 'rainy'):
        F.clouds(c, gt, '#22252C' if tod == 'storm' else '#5A626C', 0.7, heavy=True)

def smoke(c, x, base, gt, h=420, a=0.35):
    for k in range(9):
        p = ((gt * 0.06 + k / 9) % 1)
        y = base - p * h
        r = 30 + p * 110
        circle(c, x + math.sin(p * 5 + k) * 40 + p * 80, y, r); col(c, '#2A2626', a * (1 - p)); c.fill()

def skyline(c, tod, horizon, gt, seed=3):
    dk = DK[tod]
    r = np.random.default_rng(seed)
    x = -40
    while x < W + 40:
        w = r.integers(90, 200); h = r.integers(140, 380)
        tone = lerp_hex('#4A4650', '#0E0F16', dk)
        c.rectangle(x, horizon - h, w, h); c.set_source_rgba(*tone); c.fill()
        # broken top
        if r.random() < 0.4:
            poly(c, [(x + w * 0.5, horizon - h - 1), (x + w * 0.7, horizon - h + 40), (x + w, horizon - h + 10), (x + w, horizon - h - 1)], '#000000', 0)
            c.move_to(x + w * 0.5, horizon - h - 2); c.line_to(x + w * 0.75, horizon - h + 46); c.line_to(x + w + 1, horizon - h + 14); c.line_to(x + w + 1, horizon - h - 2); c.close_path()
            sa, sb = SKYA.get(tod, SKYA['day']); col(c, sb); c.fill()
        for wy in range(int(horizon - h + 30), int(horizon - 20), 42):
            for wx in range(int(x + 14), int(x + w - 20), 34):
                lit = r.random() < 0.04 and tod in ('night', 'dusk', 'storm')
                c.rectangle(wx, wy, 16, 22); col(c, '#E8B860' if lit else '#000000', 0.8 if lit else 0.25); c.fill()
        x += w + r.integers(4, 30)
    for sx in (300, 1250, 1700):
        smoke(c, sx, horizon - 200, gt + sx)

def zombie_crowd(c, n, gt, y0=860, x0=200, x1=1750, lure=None, lt=0, d=1, scale=1.0, facing=1, seed=5):
    r = np.random.default_rng(seed)
    pts = []
    for i in range(n):
        x = x0 + r.random() * (x1 - x0)
        y = y0 + r.random() * 90
        pts.append((y, x, i))
    pts.sort()
    for y, x, i in pts:
        xx = x + math.sin(gt * 0.6 + i) * 10
        if lure is not None:
            xx = lerp(x, lure + (x - (x0 + x1) / 2) * 0.25, ease(lt / d))
        f = facing if lure is None else (1 if lure > x else -1)
        person(c, xx, y, (0.55 + (y - y0) / 600) * scale, gt + i * 1.7, 'zombie', 'zombie', ZOMBIES[i % 4], facing=f)

def market_facade(c, tod, x0=360, base=820, w=1200, gate='closed', gt=0, lights=False):
    dk = DK[tod]
    wall = lerp_hex('#9A9488', '#24242C', dk)
    c.rectangle(x0, base - 420, w, 420); c.set_source_rgba(*wall); c.fill()
    c.rectangle(x0 - 20, base - 440, w + 40, 30); c.set_source_rgba(*lerp_hex('#7A746A', '#1A1A20', dk)); c.fill()
    # sign
    rrect(c, x0 + w / 2 - 330, base - 400, 660, 90, 10); c.set_source_rgba(*lerp_hex('#B8382E', '#3A1416', dk)); c.fill()
    text(c, "SUPERMERCADO ESTRELA", x0 + w / 2, base - 340, 46, '#F4EEDC', 'Inter Black', align='center', a=1 - dk * 0.5)
    # cracked sign piece
    poly(c, [(x0 + w / 2 + 250, base - 400), (x0 + w / 2 + 330, base - 400), (x0 + w / 2 + 330, base - 330)], '#000000', 0.35)
    # gate
    gx, gw = x0 + 160, w - 320
    c.rectangle(gx, base - 290, gw, 290); c.set_source_rgba(*lerp_hex('#6A6E74', '#1C1E22', dk)); c.fill()
    for yy in range(int(base - 290), base, 14):
        c.rectangle(gx, yy, gw, 3); col(c, '#000000', 0.25); c.fill()
    if lights:
        for k in range(24):
            on = (int(gt * 3) + k) % 3 == 0
            circle(c, x0 + 20 + k * (w - 40) / 23, base - 412 + (k % 2) * 6, 8); col(c, ['#FF5A5A', '#5AFF8A', '#FFD25A'][k % 3], 0.95 if on else 0.4); c.fill()
    # graffiti
    text(c, "NÃO ENTRE", gx + 40, base - 140, 54, '#C8382E', 'Inter Black', a=0.75)

def car(c, x, y, s, tod, gt, alarm=False, hue='#5A6A8A'):
    dk = DK[tod]
    c.save(); c.translate(x, y); c.scale(s, s)
    body = lerp_hex(hue, '#14161C', dk)
    rrect(c, -150, -70, 300, 60, 18); c.set_source_rgba(*body); c.fill()
    rrect(c, -90, -120, 170, 60, 20); c.set_source_rgba(*body); c.fill()
    rrect(c, -78, -110, 70, 42, 8); col(c, '#2A3440'); c.fill(); rrect(c, 2, -110, 66, 42, 8); col(c, '#2A3440'); c.fill()
    for wx in (-90, 90):
        circle(c, wx, -10, 30); col(c, '#141414'); c.fill(); circle(c, wx, -10, 12); col(c, '#6A6A6A'); c.fill()
    if alarm and (gt % 0.6) < 0.3:
        glow(c, 150, -45, 120, '#FFB040', 0.9); glow(c, -150, -45, 120, '#FF4040', 0.8)
    c.restore()

def street_bg(c, tod, gt, horizon=600):
    sky_apoc(c, tod, horizon, gt)
    skyline(c, tod, horizon, gt)
    dk = DK[tod]
    vgrad(c, 0, horizon, W, H - horizon, [(0, lerp_hex('#4A4A50', '#121218', dk)), (1, lerp_hex('#2E2E34', '#08080C', dk))])
    for k in range(0, W, 220):
        c.rectangle(k, 905, 110, 10); col(c, '#D8C060', 0.35 * (1 - dk)); c.fill()

def shot_street(c, sh, lt, d, gt):
    tod = sh.get('tod', 'dusk')
    camk = sh.get('cam', 'wide')
    c.save(); F.cam_push(c, lt, d, 0.045)
    street_bg(c, tod, gt)
    if camk in ('wide', 'gate'):
        market_facade(c, tod, gt=gt, lights=sh.get('lights', False))
        if sh.get('heli'):
            heli(c, lerp(2100, 1200, ease(lt / d)), 220, 0.9, gt, tod)
    else:  # 'cross': building across the street with kid at the window
        dk = DK[tod]
        c.rectangle(300, 120, 900, 500); c.set_source_rgba(*lerp_hex('#7A6A5A', '#1E1A1A', dk)); c.fill()
        for wy in (180, 330, 480):
            for wx in (360, 560, 760, 960):
                c.rectangle(wx, wy, 120, 100); col(c, '#101018'); c.fill()
        if sh.get('kid'):
            glow(c, 820, 380, 160, '#FFC060', 0.6)
            c.rectangle(760, 330, 120, 100); col(c, '#E8A850', 0.5); c.fill()
            person(c, 820, 430, 0.42, gt, 'stand', 'cry', TEO)
        c.rectangle(300, 520, 140, 100); col(c, '#2A2020'); c.fill()
    lure = sh.get('lure')
    lx = {'left': -200, 'right': 2100}.get(lure) if lure else None
    if sh.get('alarm'):
        car(c, 1700 if lure == 'right' else 200, 900, 0.9, tod, gt, alarm=True, hue='#8A3A3A')
    car(c, 260 if lure == 'right' else 1650, 920, 0.95, tod, gt, hue='#4A6A5A')
    nz = sh.get('zombies', 6)
    zombie_crowd(c, nz, gt, lure=lx, lt=lt, d=d)
    ch = sh.get('char')
    if ch:
        pose = {'run_cart': 'push', 'run': 'run'}.get(ch, ch)
        px = lerp(300, 1500, ease(lt / d)) if ch in ('run_cart', 'run') else 960
        person(c, px, 960, 0.9, gt, pose, sh.get('expr', 'scared'), HERO)
        if ch == 'run_cart':
            cart(c, px + 110, 960, 0.9, kid=sh.get('kid_in_cart', False), gt=gt)
    F.rain(c, gt, sh.get('rain', 0.9 if tod == 'storm' else 0))
    c.restore()
    if tod in ('night', 'storm'):
        c.rectangle(0, 0, W, H); col(c, '#05081A', 0.25); c.fill()

def cart(c, x, y, s, kid=False, gt=0):
    c.save(); c.translate(x, y); c.scale(s, s)
    if kid:
        person(c, 40, -70, 0.55, gt, 'stand', 'scared', TEO)
    c.set_line_width(5); col(c, '#B8BCC4')
    c.move_to(-10, -120); c.line_to(130, -120); c.line_to(110, -40); c.line_to(0, -40); c.close_path(); c.stroke()
    for k in range(1, 6):
        c.move_to(-10 + k * 23, -120); c.line_to(k * 20, -40)
    c.stroke()
    line(c, [(-10, -120), (-40, -150)], 6, '#B8BCC4')
    for wx in (10, 100):
        circle(c, wx, -8, 10); col(c, '#222222'); c.fill()
    c.restore()

def heli(c, x, y, s, gt, tod):
    c.save(); c.translate(x, y + math.sin(gt * 2) * 6); c.scale(s, s)
    body = lerp_hex('#4A5A4A', '#1A201A', DK.get(tod, 0))
    ellipse(c, 0, 0, 120, 50); c.set_source_rgba(*body); c.fill()
    c.rectangle(100, -14, 200, 22); c.set_source_rgba(*body); c.fill()
    ellipse(c, -50, -8, 50, 30); col(c, '#9ABCD0', 0.8); c.fill()
    w = 260 * abs(math.sin(gt * 30))
    c.rectangle(-w, -70, 2 * w, 8); col(c, '#222222', 0.8); c.fill()
    c.rectangle(-4, -66, 8, 20); col(c, '#222222'); c.fill()
    line(c, [(-60, 50), (60, 50)], 6, '#222222'); line(c, [(-40, 40), (-40, 50)], 5, '#222222'); line(c, [(40, 40), (40, 50)], 5, '#222222')
    glow(c, 0, 50, 90, '#FFF0C0', 0.5 if tod in ('night', 'dawn', 'storm') else 0.0)
    c.restore()

# ------------------------------------------------------------------ interior
PRODUCT_COLS = ['#D84A3A', '#3A7AC8', '#E8C040', '#4AA85A', '#E88A3A', '#8A5AC8', '#F2F0E8']

def shelves(c, dk, empty=0.0, seed=2):
    r = np.random.default_rng(seed)
    for sx in (60, 1360):
        c.rectangle(sx, 240, 500, 620); c.set_source_rgba(*lerp_hex('#C8C4BA', '#2A2A30', dk)); c.fill()
        for k in range(5):
            y = 300 + k * 120
            c.rectangle(sx, y + 60, 500, 12); c.set_source_rgba(*lerp_hex('#8A867C', '#1A1A20', dk)); c.fill()
            px = sx + 14
            while px < sx + 480:
                w = r.integers(30, 60); h = r.integers(40, 62)
                if r.random() > empty:
                    rrect(c, px, y + 60 - h, w - 6, h, 4); c.set_source_rgba(*lerp_hex(PRODUCT_COLS[r.integers(0, 7)], '#15151A', dk)); c.fill()
                px += w

def companions(c, who, gt, dk, base=900):
    xs = {'lurdes': 1240, 'teo': 640}
    for wname in who or []:
        o = OUTFITS.get(wname, LURDES)
        s = 1.25 if wname == 'teo' else 1.75
        person(c, xs.get(wname, 1240), base, s, gt + 2.3, 'stand', 'neutral' if wname != 'teo' else 'happy', o, facing=-1 if wname == 'lurdes' else 1)

def shot_aisle(c, sh, lt, d, gt):
    power = sh.get('power', 'off')
    dk = 0.15 if power == 'on' else 0.55
    c.save(); F.cam_push(c, lt, d, 0.04)
    vgrad(c, 0, 0, W, 880, [(0, lerp_hex('#D8D4CA', '#1E1E26', dk)), (1, lerp_hex('#B8B4AA', '#16161C', dk))])
    if power == 'on':
        for lx in (400, 960, 1520):
            c.rectangle(lx - 120, 60, 240, 16); col(c, '#FFFFFF'); c.fill(); glow(c, lx, 80, 300, '#FFFFF0', 0.25)
    # aisle perspective floor
    vgrad(c, 0, 860, W, 220, [(0, lerp_hex('#A8A49A', '#18181E', dk)), (1, lerp_hex('#8A867C', '#101014', dk))])
    for k in range(0, W, 120):
        c.move_to(960, 860); c.line_to(k * 3 - 1920, H); c.set_line_width(2); col(c, '#000000', 0.1); c.stroke()
    shelves(c, dk, sh.get('empty', 0.0))
    # center back: sign
    rrect(c, 760, 140, 400, 70, 8); c.set_source_rgba(*lerp_hex('#2F8A5A', '#123020', dk)); c.fill()
    lab = {'radio': 'ELETRÔNICOS', 'freezer': 'AÇOUGUE', 'seeds': 'JARDIM', 'pharmacy': 'FARMÁCIA', 'paint': 'CASA', 'lights': 'NATAL', 'alarm_clock': 'ELETRÔNICOS'}.get(sh.get('prop'), 'CORREDOR 4')
    text(c, lab, 960, 190, 38, '#F4EEDC', 'Inter Black', align='center', a=1 - dk * 0.4)
    prop = sh.get('prop')
    if prop == 'freezer':
        rrect(c, 640, 600, 640, 260, 14); col(c, '#E8ECEE' if power == 'on' else '#5A6066'); c.fill()
        rrect(c, 660, 620, 600, 90, 8); col(c, '#9AC0D8', 0.6); c.fill()
        for i in range(6):
            k = (lt * 0.5 + i / 6) % 1
            line(c, [(700 + i * 100, 600 - k * 120), (710 + i * 100 + math.sin(k * 8) * 12, 560 - k * 160)], 5, '#8AA060', 0.6 * (1 - k))
    companions(c, sh.get('who'), gt, dk)
    pose = sh.get('pose', 'stand'); expr = sh.get('expr', 'neutral')
    hold = 'lamp' if sh.get('flashlight') else None
    person(c, 960, 900, 1.8, gt, pose if pose != 'hold' else 'hold_lamp', expr, HERO, hold=hold)
    if prop == 'radio':
        rrect(c, 1010, 720, 130, 70, 8); col(c, '#3A3E44'); c.fill(); circle(c, 1045, 755, 20); col(c, '#22262A'); c.fill()
        rrect(c, 1075, 735, 50, 24, 4); col(c, '#7FD38A' if (lt % 1) < 0.7 else '#3A5A3A'); c.fill()
        for k in range(3):
            c.arc(1140, 720, 30 + k * 22 + (lt * 30 % 22), -0.8, 0.2); c.set_line_width(3); col(c, '#FFFFFF', 0.5 - k * 0.15); c.stroke()
    if prop == 'alarm_clock':
        circle(c, 1080, 740, 36); col(c, '#D84A3A'); c.fill(); circle(c, 1080, 740, 26); col(c, '#F4F0E4'); c.fill()
        line(c, [(1080, 740), (1080, 722)], 3, '#222'); line(c, [(1080, 740), (1094, 746)], 3, '#222')
    if prop == 'seeds':
        for i in range(4):
            rrect(c, 1000 + i * 40, 700 + (i % 2) * 10, 34, 50, 4); col(c, ['#5AA85A', '#E8C040', '#D84A3A', '#8A5AC8'][i]); c.fill()
    if prop == 'pharmacy':
        rrect(c, 1010, 710, 90, 60, 6); col(c, '#F4F4F4'); c.fill(); c.rectangle(1048, 718, 14, 44); col(c, '#D84A3A'); c.fill(); c.rectangle(1033, 733, 44, 14); col(c, '#D84A3A'); c.fill()
    if prop == 'paint':
        rrect(c, 1000, 690, 90, 100, 8); col(c, '#E8E4DA'); c.fill(); c.rectangle(1000, 690, 90, 30); col(c, '#D84A3A'); c.fill()
    if prop == 'lights':
        for k in range(14):
            circle(c, 1000 + k * 22, 720 + math.sin(k) * 20, 7); col(c, ['#FF5A5A', '#5AFF8A', '#FFD25A'][k % 3], 0.9); c.fill()
    if power == 'off':
        c.rectangle(0, 0, W, H); col(c, '#05081A', 0.35); c.fill()
        if hold:
            glow(c, 1070, 690, 460, '#FFD890', 0.35)
    c.restore()

def shot_backdoor(c, sh, lt, d, gt):
    tod = sh.get('tod', 'night')
    dk = 0.55
    shake = sh.get('shake', 0.5)
    c.save(); F.cam_push(c, lt, d, 0.05)
    vgrad(c, 0, 0, W, 880, [(0, '#2A2A30'), (1, '#1C1C22')])
    vgrad(c, 0, 860, W, 220, [(0, '#2A2826'), (1, '#121210')])
    jx = math.sin(gt * 37) * 8 * shake * (1 if (gt % 1.3) < 0.5 else 0.2)
    c.save(); c.translate(jx, 0)
    c.rectangle(640, 220, 640, 660); col(c, '#4A4E56'); c.fill()
    c.rectangle(640, 220, 640, 660); c.set_line_width(14); col(c, '#2A2C32'); c.stroke()
    text(c, "SAÍDA DE EMERGÊNCIA", 960, 280, 34, '#D8C060', 'Inter Black', align='center', a=0.8)
    if sh.get('hands', True):
        for k in range(4):
            hy = 500 + k * 70
            ext = 20 + 30 * abs(math.sin(gt * 3 + k))
            line(c, [(640, hy), (640 - ext, hy - 6)], 16, '#8FA287'); circle(c, 640 - ext, hy - 6, 10); col(c, '#8FA287'); c.fill()
    c.restore()
    # barricade
    for i, (bx, by, bw, bh, rot) in enumerate(((600, 760, 720, 40, -0.06), (620, 640, 680, 36, 0.08), (580, 520, 760, 36, -0.03))):
        c.save(); c.translate(bx + bw / 2, by); c.rotate(rot); rrect(c, -bw / 2, -bh / 2, bw, bh, 6); col(c, '#8A6A44'); c.fill(); c.restore()
    cart(c, 1300, 880, 1.4); cart(c, 1420, 880, 1.3)
    companions(c, sh.get('who'), gt, dk, base=930)
    person(c, 400, 930, 1.8, gt, sh.get('pose', 'push'), sh.get('expr', 'scared'), HERO)
    glow(c, 960, 500, 600, '#FF6A3A', 0.12 + 0.08 * math.sin(gt * 4))
    c.rectangle(0, 0, W, H); col(c, '#05081A', 0.3); c.fill()
    c.restore()

def shot_roof(c, sh, lt, d, gt):
    tod = sh.get('tod', 'day')
    dk = DK[tod]
    c.save(); F.cam_push(c, lt, d, 0.045)
    horizon = 640
    sky_apoc(c, tod, horizon, gt)
    skyline(c, tod, horizon + 40, gt, seed=11)
    vgrad(c, 0, horizon, W, H - horizon, [(0, lerp_hex('#8A847A', '#1E1E24', dk)), (1, lerp_hex('#6A665E', '#121216', dk))])
    c.rectangle(0, horizon, W, 18); c.set_source_rgba(*lerp_hex('#5A564E', '#0E0E12', dk)); c.fill()
    if sh.get('sos'):
        k = clamp(sh.get('sos_paint', 1.0) if isinstance(sh.get('sos'), bool) else 1.0)
        c.save(); c.translate(1180, 860); c.scale(1, 0.55)
        text(c, "SOS", 0, 0, 230, '#F4F0E4', 'Inter Black', align='center', a=0.85 * (1 - dk * 0.4))
        c.restore()
    if sh.get('tank', True):
        c.rectangle(1450, 300, 260, 340); c.set_source_rgba(*lerp_hex('#3A6A9A', '#101A28', dk)); c.fill()
        ellipse(c, 1580, 300, 130, 24); c.set_source_rgba(*lerp_hex('#4A7AAA', '#14202E', dk)); c.fill()
        for k in (1470, 1690):
            c.rectangle(k, 640, 16, 60); col(c, '#2A2A30'); c.fill()
        text(c, "1000 L", 1580, 480, 40, '#F4F0E4', 'Inter Black', align='center', a=0.7 * (1 - dk * 0.5))
    g = sh.get('garden', 0)
    if g:
        for i in range(8):
            px = 220 + i * 110
            rrect(c, px - 34, 760, 68, 60, 8); col(c, '#9A5A3A'); c.fill()
            hgt = 30 + 90 * g * (0.7 + 0.3 * math.sin(i * 2.3))
            for leaf in range(3):
                ellipse(c, px + (leaf - 1) * 16, 760 - hgt * (0.4 + leaf * 0.25), 16, 9); col(c, '#4AA85A'); c.fill()
            line(c, [(px, 760), (px, 760 - hgt)], 4, '#3A8A4A')
    if sh.get('lights'):
        for k in range(30):
            on = (int(gt * 3) + k) % 3 == 0
            x = 80 + k * 60; y = 660 + math.sin(k * 0.8) * 10
            glow(c, x, y, 40, ['#FF5A5A', '#5AFF8A', '#FFD25A'][k % 3], 0.9 if on else 0.35)
    hl = sh.get('heli')
    if hl == 'far':
        heli(c, lerp(1700, 1300, lt / d), 200, 0.35, gt, tod)
    elif hl == 'pass':
        heli(c, lerp(-300, 2300, ease(lt / d)), 180, 0.6, gt, tod)
    elif hl == 'arrive':
        heli(c, lerp(1700, 1100, ease_out(lt / d)), lerp(160, 360, ease_out(lt / d)), lerp(0.5, 1.3, ease_out(lt / d)), gt, tod)
    companions(c, sh.get('who'), gt, dk, base=960)
    pose = sh.get('pose', 'stand')
    person(c, 760, 960, 1.7, gt, pose, sh.get('expr', 'neutral'), HERO)
    F.rain(c, gt, sh.get('rain', 0.9 if tod == 'storm' else 0))
    c.restore()
    if tod in ('night', 'storm'):
        c.rectangle(0, 0, W, H); col(c, '#05081A', 0.25); c.fill()

# ------------------------------------------------------------------ shared types
def shot_face(c, sh, lt, d, gt):
    sh = dict(sh)
    who = sh.get('who', 'hero')
    if who == 'zombie':
        sh['expr'] = 'zombie'
    sh['_outfits'] = {'hero': HERO, None: HERO, 'lurdes': LURDES, 'teo': TEO, 'zombie': ZOMBIES[0]}
    if who is None:
        sh['who'] = 'hero'
    F.shot_face(c, sh, lt, d, gt)

def shot_title(c, sh, lt, d, gt):
    shot_street(c, {'tod': 'dusk', 'zombies': 8, 'cam': 'wide'}, lt, d, gt)
    F.title_overlay(c, sh, lt)

def shot_end_card(c, sh, lt, d, gt):
    shot_street(c, {'tod': 'night', 'zombies': 6, 'cam': 'cross', 'kid': True}, lt, d, gt)
    F.end_overlay(c, sh, lt)

def shot_horda(c, sh, lt, d, gt):
    """multidão de silhuetas com olhos brilhando, vindo na direção da câmera"""
    tod = sh.get('tod', 'dusk')
    c.save(); F.cam_push(c, lt, d, 0.06)
    street_bg(c, tod, gt)
    rng = np.random.default_rng(4)
    n = int(sh.get('n', 90))
    figs = sorted([(rng.random(), rng.random(), rng.random()) for _ in range(n)], key=lambda f: f[1])
    for fx_, depth, ph in figs:
        s_ = 0.55 + depth * 0.75
        x = ((fx_ * (W + 300) + gt * (14 + 24 * depth)) % (W + 300)) - 150
        y = 650 + depth * 330
        bob = math.sin(gt * 3.2 + ph * 6) * 5 * s_
        c.save(); c.translate(x, y + bob); c.scale(s_, s_)
        col(c, '#08080C'); 
        rrect(c, -24, -110, 48, 100, 18); c.fill()
        circle(c, 0, -128, 24); c.fill()
        for sg in (-1, 1):
            c.save(); c.translate(sg * 22, -96); c.rotate(sg * 0.1 + math.sin(gt * 3 + ph * 5) * 0.12)
            rrect(c, -7, 0, 14, 74, 6); c.fill(); c.restore()
            rrect(c, sg * 10 - 8, -14, 16, 50 + math.sin(gt * 3.2 + ph * 6 + sg) * 8, 7); c.fill()
        a = 0.75 + 0.25 * math.sin(gt * 4 + ph * 9)
        for sg in (-1, 1):
            circle(c, sg * 9, -132, 4.2); col(c, '#F4F8FF', a); c.fill()
        c.restore()
    c.restore()

SHOTS = {
    'horda': shot_horda, 'itens': FX.shot_itens, 'tv': FX.shot_tv,
    'street': shot_street, 'aisle': shot_aisle, 'backdoor': shot_backdoor, 'roof': shot_roof,
    'face': shot_face, 'card_math': F.shot_card_math, 'card_list': F.shot_card_list, 'diary': F.shot_diary,
    'title': shot_title, 'end_card': shot_end_card,
}
NO_HUD = {'title', 'end_card', 'itens', 'tv'}

GUIDE = """Mundo 'apocalipse' (apocalipse zumbi numa cidade; herói = repositor de supermercado).
Planos (k) e parâmetros:
- street: tod (day|dawn|dusk|night|storm|rainy), cam (wide=fachada do supermercado | cross=prédio do outro lado), zombies (0-30), lure (left|right: horda atraída pra um lado), alarm (bool, carro com alarme piscando), kid (bool, criança na janela em cam=cross), char (run|run_cart|stand), kid_in_cart (bool), lights (bool, pisca-pisca na fachada), heli (bool), rain (0-1)
- aisle: corredor do supermercado. power (on|off), pose, expr, who (lista: lurdes, teo), prop (radio|freezer|seeds|pharmacy|paint|lights|alarm_clock), flashlight (bool), empty (0-1 prateleiras vazias)
- backdoor: porta dos fundos barricada com zumbis empurrando. shake (0-1), hands (bool), pose, expr, who
- roof: telhado. tod, pose, expr, who, garden (0-1 horta), sos (bool), lights (bool), heli (far|pass|arrive), tank (bool, caixa d'água), rain
- face: close no rosto. who (hero|lurdes|teo|zombie), expr, mood (day|dusk|night|storm|dawn|rainy)
- card_math: lines = [[texto, blue|orange|cream], ...] (3 linhas: valor, operação, resultado)
- card_list: items = [[water|food|battery|can|heart, RÓTULO, VALOR], ...] (cresce um item por fala)
- diary: title, lines (texto manuscrito), keep (quantas linhas já aparecem prontas), highlight (índice destacado)
- horda: multidão de silhuetas pretas com olhos brilhando se aproximando (tod, n = quantidade 40-150)\n- title: cartão de título. end_card: pergunta final.
Poses: stand, walk, run, push, wave, sit, lie, hold, point, build, clean, hug, cry
Expressões: neutral, happy, worried, scared, sad, determined, surprised, sick, cry, angry
"""
GUIDE = GUIDE + '\n' + FX.GUIDE_FX
