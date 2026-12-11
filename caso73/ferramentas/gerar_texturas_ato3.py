# Texturas do Ato 3 e dos finais: a foto de 1973 (familia na frente da casa,
# com a figura alta na janela) e telhas/madeira do forro. Pixeladas, estilo PS1.
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "texturas")
rng = np.random.default_rng(73)


def foto1973():
    """Foto sepia 160x120: casa terrea, 4 pessoas no portao, figura alta na janela."""
    w, h = 160, 120
    im = Image.new("RGB", (w, h), (196, 178, 140))
    d = ImageDraw.Draw(im)
    # ceu e chao
    d.rectangle([0, 0, w, 40], fill=(214, 200, 165))
    d.rectangle([0, 92, w, h], fill=(150, 130, 98))
    # casa: fachada, telhado, porta, janela da sala
    d.rectangle([22, 38, 138, 96], fill=(176, 158, 122))
    d.polygon([(14, 40), (80, 18), (146, 40)], fill=(112, 88, 64))
    d.rectangle([40, 58, 56, 96], fill=(92, 72, 54))
    d.rectangle([84, 52, 122, 78], fill=(58, 48, 38))
    for x in range(88, 122, 6):
        d.line([(x, 52), (x, 78)], fill=(120, 104, 80))
    # a figura alta e magra dentro da janela (cabeca torta, bracos longos)
    d.rectangle([101, 54, 106, 78], fill=(22, 18, 14))
    d.ellipse([99, 50, 107, 58], fill=(22, 18, 14))
    d.line([(101, 60), (96, 77)], fill=(22, 18, 14), width=2)
    d.line([(106, 60), (112, 77)], fill=(22, 18, 14), width=2)
    # muro e portao
    d.rectangle([0, 86, w, 98], fill=(160, 142, 108))
    d.rectangle([30, 82, 66, 104], outline=(70, 58, 44))
    # a familia (4 pessoas, a menina no meio)
    for i, (x, alt) in enumerate([(36, 30), (48, 26), (58, 18), (68, 31)]):
        top = 104 - alt
        d.ellipse([x - 3, top - 6, x + 3, top], fill=(70, 56, 42))
        d.rectangle([x - 4, top, x + 4, 104], fill=(84 + i * 8, 66, 50))
    a = np.asarray(im).astype(float)
    # grao, vinheta e manchas de foto velha
    a += rng.normal(0, 9, (h, w, 1))
    yy, xx = np.mgrid[0:h, 0:w]
    v = ((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2
    a *= (1 - 0.45 * np.clip(v - 0.3, 0, 1))[..., None]
    for _ in range(6):
        cx, cy, r = rng.integers(0, w), rng.integers(0, h), rng.integers(3, 9)
        m = (xx - cx) ** 2 + (yy - cy) ** 2 < r * r
        a[m] = a[m] * 0.8 + 40
    # borda branca de foto
    out = np.zeros((h + 12, w + 12, 3)) + [228, 220, 200]
    out[6:-6, 6:-6] = a
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "foto1973.png"))


def telha():
    """Telha de barro por dentro (32x32)."""
    h, w = 32, 32
    a = np.zeros((h, w, 3)) + [120, 62, 40]
    a += rng.normal(0, 10, (h, w, 1))
    for y in range(0, h, 8):
        a[y:y + 1] *= 0.5
    for x in range(0, w, 16):
        a[:, x:x + 1] *= 0.6
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "telha.png"))


if __name__ == "__main__":
    foto1973()
    telha()
    print("ok")
