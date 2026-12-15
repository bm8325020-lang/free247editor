"""Planos (shots). Cada função desenha um plano em (lt = tempo local, d = duração, sh = dados)."""
import math
import cairo
import fx as FX
from engine import *

def cam_push(c, lt, d, amt=0.05, cx=W / 2, cy=H / 2, pan=0):
    z = 1 + amt * ease(lt / max(d, 0.1))
    c.translate(cx + pan * ease(lt / max(d, 0.1)), cy); c.scale(z, z); c.translate(-cx, -cy)

def boat_track(kind, lt, d, cam):
    """returns (boatkind, x, y, s, blink) or None"""
    p = clamp(lt / max(d, 0.1))
    far = cam in ('wide', 'aerial')
    if kind == 'supply_leave':
        return ('supply', lerp(1620, 1900, ease(p)), lerp(735, 600, ease(p)), lerp(0.75, 0.3, ease(p)), None)
    if kind == 'supply_far':
        return ('supply', 1550 + p * 80, 585, 0.32, None)
    if kind == 'fishing_far':
        on = (lt % 1.4) < 0.7
        return ('fishing', 1480 + math.sin(lt * 0.5) * 20, 600, 0.38, on)
    if kind == 'fishing_turn':
        x = lerp(1600, 1380, ease(min(p * 1.6, 1)))
        y = 610 + (ease((p - 0.6) / 0.4)) * -20
        return ('fishing', x - ease((p - 0.6) / 0.4) * -260, y, 0.42, True)
    if kind == 'fishing_blink':
        k = lt % 3.0
        on = any(a <= k < a + 0.35 for a in (0.4, 1.1, 1.8))
        return ('fishing', 1560, 600, 0.42, on)
    if kind == 'fishing_dock':
        return ('fishing', 1430, 830, 1.6, False)
    if kind == 'fishing_leave':
        return ('fishing', lerp(1430, 1900, ease(p)), lerp(830, 640, ease(p)), lerp(1.6, 0.5, ease(p)), False)
    if kind == 'cargo_far':
        return ('cargo', 1250 + p * 120, 560, 0.55, None)
    if kind == 'cargo_leave':
        return ('cargo', lerp(1380, 2200, ease(p)), 560, 0.55, None)
    if kind == 'rescue_arrive':
        return ('rescue', lerp(2050, 1480, ease_out(p)), lerp(570, 650, ease_out(p)), lerp(0.4, 0.8, ease_out(p)), None)
    if kind == 'rescue_dock':
        return ('rescue', 1450, 820, 1.7, None)
    if kind == 'rescue_leave':
        return ('rescue', lerp(1600, 1850, ease(p)), lerp(700, 600, ease(p)), lerp(0.7, 0.35, ease(p)), None)
    if kind == 'rescue_far':
        return ('rescue', 1100 + p * 60, 650, 0.9, None)
    return None

# ------------------------------------------------------------------ exterior
def shot_ext(c, sh, lt, d, gt):
    tod = sh.get('tod', 'day'); camk = sh.get('cam', 'wide')
    horizon = 560
    c.save()
    if camk == 'aerial':
        z = lerp(1.12, 0.98, ease(lt / d)); c.translate(W / 2, H / 2); c.scale(z, z); c.translate(-W / 2, -H / 2)
    else:
        cam_push(c, lt, d, 0.045)
    sky(c, tod, horizon, gt)
    sea(c, tod, gt, horizon, 2.2 if sh.get('bigwaves') or tod == 'storm' else 1.0)
    if camk == 'sea':
        lh_x, lh_base, lh_s, isl_x, isl_s = 300, 760, 0.95, 330, 0.75
    else:
        lh_x, lh_base, lh_s, isl_x, isl_s = 820, 700, 0.95, 960, 1.0
    bt = boat_track(sh.get('boat'), lt, d, camk) if sh.get('boat') else None
    if bt and bt[0] == 'cargo':
        boat(c, bt[0], bt[1], bt[2], bt[3], gt, tod, blink=bt[4])
    if sh.get('reef'):
        for i, (rx, ry, rr) in enumerate(((1250, 640, 50), (1320, 650, 34), (1190, 655, 30))):
            ellipse(c, rx, ry, rr, rr * 0.4); c.set_source_rgba(*lerp_hex('#3A3430', '#101014', DARK[tod])); c.fill()
            ellipse(c, rx, ry + 8, rr * 1.4, 8); col(c, '#FFFFFF', 0.3 + 0.2 * math.sin(gt * 3 + i)); c.fill()
    if bt and bt[0] != 'cargo' and bt[2] < 760:
        boat(c, bt[0], bt[1], bt[2], bt[3], gt, tod, blink=bt[4])
    island(c, tod, gt, isl_x, lh_base, isl_s, bigwaves=sh.get('bigwaves') or tod == 'storm')
    bm = sh.get('beam')
    light = bm
    if bm == 'fadeout':
        light = 'diesel' if lt < d * 0.6 else 'off'
    lx, ly = lighthouse(c, tod, lh_x, lh_base - 50 * isl_s, lh_s * isl_s, light, gt)
    chr_ = sh.get('char')
    if chr_:
        if chr_ == 'wave':
            person(c, isl_x + 430 * isl_s, lh_base - 22, 0.42, gt, 'wave', 'happy')
        elif chr_ == 'stand_top':
            person(c, lx + 40, ly + 75 * isl_s * lh_s, 0.16, gt, 'stand', 'happy')
        elif chr_ == 'walk':
            px = lerp(isl_x - 300, isl_x + 150, lt / d)
            person(c, px, lh_base - 50, 0.4, gt, 'walk', 'neutral')
        elif chr_ in ('stand_rock', 'stand_rock_back', 'wave_rock'):
            pose = 'wave' if chr_ == 'wave_rock' else 'stand'
            person(c, isl_x + (330 if camk == 'wide' else 170) * isl_s, lh_base - 50 * isl_s, 0.4 * isl_s, gt, pose, 'sad' if chr_ == 'stand_rock_back' else ('happy' if pose == 'wave' else 'worried'))
    if bm == 'fadeout':
        beam(c, lx, ly, gt, 'diesel', lh_s, alpha=1 - ease((lt - d * 0.3) / (d * 0.3)))
    elif bm:
        beam(c, lx, ly, gt, bm, lh_s)
    if bt and bt[0] != 'cargo' and bt[2] >= 760:
        boat(c, bt[0], bt[1], bt[2], bt[3], gt, tod, blink=bt[4])
    if sh.get('megawave'):
        p = clamp(lt / (d * 0.7))
        wx = lerp(-900, 2400, ease(p))
        c.move_to(wx - 1400, H)
        for xx in range(-1400, 401, 40):
            yy = 760 - 420 * math.exp(-((xx) / 380) ** 2) + math.sin(xx * 0.02 + gt * 3) * 12
            c.line_to(wx + xx, yy)
        c.line_to(wx + 400, H); c.close_path(); col(c, '#2A4048', 0.92); c.fill()
        for k in range(14):
            fx = wx - 120 + k * 22; fy = 345 + math.sin(k + gt * 6) * 18
            circle(c, fx, fy, 22 + (k % 4) * 6); col(c, '#E6EEF0', 0.75); c.fill()
    if sh.get('gull'):
        gull(c, lerp(900, 1200, lt / d), 380 + math.sin(gt * 1.5) * 20, 1.0, gt)
    rain(c, gt, sh.get('rain', 0))
    if sh.get('lightning'):
        lightning(c, lt, d * 0.35)
    c.restore()
    if tod in ('night', 'storm'):
        c.rectangle(0, 0, W, H); col(c, '#0A1030', 0.12); c.fill()

