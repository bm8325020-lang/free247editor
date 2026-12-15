"""Motor de desenho (cairo) do vídeo 'Preso num Farol'. Tudo vetorial, sem assets externos."""
import math, random
import cairo
import numpy as np

W, H = 1920, 1080
PI = math.pi

def hx(h, a=1.0):
    h = h.lstrip('#')
    if len(h) == 3:
        h = ''.join(ch * 2 for ch in h)
    return (int(h[0:2], 16) / 255, int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, a)

def col(c, h, a=1.0):
    c.set_source_rgba(*hx(h, a))

def clamp(v, a=0.0, b=1.0):
    return max(a, min(b, v))

def ease(v):
    v = clamp(v)
    return v * v * (3 - 2 * v)

def ease_out(v):
    v = clamp(v)
    return 1 - (1 - v) ** 3

def back_out(v):
    v = clamp(v); s = 1.70158
    return 1 + (s + 1) * (v - 1) ** 3 + s * (v - 1) ** 2

def lerp(a, b, t):
    return a + (b - a) * t

def lerp_hex(a, b, t):
    A, B = hx(a), hx(b)
    return tuple(lerp(A[i], B[i], t) for i in range(4))

def rrect(c, x, y, w, h, r):
    r = min(r, w / 2, h / 2)
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -PI / 2, 0)
    c.arc(x + w - r, y + h - r, r, 0, PI / 2)
    c.arc(x + r, y + h - r, r, PI / 2, PI)
    c.arc(x + r, y + r, r, PI, 3 * PI / 2)
    c.close_path()

def circle(c, x, y, r):
    c.new_sub_path(); c.arc(x, y, r, 0, 2 * PI)

def ellipse(c, x, y, rx, ry):
    c.save(); c.translate(x, y); c.scale(rx, ry); c.new_sub_path(); c.arc(0, 0, 1, 0, 2 * PI); c.restore()

def line(c, pts, w, h, a=1.0, cap=cairo.LINE_CAP_ROUND):
    c.set_line_width(w); c.set_line_cap(cap); c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    col(c, h, a); c.stroke()

def poly(c, pts, h, a=1.0):
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.close_path(); col(c, h, a); c.fill()

def vgrad(c, x, y, w, h, stops):
    g = cairo.LinearGradient(0, y, 0, y + h)
    for o, hc in stops:
        g.add_color_stop_rgba(o, *(hx(hc) if isinstance(hc, str) else hc))
    c.rectangle(x, y, w, h); c.set_source(g); c.fill()

def glow(c, x, y, r, h, a=1.0):
    g = cairo.RadialGradient(x, y, 0, x, y, r)
    rr, gg, bb, _ = hx(h)
    g.add_color_stop_rgba(0, rr, gg, bb, a)
    g.add_color_stop_rgba(0.35, rr, gg, bb, a * 0.35)
    g.add_color_stop_rgba(1, rr, gg, bb, 0)
    c.set_source(g); c.arc(x, y, r, 0, 2 * PI); c.fill()

def text(c, s, x, y, size, h='#FFFFFF', font='Inter Black', align='left', a=1.0, stroke=0, stroke_h='#000000', weight=0):
    c.select_font_face(font, cairo.FONT_SLANT_NORMAL, weight)
    c.set_font_size(size)
    ext = c.text_extents(s)
    if align == 'center':
        x = x - ext.x_advance / 2
    elif align == 'right':
        x = x - ext.x_advance
    c.move_to(x, y)
    if stroke:
        c.text_path(s); c.set_line_width(stroke); c.set_line_join(cairo.LINE_JOIN_ROUND)
        col(c, stroke_h, a); c.stroke_preserve(); col(c, h, a); c.fill()
    else:
        col(c, h, a); c.show_text(s)
    return ext.x_advance

def text_w(c, s, size, font='Inter Black', weight=0):
    c.select_font_face(font, cairo.FONT_SLANT_NORMAL, weight); c.set_font_size(size)
    return c.text_extents(s).x_advance

# ------------------------------------------------------------------ palettes
SKY = {
    'day':   ('#5E9ED6', '#BFE0F0', '#2D6E93', '#3E86AD'),
    'dawn':  ('#38345F', '#F4A766', '#3A4C70', '#566A8C'),
    'dusk':  ('#2A1E40', '#EE8748', '#383252', '#4D4466'),
    'night': ('#070C20', '#1E2A4C', '#0C172C', '#14223C'),
    'storm': ('#11151E', '#323A48', '#16202A', '#1F2C36'),
    'green': ('#28331F', '#8C9F66', '#26342E', '#34463C'),
    'rainy': ('#465161', '#8A94A1', '#30475A', '#3C5568'),
}
DARK = {'day': 0.0, 'dawn': 0.15, 'dusk': 0.25, 'night': 0.55, 'storm': 0.5, 'green': 0.3, 'rainy': 0.2}

RNG = np.random.default_rng(7)
RAIN = RNG.random((420, 3))
STARS = RNG.random((140, 3))
DUST = RNG.random((60, 4))

