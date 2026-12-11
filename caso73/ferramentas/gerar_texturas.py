# Gera as texturas pixeladas da casa (64x64, poucas cores, estilo PS1).
import numpy as np
from PIL import Image
import os, sys

OUT = os.path.join(os.path.dirname(__file__), "..", "texturas")
rng = np.random.default_rng(73)

def salvar(nome, arr):
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    Image.fromarray(arr, "RGB").save(os.path.join(OUT, nome + ".png"))

def ruido(h, w, amp):
    return rng.normal(0, amp, (h, w, 1))

def sujeira(arr, forca=30, manchas=6):
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w]
    for _ in range(manchas):
        cy, cx = rng.integers(0, h), rng.integers(0, w)
        r = rng.integers(6, 18)
        d = np.sqrt(((yy - cy + h//2) % h - h//2) ** 2 + ((xx - cx + w//2) % w - w//2) ** 2)
        arr -= (np.clip(1 - d / r, 0, 1) * forca)[..., None]
    return arr

def quantizar(arr, n=24):
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
    return np.array(img.quantize(n, dither=Image.Dither.NONE).convert("RGB")).astype(float)

S = 64

# Papel de parede floral anos 70 (sala)
a = np.zeros((S, S, 3)) + [176, 150, 104]
for x in range(S):
    if x % 16 in (0, 1):
        a[:, x] = [150, 118, 74]
def flor(a, cy, cx, cor, miolo):
    for dy in range(-9, 10):
        for dx in range(-9, 10):
            r = (dy*dy + dx*dx) ** 0.5
            ang = np.arctan2(dy, dx)
            petala = 5.5 + 2.8 * np.cos(ang * 5)
            if r < petala + 1.0 and r >= petala:
                a[(cy+dy) % S, (cx+dx) % S] = [90, 52, 30]
            if r < petala:
                a[(cy+dy) % S, (cx+dx) % S] = np.array(cor) + (12 if dy < 0 else -10)
            if r < 2.2:
                a[(cy+dy) % S, (cx+dx) % S] = miolo
flor(a, 14, 16, [176, 84, 40], [74, 46, 22])
flor(a, 46, 48, [140, 110, 44], [74, 46, 22])
a += ruido(S, S, 6)
a = sujeira(a, 22, 5)
salvar("parede_sala", quantizar(a))

# Azulejo de cozinha (branco esverdeado com rejunte)
a = np.zeros((S, S, 3)) + [196, 204, 186]
for i in range(S):
    if i % 16 == 0:
        a[i, :] = [120, 120, 104]
        a[:, i] = [120, 120, 104]
for ty in range(4):
    for tx in range(4):
        a[ty*16+1:ty*16+16, tx*16+1:tx*16+16] += rng.normal(0, 6)
        a[ty*16+2:ty*16+4, tx*16+2:tx*16+12] += 18
a += ruido(S, S, 4)
a = sujeira(a, 26, 4)
salvar("azulejo", quantizar(a))

# Taco de madeira (sala)
a = np.zeros((S, S, 3))
for by in range(4):
    for bx in range(4):
        base = np.array([112, 70, 38]) + rng.normal(0, 10, 3)
        vert = (by + bx) % 2 == 0
        for y in range(16):
            for x in range(16):
                veio = np.sin((x if vert else y) * 1.7 + rng.normal(0, .3)) * 7
                a[by*16+y, bx*16+x] = base + veio
        a[by*16, bx*16:bx*16+16] = [52, 32, 18]
        a[by*16:by*16+16, bx*16] = [52, 32, 18]
        if vert:
            a[by*16:by*16+16, bx*16+8] -= 18
        else:
            a[by*16+8, bx*16:bx*16+16] -= 18
a += ruido(S, S, 5)
a = sujeira(a, 20, 5)
salvar("taco", quantizar(a))

# Lajota vermelha (cozinha)
a = np.zeros((S, S, 3)) + [146, 58, 40]
for i in range(S):
    if i % 32 == 0:
        a[i, :] = [80, 64, 56]
        a[:, i] = [80, 64, 56]
a += ruido(S, S, 7)
a = sujeira(a, 30, 6)
salvar("lajota", quantizar(a))

# Teto (reboco pintado, encardido)
a = np.zeros((S, S, 3)) + [186, 180, 166] + ruido(S, S, 6)
a = sujeira(a, 34, 7)
salvar("teto", quantizar(a, 12))

# Reboco externo cinza
a = np.zeros((S, S, 3)) + [118, 116, 108] + ruido(S, S, 12)
a = sujeira(a, 30, 8)
for _ in range(3):
    y, x = rng.integers(0, S, 2)
    for k in range(rng.integers(8, 20)):
        a[(y+k) % S, (x + k//3) % S] = [60, 58, 54]
salvar("reboco", quantizar(a, 16))

# Cimento do quintal
a = np.zeros((S, S, 3)) + [96, 96, 92] + ruido(S, S, 10)
a = sujeira(a, 26, 8)
a[::32, :] -= 30
salvar("cimento", quantizar(a, 16))

# Porta de madeira escura
a = np.zeros((S, S, 3)) + [92, 58, 34]
for x in range(S):
    a[:, x] += np.sin(x * 0.9) * 6
a[4:28, 6:58] -= 16
a[34:60, 6:58] -= 16
a[4:28, 8:56] += 8
a[34:60, 8:56] += 8
a += ruido(S, S, 5)
salvar("porta", quantizar(a, 16))

# Madeira genérica (móveis, rodapé)
a = np.zeros((S, S, 3)) + [104, 66, 36]
for y in range(S):
    a[y, :] += np.sin(y * 0.55 + np.sin(np.arange(S) * 0.2) * 2)[:, None] * 9
a += ruido(S, S, 5)
salvar("madeira", quantizar(a, 16))

# Muro de blocos (quintal)
a = np.zeros((S, S, 3)) + [104, 104, 100]
for y in range(S):
    if y % 16 == 0:
        a[y, :] = [64, 64, 60]
    off = 16 if (y // 16) % 2 else 0
    for x in range(S):
        if (x + off) % 32 == 0:
            a[y, x] = [64, 64, 60]
a += ruido(S, S, 10)
a = sujeira(a, 30, 8)
salvar("muro", quantizar(a, 16))

# Tecido do sofá / cortina (xadrez marrom anos 70)
a = np.zeros((S, S, 3)) + [120, 84, 50]
for i in range(S):
    if (i // 8) % 2 == 0:
        a[i, :] += [20, 10, 0]
        a[:, i] += [14, 8, 0]
a += ruido(S, S, 6)
salvar("tecido", quantizar(a, 12))
print("texturas ok")
