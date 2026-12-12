"""Escala, orientacao e cor."""
import numpy as np
import trimesh


def orientar_e_escalar(malha: trimesh.Trimesh, altura_m: float, girar_x_graus: float = -90.0) -> trimesh.Trimesh:
    """TripoSR devolve o objeto com +Z para cima; GLB/Godot usam +Y. Depois poe a base em y=0,
    centraliza em x/z e escala para a altura pedida (em metros)."""
    if girar_x_graus:
        malha.apply_transform(trimesh.transformations.rotation_matrix(np.radians(girar_x_graus), [1, 0, 0]))
    mn, mx = malha.bounds
    malha.apply_translation([-(mn[0] + mx[0]) / 2, -mn[1], -(mn[2] + mx[2]) / 2])
    h = malha.bounds[1][1] - malha.bounds[0][1]
    if h > 0:
        malha.apply_scale(altura_m / h)
    return malha


def estilo_ps1(malha: trimesh.Trimesh, niveis: int = 12) -> trimesh.Trimesh:
    """Reduz a paleta das cores dos vertices (visual de PS1)."""
    c = np.asarray(malha.visual.vertex_colors, dtype=np.float32)
    passo = 255.0 / (niveis - 1)
    c[:, :3] = np.round(c[:, :3] / passo) * passo
    malha.visual.vertex_colors = c.astype(np.uint8)
    return malha