def sky(c, tod, horizon=560, t=0):
    top, bot, _, _ = SKY[tod]
    vgrad(c, 0, 0, W, horizon + 4, [(0, top), (1, bot)])
    if tod == 'night':
        for x, y, b in STARS:
            a = 0.3 + 0.5 * b * (0.6 + 0.4 * math.sin(t * 2 + b * 30))
            circle(c, x * W, y * horizon * 0.8, 1.2 + b * 1.4); col(c, '#FFFFFF', a); c.fill()
        glow(c, 1500, 160, 90, '#DDE6FF', 0.25); circle(c, 1500, 160, 34); col(c, '#E9EEFF'); c.fill()
    elif tod == 'day':
        glow(c, 1560, 140, 220, '#FFF6D8', 0.55); circle(c, 1560, 140, 46); col(c, '#FFF3C8'); c.fill()
        clouds(c, t, '#FFFFFF', 0.75)
    elif tod in ('dawn', 'dusk'):
        sx = 1350 if tod == 'dawn' else 560
        glow(c, sx, horizon, 380, '#FFC27A', 0.7); circle(c, sx, horizon - 10, 60); col(c, '#FFD9A0', 0.95); c.fill()
        clouds(c, t, '#F5B38A' if tod == 'dawn' else '#B0628A', 0.45)
    elif tod in ('storm', 'rainy', 'green'):
        clouds(c, t, '#0D1118' if tod == 'storm' else ('#5E6874' if tod == 'rainy' else '#3B4A2E'), 0.7, heavy=True)

def clouds(c, t, h, a, heavy=False):
    n = 9 if heavy else 5
    for i in range(n):
        x = ((i * 397 + t * (14 + i * 3)) % (W + 600)) - 300
        y = 80 + (i * 73) % (260 if heavy else 200)
        s = 1.4 if heavy else 0.9
        for dx, dy, r in ((0, 0, 60), (60, -20, 70), (130, 0, 55), (60, 20, 60), (-50, 10, 45)):
            ellipse(c, x + dx * s, y + dy * s, r * s * 1.3, r * s * 0.7)
        col(c, h, a); c.fill()

def sea(c, tod, t, horizon=560, amp=1.0):
    _, _, s1, s2 = SKY[tod]
    vgrad(c, 0, horizon, W, H - horizon, [(0, s2), (1, s1)])
    # wave lines
    for k in range(9):
        y0 = horizon + 18 + k * k * 7.5
        a = 4 + k * 2.2 * amp
        c.move_to(0, y0)
        for x in range(0, W + 41, 40):
            c.line_to(x, y0 + math.sin(x * 0.012 + t * (1.2 + k * 0.15) + k) * a)
        c.set_line_width(1.5 + k * 0.5)
        col(c, '#FFFFFF', 0.07 + 0.012 * k); c.stroke()

def rain(c, t, level, wind=0.35):
    if level <= 0:
        return
    n = int(len(RAIN) * level)
    c.set_line_width(2); c.set_line_cap(cairo.LINE_CAP_ROUND)
    col(c, '#C8D6E8', 0.35)
    for x, y, sp in RAIN[:n]:
        v = 1400 + sp * 700
        yy = (y * (H + 200) + t * v) % (H + 200) - 100
        xx = (x * (W + 400) + t * v * wind) % (W + 400) - 200
        c.move_to(xx, yy); c.line_to(xx - 18 * wind * 2, yy - 36)
    c.stroke()

def lightning(c, t, tt, seed=3):
    """flash at local time t; returns overlay alpha"""
    a = 0
    for f in (0.0, 0.12, 0.28):
        d = t - (tt + f)
        if 0 <= d < 0.09:
            a = max(a, 0.75 - d * 6)
    if a > 0:
        r = random.Random(seed)
        x, y = 1180 + r.random() * 200, 0
        pts = [(x, y)]
        while y < 430:
            y += 40 + r.random() * 40; x += (r.random() - 0.5) * 90; pts.append((x, y))
        line(c, pts, 7, '#FFFFFF', a)
        line(c, pts, 18, '#BFD4FF', a * 0.3)
        c.rectangle(0, 0, W, H); col(c, '#E8F0FF', a * 0.45); c.fill()

# ------------------------------------------------------------------ island
def island(c, tod, t, x0=960, base=700, s=1.0, house=True, dock=True, bigwaves=False):
    dk = DARK[tod]
    rock = lerp_hex('#6B5A4E', '#1A1A22', dk)
    rock2 = lerp_hex('#857062', '#24242E', dk)
    c.save(); c.translate(x0, base); c.scale(s, s)
    # rocks
    pts = [(-480, 40), (-430, -10), (-340, -40), (-200, -55), (-40, -60), (120, -52), (260, -40), (380, -12), (460, 40)]
    c.move_to(*pts[0])
    for p in pts[1:]:
        c.line_to(*p)
    c.line_to(460, 90); c.line_to(-480, 90); c.close_path(); c.set_source_rgba(*rock); c.fill()
    for bx, by, br in ((-300, -10, 60), (-120, -30, 45), (200, -20, 55), (330, 5, 40)):
        ellipse(c, bx, by, br, br * 0.45); c.set_source_rgba(*rock2); c.fill()
    if dock:
        wood = lerp_hex('#7A5638', '#2A2220', dk)
        c.rectangle(300, -22, 330, 14); c.set_source_rgba(*wood); c.fill()
        for px in range(320, 640, 60):
            c.rectangle(px, -10, 10, 60); c.set_source_rgba(*wood); c.fill()
    if house:
        wall = lerp_hex('#E9E1D2', '#3A3846', dk)
        roof = lerp_hex('#B4453A', '#3A1E24', dk)
        c.rectangle(110, -150, 170, 100); c.set_source_rgba(*wall); c.fill()
        poly(c, [(95, -148), (195, -210), (295, -148)], '#000000', 0)
        c.move_to(95, -148); c.line_to(195, -210); c.line_to(295, -148); c.close_path(); c.set_source_rgba(*roof); c.fill()
        lit = tod in ('night', 'storm', 'dusk')
        c.rectangle(140, -125, 40, 34); col(c, '#FFD27A' if lit else '#5D7A96', 0.95 if lit else 1); c.fill()
        if lit:
            glow(c, 160, -108, 70, '#FFC060', 0.35)
        c.rectangle(215, -120, 36, 70); c.set_source_rgba(*lerp_hex('#6B4A33', '#2A2020', dk)); c.fill()
    # foam
    for i in range(8):
        fx = -470 + i * 125
        a = 0.35 + 0.25 * math.sin(t * 2 + i)
        ellipse(c, fx, 55 + math.sin(t * 1.5 + i) * 4, 70, 10 + (8 if bigwaves else 0)); col(c, '#FFFFFF', a * (1.4 if bigwaves else 1) * (1 - dk * 0.5)); c.fill()
    c.restore()