# ------------------------------------------------------------------ dock close-up
def shot_dock(c, sh, lt, d, gt):
    tod = sh.get('tod', 'day')
    c.save(); cam_push(c, lt, d, 0.04)
    horizon = 520
    sky(c, tod, horizon, gt); sea(c, tod, gt, horizon, 1.4)
    dk = DARK[tod]
    if sh.get('boat') in ('supply_far',):
        boat(c, 'supply', 1500 + lt * 6, 540, 0.35, gt, tod)
    bt = boat_track(sh.get('boat'), lt, d, 'dock') if sh.get('boat') else None
    if bt and bt[2] < 760:
        boat(c, bt[0], bt[1], bt[2], bt[3], gt, tod, blink=bt[4])
    wood = lerp_hex('#8A6240', '#2A2220', dk)
    wood2 = lerp_hex('#6E4C30', '#201A18', dk)
    c.rectangle(-50, 760, 1350, 40); c.set_source_rgba(*wood); c.fill()
    for k in range(0, 1350, 90):
        c.rectangle(k, 760, 4, 40); c.set_source_rgba(*wood2); c.fill()
    for px in (60, 420, 800, 1180):
        c.rectangle(px, 800, 34, 300); c.set_source_rgba(*wood2); c.fill()
    pose = sh.get('pose', 'stand')
    if bt and bt[2] >= 760:
        boat(c, bt[0], bt[1], bt[2], bt[3], gt, tod, blink=bt[4])
    if sh.get('fishermen'):
        bx = 1430
        person(c, bx - 120, 760, 1.05, gt + 0.7, 'stand', 'happy' if sh.get('expr') != 'sad' else 'neutral', DICO, facing=-1)
        person(c, bx + 10, 745, 0.95, gt + 1.3, 'stand', 'neutral', FISH2, facing=-1)
        person(c, bx + 130, 750, 0.9, gt + 2.1, 'stand', 'neutral', FISH3, facing=-1)
    if pose == 'sit':
        person(c, 760, 770, 1.5, gt, 'sit', sh.get('expr', 'neutral'))
        rrect(c, 600, 700, 70, 70, 14); col(c, '#3D5A7A'); c.fill()
    elif pose == 'hug':
        person(c, 1080, 762, 1.5, gt, 'hug', 'cry')
        person(c, 1210, 762, 1.4, gt + 1, 'hug', 'happy', DICO, facing=-1)
    else:
        person(c, 820, 762, 1.5, gt, pose, sh.get('expr', 'neutral'))
    rain(c, gt, sh.get('rain', 0))
    c.restore()

# ------------------------------------------------------------------ room
def window(c, tod, gt, x, y, w, h, rainlv=0):
    c.save(); c.rectangle(x, y, w, h); c.clip()
    c.translate(x, y); c.scale(w / W, h / H * 1.4); c.translate(0, -180)
    sky(c, tod, 560, gt); sea(c, tod, gt, 560)
    rain(c, gt, rainlv)
    c.restore()
    c.set_line_width(16); col(c, '#5A3E28'); c.rectangle(x, y, w, h); c.stroke()
    c.rectangle(x + w / 2 - 5, y, 10, h); col(c, '#5A3E28'); c.fill()
    c.rectangle(x, y + h / 2 - 5, w, 10); col(c, '#5A3E28'); c.fill()
    c.rectangle(x - 20, y + h, w + 40, 18); col(c, '#6E4C30'); c.fill()

