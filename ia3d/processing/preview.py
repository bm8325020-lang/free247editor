"""Miniatura PNG da malha, sem GPU (rasterizacao simples em numpy + PIL)."""
import numpy as np
import trimesh
from PIL import Image, ImageDraw


def miniatura(malha: trimesh.Trimesh, caminho, tam: int = 384, yaw_graus: float = 35.0) -> None:
    v = malha.vertices.copy()
    a = np.radians(yaw_graus)
    rot = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    v = v @ rot.T
    b = np.radians(-15)
    rx = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    v = v @ rx.T
    mn, mx = v.min(0), v.max(0)
    esc = (tam * 0.85) / max(mx[0] - mn[0], mx[1] - mn[1], 1e-6)
    xy = np.stack([(v[:, 0] - (mn[0] + mx[0]) / 2) * esc + tam / 2, tam / 2 - (v[:, 1] - (mn[1] + mx[1]) / 2) * esc], 1)
    f = malha.faces
    profundidade = v[f, 2].mean(1)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    luz = np.clip(n @ np.array([0.3, 0.5, 0.8]) / np.linalg.norm([0.3, 0.5, 0.8]), 0.15, 1.0)
    cores = getattr(malha.visual, "vertex_colors", None)
    if cores is not None and len(cores) == len(malha.vertices):
        cf = np.asarray(cores)[f, :3].mean(1)
    else:
        cf = np.full((len(f), 3), 200.0)
    img = Image.new("RGB", (tam, tam), (34, 34, 38))
    d = ImageDraw.Draw(img)
    for i in np.argsort(profundidade):   # pintor: de tras para frente
        c = tuple(int(x) for x in cf[i] * luz[i])
        d.polygon([tuple(p) for p in xy[f[i]]], fill=c)
    img.save(caminho)