def lighthouse(c, tod, x, base, s=1.0, light=None, t=0):
    """light: None/'off', 'diesel', 'lamp', 'sos', returns lantern pos"""
    dk = DARK[tod]
    white = lerp_hex('#F2EEE6', '#4A4A58', dk)
    red = lerp_hex('#C8453A', '#4A2028', dk)
    dark = lerp_hex('#2B2B35', '#0E0E14', dk)
    c.save(); c.translate(x, base); c.scale(s, s)
    hgt = 470
    # tower tapered
    c.move_to(-62, 0); c.line_to(-40, -hgt); c.line_to(40, -hgt); c.line_to(62, 0); c.close_path(); c.set_source_rgba(*white); c.fill()
    # stripes
    for k in (0, 2):
        y1, y2 = -hgt * (k + 1) / 5 - 10, -hgt * (k + 2) / 5 - 10
        w1 = 62 - 22 * (-y1 / hgt); w2 = 62 - 22 * (-y2 / hgt)
        c.move_to(-w1, y1); c.line_to(-w2, y2); c.line_to(w2, y2); c.line_to(w1, y1); c.close_path(); c.set_source_rgba(*red); c.fill()
    # shading
    c.move_to(10, 0); c.line_to(8, -hgt); c.line_to(40, -hgt); c.line_to(62, 0); c.close_path(); col(c, '#000000', 0.12); c.fill()
    # gallery
    c.rectangle(-60, -hgt - 12, 120, 14); c.set_source_rgba(*dark); c.fill()
    for px in range(-56, 60, 14):
        c.rectangle(px, -hgt - 36, 3, 24); c.set_source_rgba(*dark); c.fill()
    c.rectangle(-60, -hgt - 38, 120, 4); c.set_source_rgba(*dark); c.fill()
    # lantern room
    on = light in ('diesel', 'lamp', 'sos_on')
    glass = '#FFF4C8' if on else lerp_hex('#9DB8C8', '#1E2A3A', dk)
    c.rectangle(-32, -hgt - 82, 64, 70)
    if isinstance(glass, str): col(c, glass)
    else: c.set_source_rgba(*glass)
    c.fill()
    for px in (-32, -11, 10, 30):
        c.rectangle(px, -hgt - 82, 3, 70); c.set_source_rgba(*dark); c.fill()
    # roof
    c.move_to(-42, -hgt - 82); c.line_to(0, -hgt - 125); c.line_to(42, -hgt - 82); c.close_path(); c.set_source_rgba(*red); c.fill()
    circle(c, 0, -hgt - 130, 7); c.set_source_rgba(*dark); c.fill()
    c.restore()
    return (x, base + s * (-hgt - 47))

def beam(c, lx, ly, t, mode='diesel', s=1.0, period=6.0, alpha=1.0, toward_cam_boost=True):
    if mode in (None, 'off') or alpha <= 0:
        return
    strength = {'diesel': 1.0, 'lamp': 0.55, 'sos_on': 1.0}.get(mode, 1.0) * alpha
    hue = '#FFF3C4' if mode != 'lamp' else '#FFD27A'
    th = 2 * PI * t / period
    dx = math.cos(th)
    L = 1500 * s * abs(dx) + 40
    half = 26 * s
    spread = 150 * s * (0.4 + 0.6 * abs(dx))
    ex = lx + L * (1 if dx > 0 else -1)
    g = cairo.LinearGradient(lx, ly, ex, ly)
    r, gg, b, _ = hx(hue)
    g.add_color_stop_rgba(0, r, gg, b, 0.75 * strength)
    g.add_color_stop_rgba(1, r, gg, b, 0)
    c.move_to(lx, ly - half * 0.4); c.line_to(ex, ly - spread); c.line_to(ex, ly + spread * 0.7); c.line_to(lx, ly + half * 0.4); c.close_path()
    c.set_source(g); c.fill()
    face = max(0, math.sin(th))
    glow(c, lx, ly, (90 + 260 * face ** 6) * s, hue, (0.55 + 0.45 * face ** 4) * strength)