def shot_room(c, sh, lt, d, gt):
    tod = sh.get('tod', 'day')
    dk = DARK[tod] * 0.8
    c.save(); cam_push(c, lt, d, 0.04)
    # wall planks
    base = lerp_hex('#B98A5E', '#3A2A22', dk)
    c.rectangle(0, 0, W, H); c.set_source_rgba(*base); c.fill()
    for k in range(0, W, 120):
        c.rectangle(k, 0, 3, 880); col(c, '#000000', 0.18); c.fill()
    vgrad(c, 0, 860, W, 220, [(0, lerp_hex('#6E4C30', '#241A16', dk)), (1, lerp_hex('#4E3420', '#160F0C', dk))])
    window(c, tod, gt, 1230, 200, 460, 360, sh.get('rain', 0.8 if tod == 'storm' else 0))
    # shelf / pantry
    prop = sh.get('prop')
    c.rectangle(120, 260, 380, 16); col(c, '#5A3E28'); c.fill()
    cans = 2 if prop == 'pantry' else 6
    for i in range(cans):
        icon_food(c, 160 + i * 58, 232, 1.6)
    # table
    c.rectangle(150, 640, 560, 26); col(c, '#6A4A2E'); c.fill()
    c.rectangle(180, 666, 22, 200); col(c, '#553A24'); c.fill(); c.rectangle(660, 666, 22, 200); col(c, '#553A24'); c.fill()
    # radio
    rad = sh.get('radio')
    rrect(c, 200, 540, 190, 100, 10); col(c, '#3A3E44'); c.fill()
    circle(c, 250, 590, 26); col(c, '#22262A'); c.fill()
    rrect(c, 290, 560, 80, 34, 5); col(c, '#1A1F1A' if rad else '#7FD38A'); c.fill()
    line(c, [(370, 540), (420, 420)], 4, '#555555')
    if rad == 'smoke':
        for i in range(6):
            k = (lt * 0.5 + i / 6) % 1
            circle(c, 300 + math.sin(k * 6 + i) * 20, 530 - k * 260, 20 + k * 40); col(c, '#8A8A8A', 0.45 * (1 - k)); c.fill()
    if rad == 'dead' and (lt % 1.2) < 0.6:
        text(c, "SEM SINAL", 296, 584, 16, '#E05A4A', 'Inter', weight=1)
    # lamp on table (warm light) at night
    if tod in ('night', 'storm', 'dusk'):
        glow(c, 600, 600, 520, '#FFB050', 0.35)
        rrect(c, 580, 580, 40, 60, 8); col(c, '#3A3A3A'); c.fill(); ellipse(c, 600, 605, 8, 14); col(c, '#FFE6A0'); c.fill()
    if prop == 'paper':
        rrect(c, 420, 610, 140, 34, 3); col(c, '#F2EEE2'); c.fill()
        for k in range(3):
            line(c, [(432, 620 + k * 8), (540 - k * 20, 620 + k * 8)], 2, '#3A3A6A')
    if prop == 'fish':
        ellipse(c, 480, 628, 80, 14); col(c, '#E8E8E8'); c.fill()
        ellipse(c, 480, 620, 54, 14); col(c, '#C88A4A'); c.fill()
        poly(c, [(530, 620), (556, 606), (556, 634)], '#B07A40')
    if prop in ('diary_write',):
        rrect(c, 430, 600, 150, 40, 4); col(c, '#2E3A56'); c.fill()
        rrect(c, 440, 606, 130, 30, 3); col(c, '#F2EEE2'); c.fill()
    if prop in ('gull',):
        gull(c, 1460 + math.sin(gt) * 4, 548, 1.6, gt, perched=True)
    pose = sh.get('pose', 'stand'); expr = sh.get('expr', 'neutral')
    if pose == 'sit_table':
        c.rectangle(700, 760, 120, 20); col(c, '#553A24'); c.fill(); c.rectangle(750, 780, 20, 90); col(c, '#553A24'); c.fill()
        person(c, 790, 760, 1.6, gt, 'sit_table', expr, facing=-1)
    elif pose in ('lie', 'lie_wake'):
        rrect(c, 760, 870, 520, 50, 20); col(c, '#6A7A9A'); c.fill()
        person(c, 900, 880, 1.5, lt, pose, expr)
    elif pose == 'radio':
        person(c, 560, 900, 1.9, gt, 'radio', expr, facing=-1)
    else:
        hold = 'lamp' if prop == 'lamp' else None
        person(c, 960, 900, 1.9, gt, 'hold_lamp' if prop == 'lamp' else pose, expr, facing=1 if prop in ('gull', 'window_empty') else -1)
        if prop == 'diary':
            c.save(); c.translate(960 - 70, 760); c.rotate(-0.2)
            rrect(c, -40, -30, 80, 60, 5); col(c, '#2E3A56'); c.fill(); c.rectangle(-36, -26, 4, 52); col(c, '#C8A040'); c.fill()
            c.restore()
    c.restore()
    if tod in ('night', 'storm'):
        c.rectangle(0, 0, W, H); col(c, '#0A0F28', 0.28); c.fill()

# ------------------------------------------------------------------ lantern room
def lens(c, x, y, w, h, power, hue='#FFF2C0', gt=0):
    rrect(c, x - w / 2 - 14, y - h / 2 - 14, w + 28, h + 28, 18); col(c, '#8A6A2A'); c.fill()
    rrect(c, x - w / 2, y - h / 2, w, h, 12)
    g = cairo.LinearGradient(x - w / 2, 0, x + w / 2, 0)
    g.add_color_stop_rgba(0, 0.55, 0.7, 0.75, 0.55); g.add_color_stop_rgba(0.5, 0.85, 0.95, 1, 0.75); g.add_color_stop_rgba(1, 0.55, 0.7, 0.75, 0.55)
    c.set_source(g); c.fill()
    for k in range(1, 9):
        ellipse(c, x, y, w / 2 * k / 9, h / 2 * k / 9 * 1.0)
        c.set_line_width(4); col(c, '#FFFFFF', 0.35); c.stroke()
    for k in range(1, 6):
        c.rectangle(x - w / 2, y - h / 2 + k * h / 6, w, 3); col(c, '#6A5220', 0.6); c.fill()
    if power > 0:
        glow(c, x, y, 520 * power + 80, hue, 0.95 * min(1, power + 0.2))
        circle(c, x, y, 30 + 30 * power); col(c, '#FFFFFF', 0.9 * min(1, power + 0.3)); c.fill()

