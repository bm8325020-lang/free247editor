"""Detalhador de rosto: a cabeca na imagem de referencia ocupa poucos pixels (~60 px numa
figura de corpo inteiro em 512x768), e nada depois disso recupera olho, boca ou expressao.
Aqui a cabeca e achada, ampliada, REDESENHADA em alta resolucao pela IA de imagem
(imagem -> imagem, mesma pose e cor) e colada de volta numa referencia ampliada 2x.
O motor 3D recebe um rosto nitido (forma de nariz, olho, boca) e a textura tambem.
"""
import numpy as np
from PIL import Image, ImageFilter


def mascara_figura(img: Image.Image) -> np.ndarray:
    """Figura x fundo liso de estudio (o fundo e a cor dos cantos)."""
    import cv2
    a = np.asarray(img.convert("RGB")).astype(np.float32)
    c = 8
    cantos = np.concatenate([a[:c, :c].reshape(-1, 3), a[:c, -c:].reshape(-1, 3),
                             a[-c:, :c].reshape(-1, 3), a[-c:, -c:].reshape(-1, 3)])
    fundo = np.median(cantos, 0)
    m = (np.abs(a - fundo).max(2) > 26).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    n, rot, est, _ = cv2.connectedComponentsWithStats(m)
    if n <= 1:
        return m > 0
    maior = 1 + int(np.argmax(est[1:, cv2.CC_STAT_AREA]))
    return rot == maior


def achar_cabeca(img: Image.Image, fracao: float = 0.2):
    """Caixa quadrada (x0, y0, x1, y1) em volta da cabeca, ou None.
    1) detector de rosto do OpenCV (gente); 2) senao, o topo da silhueta: a faixa de cima
    com `fracao` da altura, centrada no meio da largura dessa faixa (criatura, robo, golem)."""
    import cv2
    m = mascara_figura(img)
    ys, xs = np.where(m)
    if len(ys) < 200:
        return None
    topo, base = ys.min(), ys.max()
    alt = base - topo
    g = cv2.cvtColor(np.asarray(img.convert("RGB")), cv2.COLOR_RGB2GRAY)
    try:
        det = cv2.CascadeClassifier(cv2.data.haarcascades + "haarcascade_frontalface_default.xml")
        rostos = det.detectMultiScale(g, 1.1, 4, minSize=(16, 16))
    except Exception:
        rostos = ()
    if len(rostos):
        x, y, w, h = max(rostos, key=lambda r: r[2] * r[3])
        cx, cy, lado = x + w / 2, y + h / 2, max(w, h) * 2.2
    else:
        # cabeca = do topo ate a linha dos ombros (onde a silhueta alarga de repente)
        larguras = []
        for y in range(topo, topo + max(8, int(alt * 0.35))):
            cols = np.where(m[y])[0]
            larguras.append((y, cols.min(), cols.max()) if len(cols) else (y, 0, 0))
        n0 = max(3, int(alt * 0.04))
        ref = np.median([b - a for _, a, b in larguras[n0:2 * n0]]) or 1
        ombro = larguras[-1][0]
        for y, a, b in larguras[2 * n0:]:
            if b - a > ref * 1.7:
                ombro = y
                break
        alt_cab = max(ombro - topo, alt * 0.08)
        bloco = [(a, b) for _, a, b in larguras[: max(1, ombro - topo)] if b > a]
        cx = np.median([(a + b) / 2 for a, b in bloco]) if bloco else xs.mean()
        larg = np.median([b - a for a, b in bloco]) if bloco else alt_cab
        lado = max(larg, alt_cab) * 1.7
        cy = topo + alt_cab * 0.55
    W, H = img.size
    lado = min(lado, W, H)
    x0 = int(np.clip(cx - lado / 2, 0, W - lado))
    y0 = int(np.clip(cy - lado / 2, 0, H - lado))
    return x0, y0, int(x0 + lado), int(y0 + lado)


def detalhar_rosto(img: Image.Image, refinador, assunto: str, semente: int = 0,
                   escala: int = 2, forca: float = 0.5, lado_ia: int = 512, pasta=None) -> Image.Image:
    """Devolve a referencia ampliada `escala`x com a cabeca redesenhada em detalhe."""
    caixa = achar_cabeca(img)
    grande = img.convert("RGB").resize((img.width * escala, img.height * escala), Image.LANCZOS)
    if caixa is None:
        return grande
    x0, y0, x1, y1 = caixa
    corte = img.convert("RGB").crop(caixa).resize((lado_ia, lado_ia), Image.LANCZOS)
    prompt = (f"close-up of the head and face of {assunto}, highly detailed expressive face, "
              f"sharp clear eyes with pupils, defined nose and mouth, detailed skin texture, "
              f"same colors, same lighting, plain background")
    novo = refinador.refinar(corte, prompt, semente, forca=forca)
    if pasta is not None:
        corte.save(pasta / "rosto_antes.png")
        novo.save(pasta / "rosto_depois.png")
    lado_g = (x1 - x0) * escala
    novo = novo.resize((lado_g, lado_g), Image.LANCZOS)
    # mascara com borda suave: o miolo troca inteiro, a borda mistura (sem costura)
    mask = Image.new("L", (lado_g, lado_g), 0)
    margem = lado_g // 6
    mask.paste(255, (margem, margem, lado_g - margem, lado_g - margem))
    mask = mask.filter(ImageFilter.GaussianBlur(margem / 2))
    # so dentro da figura: o fundo redesenhado nao vaza para fora do contorno
    # so onde as DUAS imagens tem figura: o fundo redesenhado nao vaza para dentro
    # (entre braco e tronco ele virava mancha branca no 3D) nem a figura vaza para o fundo
    fig = Image.fromarray((mascara_figura(img).astype(np.uint8) * 255)).resize(grande.size, Image.NEAREST)
    fig = fig.crop((x0 * escala, y0 * escala, x0 * escala + lado_g, y0 * escala + lado_g))
    fig_novo = Image.fromarray((mascara_figura(novo).astype(np.uint8) * 255))
    ambos = np.minimum(np.asarray(fig), np.asarray(fig_novo))
    import cv2
    ambos = cv2.erode(ambos, np.ones((5, 5), np.uint8))
    ambos = np.asarray(Image.fromarray(ambos).filter(ImageFilter.GaussianBlur(3)))
    mask = Image.fromarray(np.minimum(np.asarray(mask), ambos))
    grande.paste(novo, (x0 * escala, y0 * escala), mask)
    return grande