# ------------------------------------------------------------------ boats
def boat(c, kind, x, y, s, t, tod, light_on=True, blink=None):
    dk = DARK[tod]
    c.save(); c.translate(x, y + math.sin(t * 2.1) * 4 * s); c.rotate(math.sin(t * 1.7) * 0.05); c.scale(s, s)
    if kind == 'cargo':
        hull = lerp_hex('#3B4656', '#10141C', dk)
        c.move_to(-260, -30); c.line_to(250, -30); c.line_to(220, 20); c.line_to(-240, 20); c.close_path(); c.set_source_rgba(*hull); c.fill()
        for i, hc in enumerate(('#B04A3A', '#3A7AA8', '#C8A040', '#4E8A5A', '#B04A3A', '#3A7AA8')):
            c.rectangle(-200 + i * 62, -66, 56, 36); c.set_source_rgba(*lerp_hex(hc, '#151820', dk)); c.fill()
        c.rectangle(170, -100, 50, 70); c.set_source_rgba(*lerp_hex('#E8E4DA', '#2A2A33', dk)); c.fill()
    elif kind in ('fishing',):
        hull = lerp_hex('#8B5A3C', '#2A1E1A', dk)
        c.move_to(-90, -10); c.line_to(90, -10); c.line_to(70, 25); c.line_to(-70, 25); c.close_path(); c.set_source_rgba(*hull); c.fill()
        c.rectangle(-90, -16, 180, 8); c.set_source_rgba(*lerp_hex('#E6D7B8', '#3A3530', dk)); c.fill()
        c.rectangle(-20, -60, 50, 44); c.set_source_rgba(*lerp_hex('#E6E0D0', '#353540', dk)); c.fill()
        c.rectangle(-5, -130, 6, 75); c.set_source_rgba(*lerp_hex('#4A3A30', '#15151A', dk)); c.fill()
        on = light_on if blink is None else blink
        if on:
            glow(c, -2, -132, 60, '#FFE08A', 0.9); circle(c, -2, -132, 6); col(c, '#FFF6D0'); c.fill()
    elif kind == 'rescue':
        hull = lerp_hex('#7D8790', '#2A3038', dk)
        c.move_to(-150, -20); c.line_to(150, -20); c.line_to(120, 25); c.line_to(-130, 25); c.close_path(); c.set_source_rgba(*hull); c.fill()
        c.rectangle(-150, -8, 300, 8); col(c, '#E2683A'); c.fill()
        c.rectangle(-40, -80, 110, 60); c.set_source_rgba(*lerp_hex('#D9DDE0', '#40464E', dk)); c.fill()
        c.rectangle(-28, -68, 86, 22); col(c, '#2A3A4A'); c.fill()
        c.rectangle(10, -120, 6, 40); col(c, '#333A40'); c.fill()
        glow(c, 13, -122, 30, '#FF6A4A', 0.5 + 0.5 * math.sin(t * 6))
    else:  # supply
        hull = lerp_hex('#E9E6DE', '#3A3A44', dk)
        c.move_to(-120, -16); c.line_to(120, -16); c.line_to(95, 22); c.line_to(-100, 22); c.close_path(); c.set_source_rgba(*hull); c.fill()
        c.rectangle(-120, -4, 240, 7); col(c, '#2F6FAF'); c.fill()
        c.rectangle(-30, -66, 80, 50); c.set_source_rgba(*lerp_hex('#F4F2EC', '#40404A', dk)); c.fill()
        c.rectangle(-18, -56, 56, 16); col(c, '#2A3A4A'); c.fill()
    # wake
    ellipse(c, 0, 26, 130 if kind != 'cargo' else 280, 6); col(c, '#FFFFFF', 0.25 * (1 - dk * 0.5)); c.fill()
    c.restore()

def gull(c, x, y, s, t, perched=False, h='#F4F1EA'):
    c.save(); c.translate(x, y); c.scale(s, s)
    if perched:
        ellipse(c, 0, 0, 34, 20); col(c, h); c.fill()
        circle(c, 30, -18, 14); col(c, h); c.fill()
        poly(c, [(42, -20), (60, -16), (42, -13)], '#F0A830')
        circle(c, 34, -21, 2.6); col(c, '#111111'); c.fill()
        c.move_to(-22, -6); c.line_to(10, -10); c.line_to(-30, 8); c.close_path(); col(c, '#9AA3AD'); c.fill()
        line(c, [(-6, 18), (-6, 30)], 3, '#F0A830'); line(c, [(8, 18), (8, 30)], 3, '#F0A830')
        # crooked wing tip
        line(c, [(-30, 2), (-48, -14)], 5, '#9AA3AD')
    else:
        f = math.sin(t * 9) * 18
        line(c, [(-40, f), (-16, -6), (0, 0), (16, -6), (40, f)], 6, h)
    c.restore()

# ------------------------------------------------------------------ characters
KEEPER = dict(coat='#F2B233', coat2='#D69420', pants='#2D3550', skin='#E8B48A', hat='cap', hatc='#24345A')
DICO = dict(coat='#B5523B', coat2='#8E3E2C', pants='#3A3A3A', skin='#C98E62', hat='bucket', hatc='#6B5B3A', beard=True)
FISH2 = dict(coat='#3F7A5A', coat2='#2F5E44', pants='#2A2A35', skin='#B07850', hat='beanie', hatc='#C0392B')
FISH3 = dict(coat='#5B6FA8', coat2='#46578A', pants='#2A2A35', skin='#E0A880', hat=None, hatc='#000000')