def shot_lantern(c, sh, lt, d, gt):
    tod = sh.get('tod', 'night')
    c.save(); cam_push(c, lt, d, 0.05)
    # glass walls with outside view
    sky(c, tod, 700, gt); sea(c, tod, gt, 700)
    rain(c, gt, sh.get('rain', 0))
    for k in range(0, W + 1, 320):
        c.rectangle(k - 10, 0, 20, H); col(c, '#1E2228'); c.fill()
    c.rectangle(0, 0, W, 60); col(c, '#1E2228'); c.fill()
    vgrad(c, 0, 880, W, 200, [(0, '#3A3E46'), (1, '#1C1F24')])
    for k in range(0, W, 60):
        c.rectangle(k, 880, 3, 200); col(c, '#000000', 0.3); c.fill()
    light = sh.get('light', 'off')
    power, hue = 0, '#FFF2C0'
    if light == 'diesel':
        power = 1.0
    elif light == 'lamp':
        power, hue = 0.5 + 0.05 * math.sin(gt * 8), '#FFC860'
    elif light == 'lamp_place':
        power, hue = 0.5 * ease((lt - d * 0.45) / (d * 0.3)), '#FFC860'
    elif light == 'diesel_on':
        power = 0.45 * (lt < d * 0.35) + 1.0 * ease((lt - d * 0.35) / 0.3)
        hue = '#FFC860' if lt < d * 0.35 else '#FFF2C0'
    elif light == 'sos':
        pat = [1, 0, 1, 0, 1, 0, 0, 3, 0, 3, 0, 3, 0, 0, 1, 0, 1, 0, 1, 0, 0, 0]
        seq = []
        for p in pat:
            seq += [1] * p if p else [0]
        idx = int(lt * 5) % len(seq)
        power = 1.0 * seq[idx]
    stand = 600
    if light in ('diesel', 'diesel_on', 'sos') and power > 0.6:
        # rotating rays
        th = gt * 1.2
        for sgn in (1, -1):
            dx = math.cos(th) * sgn
            ex = 960 + dx * 1400
            g = cairo.LinearGradient(960, 470, ex, 470)
            g.add_color_stop_rgba(0, 1, 0.96, 0.8, 0.5 * power); g.add_color_stop_rgba(1, 1, 0.96, 0.8, 0)
            c.move_to(960, 440); c.line_to(ex, 300); c.line_to(ex, 640); c.line_to(960, 500); c.close_path(); c.set_source(g); c.fill()
    # pedestal
    c.rectangle(900, 720, 120, 170); col(c, '#2A2E36'); c.fill()
    lens(c, 960, 470, 340, 470, power, hue, gt)
    if light in ('lamp', 'lamp_place'):
        k = ease(lt / (d * 0.45)) if light == 'lamp_place' else 1
        ly = lerp(820, 500, k)
        lx = lerp(640, 960, k)
        rrect(c, lx - 18, ly, 36, 50, 6); col(c, '#3A3A3A'); c.fill()
        ellipse(c, lx, ly + 22, 6, 11); col(c, '#FFE6A0'); c.fill()
    if sh.get('clock'):
        circle(c, 1640, 220, 90); col(c, '#F2EEE2'); c.fill(); c.set_line_width(8); col(c, '#2A2A35'); circle(c, 1640, 220, 90); c.stroke()
        c.move_to(1640, 220); c.arc(1640, 220, 80, -PI / 2, -PI / 2 + 2 * PI * 4 / 12 * ease(lt / d)); c.close_path(); col(c, '#FFC93C', 0.7); c.fill()
        line(c, [(1640, 220), (1640 + 50 * math.sin(2 * PI * 4 / 12 * ease(lt / d)), 220 - 50 * math.cos(2 * PI * 4 / 12 * ease(lt / d)))], 7, '#2A2A35')
        text(c, "00h → 04h", 1640, 360, 40, '#FFFFFF', align='center', stroke=8)
    if sh.get('prop') == 'diary_open':
        c.rectangle(1300, 800, 300, 18); col(c, '#5A3E28'); c.fill()
        rrect(c, 1340, 760, 220, 46, 4); col(c, '#F2EEE2'); c.fill(); c.rectangle(1448, 760, 4, 46); col(c, '#8A8A8A'); c.fill()
    pose = sh.get('pose', 'stand')
    if pose == 'sit':
        rrect(c, 440, 800, 250, 130, 8); col(c, '#6A4A2E'); c.fill()
        c.rectangle(440, 840, 250, 6); col(c, '#4E3420'); c.fill()
        person(c, 530, 800, 1.8, gt, 'sit', sh.get('expr', 'neutral'))
    elif pose == 'clean':
        person(c, 690, 960, 2.0, gt, 'clean', sh.get('expr', 'neutral'))
    else:
        person(c, 560, 960, 2.0, gt, pose, sh.get('expr', 'neutral'))
    c.restore()
    if tod in ('night', 'storm') and power < 0.3:
        c.rectangle(0, 0, W, H); col(c, '#05081A', 0.35); c.fill()

# ------------------------------------------------------------------ stairs
def shot_stairs(c, sh, lt, d, gt):
    tod = sh.get('tod', 'night')
    night = tod in ('night', 'storm')
    c.rectangle(0, 0, W, H); col(c, '#2A2A33' if night else '#8E8478'); c.fill()
    g = cairo.LinearGradient(0, 0, W, 0)
    g.add_color_stop_rgba(0, 0, 0, 0, 0.55); g.add_color_stop_rgba(0.5, 0, 0, 0, 0); g.add_color_stop_rgba(1, 0, 0, 0, 0.55)
    c.rectangle(0, 0, W, H); c.set_source(g); c.fill()
    crawl = sh.get('pose') == 'crawl'
    speed = 60 if crawl else 180
    scroll = lt * speed
    stepc = '#4A4A55' if night else '#B8AE9E'
    for i in range(-4, 16):
        y = 1000 - i * 90 + (scroll % 90)
        x = 300 + i * 110 - (scroll % 90) * 110 / 90
        c.rectangle(x, y, 260, 22); col(c, stepc); c.fill()
        c.rectangle(x, y + 22, 260, 60); col(c, '#000000', 0.25); c.fill()
    line(c, [(250, 1150), (1900, -100)], 8, '#6A6A70')
    # window slit
    rrect(c, 1500, 160, 90, 220, 40); col(c, '#1A2240' if night else '#BFE0F0'); c.fill()
    pose = 'crawl' if crawl else 'climb'
    person(c, 840, 690, 1.6, gt, pose, 'sick' if crawl else 'determined')
    if night:
        glow(c, 920, 560, 420, '#FFC060', 0.35)
        c.rectangle(0, 0, W, H); col(c, '#05081A', 0.25); c.fill()
    # step counter
    n = int(min(112, lt / d * 112)) if not crawl else int(min(112, lt / d * 60))
    text(c, f"{n}/112", 1780, 1000 - 0, 48, '#FFFFFF', align='right', stroke=9)

