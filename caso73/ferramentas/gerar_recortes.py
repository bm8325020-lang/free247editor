"""Gera os 5 recortes de jornal de 1973 (texturas/recorte1..5.png).
Jornal ficticio; nomes alterados, como no resto do jogo."""
import random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

FONTE_T = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
FONTE_C = "/usr/share/fonts/truetype/liberation/LiberationSerif-Italic.ttf"

RECORTES = [
    ("CHUVA DE PEDRAS\nNA VILA ESPERANÇA", "12 abr. 1973"),
    ("FOGO SURGE SOZINHO\nEM ROUPAS DE FAMÍLIA", "19 abr. 1973"),
    ("MENINA SERIA O\nCENTRO DOS FENÔMENOS", "24 abr. 1973"),
    ("PADRE VISITA A CASA\nE SAI SEM FALAR", "2 mai. 1973"),
    ("FAMÍLIA ABANDONA\nA CASA DA RUA 7", "15 mai. 1973"),
]

W, H = 224, 260
for i, (titulo, data) in enumerate(RECORTES, 1):
    rnd = random.Random(i * 73)
    img = Image.new("RGB", (W, H), (214, 199, 160))
    px = img.load()
    for y in range(H):
        for x in range(W):
            r, g, b = px[x, y]
            n = rnd.randint(-14, 8)
            px[x, y] = (r + n, g + n, b + n - 4)
    d = ImageDraw.Draw(img)
    d.text((10, 6), "O DIÁRIO DA VILA  ·  " + data, font=ImageFont.truetype(FONTE_C, 11), fill=(60, 52, 40))
    d.line((8, 21, W - 8, 21), fill=(50, 44, 36), width=1)
    d.multiline_text((10, 25), titulo, font=ImageFont.truetype(FONTE_T, 14), fill=(25, 22, 18), spacing=2)
    # foto granulada
    fx, fy, fw, fh = 10, 70, 116, 80
    foto = Image.new("L", (fw, fh), 90)
    fp = foto.load()
    for y in range(fh):
        for x in range(fw):
            base = 70 + (40 if y > fh * 0.55 else 0) - (30 if 30 < x < 60 and 15 < y < fh * 0.55 else 0)
            fp[x, y] = max(0, min(255, base + rnd.randint(-35, 35)))
    # silhueta escura na janela (em todas, discreta)
    ImageDraw.Draw(foto).rectangle((38, 18, 52, 40), fill=25)
    foto = foto.filter(ImageFilter.GaussianBlur(0.8))
    img.paste(Image.merge("RGB", (foto, foto, foto)).point(lambda v: v * 0.9), (fx, fy))
    # colunas de texto
    for col, (x0, x1, y0) in enumerate([(134, 214, 72), (10, 126, 160), (134, 214, 160)]):
        y = y0
        while y < H - 12:
            fim = x1 - rnd.randint(0, 14)
            d.line((x0, y, fim, y), fill=(95, 86, 70), width=2)
            y += 5
    # borda rasgada
    m = Image.new("L", (W, H), 255)
    md = ImageDraw.Draw(m)
    for x in range(0, W, 3):
        md.rectangle((x, 0, x + 3, rnd.randint(0, 4)), fill=0)
        md.rectangle((x, H - rnd.randint(1, 5), x + 3, H), fill=0)
    for y in range(0, H, 3):
        md.rectangle((0, y, rnd.randint(0, 4), y + 3), fill=0)
        md.rectangle((W - rnd.randint(1, 5), y, W, y + 3), fill=0)
    out = img.convert("RGBA")
    out.putalpha(m)
    out.save(f"texturas/recorte{i}.png")
print("ok")
