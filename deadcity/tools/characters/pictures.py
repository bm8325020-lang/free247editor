"""City surfaces as text: CC0 photos (ambientCG facades, Poly Haven ground) cut down and packed like the bodies.  pictures.py PH_DIR SRC_DIR OUT"""
import sys, json, base64
from PIL import Image, ImageEnhance
ph, src, out = sys.argv[1:4]
def cut(path, box, size, light=1.0, color=1.0):
    im = Image.open(path).convert('RGB'); im = im.crop(box) if box else im
    im = im.resize((size, size), Image.LANCZOS); return ImageEnhance.Color(ImageEnhance.Brightness(im).enhance(light)).enhance(color)
P = {
    'brickblock': cut(f'{ph}/Facade018A/Facade018A_1K-JPG_Color.jpg', (0, 0, 512, 512), 512, .95, .9),
    'pillars': cut(f'{ph}/Facade020A/Facade020A_1K-JPG_Color.jpg', None, 512, 1.05, .9),
    'office': cut(f'{ph}/Facade019A/Facade019A_1K-JPG_Color.jpg', None, 512, 1.1, .85),
    'tower': cut(f'{ph}/Facade022A/Facade022A_1K-JPG_Color.jpg', (0, 0, 512, 512), 256, 1.15, .9),
    'asphalt': cut(f'{src}/asphalt_02_diff.jpg', None, 256, 1.0, .8), 'pavement': cut(f'{src}/pavement_diff.jpg', None, 256, 1.0, .8),
    'plaster': cut(f'{src}/crackwall_diff.jpg', None, 256, 1.0, .8), 'brick': cut(f'{src}/brick_diff.jpg', None, 256, 1.0, .85),
}
res = {}
for n, im in P.items():
    q = im.quantize(200, Image.MEDIANCUT, dither=Image.FLOYDSTEINBERG); pal = bytes((q.getpalette()[:600] + [0]*600)[:600]); raw = q.tobytes(); w, h = im.size
    res[n] = dict(w=w, h=h, pal=base64.b64encode(pal).decode(), strips=[base64.b64encode(raw[i:i+131072]).decode() for i in range(0, len(raw), 131072)])
json.dump(res, open(out, 'w')); print('KB', len(json.dumps(res))//1024)
S = Image.new('RGB', (256*len(P), 256))
for i, im in enumerate(P.values()): S.paste(im.resize((256, 256)), (i*256, 0))
S.save('/tmp/claude-0/s/475222743039/scratchpad/ph/pics.png')