EXPRS = set('neutral happy worried scared sad determined surprised zombie sick cry angry'.split())
EXPR_SIN = {'focused': 'determined', 'focado': 'determined', 'serious': 'determined', 'confident': 'determined', 'brave': 'determined',
            'tired': 'sad', 'exhausted': 'sad', 'cansado': 'sad', 'afraid': 'scared', 'fear': 'scared', 'terrified': 'scared', 'panic': 'scared',
            'nervous': 'worried', 'anxious': 'worried', 'tense': 'worried', 'smile': 'happy', 'relieved': 'happy', 'hopeful': 'happy', 'proud': 'happy',
            'shocked': 'surprised', 'shock': 'surprised', 'crying': 'cry', 'furious': 'angry', 'mad': 'angry', 'pain': 'sick', 'hurt': 'sick'}

def expr_ok(e):
    e = str(e or 'neutral').lower()
    return e if e in EXPRS else EXPR_SIN.get(e, 'neutral')

def head(c, hx_, hy, t, expr='neutral', o=KEEPER, look=1.0, r=40):
    expr = expr_ok(expr)
    skin = o['skin']
    if expr == 'sick':
        skin = '#C8C49A'
    circle(c, hx_, hy, r); col(c, skin); c.fill()
    # ear
    circle(c, hx_ - r * 0.9, hy + 4, r * 0.18); col(c, skin); c.fill()
    fx = hx_ + 8 * look
    ey = hy - 2
    blink = (t % 3.7) < 0.12
    big = expr in ('scared', 'surprised')
    # eyes
    for ex in (fx - 13, fx + 14):
        if expr == 'zombie':
            circle(c, ex, ey, 7); col(c, '#E8EAD0'); c.fill()
        elif expr == 'sick' or blink:
            line(c, [(ex - 6, ey), (ex + 6, ey)], 3.5, '#1B1B2A')
        elif big:
            ellipse(c, ex, ey, 9, 11); col(c, '#FFFFFF'); c.fill()
            circle(c, ex + 1, ey + 1, 4); col(c, '#1B1B2A'); c.fill()
        else:
            ellipse(c, ex, ey, 5, 7); col(c, '#1B1B2A'); c.fill()
            circle(c, ex + 1.5, ey - 2.5, 1.6); col(c, '#FFFFFF'); c.fill()
    # brows
    by = ey - 16
    B = {
        'neutral': ((0, 0), (0, 0)), 'happy': ((-3, -3), (-3, -3)), 'worried': ((3, -4), (-4, 3)),
        'scared': ((3, -6), (-6, 3)), 'sad': ((4, -2), (-2, 4)), 'determined': ((-4, 4), (4, -4)),
        'surprised': ((-6, -6), (-6, -6)), 'zombie': ((2, 2), (2, 2)), 'sick': ((3, -2), (-2, 3)), 'cry': ((4, -4), (-4, 4)), 'angry': ((-6, 5), (5, -6)),
    }[expr]
    (a1, a2), (b1, b2) = B
    line(c, [(fx - 21, by + a1), (fx - 6, by + a2)], 3.5, '#2A1E1A')
    line(c, [(fx + 7, by + b1), (fx + 22, by + b2)], 3.5, '#2A1E1A')
    # mouth
    my = hy + 18
    c.set_line_width(3.5); col(c, '#3A1E1A')
    if expr == 'happy':
        c.arc(fx, my - 6, 11, 0.15 * PI, 0.85 * PI); c.stroke()
    elif expr in ('sad', 'cry', 'angry'):
        c.arc(fx, my + 8, 9, 1.2 * PI, 1.8 * PI); c.stroke()
    elif expr == 'zombie':
        ellipse(c, fx, my + 4, 9, 11 + 3 * math.sin(t * 5)); col(c, '#2A1218'); c.fill()
    elif expr in ('scared', 'surprised'):
        ellipse(c, fx, my + 2, 6, 8); col(c, '#3A1E1A'); c.fill()
    elif expr in ('worried', 'sick'):
        line(c, [(fx - 9, my + 2), (fx - 3, my - 1), (fx + 3, my + 2), (fx + 9, my - 1)], 3, '#3A1E1A')
    else:
        line(c, [(fx - 8, my), (fx + 8, my)], 3.5, '#3A1E1A')
    if expr == 'cry':
        for ex in (fx - 13, fx + 14):
            k = (t * 1.3) % 1
            line(c, [(ex, ey + 8), (ex - 1, ey + 8 + 30 * k)], 4, '#7FC4F0', 0.9)
    if expr == 'sick':
        ellipse(c, fx + 26, hy - 20, 4, 6); col(c, '#9AD0F0'); c.fill()
    if o.get('glasses'):
        for ex in (fx - 13, fx + 14):
            circle(c, ex, ey, 11); c.set_line_width(3); col(c, '#2A2A35'); c.stroke()
        line(c, [(fx - 2, ey), (fx + 3, ey)], 3, '#2A2A35')
    if o.get('beard'):
        c.arc(hx_ + 4, hy + 8, r * 0.75, 0.05 * PI, 0.95 * PI); c.close_path(); col(c, '#A8A8A8'); c.fill()
        line(c, [(fx - 8, my - 4), (fx + 8, my - 4)], 3, '#3A1E1A')
    # hat
    hat = o.get('hat')
    if hat == 'cap':
        c.arc(hx_, hy - 6, r + 2, PI, 2 * PI); c.close_path(); col(c, o['hatc']); c.fill()
        rrect(c, hx_ - 10, hy - 12, r + 34, 10, 5); col(c, '#18233F'); c.fill()
        circle(c, hx_ + 8, hy - 26, 6); col(c, '#E8C15A'); c.fill()
    elif hat == 'bucket':
        c.arc(hx_, hy - 8, r, PI, 2 * PI); c.close_path(); col(c, o['hatc']); c.fill()
        rrect(c, hx_ - r - 12, hy - 14, 2 * r + 24, 10, 5); col(c, o['hatc']); c.fill()
    elif hat == 'hair':
        c.arc(hx_, hy - 4, r + 3, PI * 1.02, PI * 1.98); c.close_path(); col(c, o['hatc']); c.fill()
        for k in range(5):
            circle(c, hx_ - 30 + k * 15, hy - r + 2 - (k % 2) * 6, 12); col(c, o['hatc']); c.fill()
    elif hat == 'bun':
        c.arc(hx_, hy - 4, r + 2, PI * 1.05, PI * 1.95); c.close_path(); col(c, o['hatc']); c.fill()
        circle(c, hx_ - 18, hy - r - 12, 16); col(c, o['hatc']); c.fill()
    elif hat == 'hood':
        c.arc(hx_, hy, r + 9, PI * 0.95, PI * 2.05); c.set_line_width(14); col(c, o['hatc']); c.stroke()
    elif hat == 'beanie':
        c.arc(hx_, hy - 8, r + 1, PI, 2 * PI); c.close_path(); col(c, o['hatc']); c.fill()
        circle(c, hx_, hy - r - 10, 8); col(c, o['hatc']); c.fill()

