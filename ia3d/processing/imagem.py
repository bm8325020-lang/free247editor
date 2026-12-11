"""Escolha e preparo da imagem de referencia (antes do motor 3D). Roda aqui e na GPU do Kaggle."""


def nota_isolamento(img) -> float:
    """0 a 1: quanto a imagem parece um objeto sozinho num fundo liso de estudio.
    Mede as bordas (Canny) na moldura da imagem: fundo liso ou degrade quase nao tem
    bordas; parede de tijolo, armario do lado ou objeto cortado tem muitas. Tambem quer
    o objeto ocupando um bom pedaco do meio."""
    import cv2
    import numpy as np
    g = cv2.cvtColor(np.asarray(img.convert("RGB")), cv2.COLOR_RGB2GRAY)
    bordas = cv2.Canny(cv2.GaussianBlur(g, (5, 5), 0), 40, 120) > 0
    b = max(8, g.shape[0] // 10)
    m = np.ones_like(bordas)
    m[b:-b, b:-b] = False
    na_moldura = bordas[m].mean()
    no_meio = bordas[~m].mean()
    limpo = np.clip(1 - na_moldura / 0.02, 0, 1)
    tem_objeto = np.clip(no_meio / 0.04, 0, 1)
    # objeto cortado pela borda (cabeca ou braco para fora do quadro) estraga o 3D:
    # conta quantos lados da imagem o objeto encosta (fundo = quase branco)
    lados = lados_tocados(img)
    cortes = sum(1.0 for f in lados if f > 0.04) + sum(f for f in lados)
    return float(limpo * 0.75 + tem_objeto * 0.25 - 0.3 * cortes)


def lados_tocados(img):
    """Fracao de pixels de objeto (nao-branco) em cada faixa da borda: cima, baixo, esq, dir."""
    import numpy as np
    rgb = np.asarray(img.convert("RGB")).astype(np.int16)
    objeto = (255 - rgb.min(2)) > 40
    t = max(3, rgb.shape[0] // 50)
    return [float(objeto[:t].mean()), float(objeto[-t:].mean()),
            float(objeto[:, :t].mean()), float(objeto[:, -t:].mean())]


def quadrar(img):
    """Completa com branco ate ficar quadrado (o motor 3D e a nota esperam quadrado)."""
    from PIL import Image
    w, h = img.size
    if w == h:
        return img
    s = max(w, h)
    q = Image.new("RGB", (s, s), (255, 255, 255))
    q.paste(img, ((s - w) // 2, (s - h) // 2))
    return q


def cortada(img) -> bool:
    """Cabeca ou lado para fora do quadro. Embaixo aceita pe e sombra encostando
    (gente em pe sempre toca o chao); so conta corte se a faixa de baixo for larga."""
    cima, baixo, esq, dir_ = lados_tocados(img)
    return cima > 0.04 or esq > 0.04 or dir_ > 0.04 or baixo > 0.3


def preparar_imagem(img):
    import numpy as np
    import rembg
    from PIL import Image
    # u2net (Apache 2.0). O padrao novo do rembg e o BRIA RMBG, que NAO permite uso
    # comercial sem acordo com a BRIA, e ainda gasta varios GB de RAM.
    sem_fundo = rembg.remove(img, session=rembg.new_session("u2net"))   # RGBA
    a = np.asarray(sem_fundo)
    alfa = a[:, :, 3]
    ys, xs = np.where(alfa > 10)
    if len(xs) == 0:
        raise RuntimeError("o removedor de fundo apagou a imagem inteira")
    recorte = sem_fundo.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    lado = int(max(recorte.size) / 0.85)
    quadro = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    quadro.paste(recorte, ((lado - recorte.width) // 2, (lado - recorte.height) // 2))
    # TripoSR espera fundo cinza 0.5 sem alfa
    fundo = Image.new("RGBA", quadro.size, (127, 127, 127, 255))
    rgb = Image.alpha_composite(fundo, quadro).convert("RGB").resize((512, 512))
    # o RGBA sai em 1024: e dele que vem a textura (o dobro de detalhe do que o motor ve)
    return rgb, quadro.resize((1024, 1024), Image.LANCZOS)