# ------------------------------------------------------------------ rocks / fishing
def shot_rocks(c, sh, lt, d, gt):
    tod = sh.get('tod', 'day')
    c.save(); cam_push(c, lt, d, 0.04)
    sky(c, tod, 480, gt); sea(c, tod, gt, 480, 1.6)
    dk = DARK[tod]
    poly(c, [(0, 820), (200, 760), (520, 740), (900, 780), (1100, 860), (1200, H), (0, H)], '#000000', 0)
    c.move_to(0, 820); c.line_to(200, 760); c.line_to(520, 740); c.line_to(900, 780); c.line_to(1100, 860); c.line_to(1200, H); c.line_to(0, H); c.close_path()
    c.set_source_rgba(*lerp_hex('#5E5048', '#1E1C20', dk)); c.fill()
    for bx, by, br in ((250, 800, 90), (650, 790, 70), (950, 850, 60)):
        ellipse(c, bx, by, br, br * 0.35); c.set_source_rgba(*lerp_hex('#76645A', '#2A262A', dk)); c.fill()
    for i in range(6):
        ellipse(c, 1150 + i * 140, 900 + math.sin(gt * 2 + i) * 6, 90, 12); col(c, '#FFFFFF', 0.3); c.fill()
    pose = sh.get('pose', 'stand')
    if pose == 'stand':
        person(c, 640, 770, 1.6, gt, 'stand', sh.get('expr', 'neutral'))
        line(c, [(720, 700), (900, 560)], 5, '#5A4632')
    else:
        person(c, 640, 770, 1.6, gt, pose, sh.get('expr', 'neutral'), hold='bigfish' if sh.get('bigfish') else None)
        if pose == 'fish_catch':
            for i in range(8):
                a = i / 8 * 2 * PI + lt
                r = 140 + 30 * math.sin(lt * 4 + i)
                circle(c, 900 + math.cos(a) * r, 330 + math.sin(a) * r, 6); col(c, '#FFE08A', 0.7); c.fill()
    c.restore()

# ------------------------------------------------------------------ cistern
def shot_cistern(c, sh, lt, d, gt):
    tod = sh.get('tod', 'day')
    c.save(); cam_push(c, lt, d, 0.04)
    sky(c, tod, 520, gt); sea(c, tod, gt, 520, 1.5 if tod == 'storm' else 1)
    dk = DARK[tod]
    vgrad(c, 0, 780, W, 300, [(0, lerp_hex('#7A6A5E', '#26242A', dk)), (1, lerp_hex('#5E5048', '#18161A', dk))])
    st = sh.get('state')
    conc = lerp_hex('#B0AAA0', '#3E3E46', dk)
    c.rectangle(180, 560, 420, 240); c.set_source_rgba(*conc); c.fill()
    c.rectangle(180, 560, 420, 18); col(c, '#000000', 0.2); c.fill()
    text(c, "CISTERNA", 390, 700, 34, '#00000055'[:7], 'Inter Black', align='center', a=0.35)
    if st == 'broken':
        ellipse(c, 390, 566, 170, 14); col(c, '#2A4A5A'); c.fill()
        text(c, "SAL", 390, 520, 60, '#FFFFFF', align='center', stroke=10, a=ease(lt / 0.6))
        for i in range(10):
            k = (lt * 0.8 + i / 10) % 1
            circle(c, 220 + i * 40, 560 - math.sin(k * PI) * 160, 10); col(c, '#E8F2F4', 0.6 * (1 - k)); c.fill()
    else:
        rrect(c, 170, 540, 440, 28, 8); c.set_source_rgba(*lerp_hex('#8E887E', '#33333A', dk)); c.fill()
    if st == 'drum':
        c.save(); c.translate(1320, 760); c.rotate(PI / 2 * 0.95)
        rrect(c, -70, -100, 140, 200, 14); col(c, '#2F6F4F'); c.fill()
        for yy in (-50, 50):
            c.rectangle(-70, yy, 140, 8); col(c, '#24573E'); c.fill()
        c.restore()
        ellipse(c, 1150, 830, 150 + lt * 10, 26); col(c, '#1A1A1A', 0.75); c.fill()
    if st in ('collector', 'collector_fill'):
        for px in (820, 1460):
            c.rectangle(px, 380, 14, 420); col(c, '#4A4A50'); c.fill()
        c.move_to(820, 400); c.curve_to(1000, 420, 1080, 640, 1140, 690); c.curve_to(1200, 640, 1280, 420, 1460, 400); c.close_path()
        col(c, '#2F6FAF'); c.fill()
        rrect(c, 1090, 690, 100, 110, 10); col(c, '#C8C2B4'); c.fill()
        lvl = 0.25 + (0.7 * ease(lt / d) if st == 'collector_fill' else 0)
        c.rectangle(1096, 800 - 104 * lvl, 88, 104 * lvl - 6); col(c, '#5AA8E0'); c.fill()
        if st == 'collector_fill':
            for i in range(6):
                k = (lt * 2 + i / 6) % 1
                circle(c, 1140, 690 + k * 60, 6); col(c, '#9AD0F0', 0.8); c.fill()
    pose = sh.get('pose', 'stand')
    px = 700 if st in ('collector', 'collector_fill') else 900
    person(c, px, 830, 1.5, gt, pose, sh.get('expr', 'neutral'), facing=1 if st in ('collector', 'collector_fill', 'drum') else -1)
    rain(c, gt, sh.get('rain', 0.6 if tod == 'storm' else 0))
    c.restore()

# ------------------------------------------------------------------ face close-up
MOOD = {'storm': ('#10151E', '#2A3442'), 'night': ('#0A0F26', '#24305A'), 'day': ('#7FB4DE', '#D6EAF4'),
        'dusk': ('#3A2240', '#E08A52'), 'dawn': ('#3A3A66', '#F0A86A'), 'rainy': ('#4A5563', '#8C96A3')}

