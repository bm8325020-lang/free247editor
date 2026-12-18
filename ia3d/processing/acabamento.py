"""Acabamento: a ultima passada antes de exportar, cuidando dos detalhes que o gerador erra.

Malha:
  - tira espinhos (vertice que escapa muito dos vizinhos, comum no marching cubes)
  - tira lascas soltas pequenas (sobram mesmo depois do conserto)
  - respeita o limite de triangulos do destino (Roblox: 20 mil por malha)
Cor (paleta cheia, 24 bits; o estilo PS1 continua sendo o unico que reduz a paleta):
  - contraste local (CLAHE no L do Lab): realça poro, rachadura, escama
  - vibrancia: satura mais o que esta apagado, sem estourar o que ja e forte
  - nitidez na metade da frente do atlas (a imagem de referencia)
  - sombra de cavidade: escurece dobras e realça quinas (cor por vertice),
    ou na textura, pela malha, quando ela tem UV
Tudo com numpy/cv2/scipy, sem GPU.
"""
import numpy as np
import trimesh
from scipy import sparse

LIMITE_ROBLOX = 19500     # MeshPart aceita ate 20.000 triangulos; folga para arredondamento


# --------------------------------------------------------------------------- malha
def _vizinhanca(malha: trimesh.Trimesh):
    """Matriz esparsa linha-normalizada: (A @ v) = media dos vizinhos de cada vertice."""
    e = malha.edges_unique
    n = len(malha.vertices)
    i = np.concatenate([e[:, 0], e[:, 1]])
    j = np.concatenate([e[:, 1], e[:, 0]])
    a = sparse.coo_matrix((np.ones(len(i)), (i, j)), shape=(n, n)).tocsr()
    grau = np.asarray(a.sum(1)).ravel()
    grau[grau == 0] = 1
    return sparse.diags(1.0 / grau) @ a


def tirar_espinhos(malha: trimesh.Trimesh, limite: float = 1.6, passadas: int = 3) -> trimesh.Trimesh:
    """Vertice cujo desvio da media dos vizinhos passa de `limite` x a aresta media local
    vira a media dos vizinhos. So mexe nos estourados: o resto da forma fica intacto."""
    if len(malha.faces) == 0:
        return malha
    v = malha.vertices.copy()
    for _ in range(passadas):
        A = _vizinhanca(malha)
        media = A @ v
        e = malha.edges_unique
        comp = np.linalg.norm(v[e[:, 0]] - v[e[:, 1]], axis=1)
        soma = np.bincount(e.ravel(), np.repeat(comp, 2), len(v))
        cont = np.bincount(e.ravel(), minlength=len(v)).clip(1)
        aresta = soma / cont
        desvio = np.linalg.norm(media - v, axis=1)
        ruins = desvio > limite * aresta.clip(1e-9)
        if not ruins.any():
            break
        v[ruins] = media[ruins]
        malha.vertices = v
    return malha


def tirar_lascas(malha: trimesh.Trimesh, fracao: float = 0.04) -> trimesh.Trimesh:
    partes = malha.split(only_watertight=False)
    if len(partes) <= 1:
        return malha
    maior = max(len(p.faces) for p in partes)
    boas = [p for p in partes if len(p.faces) >= maior * fracao]
    return trimesh.util.concatenate(boas)


def cavidade(malha: trimesh.Trimesh, raio_passos: int = 2) -> np.ndarray:
    """-1 (quina, convexo) .. +1 (dobra, concavo) por vertice.
    Mede para que lado da normal fica a media dos vizinhos (curvatura media discreta),
    espalhada por `raio_passos` aneis para pegar dobras largas e nao so ruido."""
    A = _vizinhanca(malha)
    v = malha.vertices
    lap = (A @ v) - v
    c = np.einsum("ij,ij->i", lap, malha.vertex_normals)
    for _ in range(raio_passos):
        c = 0.5 * c + 0.5 * (A @ c)
    escala = np.percentile(np.abs(c), 95) or 1.0
    return np.clip(c / escala, -1, 1)


# --------------------------------------------------------------------------- cor
def realcar(rgb: np.ndarray, contraste: float = 2.0, vibrancia: float = 0.35, nitidez: float = 0.0) -> np.ndarray:
    """rgb float 0..255 (H, W, 3) -> realçado. Mantem a paleta cheia (sem quantizar)."""
    import cv2
    img = np.clip(rgb, 0, 255).astype(np.uint8)
    lab = cv2.cvtColor(img, cv2.COLOR_RGB2LAB)
    clahe = cv2.createCLAHE(clipLimit=contraste, tileGridSize=(8, 8))
    lab[:, :, 0] = clahe.apply(lab[:, :, 0])
    img = cv2.cvtColor(lab, cv2.COLOR_LAB2RGB).astype(np.float32)
    if vibrancia:
        hsv = cv2.cvtColor(np.clip(img, 0, 255).astype(np.uint8), cv2.COLOR_RGB2HSV).astype(np.float32)
        s = hsv[:, :, 1] / 255.0
        s = s + vibrancia * (1 - s) * s * 2.0      # sobe o meio-apagado, quase nao mexe no cinza puro nem no ja forte
        hsv[:, :, 1] = np.clip(s, 0, 1) * 255
        img = cv2.cvtColor(hsv.astype(np.uint8), cv2.COLOR_HSV2RGB).astype(np.float32)
    if nitidez:
        borr = cv2.GaussianBlur(img, (0, 0), 1.2)
        img = img + nitidez * (img - borr)
    return np.clip(img, 0, 255)


