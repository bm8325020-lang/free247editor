"""Shim mínimo do pycairo sobre o Canvas 2D (OffscreenCanvas), para rodar o motor do estúdio
dentro do Pyodide (navegador / WebView do Android). Cobre só o que o motor usa."""
import math
import js

FORMAT_ARGB32, FORMAT_RGB24 = 0, 1
FONT_SLANT_NORMAL = 0
FONT_WEIGHT_NORMAL, FONT_WEIGHT_BOLD = 0, 1
LINE_CAP_BUTT, LINE_CAP_ROUND, LINE_CAP_SQUARE = 0, 1, 2
LINE_JOIN_MITER, LINE_JOIN_ROUND, LINE_JOIN_BEVEL = 0, 1, 2
FILTER_BEST = 0
OPERATOR_OVER, OPERATOR_MULTIPLY, OPERATOR_HSL_SATURATION, OPERATOR_SCREEN, OPERATOR_ADD, OPERATOR_SOURCE = range(6)
_OPS = {OPERATOR_OVER: 'source-over', OPERATOR_MULTIPLY: 'multiply', OPERATOR_HSL_SATURATION: 'saturation',
        OPERATOR_SCREEN: 'screen', OPERATOR_ADD: 'lighter', OPERATOR_SOURCE: 'copy'}
_CAPS = ['butt', 'round', 'square']
_JOINS = ['miter', 'round', 'bevel']


SCALE = 1.0      # resolução de saída / resolução do motor (1.0 = 1080p, 2/3 = 720p)
_CSSC = {}

def _css(r, g, b, a=1.0):
    k = (r, g, b, a)
    v = _CSSC.get(k)
    if v is None:
        if len(_CSSC) > 50000:
            _CSSC.clear()
        v = _CSSC[k] = _css0(r, g, b, a)
    return v

def _css0(r, g, b, a):
    return f'rgba({int(max(0, min(1, r)) * 255 + .5)},{int(max(0, min(1, g)) * 255 + .5)},{int(max(0, min(1, b)) * 255 + .5)},{max(0.0, min(1.0, a)):.4f})'


class ImageSurface:
    def __init__(self, fmt, w, h, canvas=None):
        self.fmt, self.w, self.h = fmt, w, h
        self.cv = canvas if canvas is not None else js.OffscreenCanvas.new(max(1, round(w * SCALE)), max(1, round(h * SCALE)))

    def flush(self):
        pass

    def get_width(self):
        return self.w

    def get_height(self):
        return self.h


class _Pattern:
    is_surf = False
    def set_filter(self, f):
        pass


class LinearGradient(_Pattern):
    def __init__(self, x0, y0, x1, y1):
        self.args = ('L', x0, y0, x1, y1); self.stops = []

    def add_color_stop_rgba(self, o, r, g, b, a=1.0):
        self.stops.append((o, _css(r, g, b, a)))

    def add_color_stop_rgb(self, o, r, g, b):
        self.stops.append((o, _css(r, g, b)))


class RadialGradient(LinearGradient):
    def __init__(self, cx0, cy0, r0, cx1, cy1, r1):
        self.args = ('R', cx0, cy0, r0, cx1, cy1, r1); self.stops = []


class SurfacePattern(_Pattern):
    is_surf = True
    def __init__(self, surf, x=0, y=0):
        self.surf, self.x, self.y = surf, x, y


class _Ext:
    def __init__(self, xb, yb, w, h, xa, ya=0.0):
        self.x_bearing, self.y_bearing, self.width, self.height, self.x_advance, self.y_advance = xb, yb, w, h, xa, ya

    def __iter__(self):
        return iter((self.x_bearing, self.y_bearing, self.width, self.height, self.x_advance, self.y_advance))


_GPOOL = {}