def projetar_cor(malha: trimesh.Trimesh, rgba, borrao: int = 41) -> trimesh.Trimesh:
    """Pinta os vertices projetando a imagem de referencia (vista de frente).
    Espera a malha com +Y para cima e a frente virada para +Z (saida do Hunyuan3D).
    O lado da frente recebe a imagem nitida; as costas recebem a media borrada da
    mesma regiao (a cor geral do material, sem os detalhes da frente)."""
    import cv2
    a = np.asarray(rgba.convert("RGBA")).astype(np.float32)
    alfa = a[:, :, 3] > 10
    ys, xs = np.where(alfa)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    # o preenchimento so copia pixel bem opaco: a borda meio transparente do recorte
    # tem cor escura (pre-multiplicada) e virava listra preta na silhueta do modelo
    alfa = cv2.erode((a[:, :, 3] > 200).astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    if alfa.sum() < 50:
        alfa = a[:, :, 3] > 10
    ys, xs = np.where(alfa)
    rgb = a[:, :, :3].copy()
    # preenche o fundo com a cor do pixel opaco mais proximo (para a borda nao pegar fundo)
    _, idx = cv2.distanceTransformWithLabels((~alfa).astype(np.uint8), cv2.DIST_L2, 5,
                                             labelType=cv2.DIST_LABEL_PIXEL)
    lab = np.zeros(idx.max() + 1, dtype=np.int64)
    lab[idx[ys, xs]] = np.arange(len(xs))     # rotulo de cada pixel opaco -> sua posicao
    pys, pxs = ys, xs
    cheio = rgb[pys[lab[idx]], pxs[lab[idx]]]
    k = max(borrao, (cheio.shape[0] // 14) | 1)    # borrao proporcional: em 1024 px o 31 ainda deixava o olho
    liso = cv2.GaussianBlur(cheio, (k, k), 0)
    v = malha.vertices
    mn, mx = v.min(0), v.max(0)
    px = x0 + (v[:, 0] - mn[0]) / max(mx[0] - mn[0], 1e-6) * (x1 - x0)
    py = y0 + (mx[1] - v[:, 1]) / max(mx[1] - mn[1], 1e-6) * (y1 - y0)
    px = np.clip(np.round(px).astype(int), 0, a.shape[1] - 1)
    py = np.clip(np.round(py).astype(int), 0, a.shape[0] - 1)
    nz = malha.vertex_normals[:, 2]
    w = np.clip((nz + 0.35) / 0.6, 0, 1)[:, None]
    cor = w * cheio[py, px] + (1 - w) * liso[py, px]
    rgba_v = np.concatenate([np.clip(cor, 0, 255), np.full((len(v), 1), 255)], 1).astype(np.uint8)
    malha.visual = trimesh.visual.ColorVisuals(malha, vertex_colors=rgba_v)
    return malha


def _detalhe_embaralhado(rgb, alfa, bloco: int = 0, forca: float = 0.8, semente: int = 7):
    """Detalhe fino (poro, ruga, escama, trama do pano) da frente, em blocos embaralhados.
    Vai por cima da metade borrada do atlas (costas e lados): sem isso as costas ficam
    lisas como plastico; embaralhando, o detalhe aparece mas olho e boca nao."""
    import cv2
    h, w = rgb.shape[:2]
    bloco = bloco or max(8, h // 24)
    fino = rgb - cv2.GaussianBlur(rgb, (0, 0), 2.0)
    ny, nx = h // bloco, w // bloco
    bons = [(i, j) for i in range(ny) for j in range(nx)
            if alfa[i * bloco:(i + 1) * bloco, j * bloco:(j + 1) * bloco].mean() > 0.95]
    out = np.zeros_like(rgb)
    if not bons:
        return out
    rng = np.random.default_rng(semente)
    for i in range(ny):
        for j in range(nx):
            si, sj = bons[rng.integers(len(bons))]
            out[i * bloco:(i + 1) * bloco, j * bloco:(j + 1) * bloco] = \
                fino[si * bloco:(si + 1) * bloco, sj * bloco:(sj + 1) * bloco]
    return out * forca


def _cor_das_bordas(rgb, alfa, k: int, faixa: float = 0.2):
    """Imagem em que cada linha tem a cor media das bordas esquerda e direita da silhueta."""
    import cv2
    h, w = alfa.shape
    cores = np.zeros((h, 3), np.float32)
    tem = np.zeros(h, bool)
    for y in range(h):
        xs = np.flatnonzero(alfa[y])
        if len(xs) < 4:
            continue
        b = max(2, int((xs[-1] - xs[0]) * faixa))
        sel = np.concatenate([xs[xs <= xs[0] + b], xs[xs >= xs[-1] - b]])
        cores[y] = rgb[y, sel].mean(0)
        tem[y] = True
    if not tem.any():
        return cv2.GaussianBlur(rgb, (k, k), 0)
    ys = np.flatnonzero(tem)
    for c in range(3):
        cores[:, c] = np.interp(np.arange(h), ys, cores[ys, c])
    cores = cv2.GaussianBlur(cores.reshape(h, 1, 3), (1, (k // 2) | 1), 0).reshape(h, 3)
    return np.repeat(cores[:, None, :], w, 1)


def textura_frontal(malha: trimesh.Trimesh, img, frente: str = "+x", tam: int = 512,
                    borrao: int = 31) -> trimesh.Trimesh:
    """Troca a cor dos vertices por uma TEXTURA projetada da imagem de referencia.

    A cor por vertice so guarda ~1 cor a cada poucos centimetros: dentes, olhos e
    veias viram borrao ("massinha"). Aqui a imagem inteira vira textura, projetada
    de frente. Espera a malha com +Y para cima e a frente para `frente` ("+x" no
    TripoSR, "+z" no Hunyuan3D). O atlas tem duas metades: a da esquerda e a imagem
    nitida (faces viradas para a frente); a da direita, a mesma imagem borrada
    (faces das costas e dos lados, que a camera de referencia nao via).
    """
    import cv2
    from PIL import Image
    a = np.asarray(img.convert("RGBA")).astype(np.float32)
    if a[:, :, 3].min() > 250:
        # sem alfa: o TripoSR compoe o objeto num fundo cinza 0.5
        dif = np.abs(a[:, :, :3] - 127.5).max(2)
        a[:, :, 3] = np.where(dif > 14, 255, 0)
        a[:, :, 3] = cv2.morphologyEx(a[:, :, 3].astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    alfa = a[:, :, 3] > 10
    ys, xs = np.where(alfa)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    # o preenchimento so copia pixel bem opaco: a borda meio transparente do recorte
    # tem cor escura (pre-multiplicada) e virava listra preta na silhueta do modelo
    alfa = cv2.erode((a[:, :, 3] > 200).astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    if alfa.sum() < 50:
        alfa = a[:, :, 3] > 10
    ys, xs = np.where(alfa)
    rgb = a[:, :, :3]
    # fundo preenchido com a cor do pixel opaco mais proximo (a borda nao pega o cinza)
    _, idx = cv2.distanceTransformWithLabels((~alfa).astype(np.uint8), cv2.DIST_L2, 5,
                                             labelType=cv2.DIST_LABEL_PIXEL)
    lab = np.zeros(idx.max() + 1, dtype=np.int64)
    lab[idx[ys, xs]] = np.arange(len(xs))
    cheio = rgb[ys[lab[idx]], xs[lab[idx]]]
    k = max(borrao, (cheio.shape[0] // 14) | 1)    # borrao proporcional: em 1024 px o 31 ainda deixava o olho
    liso = cv2.GaussianBlur(cheio, (k, k), 0)
    h, w = cheio.shape[:2]
    # costas: a cor de cada altura vem das BORDAS da silhueta (cabelo na altura da cabeca,
    # manga e roupa no corpo), nao do miolo da frente: o rosto borrado nao aparece na nuca
    # so no alto da figura (onde fica a cabeca); mais abaixo, a borda pegaria as maos
    # e faria uma faixa de pele atravessando as costas
    ysil = np.flatnonzero(alfa.any(1))
    topo, alt = ysil[0], max(ysil[-1] - ysil[0], 1)
    rel = (np.arange(h) - topo) / alt
    peso = np.clip((0.32 - rel) / 0.1, 0.0, 1.0)[:, None, None] * 0.8
    liso = (1 - peso) * liso + peso * _cor_das_bordas(rgb, alfa, k)
    liso = liso + _detalhe_embaralhado(cheio, alfa)
    atlas = np.concatenate([cv2.resize(cheio, (tam, tam)), cv2.resize(liso, (tam, tam))], 1)

    atlas = clarear(atlas)
    # normais SUAVES da malha inteira, guardadas antes de separar os vertices: sem
    # normal no GLB o Godot iluminava errado e o modelo ficava escuro
    malha = malha.copy()
    normais = np.asarray(malha.vertex_normals)[malha.faces].reshape(-1, 3)
    # cada face com os seus 3 vertices (para escolher a metade do atlas por face)
    malha.unmerge_vertices()
    v = malha.vertices
    mn, mx = v.min(0), v.max(0)
    if frente == "+x":
        horiz = (mx[2] - v[:, 2]) / max(mx[2] - mn[2], 1e-6)     # direita da imagem = -z
        nf = malha.face_normals[:, 0]
    else:
        horiz = (v[:, 0] - mn[0]) / max(mx[0] - mn[0], 1e-6)
        nf = malha.face_normals[:, 2]
    vert = (mx[1] - v[:, 1]) / max(mx[1] - mn[1], 1e-6)
    px = (x0 + horiz * (x1 - x0)) / w
    py = (y0 + vert * (y1 - y0)) / h
    u = np.clip(px, 0.002, 0.998) * 0.5
    frente_face = nf > -0.15
    metade = np.repeat(np.where(frente_face, 0.0, 0.5), 3)
    uv = np.stack([u + metade, 1.0 - np.clip(py, 0.002, 0.998)], 1)
    textura = Image.fromarray(np.clip(atlas, 0, 255).astype(np.uint8))
    mat = trimesh.visual.material.PBRMaterial(baseColorTexture=textura, metallicFactor=0.0,
                                               roughnessFactor=1.0)
    malha.visual = trimesh.visual.TextureVisuals(uv=uv, material=mat)
    malha.vertex_normals = normais
    return malha


def clarear(rgb, alvo: float = 0.42, maximo: float = 2.2):
    """Se a textura saiu escura (luz de estudio do gerador de imagem), sobe o brilho por
    gama ate a mediana da luminancia chegar no `alvo` (0..1). Nao mexe no que ja e claro.
    No jogo a cena e escura: textura escura + cena escura = mancha preta."""
    a = np.asarray(rgb, dtype=np.float32) / 255.0
    lum = a @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    med = float(np.median(lum))
    if med >= alvo or med <= 0.01:
        return rgb
    g = np.clip(np.log(alvo) / np.log(med), 1.0 / maximo, 1.0)
    return (np.power(np.clip(a, 0, 1), g) * 255.0).astype(np.float32)


def exportar_glb(malha: trimesh.Trimesh, caminho: str):
    """Exporta SEMPRE com normais (o trimesh so as grava se estiverem em cache)."""
    _ = malha.vertex_normals
    malha.export(caminho, include_normals=True)


def mapa_gradiente(img, paradas, mistura: float = 0.85):
    """Recolore uma imagem pelo brilho (gradient map): cada nivel de luz vira uma cor.
    `paradas` = lista de (brilho 0..1, (r, g, b) 0..255). Serve para tirar o bege de
    "escultura de catalogo" das criaturas: o escuro (boca, dobras) vira vermelho de
    carne, o meio vira a cor da pele, o claro vira o brilho da pele.
    `mistura` = quanto da cor nova entra (o resto guarda um pouco da cor original)."""
    from PIL import Image
    a = np.asarray(img.convert("RGB")).astype(np.float32) / 255.0
    lum = a @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    # estica o contraste para usar a paleta toda
    lo, hi = np.percentile(lum, 3), np.percentile(lum, 97)
    lum = np.clip((lum - lo) / max(hi - lo, 1e-3), 0, 1)
    xs = np.array([p[0] for p in paradas], dtype=np.float32)
    cs = np.array([p[1] for p in paradas], dtype=np.float32) / 255.0
    nova = np.stack([np.interp(lum, xs, cs[:, k]) for k in range(3)], -1)
    out = nova * mistura + a * (1 - mistura)
    return Image.fromarray(np.clip(out * 255, 0, 255).astype(np.uint8))
