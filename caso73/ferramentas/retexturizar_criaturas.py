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

CRIATURAS = {"criatura_esqueleto": "00016", "criatura_rastejante": "00019",
             "criatura_sorriso": "00020", "criatura_boca": "00021"}
FACES = int(sys.argv[1]) if len(sys.argv) > 1 else 20000

for nome, n in CRIATURAS.items():
    pasta = RAIZ / "ia3d" / "exports" / n
    m = trimesh.load(pasta / "bruto.glb", force="mesh")
    m = mesh_repair.consertar(m)
    m = optimization.reduzir(m, FACES)
    m = texture.orientar_e_escalar(m, 2.1, -90.0)
    m = texture.textura_frontal(m, Image.open(pasta / "objeto.png"), "+x")
    saida = RAIZ / "caso73" / "modelos" / f"{nome}.glb"
    m.export(saida)
    print(nome, len(m.faces), "faces ->", saida.name)