def shot_face(c, sh, lt, d, gt):
    a, b = MOOD.get(sh.get('mood', 'day'), MOOD['day'])
    vgrad(c, 0, 0, W, H, [(0, a), (1, b)])
    for i, (x, y, r, s) in enumerate(DUST[:24]):
        circle(c, x * W, (y * H - lt * 20 * s) % H, 30 + r * 90); col(c, '#FFFFFF', 0.04 + 0.04 * s); c.fill()
    who = sh.get('who')
    o = sh.get('_outfits', {}).get(who) or (DICO if who == 'dico' else KEEPER)
    z = 1 + 0.06 * ease(lt / d)
    c.save(); c.translate(W / 2 - 60, 700); c.scale(z, z)
    sc = 4.2
    c.save(); c.scale(sc, sc)
    rrect(c, -40, 20, 80, 120, 30); col(c, o['coat']); c.fill()
    head(c, 0, math.sin(gt * 1.8) * 1.2 - 30, gt, sh.get('expr', 'neutral'), o, look=0.6)
    c.restore(); c.restore()
    if who == 'gull':
        gull(c, 1480 + math.sin(gt) * 6, 620, 3.2, gt, perched=True)
    if sh.get('mood') == 'storm':
        rain(c, gt, 0.7)
        if 1.2 < lt < 1.5:
            c.rectangle(0, 0, W, H); col(c, '#DDE6FF', 0.25); c.fill()

# ------------------------------------------------------------------ cards
def card_bg(c, lt):
    vgrad(c, 0, 0, W, H, [(0, '#1E1528'), (1, '#120D1A')])
    c.set_line_width(1)
    for x in range(0, W, 50):
        c.move_to(x, 0); c.line_to(x, H)
    for y in range(0, H, 50):
        c.move_to(0, y); c.line_to(W, y)
    col(c, '#FF9A5A', 0.05); c.stroke()

COLS = {'blue': '#6EA8FF', 'orange': '#F5A623', 'cream': '#F3E6C8'}

def shot_card_math(c, sh, lt, d, gt):
    card_bg(c, lt)
    lines = []
    for l in sh.get('lines') or []:
        if isinstance(l, (list, tuple)) and l:
            lines.append((str(l[0]), l[1] if len(l) > 1 and l[1] in COLS else 'cream'))
        elif isinstance(l, (str, int, float)):
            lines.append((str(l), 'cream'))
    if not lines:
        return
    lines[-1] = (lines[-1][0], lines[-1][1] if lines[-1][1] != 'cream' or len(lines) == 1 else 'orange')
    n = len(lines)
    for i, (s, cl) in enumerate(lines):
        st = i * (d * 0.8) / n
        k = lt - st
        if k < 0:
            continue
        sc = back_out(k / 0.35)
        big = i == n - 1
        size = 130 if big else 82
        y = 330 + i * 170 + (30 if big else 0)
        c.save(); c.translate(W / 2, y); c.scale(sc, sc)
        text(c, s, 0, 0, size, COLS[cl], 'Montserrat', align='center', weight=1, a=ease(k / 0.2))
        c.restore()

def shot_card_list(c, sh, lt, d, gt):
    card_bg(c, lt)
    items = []
    for it in sh.get('items') or []:
        if isinstance(it, dict):
            it = [it.get('ico') or it.get('icon') or 'food', it.get('nome') or it.get('label') or '', it.get('valor') or it.get('value') or '']
        if isinstance(it, (list, tuple)):
            it = list(it) + ['', '', '']
            ic = str(it[0]); ic = {'agua': 'water', 'água': 'water', 'comida': 'food', 'pilha': 'battery', 'bateria': 'battery',
                                   'combustivel': 'can', 'combustível': 'can', 'fuel': 'can', 'diesel': 'can', 'saude': 'heart', 'saúde': 'heart'}.get(ic.lower(), ic)
            items.append((ic, str(it[1]).upper(), str(it[2])))
    items = items[-5:]
    if not items:
        return
    icons = ICONS
    y0 = 540 - (len(items) - 1) * 90
    for i, (ic, lab, val) in enumerate(items):
        new = i == len(items) - 1
        k = lt if new else 9
        sc = back_out(k / 0.4) if new else 1
        y = y0 + i * 180
        c.save(); c.translate(W / 2, y); c.scale(sc, sc)
        rrect(c, -520, -70, 1040, 140, 30); col(c, '#FFFFFF', 0.08); c.fill()
        icons.get(ic, icon_food)(c, -420, 0, 3.2)
        text(c, lab, -330, 24, 64, '#F3E6C8', 'Montserrat', weight=1)
        text(c, val, 480, 26, 76, '#FFC93C', 'Montserrat', align='right', weight=1)
        c.restore()

def shot_diary(c, sh, lt, d, gt):
    vgrad(c, 0, 0, W, H, [(0, '#3A2618'), (1, '#1E140C')])
    for i, (x, y, r, s) in enumerate(DUST[:14]):
        circle(c, x * W, y * H, 60 + r * 120); col(c, '#C88A3A', 0.12); c.fill()
    c.save(); c.translate(W / 2, H / 2 - 10); c.rotate(-0.025); z = 1 + 0.04 * ease(lt / d); c.scale(z, z)
    rrect(c, -560, -400, 1120, 780, 16); col(c, '#15151A'); c.fill()
    rrect(c, -540, -385, 530, 750, 6); col(c, '#F1EADA'); c.fill()
    rrect(c, 10, -385, 530, 750, 6); col(c, '#F1EADA'); c.fill()
    for k in range(13):
        yy = -320 + k * 54
        line(c, [(-520, yy), (-30, yy)], 2, '#A8B8E0', 0.8); line(c, [(30, yy), (520, yy)], 2, '#A8B8E0', 0.8)
    title = sh.get('title', '')
    lines = sh.get('lines')
    if isinstance(lines, str):
        lines = [lines]
    if not lines:   # sem texto do caderno: usa o trecho entre aspas da fala, ou o começo dela
        import re as _re
        m = _re.search(r'[“"]([^”"]{4,})[”"]', sh.get('t', ''))
        frase = m.group(1) if m else sh.get('t', '')
        lines, cur = [], ''
        for w in frase.split():
            if len(cur) + len(w) > 26:
                lines.append(cur); cur = w
            else:
                cur = (cur + ' ' + w).strip()
        lines.append(cur)
    lines = [str(l) for l in lines][:13]
    keep = int(sh.get('keep', 0) or 0)
    hl = sh.get('highlight')
    if title:
        ts = 52
        while ts > 30 and text_w(c, title, ts, 'Caveat', 1) > 480:
            ts -= 2
        text(c, title, -500, -335, ts, '#2A2A5A', 'Caveat', weight=1)
    allc = sum(len(l) for l in lines[keep:]) or 1
    done = (lt / (d * 0.8)) * allc
    acc = 0
    for i, l in enumerate(lines):
        xcol = -500 if i < 7 else 50
        yy = -266 + i * 54 + (0 if title else -54)
        if hl is not None and i in (hl, hl + 1) and (i == hl or lines[i].startswith('   ')):
            c.rectangle(xcol - 8, yy - 38, 480, 50); col(c, '#FFD84A', 0.55); c.fill()
        if i < keep:
            text(c, l, xcol, yy, 46, '#2A2A5A', 'Caveat')
            continue
        n = int(clamp(done - acc, 0, len(l)))
        acc += len(l)
        if n > 0:
            text(c, l[:n], xcol, yy, 46, '#2A2A5A', 'Caveat')
    c.restore()