class Context:
    def __init__(self, surf):
        self.surf = surf
        self.x = surf.cv.getContext('2d')
        self._stack = []
        self._st = {'src': None, 'font': ('sans-serif', 0, 10.0)}
        self._pt = None          # ponto atual (espaço do usuário)
        self._sub = False        # new_sub_path pendente
        self._texts = []         # text_path pendentes: (s, x, y)
        self._groups = []
        self.x.lineWidth = 2.0
        if SCALE != 1.0:
            self.x.setTransform(SCALE, 0, 0, SCALE, 0, 0)

    # --- estado ---
    def save(self):
        self.x.save(); self._stack.append(dict(self._st))

    def restore(self):
        self.x.restore()
        if self._stack:
            self._st = self._stack.pop()

    def translate(self, a, b):
        self.x.translate(a, b)

    def scale(self, a, b):
        self.x.scale(a, b)

    def rotate(self, a):
        self.x.rotate(a)

    def set_line_width(self, w):
        self.x.lineWidth = w

    def get_target(self):
        return self.surf

    def set_dash(self, dashes, offset=0):
        # canvas 2D: setLineDash precisa de um array JS
        from pyodide.ffi import to_js
        self.x.setLineDash(to_js([float(d) for d in dashes]))
        self.x.lineDashOffset = offset

    def set_line_cap(self, v):
        self.x.lineCap = _CAPS[v]

    def set_line_join(self, v):
        self.x.lineJoin = _JOINS[v]

    def set_operator(self, op):
        self.x.globalCompositeOperation = _OPS.get(op, 'source-over')

    # --- fonte ---
    def set_source_rgba(self, r, g, b, a=1.0):
        self._st['src'] = None
        s = _css(r, g, b, a); self.x.fillStyle = s; self.x.strokeStyle = s

    def set_source_rgb(self, r, g, b):
        self.set_source_rgba(r, g, b, 1.0)

    def set_source(self, p):
        self._st['src'] = p
        if p.is_surf:
            return
        a = p.args
        g = self.x.createLinearGradient(*a[1:]) if a[0] == 'L' else self.x.createRadialGradient(*a[1:])
        for o, c in p.stops:
            g.addColorStop(max(0.0, min(1.0, o)), c)
        self.x.fillStyle = g; self.x.strokeStyle = g

    def set_source_surface(self, surf, x=0, y=0):
        self._st['src'] = SurfacePattern(surf, x, y)

    def get_source(self):
        return self._st['src'] or _Pattern()

    # --- caminho ---
    def _end(self):
        self.x.beginPath(); self._pt = None; self._texts = []

    def new_path(self):
        self._end()

    def move_to(self, x, y):
        self.x.moveTo(x, y); self._pt = (x, y)

    def line_to(self, x, y):
        if self._pt is None:
            self.x.moveTo(x, y)
        else:
            self.x.lineTo(x, y)
        self._pt = (x, y)

    def rel_line_to(self, dx, dy):
        px, py = self._pt or (0, 0); self.line_to(px + dx, py + dy)

    def curve_to(self, a, b, c, d, e, f):
        if self._pt is None:
            self.x.moveTo(a, b)
        self.x.bezierCurveTo(a, b, c, d, e, f); self._pt = (e, f)

    def rectangle(self, x, y, w, h):
        self.x.rect(x, y, w, h); self._pt = (x, y)

    def arc(self, cx, cy, r, a1, a2, ccw=False):
        r = abs(r)
        if self._sub or self._pt is None:
            self.x.moveTo(cx + r * math.cos(a1), cy + r * math.sin(a1)); self._sub = False
        if not ccw:
            while a2 < a1:
                a2 += 2 * math.pi
        self.x.arc(cx, cy, r, a1, a2, ccw)
        self._pt = (cx + r * math.cos(a2), cy + r * math.sin(a2))

    def arc_negative(self, cx, cy, r, a1, a2):
        while a2 > a1:
            a2 -= 2 * math.pi
        self.arc(cx, cy, r, a1, a2, True)

    def new_sub_path(self):
        self._sub = True

    def close_path(self):
        self.x.closePath()

    def get_current_point(self):
        return self._pt or (0.0, 0.0)

    # --- pintura ---
    def _surface_fill(self, fill_path):
        p = self._st['src']
        if fill_path:
            self.x.save(); self.x.clip()
        self.x.drawImage(p.surf.cv, p.x, p.y, p.surf.w, p.surf.h)
        if fill_path:
            self.x.restore()

    def _do_fill(self):
        if (self._st['src'] is not None and self._st['src'].is_surf):
            self._surface_fill(True)
        else:
            self.x.fill()
        for s, tx, ty in self._texts:
            self.x.fillText(s, tx, ty)

    def _do_stroke(self):
        self.x.stroke()
        for s, tx, ty in self._texts:
            self.x.strokeText(s, tx, ty)

    def fill(self):
        self._do_fill(); self._end()

    def fill_preserve(self):
        self._do_fill()

    def stroke(self):
        self._do_stroke(); self._end()

    def stroke_preserve(self):
        self._do_stroke()

    def clip(self):
        self.x.clip(); self._end()

    def paint(self):
        if (self._st['src'] is not None and self._st['src'].is_surf):
            self._surface_fill(False)
        else:
            self.x.fillRect(-20000, -20000, 40000, 40000)

    def paint_with_alpha(self, a):
        ga = self.x.globalAlpha; self.x.globalAlpha = ga * a
        self.paint(); self.x.globalAlpha = ga

    def push_group(self):
        m = self.x.getTransform()
        pool = _GPOOL.setdefault((self.surf.cv.width, self.surf.cv.height), [])
        if pool:
            cv, nx = pool.pop()
            nx.setTransform(1, 0, 0, 1, 0, 0); nx.globalAlpha = 1; nx.globalCompositeOperation = 'source-over'
            nx.clearRect(0, 0, cv.width, cv.height)
        else:
            cv = js.OffscreenCanvas.new(self.surf.cv.width, self.surf.cv.height); nx = cv.getContext('2d')
        nx.setTransform(m)
        for k in ('lineWidth', 'lineJoin', 'lineCap', 'fillStyle', 'strokeStyle', 'font', 'textBaseline'):
            setattr(nx, k, getattr(self.x, k))
        self._groups.append((self.x, cv, nx))
        self.x = nx; self.x.beginPath()

    def pop_group_to_source(self):
        old, cv, nx = self._groups.pop()
        self.x = old; self._end()
        surf = ImageSurface(FORMAT_ARGB32, self.surf.w, self.surf.h, cv)
        surf._pool = (cv, nx)
        # o grupo foi desenhado em coordenadas de dispositivo: compensa a matriz atual
        self.x.save(); self.x.setTransform(1, 0, 0, 1, 0, 0)
        self._st['src'] = SurfacePattern(surf, 0, 0)
        self._group_pending = True

    # --- texto ---
    def select_font_face(self, family, slant=0, weight=0):
        self._st['font'] = (family, weight, self._st['font'][2]); self._apply_font()

    def set_font_size(self, s):
        f = self._st['font']; self._st['font'] = (f[0], f[1], s); self._apply_font()

    def _apply_font(self):
        fam, w, s = self._st['font']
        self.x.font = f'{"bold " if w else ""}{s:.2f}px "{fam}"'
        self.x.textBaseline = 'alphabetic'

    def text_extents(self, s):
        m = self.x.measureText(s)
        asc, desc = m.actualBoundingBoxAscent, m.actualBoundingBoxDescent
        l, r = m.actualBoundingBoxLeft, m.actualBoundingBoxRight
        return _Ext(-l, -asc, l + r, asc + desc, m.width)

    def show_text(self, s):
        px, py = self._pt or (0, 0)
        self.x.fillText(s, px, py)
        self._pt = (px + self.x.measureText(s).width, py)

    def text_path(self, s):
        px, py = self._pt or (0, 0)
        self._texts.append((s, px, py))
        self._pt = (px + self.x.measureText(s).width, py)


# pop_group_to_source + paint_with_alpha: termina a composição do grupo
_orig_pwa = Context.paint_with_alpha
def _pwa(self, a):
    if getattr(self, '_group_pending', False):
        p = self._st['src']
        ga = self.x.globalAlpha; self.x.globalAlpha = ga * a
        self.x.drawImage(p.surf.cv, 0, 0)
        self.x.globalAlpha = ga
        _GPOOL.setdefault((p.surf.cv.width, p.surf.cv.height), []).append(p.surf._pool)
        self.x.restore(); self._group_pending = False; self._st['src'] = None
        return
    _orig_pwa(self, a)
Context.paint_with_alpha = _pwa
