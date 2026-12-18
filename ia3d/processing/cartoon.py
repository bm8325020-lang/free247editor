"""Pintura cartoon (estilo do jogo): cores CHAPADAS por regiao, sem estilhaco.

Por que existe: a textura_frontal escolhia, triangulo por triangulo, entre a imagem nitida
e a borrada pela normal da face. Na malha do marching cubes a normal treme de um
triangulo para o outro, e o modelo saia com cacos de cor (frente/costas alternando).

Aqui:
  1. a malha e alisada (Taubin, nao encolhe) antes de reduzir: some o degrau do voxel;
  2. a imagem de referencia vira uma paleta curta (k-means, ~8 cores) depois de um filtro
     que achata textura fina (bilateral): parede vira UMA cor, telhado outra, porta outra;
  3. cada face pega a cor projetada pelo centro (projecao ortografica de frente, que
     atravessa o modelo: a parede de tras tem a mesma cor da da frente);
  4. voto de maioria entre faces vizinhas (varias passadas) apaga as ilhas pequenas;
  5. a cor vai numa TEXTURA DE PALETA (uma faixa por cor) com UV no centro da faixa:
     abre igual no Roblox (MeshPart.TextureID), no Godot e em qualquer visualizador.
"""
import numpy as np
import trimesh


def alisar(malha: trimesh.Trimesh, passadas: int = 10) -> trimesh.Trimesh:
    malha = malha.copy()
    trimesh.smoothing.filter_taubin(malha, lamb=0.5, nu=-0.53, iterations=passadas)
    return malha


def paleta(img_rgba, k: int = 8):
    """Achata a imagem e reduz para k cores. Devolve (rotulos HxW, cores kx3, alfa HxW)."""
    import cv2
    a = np.asarray(img_rgba.convert("RGBA"))
    alfa = a[:, :, 3] > 200
    rgb = a[:, :, :3].copy()
    for _ in range(3):
        rgb = cv2.bilateralFilter(rgb, 9, 60, 9)
    rgb = cv2.medianBlur(rgb, 5)
    lab = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB).astype(np.float32)
    amostra = lab[alfa]
    if len(amostra) > 60000:
        amostra = amostra[np.random.default_rng(0).choice(len(amostra), 60000, replace=False)]
    crit = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 40, 0.5)
    _, _, centros = cv2.kmeans(amostra, k, None, crit, 4, cv2.KMEANS_PP_CENTERS)
    # junta cores parecidas (sombra da mesma parede vira a mesma cor): delta E < 30 no Lab do OpenCV
    centros = centros.copy()
    vivos = list(range(len(centros)))
    mudou = True
    while mudou:
        mudou = False
        for a in vivos:
            for b in vivos:
                if a < b and np.linalg.norm(centros[a] - centros[b]) < 30:
                    centros[a] = (centros[a] + centros[b]) / 2
                    centros[b] = centros[a]
                    vivos.remove(b)
                    mudou = True
                    break
            if mudou:
                break
    d = ((lab.reshape(-1, 1, 3) - centros[None]) ** 2).sum(2)
    rot = d.argmin(1).reshape(alfa.shape).astype(np.int32)
    # fundo: rotulo do pixel opaco mais proximo (a borda do modelo nao pega o branco)
    _, idx = cv2.distanceTransformWithLabels((~alfa).astype(np.uint8), cv2.DIST_L2, 5,
                                             labelType=cv2.DIST_LABEL_PIXEL)
    ys, xs = np.where(alfa)
    lab_idx = np.zeros(idx.max() + 1, dtype=np.int64)
    lab_idx[idx[ys, xs]] = np.arange(len(xs))
    rot = rot[ys[lab_idx[idx]], xs[lab_idx[idx]]]
    # filtro de moda 7x7: tira o chuvisco de pixel isolado
    uma = np.stack([(rot == c).astype(np.float32) for c in range(k)], 0)
    uma = np.stack([cv2.boxFilter(u, -1, (15, 15)) for u in uma], 0)
    rot = uma.argmax(0)
    cores_lab = centros.reshape(1, k, 3).astype(np.uint8)
    cores = cv2.cvtColor(cores_lab, cv2.COLOR_LAB2RGB).reshape(k, 3).astype(np.float32)
    return rot, cores, alfa