def shot_lens_diagram(c, sh, lt, d, gt):
    card_bg(c, lt)
    # flame
    fx, fy = 420, 540
    glow(c, fx, fy, 90, '#FFC860', 0.9); ellipse(c, fx, fy, 14, 24); col(c, '#FFE6A0'); c.fill()
    text(c, "LUZ PEQUENA", fx, fy + 140, 40, '#F3E6C8', 'Montserrat', align='center', weight=1, a=ease(lt / 0.5))
    # lens
    lx = 860
    for k in range(7):
        h = 380 - k * 40
        c.move_to(lx + k * 10, fy - h / 2); c.curve_to(lx + 60 + k * 10, fy - h / 4, lx + 60 + k * 10, fy + h / 4, lx + k * 10, fy + h / 2)
        c.set_line_width(10); col(c, '#9FD8F0', 0.7); c.stroke()
    text(c, "LENTE", lx + 40, fy + 280, 40, '#6EA8FF', 'Montserrat', align='center', weight=1, a=ease((lt - d * 0.25) / 0.5))
    # rays in
    p = ease(lt / (d * 0.4))
    for k in range(-3, 4):
        ang = k * 0.17
        ex = fx + (lx - fx) * p
        line(c, [(fx, fy), (ex, fy + math.tan(ang) * (ex - fx))], 4, '#FFD27A', 0.8)
    p2 = ease((lt - d * 0.4) / (d * 0.4))
    if p2 > 0:
        for k in range(-3, 4):
            y = fy + k * 40
            line(c, [(lx + 70, y), (lx + 70 + 900 * p2, y)], 6, '#FFF2C0', 0.85)
        text(c, "KM DE ALCANCE", 1550, fy - 220, 48, '#F5A623', 'Montserrat', align='center', weight=1, a=ease((lt - d * 0.6) / 0.5))

def shot_sea_boat(c, sh, lt, d, gt):
    tod = sh.get('tod', 'storm')
    c.save(); cam_push(c, lt, d, 0.05)
    sky(c, tod, 500, gt); sea(c, tod, gt, 500, 3.0)
    turn = sh.get('turn')
    p = ease(lt / d)
    bx = lerp(700, 1000, p) if not turn else lerp(1000, 700, p)
    by = 700 + math.sin(gt * 1.6) * 30
    c.save()
    if turn:
        c.translate(bx, by); c.scale(1 if p < 0.3 else -1, 1); c.translate(-bx, -by)
    boat(c, 'fishing', bx, by, 1.6, gt, tod, blink=(gt % 1.2) < 0.6)
    c.restore()
    # big waves front
    for k in range(3):
        y0 = 800 + k * 90
        c.move_to(0, H)
        for x in range(0, W + 41, 40):
            c.line_to(x, y0 + math.sin(x * 0.006 + gt * (1.4 + k * 0.3) + k * 2) * (50 - k * 10))
        c.line_to(W, H); c.close_path(); col(c, ['#1E2C38', '#18242F', '#121C26'][k], 0.95); c.fill()
    # reef
    for rx, rr in ((1500, 120), (1680, 90), (1360, 70)):
        ellipse(c, rx, 860, rr, rr * 0.6); col(c, '#0E0E12'); c.fill()
        ellipse(c, rx, 830, rr * 1.2, 14); col(c, '#FFFFFF', 0.35 + 0.2 * math.sin(gt * 3 + rx)); c.fill()
    # beam sweeping over
    th = gt * 1.05
    a = max(0, math.sin(th)) ** 3
    if a > 0.02:
        g = cairo.LinearGradient(0, 0, W, 0)
        g.add_color_stop_rgba(0, 1, 0.95, 0.8, 0); g.add_color_stop_rgba(0.5, 1, 0.95, 0.8, 0.35 * a); g.add_color_stop_rgba(1, 1, 0.95, 0.8, 0)
        c.move_to(-200, 300); c.line_to(W + 200, 420); c.line_to(W + 200, 620); c.line_to(-200, 520); c.close_path(); c.set_source(g); c.fill()
    rain(c, gt, sh.get('rain', 1.0))
    c.restore()

def title_overlay(c, sh, lt):
    c.rectangle(0, 0, W, H); col(c, '#000000', 0.62); c.fill()
    k = back_out(lt / 0.5)
    tc = sh.get('meta', {}).get('title_card', ["", ""])
    c.save(); c.translate(W / 2, 440); c.scale(k, k)
    text(c, tc[0], 0, 0, 120 if len(tc[0]) < 20 else 96, '#FFFFFF', 'Inter Black', align='center', stroke=14)
    c.restore()
    k2 = back_out((lt - 0.5) / 0.5)
    if k2 > 0 and len(tc) > 1:
        c.save(); c.translate(W / 2, 580); c.scale(k2, k2)
        text(c, tc[1], 0, 0, 76, '#FFC93C', 'Inter Black', align='center', stroke=12)
        c.restore()

