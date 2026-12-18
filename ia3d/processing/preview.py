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
    cf = None
    if isinstance(malha.visual, trimesh.visual.TextureVisuals) and malha.visual.uv is not None:
        # com textura: cor do centro de cada triangulo no atlas
        mat = malha.visual.material
        tex = getattr(mat, "baseColorTexture", None) or getattr(mat, "image", None)
        if tex is not None:
            t = np.asarray(tex.convert("RGB")).astype(np.float32)
            uvc = malha.visual.uv[f].mean(1)
            tx = np.clip((uvc[:, 0] * (t.shape[1] - 1)).astype(int), 0, t.shape[1] - 1)
            ty = np.clip(((1 - uvc[:, 1]) * (t.shape[0] - 1)).astype(int), 0, t.shape[0] - 1)
            cf = t[ty, tx]
    if cf is None:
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


def render_texturizado(malha: trimesh.Trimesh, caminho, tam: int = 512, yaw_graus: float = 0.0,
                       frente: str = "+x") -> None:
    """Render com a textura amostrada por PIXEL (z-buffer + baricentricas), para conferir rosto
    e detalhe de verdade. A miniatura() pinta 1 cor por triangulo e apaga olho e boca."""
    v = malha.vertices.copy()
    # gira para a frente olhar para a camera (+z da tela)
    base = {"+x": np.radians(-90), "+z": 0.0}.get(frente, 0.0) + np.radians(yaw_graus)
    rot = np.array([[np.cos(base), 0, np.sin(base)], [0, 1, 0], [-np.sin(base), 0, np.cos(base)]])
    v = v @ rot.T
    mn, mx = v.min(0), v.max(0)
    esc = (tam * 0.9) / max(mx[0] - mn[0], mx[1] - mn[1], 1e-6)
    sx = (v[:, 0] - (mn[0] + mx[0]) / 2) * esc + tam / 2
    sy = tam / 2 - (v[:, 1] - (mn[1] + mx[1]) / 2) * esc
    z = v[:, 2]
    f = malha.faces
    tex = None
    uv = None
    if isinstance(malha.visual, trimesh.visual.TextureVisuals) and malha.visual.uv is not None:
        mat = malha.visual.material
        t = getattr(mat, "baseColorTexture", None) or getattr(mat, "image", None)
        if t is not None:
            tex = np.asarray(t.convert("RGB")).astype(np.float32)
            uv = malha.visual.uv
    vc = getattr(malha.visual, "vertex_colors", None) if tex is None else None
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    luz_dir = np.array([0.35, 0.55, 0.75]); luz_dir /= np.linalg.norm(luz_dir)
    luz = np.clip(np.abs(n @ luz_dir) * 0.75 + 0.35, 0, 1.15)
    img = np.full((tam, tam, 3), (34, 34, 38), np.float32)
    zb = np.full((tam, tam), -np.inf, np.float32)
    for i in range(len(f)):
        a, b, c = f[i]
        xs = np.array([sx[a], sx[b], sx[c]]); ys = np.array([sy[a], sy[b], sy[c]])
        x0, x1 = int(max(xs.min(), 0)), int(min(xs.max() + 1, tam))
        y0, y1 = int(max(ys.min(), 0)), int(min(ys.max() + 1, tam))
        if x1 <= x0 or y1 <= y0:
            continue
        den = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
        if abs(den) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        w0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / den
        w1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / den
        w2 = 1 - w0 - w1
        dentro = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        if not dentro.any():
            continue
        zz = w0 * z[a] + w1 * z[b] + w2 * z[c]
        sub = zb[y0:y1, x0:x1]
        ok = dentro & (zz > sub)
        if not ok.any():
            continue
        sub[ok] = zz[ok]
        if tex is not None:
            k = 3 * i if len(uv) == 3 * len(f) else None
            ua = uv[a] if k is None else uv[k]
            ub = uv[b] if k is None else uv[k + 1]
            uc = uv[c] if k is None else uv[k + 2]
            uu = w0 * ua[0] + w1 * ub[0] + w2 * uc[0]
            vv = w0 * ua[1] + w1 * ub[1] + w2 * uc[1]
            tx = np.clip((uu * (tex.shape[1] - 1)).astype(int), 0, tex.shape[1] - 1)
            ty = np.clip(((1 - vv) * (tex.shape[0] - 1)).astype(int), 0, tex.shape[0] - 1)
            cor = tex[ty, tx]
        elif vc is not None and len(vc) == len(malha.vertices):
            cv = np.asarray(vc, np.float32)[:, :3]
            cor = w0[..., None] * cv[a] + w1[..., None] * cv[b] + w2[..., None] * cv[c]
        else:
            cor = np.full(gx.shape + (3,), 200.0)
        img[y0:y1, x0:x1][ok] = np.clip(cor[ok] * luz[i], 0, 255)
    Image.fromarray(img.astype(np.uint8)).save(caminho)
