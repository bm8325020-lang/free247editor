"""Imagens das descobertas (mesmo estilo da foto1973 de gerar_texturas_ato3.py):
foto_familia_1..3 (a foto da sala que muda a cada ato) e calendario1973."""
import os
import numpy as np
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "texturas")
W, H = 160, 120


def envelhecer(im, semente):
    rng = np.random.default_rng(semente)
    h, w = im.size[1], im.size[0]
    a = np.asarray(im).astype(float)
    a += rng.normal(0, 9, (h, w, 1))
    yy, xx = np.mgrid[0:h, 0:w]
    v = ((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2
    a *= (1 - 0.45 * np.clip(v - 0.3, 0, 1))[..., None]
    for _ in range(6):
        cx, cy, r = rng.integers(0, w), rng.integers(0, h), rng.integers(3, 9)
        m = (xx - cx) ** 2 + (yy - cy) ** 2 < r * r
        a[m] = a[m] * 0.8 + 40
    out = np.zeros((h + 12, w + 12, 3)) + [228, 220, 200]
    out[6:-6, 6:-6] = a
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def pessoa(d, x, alt, base, cor):
    top = base - alt
    d.ellipse([x - 4, top - 8, x + 4, top], fill=(70, 56, 42))
    d.rectangle([x - 6, top, x + 6, base], fill=cor)


def figura(d, x, base, alt, larg=3, c=(20, 16, 12)):
    """A coisa: alta, fina, cabeca torta, bracos ate o joelho."""
    top = base - alt
    d.rectangle([x - larg, top + 8, x + larg, base], fill=c)
    d.ellipse([x - 4, top, x + 5, top + 9], fill=c)
    d.line([(x - larg, top + 12), (x - larg - 5, base - 10)], fill=c, width=2)
    d.line([(x + larg, top + 12), (x + larg + 5, base - 10)], fill=c, width=2)


def foto_familia(versao):
    """Retrato dentro da sala: pai, mae, menino e a menina (Ana) no sofa; porta da cozinha ao fundo."""
    im = Image.new("RGB", (W, H), (190, 172, 136))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, W, 70], fill=(176, 160, 126))            # parede
    d.rectangle([0, 70, W, H], fill=(140, 118, 88))             # chao
    d.rectangle([112, 20, 140, 78], fill=(70, 58, 44))          # porta da cozinha (escura)
    d.rectangle([18, 72, 100, 92], fill=(120, 72, 58))          # sofa
    d.rectangle([14, 64, 104, 76], fill=(110, 64, 52))
    pessoa(d, 30, 44, 92, (92, 74, 58))    # pai, de pe
    pessoa(d, 50, 30, 86, (128, 84, 72))   # mae, sentada
    pessoa(d, 68, 22, 86, (84, 90, 70))    # menino
    pessoa(d, 86, 20, 86, (150, 120, 100)) # a menina
    if versao >= 2:
        # alguem parado no escuro da porta da cozinha (quase nao se ve)
        figura(d, 126, 78, 54, c=(50, 41, 31))
    if versao >= 3:
        # agora atras da menina, curvada, o rosto acima da cabeca dela
        im2 = Image.new("RGB", (W, H))
        im2.paste(im)
        d = ImageDraw.Draw(im)
        d.rectangle([112, 20, 140, 78], fill=(70, 58, 44))      # a porta vazia de novo
        figura(d, 94, 86, 66, 4)
        pessoa(d, 86, 20, 86, (150, 120, 100))                  # a menina na frente dela
    envelhecer(im, 73 + versao * 0).save(os.path.join(OUT, f"foto_familia_{versao}.png"))


def calendario():
    """Calendario de parede, maio de 1973: os dias 12 riscados, o 15 circulado."""
    w, h = 120, 150
    im = Image.new("RGB", (w, h), (226, 216, 190))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w, 44], fill=(160, 60, 48))               # figura do topo (vermelha)
    d.rectangle([10, 8, 110, 38], fill=(190, 150, 110))
    d.text((34, 48), "MAIO 1973", fill=(60, 40, 30))
    for i in range(7):
        d.text((8 + i * 15, 62), "DSTQQSS"[i], fill=(120, 40, 30))
    dia = 1
    col = 2   # maio de 1973 comecou numa terca
    lin = 0
    while dia <= 31:
        x, y = 8 + col * 15, 76 + lin * 13
        d.text((x, y), str(dia), fill=(40, 30, 24))
        if dia == 12:
            d.line([(x - 2, y - 1), (x + 12, y + 10)], fill=(20, 16, 14), width=2)
            d.line([(x + 12, y - 1), (x - 2, y + 10)], fill=(20, 16, 14), width=2)
        if dia == 15:
            d.ellipse([x - 4, y - 3, x + 14, y + 12], outline=(150, 30, 24), width=2)
        dia += 1
        col += 1
        if col == 7:
            col = 0
            lin += 1
    d.text((26, 140), "MUDANCA", fill=(150, 30, 24))
    rng = np.random.default_rng(15)
    a = np.asarray(im).astype(float) + rng.normal(0, 7, (h, w, 1))
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "calendario1973.png"))


if __name__ == "__main__":
    for v in (1, 2, 3):
        foto_familia(v)
    calendario()
    print("ok")
