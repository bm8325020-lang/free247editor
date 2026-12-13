"""Miniaturas 1280x720 dos vídeos longos.  python3 studio/thumb.py"""
import sys, os, math, cairo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine import *
import worlds

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def scene(world, k, params, t=3.0):
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); c = cairo.Context(surf)
    sh = dict(params, k=k, i=0, start=0, lead=0, vdur=5, dur=8, hud=(1, 0, 0, 0), meta={})
    world.SHOTS[k](c, sh, t, 8, t)
    surf.flush(); return surf

def boost(c, a=0.25):
    # contraste: escurece bordas
    g = cairo.RadialGradient(W / 2, H / 2, H * 0.3, W / 2, H / 2, W * 0.7)
    g.add_color_stop_rgba(0, 0, 0, 0, 0); g.add_color_stop_rgba(1, 0, 0, 0, 0.6)
    c.set_source(g); c.paint()

def big(c, s, x, y, size, h, stroke=22):
    text(c, s, x, y, size, h, 'Inter Black', stroke=stroke, stroke_h='#0B0B10')

def make(name, world, k, params, lines, num_col, face, out):
    w = worlds.get(world)
    bg = scene(w, k, params)
    surf = cairo.ImageSurface(cairo.FORMAT_RGB24, W, H); c = cairo.Context(surf)
    c.set_source_surface(bg, 0, 0); c.paint()
    # leve saturação/contraste: camada escura embaixo-esquerda pro texto
    g = cairo.LinearGradient(0, 0, W * 0.65, 0)
    g.add_color_stop_rgba(0, 0, 0, 0, 0.78); g.add_color_stop_rgba(1, 0, 0, 0, 0)
    c.set_source(g); c.paint()
    boost(c)
    # rosto grande à direita
    if face:
        c.save(); c.translate(1500, 620); c.scale(3.1, 3.1)
        person(c, 0, 120, 1.0, 1.0, pose='stand', expr=face['expr'], o=face['o'])
        c.restore()
    # texto
    (l1, s1, c1), (l2, s2, c2), (l3, s3, c3) = lines
    big(c, l1, 70, 330, s1, c1)
    big(c, l2, 70, 590, s2, c2, 26)
    big(c, l3, 70, 800, s3, c3)
    surf.flush()
    # reduz pra 1280x720
    o = cairo.ImageSurface(cairo.FORMAT_RGB24, 1280, 720); oc = cairo.Context(o)
    oc.scale(1280 / W, 720 / H); oc.set_source_surface(surf, 0, 0)
    oc.get_source().set_filter(cairo.FILTER_BEST); oc.paint()
    p = os.path.join(ROOT, 'outbox', out); o.write_to_png(p); return p

if __name__ == '__main__':
    import scenes_apoc as A, scenes_farol as F
    if len(sys.argv) > 1 and sys.argv[1] == 'acao':
        print(make('a2', 'apocalipse', 'backdoor', dict(zombie_hands=True, shake=1.0, tod='night'),
             [('100 DIAS', 190, '#FFD54A'), ('NÃO ABRA', 150, '#FFFFFF'), ('A PORTA', 190, '#FF4A3D')],
             None, None, 'thumb-apocalipse-acao.png'))
        print(make('f2', 'farol', 'sea_boat', dict(tod='storm', rain=1.0, lightning=True),
             [('100 DIAS', 190, '#FFD54A'), ('LIGO O', 150, '#FFFFFF'), ('FAROL?', 190, '#FF6A3D')],
             None, None, 'thumb-farol-acao.png'))
        sys.exit()
    print(make('apoc', 'apocalipse', 'street', dict(cam='wide', tod='dusk', zombies=16),
         [('100 DIAS', 210, '#FFD54A'), ('PRESO NO', 120, '#FFFFFF'), ('MERCADO', 150, '#FF4A3D')],
         None, dict(expr='scared', o=A.HERO), 'thumb-apocalipse.png'))
    print(make('farol', 'farol', 'ext', dict(tod='storm', rain=1.0, lightning=True),
         [('100 DIAS', 210, '#FFD54A'), ('ESQUECIDO NUM', 100, '#FFFFFF'), ('FAROL', 190, '#FF6A3D')],
         None, dict(expr='scared', o=F.KEEPER), 'thumb-farol.png'))
