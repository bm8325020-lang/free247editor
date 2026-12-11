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
    rgb = a[:, :, :3].copy()
    # preenche o fundo com a cor do pixel opaco mais proximo (para a borda nao pegar fundo)
    _, idx = cv2.distanceTransformWithLabels((~alfa).astype(np.uint8), cv2.DIST_L2, 5,
                                             labelType=cv2.DIST_LABEL_PIXEL)
    lab = np.zeros(idx.max() + 1, dtype=np.int64)
    lab[idx[ys, xs]] = np.arange(len(xs))     # rotulo de cada pixel opaco -> sua posicao
    pys, pxs = ys, xs
    cheio = rgb[pys[lab[idx]], pxs[lab[idx]]]
    liso = cv2.GaussianBlur(cheio, (borrao, borrao), 0)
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