def person(c, x, y, s, t, pose='stand', expr='neutral', o=KEEPER, facing=1, hold=None):
    expr = expr_ok(expr)
    c.save(); c.translate(x, y)
    if pose in ('lie', 'lie_wake'):
        up = 0
        if pose == 'lie_wake':
            up = ease((t - 1.0) / 0.8)
        c.rotate(-PI / 2 * (1 - up)); c.translate(0, 0)
        pose = 'stand' if up > 0.5 else 'lie_s'
    c.scale(s * facing, s)
    breathe = math.sin(t * 2.2) * 1.6
    dy = 0
    if pose in ('sit', 'sit_table'):
        dy = 62
    if pose == 'crawl':
        dy = 70
    # legs
    pc = o['pants']
    if pose in ('walk', 'climb', 'zombie', 'push', 'run'):
        ph = t * (3 if pose == 'zombie' else (11 if pose == 'run' else 7))
        a = math.sin(ph) * 14
        line(c, [(-8, -70), (-8 + a, -32), (-8 + a * 1.2, 0)], 17, pc)
        line(c, [(8, -70), (8 - a, -32), (8 - a * 1.2, 0)], 17, pc)
        for fxx in (-8 + a * 1.2, 8 - a * 1.2):
            ellipse(c, fxx + 6, 2, 14, 7); col(c, '#3A2A22'); c.fill()
    elif pose in ('sit', 'sit_table'):
        line(c, [(-6, -8), (34, -8), (38, 40)], 17, pc)
        line(c, [(8, -8), (46, -6), (52, 40)], 17, pc)
        ellipse(c, 46, 44, 13, 7); col(c, '#3A2A22'); c.fill(); ellipse(c, 60, 44, 13, 7); col(c, '#3A2A22'); c.fill()
    elif pose == 'crawl':
        line(c, [(-30, -10), (0, -40)], 17, pc); line(c, [(-40, 0), (-10, -40)], 17, pc)
    else:
        line(c, [(-10, -70), (-13, 0)], 17, pc)
        line(c, [(10, -70), (13, 0)], 17, pc)
        ellipse(c, -9, 2, 14, 7); col(c, '#3A2A22'); c.fill(); ellipse(c, 17, 2, 14, 7); col(c, '#3A2A22'); c.fill()
    # body
    c.save(); c.translate(0, dy)
    if pose == 'crawl':
        c.rotate(0.9)
    rrect(c, -32, -152 + breathe, 64, 96 - breathe, 26); col(c, o['coat']); c.fill()
    c.rectangle(-2, -146 + breathe, 4, 84); col(c, o['coat2']); c.fill()
    if o.get('apron'):
        rrect(c, -24, -128 + breathe, 48, 72, 8); col(c, o['apron']); c.fill()
        rrect(c, -10, -108 + breathe, 20, 12, 3); col(c, '#F4F1E8'); c.fill()
    if o.get('torn'):
        poly(c, [(-32, -70), (-20, -56), (-8, -70), (6, -56), (20, -70), (32, -58), (32, -56), (-32, -56)], o['coat2'])
        circle(c, 12, -110, 7); col(c, '#6A2A2A', 0.8); c.fill()
    circle(c, 10, -125, 3); col(c, o['coat2']); c.fill(); circle(c, 10, -100, 3); col(c, o['coat2']); c.fill()
    # arms
    sh = [(-24, -140 + breathe), (24, -140 + breathe)]
    hands = [(-36, -82), (36, -82)]
    if pose == 'wave':
        hands = [(-36, -82), (50 + math.sin(t * 9) * 14, -215)]
    elif pose in ('radio', 'hug'):
        hands = [(48, -108), (62, -112)]
    elif pose == 'hold_lamp':
        hands = [(-36, -82), (60, -118)]
    elif pose in ('fish',):
        hands = [(40, -110), (56, -122)]
    elif pose == 'fish_catch':
        hands = [(36, -150), (50, -165)]
    elif pose == 'clean':
        hands = [(-36, -82), (70 + math.cos(t * 6) * 16, -160 + math.sin(t * 6) * 16)]
    elif pose == 'build':
        hands = [(50 + math.sin(t * 5) * 8, -180 + math.cos(t * 5) * 10), (60 - math.sin(t * 5) * 8, -170)]
    elif pose in ('sit_table',):
        hands = [(50, -100), (62, -100)]
    elif pose == 'cry' or expr == 'cry' and pose == 'sit':
        hands = [(4, -175), (26, -175)]
    elif pose == 'crawl':
        hands = [(40, -60), (60, -50)]
    elif pose in ('walk', 'climb'):
        sw = math.sin(t * 7) * 18
        hands = [(-30 - sw, -82), (30 + sw, -82)]
    elif pose == 'point':
        hands = [(-36, -82), (90, -150)]
    elif pose == 'zombie':
        sw = math.sin(t * 3) * 6
        hands = [(70, -150 + sw), (82, -140 - sw)]
    elif pose == 'push':
        hands = [(64, -110), (70, -100)]
    for (sx, sy), (hx_, hy) in zip(sh, hands):
        line(c, [(sx, sy), (hx_, hy)], 15, o['coat'])
        circle(c, hx_, hy, 9); col(c, o['skin']); c.fill()
    if pose == 'hold_lamp' or hold == 'lamp':
        lx, ly = hands[1]
        line(c, [(lx, ly), (lx, ly + 16)], 3, '#333333')
        rrect(c, lx - 14, ly + 14, 28, 36, 6); col(c, '#3A3A3A'); c.fill()
        glow(c, lx, ly + 32, 80, '#FFC860', 0.8); ellipse(c, lx, ly + 32, 6, 10); col(c, '#FFE9A8'); c.fill()
    if pose in ('fish', 'fish_catch'):
        hx_, hy = hands[1]
        tip = (hx_ + 230, hy - 150) if pose == 'fish' else (hx_ + 120, hy - 230)
        line(c, [(hx_, hy), tip], 5, '#5A4632')
        if pose == 'fish':
            line(c, [tip, (tip[0] + 80, tip[1] + 330)], 1.5, '#E8E8E8', 0.8)
        else:
            fy = tip[1] + 120 + math.sin(t * 8) * 6
            line(c, [tip, (tip[0] + 6, fy)], 1.5, '#E8E8E8', 0.8)
            fs = 1.6 if hold == 'bigfish' else 1.0
            c.save(); c.translate(tip[0] + 6, fy + 40 * fs); c.rotate(PI / 2 + math.sin(t * 10) * 0.25); c.scale(fs, fs)
            ellipse(c, 0, 0, 42, 16); col(c, '#7FA8C0'); c.fill()
            poly(c, [(38, 0), (62, -16), (62, 16)], '#6A92AA')
            circle(c, -26, -4, 3); col(c, '#111111'); c.fill()
            c.restore()
    if pose == 'clean':
        hx_, hy = hands[1]
        rrect(c, hx_ - 10, hy - 6, 22, 16, 4); col(c, '#E8E2D0'); c.fill()
    # head
    hy = -192 + breathe
    if pose == 'crawl':
        hy = -170
    head(c, 0, hy, t, expr, o)
    c.restore()
    c.restore()