def _sombrear_vertices(malha: trimesh.Trimesh, forca: float):
    cor = np.asarray(malha.visual.vertex_colors, dtype=np.float32)
    c = cavidade(malha)
    fator = 1.0 - forca * np.clip(c, 0, 1) + forca * 0.35 * np.clip(-c, 0, 1)
    cor[:, :3] = np.clip(cor[:, :3] * fator[:, None], 0, 255)
    # realce de cor tambem na cor por vertice (como uma "imagem" de 1 linha)
    cor[:, :3] = realcar(cor[None, :, :3], contraste=1.5, vibrancia=0.3)[0]
    malha.visual.vertex_colors = cor.astype(np.uint8)


def _sombrear_textura(malha: trimesh.Trimesh, forca: float):
    """Pinta a cavidade NA textura: cada triangulo escurece a regiao de UV que ele usa.
    Como frente e costas usam metades separadas do atlas, uma nao suja a outra."""
    import cv2
    from PIL import Image
    mat = malha.visual.material
    tex = getattr(mat, "baseColorTexture", None) or getattr(mat, "image", None)
    if tex is None or malha.visual.uv is None:
        return
    img = np.asarray(tex.convert("RGB")).astype(np.float32)
    h, w = img.shape[:2]
    # cavidade calculada na malha soldada (a texturizada tem vertices separados por face)
    soldada = malha.copy()
    soldada.merge_vertices(merge_tex=True, merge_norm=True)
    c_sold = cavidade(soldada)
    _, idx = soldada.nearest.vertex(malha.vertices) if hasattr(soldada, "nearest") else (None, None)
    c = c_sold[idx] if idx is not None else np.zeros(len(malha.vertices))
    fator_v = 1.0 - forca * np.clip(c, 0, 1) + forca * 0.35 * np.clip(-c, 0, 1)
    mapa = np.zeros((h, w), np.float32)
    peso = np.zeros((h, w), np.float32)
    uv = malha.visual.uv
    for f in malha.faces:
        pts = np.stack([uv[f, 0] * (w - 1), (1 - uv[f, 1]) * (h - 1)], 1).astype(np.int32)
        val = float(fator_v[f].mean())
        cv2.fillConvexPoly(mapa, pts, val)
        cv2.fillConvexPoly(peso, pts, 1.0)
    mapa = np.where(peso > 0, mapa, 1.0)
    mapa = cv2.GaussianBlur(mapa, (0, 0), 2.0)
    img = np.clip(img * mapa[:, :, None], 0, 255)
    nova = Image.fromarray(img.astype(np.uint8))
    if hasattr(mat, "baseColorTexture"):
        mat.baseColorTexture = nova
    else:
        mat.image = nova


def realcar_textura(malha: trimesh.Trimesh, nitidez_frente: float = 0.6):
    from PIL import Image
    mat = getattr(malha.visual, "material", None)
    tex = getattr(mat, "baseColorTexture", None) if mat is not None else None
    if tex is None:
        return
    img = np.asarray(tex.convert("RGB")).astype(np.float32)
    w = img.shape[1]
    frente = realcar(img[:, : w // 2], contraste=2.0, vibrancia=0.35, nitidez=nitidez_frente)
    costas = realcar(img[:, w // 2:], contraste=1.6, vibrancia=0.35, nitidez=0.0)
    mat.baseColorTexture = Image.fromarray(np.concatenate([frente, costas], 1).astype(np.uint8))


# --------------------------------------------------------------------------- etapas
def limpar_malha(malha: trimesh.Trimesh, organico: bool = False) -> trimesh.Trimesh:
    """Logo depois do conserto, antes de reduzir e colorir."""
    malha = tirar_lascas(malha)
    malha = tirar_espinhos(malha, limite=1.3 if organico else 1.6)
    if organico:
        trimesh.smoothing.filter_taubin(malha, lamb=0.5, nu=-0.53, iterations=2)
    return malha


def limite_faces(faces: int, destino: str) -> int:
    return min(faces, LIMITE_ROBLOX) if destino == "roblox" else faces


def finalizar_cor(malha: trimesh.Trimesh, sombra: float = 0.35) -> trimesh.Trimesh:
    """Por ultimo, antes de exportar. Nunca derruba a geracao: e acabamento."""
    try:
        if isinstance(malha.visual, trimesh.visual.TextureVisuals):
            realcar_textura(malha)
            _sombrear_textura(malha, sombra)
        elif getattr(malha.visual, "vertex_colors", None) is not None:
            _sombrear_vertices(malha, sombra)
    except Exception:
        import traceback
        traceback.print_exc()
    return malha