def end_overlay(c, sh, lt):
    e = sh.get('meta', {}).get('end_card', {"question": "E VOCÊ?", "a": "A", "b": "B"})
    c.rectangle(0, 0, W, H); col(c, '#000000', 0.5); c.fill()
    q = str(e['question']); size = 90
    while size > 56 and text_w(c, q, size, 'Inter Black') > W - 160:
        size -= 4
    if text_w(c, q, size, 'Inter Black') > W - 160:   # ainda grande: duas linhas
        ws = q.split(); meio = len(ws) // 2
        for k, ln in enumerate((' '.join(ws[:meio]), ' '.join(ws[meio:]))):
            text(c, ln, W / 2, 250 + k * 80, size, '#FFFFFF', 'Inter Black', align='center', stroke=10, a=ease(lt / 0.4))
    else:
        text(c, q, W / 2, 300, size, '#FFFFFF', 'Inter Black', align='center', stroke=12, a=ease(lt / 0.4))
    for i, (s_, hcol) in enumerate(((e['a'], '#FFC93C'), (e['b'], '#6EA8FF'))):
        k = back_out((lt - 0.6 - i * 0.5) / 0.4)
        if k <= 0:
            continue
        c.save(); c.translate(W / 2 + (-420 if i == 0 else 420), 520); c.scale(k, k)
        rrect(c, -380, -90, 760, 180, 30); col(c, '#FFFFFF', 0.12); c.fill_preserve(); c.set_line_width(5); col(c, hcol); c.stroke()
        size = 56
        while size > 30 and text_w(c, s_, size, 'Inter Black') > 700:
            size -= 3
        text(c, s_, 0, 20, size, hcol, 'Inter Black', align='center')
        c.restore()
    text(c, "COMENTA AÍ", W / 2, 760, 64, '#FFFFFF', 'Inter Black', align='center', stroke=10, a=ease((lt - 2) / 0.5))

def shot_title(c, sh, lt, d, gt):
    shot_ext(c, {'tod': 'night', 'beam': 'diesel', 'cam': 'wide'}, lt, d, gt)
    title_overlay(c, sh, lt)
    return
    c.rectangle(0, 0, W, H); col(c, '#000000', 0.45); c.fill()
    k = back_out(lt / 0.5)
    c.save(); c.translate(W / 2, 440); c.scale(k, k)
    tc = sh.get('meta', {}).get('title_card', ["PRESO NUM FAROL", "DO DIA 1 AO DIA 100"])
    text(c, tc[0], 0, 0, 120, '#FFFFFF', 'Inter Black', align='center', stroke=14)
    c.restore()
    k2 = back_out((lt - 0.5) / 0.5)
    if k2 > 0:
        c.save(); c.translate(W / 2, 580); c.scale(k2, k2)
        text(c, tc[1] if len(tc) > 1 else "", 0, 0, 76, '#FFC93C', 'Inter Black', align='center', stroke=12)
        c.restore()

def shot_end_card(c, sh, lt, d, gt):
    shot_ext(c, {'tod': 'night', 'beam': 'lamp', 'cam': 'wide'}, lt, d, gt)
    end_overlay(c, sh, lt)
    return
    c.rectangle(0, 0, W, H); col(c, '#000000', 0.5); c.fill()
    text(c, "NO DIA 63, VOCÊ...", W / 2, 300, 90, '#FFFFFF', 'Inter Black', align='center', stroke=12, a=ease(lt / 0.4))
    for i, (s, hcol) in enumerate((("LIGAVA O FAROL", '#FFC93C'), ("GUARDAVA O DIESEL", '#6EA8FF'))):
        k = back_out((lt - 0.6 - i * 0.5) / 0.4)
        if k <= 0:
            continue
        c.save(); c.translate(W / 2 + (-420 if i == 0 else 420), 520); c.scale(k, k)
        rrect(c, -360, -90, 720, 180, 30); col(c, '#FFFFFF', 0.12); c.fill_preserve(); c.set_line_width(5); col(c, hcol); c.stroke()
        text(c, s, 0, 22, 56, hcol, 'Inter Black', align='center')
        c.restore()
    text(c, "COMENTA AÍ 👇" if False else "COMENTA AÍ", W / 2, 760, 64, '#FFFFFF', 'Inter Black', align='center', stroke=10, a=ease((lt - 2) / 0.5))

SHOTS = {
    'ext': shot_ext, 'dock': shot_dock, 'room': shot_room, 'lantern': shot_lantern, 'stairs': shot_stairs,
    'rocks': shot_rocks, 'cistern': shot_cistern, 'face': shot_face, 'card_math': shot_card_math,
    'card_list': shot_card_list, 'diary': shot_diary, 'lens_diagram': shot_lens_diagram, 'sea_boat': shot_sea_boat,
    'title': shot_title, 'end_card': shot_end_card, 'itens': FX.shot_itens, 'tv': FX.shot_tv,
}
NO_HUD = {'title', 'end_card', 'lens_diagram', 'itens', 'tv'}

GUIDE = """Mundo 'farol' (faroleiro preso numa ilha de pedra no mar).
Planos (k) e parâmetros:
- ext: ilha com farol. tod (day|dawn|dusk|night|storm|green|rainy), cam (wide|sea|aerial), beam (diesel|lamp|off|fadeout), boat (supply_leave|supply_far|fishing_far|fishing_turn|fishing_blink|cargo_far|cargo_leave|rescue_arrive|rescue_leave|rescue_far), char (wave|stand_top|walk|stand_rock|stand_rock_back|wave_rock), rain (0-1), lightning (bool), bigwaves, megawave, reef, gull
- dock: cais de perto. tod, pose (stand|sit|wave|hug), expr, boat (supply_far|fishing_dock|fishing_leave|rescue_dock), fishermen (bool)
- room: casinha. tod, pose (stand|sit_table|radio|lie|lie_wake), expr, radio (smoke|dead), prop (paper|pantry|fish|diary|lamp|gull|window_empty|diary_write), rain
- lantern: sala da lente. tod, light (off|diesel|lamp|lamp_place|diesel_on|sos), pose (stand|sit|clean), expr, clock (bool), prop (diary_open), rain
- stairs: escada. tod, pose (climb|crawl)
- rocks: pescando. tod, pose (stand|fish|fish_catch), rod, fish, bigfish
- cistern: tod, state (broken|drum|collector|collector_fill), pose, expr, rain
- sea_boat: barco na tempestade perto do recife. tod, rain, turn (bool)
- lens_diagram: diagrama da lente
- face, card_math, card_list, diary, title, end_card (como no mundo apocalipse)
"""
GUIDE = GUIDE + '\n' + FX.GUIDE_FX