# ------------------------------------------------------------------ HUD & captions
def icon_drop(c, x, y, s=1):
    c.move_to(x, y - 13 * s); c.curve_to(x + 12 * s, y + 2 * s, x + 10 * s, y + 12 * s, x, y + 12 * s)
    c.curve_to(x - 10 * s, y + 12 * s, x - 12 * s, y + 2 * s, x, y - 13 * s); col(c, '#3D8FE0'); c.fill()

def icon_can(c, x, y, s=1):
    rrect(c, x - 10 * s, y - 10 * s, 20 * s, 24 * s, 3 * s); col(c, '#D24A3A'); c.fill()
    c.rectangle(x - 4 * s, y - 15 * s, 8 * s, 6 * s); col(c, '#3A3A3A'); c.fill()
    line(c, [(x - 6 * s, y - 4 * s), (x + 6 * s, y + 8 * s)], 2 * s, '#F2D0C8')

def icon_food(c, x, y, s=1):
    rrect(c, x - 11 * s, y - 9 * s, 22 * s, 22 * s, 3 * s); col(c, '#C9A15A'); c.fill()
    c.rectangle(x - 11 * s, y - 2 * s, 22 * s, 8 * s); col(c, '#8E6A2E'); c.fill()
    ellipse(c, x, y - 9 * s, 11 * s, 3 * s); col(c, '#E2C27E'); c.fill()

def icon_battery(c, x, y, s=1):
    rrect(c, x - 13 * s, y - 8 * s, 24 * s, 16 * s, 3 * s); c.set_line_width(2.5 * s); col(c, '#2A2A35'); c.stroke()
    c.rectangle(x + 11 * s, y - 4 * s, 4 * s, 8 * s); col(c, '#2A2A35'); c.fill()
    c.rectangle(x - 10 * s, y - 5 * s, 15 * s, 10 * s); col(c, '#3FAE5A'); c.fill()

