"""Refaz as criaturas do susto com mais detalhe: 20 mil faces (eram 8 mil) e a
imagem de referencia projetada como textura, no lugar da cor por vertice.
Roda com o Python do ia3d:  ia3d/.venv/bin/python caso73/ferramentas/retexturizar_criaturas.py
"""
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "ia3d"))
import trimesh
from PIL import Image
from processing import mesh_repair, optimization, texture

# nome no jogo -> (pasta em ia3d/exports, altura em metros)
CRIATURAS = {"criatura_esqueleto": ("00016", 2.1), "criatura_rastejante": ("00019", 2.1),
             "criatura_sorriso": ("00020", 2.1), "criatura_boca": ("00021", 2.1),
             "zuleica": ("00023", 1.55)}
# cor de cada um (brilho -> cor): escuro = boca e dobras, meio = pele, claro = brilho
CARNE = (0.0, (25, 4, 6)), (0.18, (110, 18, 20))
PALETAS = {
    "criatura_boca": [*CARNE, (0.45, (92, 104, 80)), (0.75, (150, 160, 128)), (1.0, (215, 214, 180))],     # cinza esverdeado, podre
    "criatura_sorriso": [*CARNE, (0.45, (98, 78, 112)), (0.75, (160, 140, 170)), (1.0, (222, 210, 225))],  # roxo palido, afogado
    "criatura_esqueleto": [(0.0, (12, 8, 6)), (0.3, (70, 45, 30)), (0.6, (160, 145, 120)), (1.0, (235, 228, 205))],  # osso sujo
    "criatura_rastejante": [*CARNE, (0.45, (150, 70, 62)), (0.75, (200, 130, 115)), (1.0, (240, 205, 190))],  # carne viva
}
SO = sys.argv[2:]   # opcional: so estes nomes
FACES = int(sys.argv[1]) if len(sys.argv) > 1 else 20000

for nome, (n, altura) in CRIATURAS.items():
    if SO and nome not in SO:
        continue
    pasta = RAIZ / "ia3d" / "exports" / n
    m = trimesh.load(pasta / "bruto.glb", force="mesh")
    m = mesh_repair.consertar(m)
    m = optimization.reduzir(m, FACES)
    m = texture.orientar_e_escalar(m, altura, -90.0)
    m = texture.textura_frontal(m, Image.open(pasta / "objeto.png"), "+x")
    if nome in PALETAS:
        mat = m.visual.material
        mat.baseColorTexture = texture.mapa_gradiente(mat.baseColorTexture, PALETAS[nome])
    saida = RAIZ / "caso73" / "modelos" / f"{nome}.glb"
    m.export(saida)
    print(nome, len(m.faces), "faces ->", saida.name)
