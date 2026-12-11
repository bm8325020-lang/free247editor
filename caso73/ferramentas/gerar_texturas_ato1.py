# Texturas do Ato 1 (espelho embacado, cortina do box, rasgo do sofa,
# caixa de pizza, etiqueta da fita). Pixeladas, estilo PS1.
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "texturas")
rng = np.random.default_rng(1973)


def salvar(nome, arr, alfa=None):
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    if alfa is not None:
        a = np.clip(alfa, 0, 255).astype(np.uint8)
        img = Image.fromarray(np.dstack([arr, a]), "RGBA")
    else:
        img = Image.fromarray(arr, "RGB")
    img.save(os.path.join(OUT, nome + ".png"))


# --- espelho embacado (48x64): vapor claro, borda de ferrugem, risco de dedo
def espelho(escrita):
    h, w = 64, 48
    a = np.zeros((h, w, 3)) + [150, 158, 160]
    a += rng.normal(0, 7, (h, w, 1))
    yy, xx = np.mgrid[0:h, 0:w]
    # gotas escorrendo
    for _ in range(9):
        x = rng.integers(2, w - 2)
        y0 = rng.integers(0, h // 2)
        comp = rng.integers(8, 30)
        a[y0:y0 + comp, x] -= 55
    # risco de dedo de cima a baixo (vidro limpo = escuro)
    for y in range(h):
        x = int(23 + 3 * np.sin(y / 9.0))
        a[y, x - 2:x + 2] = [28, 30, 34]
    if escrita:
        img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
        d = ImageDraw.Draw(img)
        # "SAI" escrito com o dedo, torto
        pts_s = [(9, 14), (4, 12), (3, 17), (8, 21), (9, 26), (3, 27)]
        d.line(pts_s, fill=(30, 32, 36), width=2)
        d.line([(31, 27), (35, 12), (39, 27)], fill=(30, 32, 36), width=2)
        d.line([(33, 21), (38, 21)], fill=(30, 32, 36), width=2)
        d.line([(44, 12), (44, 28)], fill=(30, 32, 36), width=2)
        a = np.array(img).astype(float)
    # moldura enferrujada
    a[:2, :] = a[-2:, :] = [110, 72, 40]
    a[:, :2] = a[:, -2:] = [110, 72, 40]
    salvar("espelho_sai" if escrita else "espelho", a)


espelho(False)
espelho(True)

# --- cortina do box florida (64x64), repetivel
S = 64
a = np.zeros((S, S, 3)) + [214, 200, 150]
yy, xx = np.mgrid[0:S, 0:S]
for (cy, cx) in [(12, 14), (44, 46), (40, 10), (16, 48)]:
    d = np.sqrt((yy - cy) ** 2 + (xx - cx) ** 2)
    for k in range(5):
        ang = k * 2 * np.pi / 5
        py, px = cy + 5 * np.sin(ang), cx + 5 * np.cos(ang)
        dp = np.sqrt((yy - py) ** 2 + (xx - px) ** 2)
        a[dp < 3.6] = [196, 98, 44]
    a[d < 2.4] = [120, 70, 30]
# dobras verticais da cortina
for x in range(S):
    a[:, x] *= 0.86 + 0.14 * np.cos(x / S * 2 * np.pi * 4)
a += rng.normal(0, 4, (S, S, 1))
salvar("cortina", a)

# --- rasgo no sofa (64x32, com alfa): corte escuro com espuma amarela
h, w = 32, 64
a = np.zeros((h, w, 3))
alfa = np.zeros((h, w))
for x in range(4, 60):
    y = int(16 + 6 * np.sin(x / 12.0) + (x - 32) * 0.12)
    larg = int(2 + 3 * np.sin(np.pi * (x - 4) / 56))
    alfa[y - larg - 1:y + larg + 2, x] = 255
    a[y - larg - 1:y + larg + 2, x] = [200, 178, 110]   # espuma
    a[y - larg + 1:y + larg, x] = [14, 8, 8]            # fundo do corte
salvar("rasgo", a, alfa)

# --- tampa da caixa de pizza (64x64)
img = Image.new("RGB", (64, 64), (196, 170, 130))
d = ImageDraw.Draw(img)
d.rectangle([3, 3, 60, 60], outline=(150, 120, 86))
d.ellipse([16, 10, 48, 42], outline=(170, 40, 30), width=3)
d.rectangle([12, 46, 52, 54], fill=(170, 40, 30))
arr = np.array(img).astype(float) + rng.normal(0, 5, (64, 64, 1))
salvar("pizza", arr)

# --- etiqueta da fita cassete (64x40)
img = Image.new("RGB", (64, 40), (40, 38, 36))
d = ImageDraw.Draw(img)
d.rectangle([4, 4, 59, 22], fill=(216, 206, 180))
d.line([(8, 10), (54, 10)], fill=(60, 50, 120), width=1)
d.text((8, 11), "27/04/73", fill=(40, 40, 110))
d.ellipse([14, 26, 24, 36], outline=(140, 140, 140))
d.ellipse([40, 26, 50, 36], outline=(140, 140, 140))
salvar("fita", np.array(img).astype(float))
print("ok")