def icon_heart(c, x, y, s=1):
    c.move_to(x, y + 10 * s); c.curve_to(x - 16 * s, y - 2 * s, x - 8 * s, y - 14 * s, x, y - 5 * s)
    c.curve_to(x + 8 * s, y - 14 * s, x + 16 * s, y - 2 * s, x, y + 10 * s); col(c, '#E04A4A'); c.fill()

ICONS = {'water': icon_drop, 'can': icon_can, 'diesel': icon_can, 'food': icon_food, 'battery': icon_battery, 'heart': icon_heart}

def hud(c, vals, items=None, a=1.0, clock=None):
    if a <= 0:
        return
    so_dia = items == 'dia'
    items = [] if so_dia else (items or [['water', 'L'], ['can', 'L'], ['food', 'dias']])
    x, y, hh = 40, 30, 58
    parts = [(None, f"DIA {vals[0]}" + (f" · {clock // 60:02d}h{clock % 60:02d}" if clock is not None else " de 100"))] + [(ICONS.get(ic, icon_food), f"{v}{'' if u == '%' else ' '}{u}") for (ic, u), v in zip(items, vals[1:])]
    size = 27
    widths = []
    for ic, s in parts:
        widths.append(text_w(c, s, size, 'Inter', 1) + (36 if ic else 0))
    total = sum(widths) + 30 * (len(parts) - 1) + 48
    c.push_group()
    rrect(c, x + 3, y + 4, total, hh, 16); col(c, '#000000', 0.35); c.fill()
    rrect(c, x, y, total, hh, 16); col(c, '#FBFAF6'); c.fill_preserve(); c.set_line_width(3); col(c, '#2A2A35'); c.stroke()
    cx = x + 24
    for i, ((ic, s), wd) in enumerate(zip(parts, widths)):
        if ic:
            ic(c, cx + 12, y + hh / 2, 1.05); cx += 36
        text(c, s, cx, y + hh / 2 + 10, size, '#22222C', 'Inter', weight=1)
        cx += wd - (36 if ic else 0)
        if i < len(parts) - 1:
            c.rectangle(cx + 14, y + 13, 2.5, hh - 26); col(c, '#C9C6BE'); c.fill(); cx += 30
    c.pop_group_to_source(); c.paint_with_alpha(a)

def day_stamp(c, day, lt):
    if lt > 2.6:
        return
    a = ease(lt / 0.25) * (1 - ease((lt - 2.1) / 0.5))
    sc = back_out(lt / 0.45)
    c.save(); c.translate(70, 200); c.scale(sc, sc)
    text(c, "DIA", 0, 0, 34, '#FFFFFF', 'Inter Black', a=a, stroke=7)
    text(c, str(day), 0, 108, 120, '#FFC93C', 'Inter Black', a=a, stroke=12)
    c.restore()

NUMWORDS = set("dois três quatro cinco seis sete oito nove dez onze doze treze catorze quinze dezesseis dezessete dezoito dezenove vinte trinta quarenta cinquenta sessenta setenta oitenta noventa cem cento duzentos novecentos doze mil litros".split())

def chunks(txt, maxc=26):
    words = txt.split()
    out, cur = [], []
    for w in words:
        trial = " ".join(cur + [w])
        if cur and (len(trial) > maxc):
            out.append(cur); cur = [w]
        else:
            cur.append(w)
        if w.endswith(('.', '?', '!', ':')) and cur:
            out.append(cur); cur = []
    if cur:
        out.append(cur)
    return out

def caption(c, txt, lt, vdur, y=985, cx=None, size=60, maxc=26):
    """chunked captions timed by char proportion over the voice duration"""
    if lt < 0 or lt > vdur + 0.15:
        return
    cs = chunks(txt, maxc)
    lens = [sum(len(w) + 1 for w in ch) + 4 for ch in cs]
    tot = sum(lens); acc = 0
    for ch, ln in zip(cs, lens):
        st = acc / tot * vdur; en = (acc + ln) / tot * vdur; acc += ln
        if st <= lt < en or (ch is cs[-1] and lt >= st):
            k = lt - st
            sc = 0.85 + 0.15 * back_out(k / 0.18)
            words = [w for w in ch]
            ws = [text_w(c, w.upper() + ' ', size) for w in words]
            total = sum(ws)
            c.save(); c.translate(W / 2 if cx is None else cx, y); c.scale(sc, sc)
            x = -total / 2
            for w, wd in zip(words, ws):
                bare = w.strip('.,:;!?').lower()
                hcol = '#FFD54A' if (bare in NUMWORDS or any(ch_.isdigit() for ch_ in bare)) else '#FFFFFF'
                text(c, w.upper(), x, 0, size, hcol, 'Inter Black', stroke=11, stroke_h='#111118')
                x += wd
            c.restore()
            return

_VIG = None
def vignette(c):
    global _VIG
    if _VIG is None:
        _VIG = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
        v = cairo.Context(_VIG)
        g = cairo.RadialGradient(W / 2, H / 2, H * 0.35, W / 2, H / 2, W * 0.62)
        g.add_color_stop_rgba(0, 0, 0, 0, 0); g.add_color_stop_rgba(1, 0, 0, 0, 0.55)
        v.set_source(g); v.paint()
    c.set_source_surface(_VIG, 0, 0); c.paint()
