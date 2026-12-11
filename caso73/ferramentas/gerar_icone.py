"""Monta o icone do app a partir de uma captura do modo --teste-icone (build web).
Uso: python3 gerar_icone.py captura.png"""
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

cap = Image.open(sys.argv[1]).convert("RGB")
base = cap.crop((360, 150, 600, 390)).resize((512, 512), Image.NEAREST)
# brilho em volta dos olhos (para ler no tamanho pequeno da tela do celular)
glow = Image.new("RGB", (512, 512), (0, 0, 0))
g = ImageDraw.Draw(glow)
for x in (237, 273):
    g.ellipse((x - 14, 152 - 10, x + 14, 152 + 10), fill=(255, 250, 225))
glow = glow.filter(ImageFilter.GaussianBlur(9))
img = ImageChops.add(base, glow)
d = ImageDraw.Draw(img)
for x in (237, 273):
    d.rectangle((x - 5, 149, x + 5, 155), fill=(255, 255, 245))
# "73" vermelho no canto
f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 92)
d.text((330, 400), "73", font=f, fill=(150, 22, 18), stroke_width=3, stroke_fill=(0, 0, 0))
img.save("icone.png")
# icone adaptativo do Android: frente 432 com a imagem reduzida no centro, fundo preto
frente = Image.new("RGBA", (432, 432), (0, 0, 0, 255))
# o Android corta a frente num circulo de ~66%: a imagem inteira vai no meio
frente.paste(img.resize((300, 300), Image.LANCZOS), (66, 66))
frente.save("icone_frente.png")
Image.new("RGB", (432, 432), (0, 0, 0)).save("icone_fundo.png")
img.resize((192, 192), Image.LANCZOS).save("icone_192.png")
print("ok")
# monocromatico (icones com tema do Android 13+): dois olhos e "73", so a forma conta
mono = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
md = ImageDraw.Draw(mono)
for x in (186, 246):
    md.rectangle((x - 14, 150, x + 14, 166), fill=(255, 255, 255, 255))
fm = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 96)
md.text((216, 250), "73", font=fm, fill=(255, 255, 255, 255), anchor="mm")
mono.save("icone_mono.png")