def _cores_vivas(cores: np.ndarray, saturar: float = 1.35, brilho: float = 1.08) -> np.ndarray:
    """Cartoon: mais saturado e um pouco mais claro (o jogo e colorido)."""
    import colorsys
    out = []
    for r, g, b in cores / 255.0:
        h, l, s = colorsys.rgb_to_hls(r, g, b)
        s = min(1.0, s * saturar)
        l = min(0.92, max(0.12, l * brilho))
        out.append(colorsys.hls_to_rgb(h, l, s))
    return np.clip(np.array(out) * 255, 0, 255)


def pintar(malha: trimesh.Trimesh, img_rgba, frente: str = "+x", k: int = 6,
           passadas_voto: int = 20, swatch: int = 16) -> trimesh.Trimesh:
    """Espera a malha com +Y para cima e a frente para `frente` (+x no TripoSR/TripoSG)."""
    from PIL import Image
    rot, cores, alfa = paleta(img_rgba, k)
    ys, xs = np.where(alfa)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    c = malha.triangles_center
    mn, mx = malha.bounds
    if frente == "+x":
        horiz = (mx[2] - c[:, 2]) / max(mx[2] - mn[2], 1e-6)
    else:
        horiz = (c[:, 0] - mn[0]) / max(mx[0] - mn[0], 1e-6)
    vert = (mx[1] - c[:, 1]) / max(mx[1] - mn[1], 1e-6)
    px = np.clip(np.round(x0 + horiz * (x1 - x0)).astype(int), 0, rot.shape[1] - 1)
    py = np.clip(np.round(y0 + vert * (y1 - y0)).astype(int), 0, rot.shape[0] - 1)
    rf = rot[py, px]
    # a referencia quase nunca e de frente pura (o gerador gosta de 3/4): a projecao manda cor
    # de telhado para a parede. Regra pela geometria: face virada para cima fica com a cor
    # que domina as faces de cima; face vertical nunca recebe essa cor (vira a cor da parede).
    ny = malha.face_normals[:, 1]
    area0 = malha.area_faces
    cima = ny > 0.45
    lado = np.abs(ny) < 0.35
    if cima.sum() > 20 and lado.sum() > 20:
        cor_cima = np.bincount(rf[cima], weights=area0[cima], minlength=k).argmax()
        pesos_lado = np.bincount(rf[lado], weights=area0[lado], minlength=k)
        pesos_lado[cor_cima] = 0
        cor_parede = pesos_lado.argmax()
        rf = rf.copy()
        rf[cima] = cor_cima
        rf[lado & (rf == cor_cima)] = cor_parede
    # voto de maioria entre vizinhos (pesado pela area): regioes limpas
    adj = malha.face_adjacency
    area = malha.area_faces
    for _ in range(passadas_voto):
        votos = np.zeros((len(rf), k))
        np.add.at(votos, (np.arange(len(rf)), rf), area * 1.5)
        np.add.at(votos, (adj[:, 0], rf[adj[:, 1]]), area[adj[:, 1]])
        np.add.at(votos, (adj[:, 1], rf[adj[:, 0]]), area[adj[:, 0]])
        rf = votos.argmax(1)
    vivas = _cores_vivas(cores)
    # textura de paleta: k faixas de swatch x swatch
    tex = np.zeros((swatch, swatch * k, 3), np.uint8)
    for i in range(k):
        tex[:, i * swatch:(i + 1) * swatch] = vivas[i]
    malha = malha.copy()
    normais = np.asarray(malha.vertex_normals)[malha.faces].reshape(-1, 3)
    malha.unmerge_vertices()
    u = (np.repeat(rf, 3) + 0.5) / k
    uv = np.stack([u, np.full_like(u, 0.5)], 1)
    mat = trimesh.visual.material.PBRMaterial(baseColorTexture=Image.fromarray(tex),
                                              metallicFactor=0.0, roughnessFactor=1.0)
    malha.visual = trimesh.visual.TextureVisuals(uv=uv, material=mat)
    malha.vertex_normals = normais
    return malha
