"""Reducao de poligonos (com as cores dos vertices preservadas) e niveis de detalhe."""
import numpy as np
import trimesh
from scipy.spatial import cKDTree


def reduzir(malha: trimesh.Trimesh, faces_alvo: int) -> trimesh.Trimesh:
    if len(malha.faces) <= faces_alvo:
        return malha
    import fast_simplification
    alvo = 1.0 - faces_alvo / len(malha.faces)
    v, f = fast_simplification.simplify(malha.vertices.astype(np.float32), malha.faces.astype(np.int64), target_reduction=alvo)
    nova = trimesh.Trimesh(v, f, process=False)
    cores = getattr(malha.visual, "vertex_colors", None)
    if cores is not None and len(cores) == len(malha.vertices):
        _, idx = cKDTree(malha.vertices).query(v)
        nova.visual.vertex_colors = cores[idx]
    return nova


def lods(malha: trimesh.Trimesh, niveis=(1.0, 0.4, 0.12)) -> list:
    base = len(malha.faces)
    return [reduzir(malha.copy(), max(64, int(base * n))) for n in niveis]
