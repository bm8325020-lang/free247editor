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
