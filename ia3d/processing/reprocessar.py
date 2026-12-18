"""Refaz um modelo SO NA CPU, sem GPU, a partir do que a GPU ja gerou uma vez:
  bruto.npz        forma bruta do TripoSG (~150 mil faces), antes de consertar/reduzir
  objeto_rgba.png  imagem recortada que vira a textura
Serve para mudar polígonos, altura, conserto e textura depois que a cota de GPU acabar.
Sem bruto.npz (modelos antigos), usa o modelo.glb da pasta (ja reduzido: da pra
consertar normais e textura, mas nao ganha detalhe).

Uso:
  python -m processing.reprocessar PASTA [--faces 8000] [--altura 1.2] [--suavizar 5]
         [--categoria objeto] [--saida arquivo.glb]
"""
import argparse
import json
import os

import numpy as np
import trimesh
from PIL import Image

from processing import mesh_repair, optimization, texture


def carregar_forma(pasta: str) -> tuple[trimesh.Trimesh, bool]:
    """(malha, bruta?) A bruta vem no eixo do TripoSR (+Z cima, frente +X)."""
    b = os.path.join(pasta, "bruto.npz")
    if os.path.exists(b):
        d = np.load(b)
        return trimesh.Trimesh(d["v"], d["f"], process=False), True
    m = trimesh.load(os.path.join(pasta, "modelo.glb"), force="mesh")
    m = trimesh.Trimesh(m.vertices, m.faces)       # tira a textura velha, junta vertices
    m.merge_vertices()
    return m, False


def reprocessar(pasta: str, faces: int | None = None, altura: float | None = None,
                suavizar: int = 0, saida: str | None = None, tam: int | None = None) -> str:
    info = {}
    ip = os.path.join(pasta, "info.json")
    if os.path.exists(ip):
        info = json.load(open(ip))
    pers = info.get("categoria") in ("criatura", "personagem", "fantasia")
    altura = altura or info.get("altura_m") or 1.0
    faces = faces or (30000 if pers else 10000)
    malha, bruta = carregar_forma(pasta)
    malha = mesh_repair.consertar(malha)
    if suavizar:
        malha = mesh_repair.suavizar(malha, suavizar)
    malha = optimization.reduzir(malha, faces)
    # a bruta esta deitada (+Z cima); o modelo.glb antigo ja esta em pe (+Y cima)
    malha = texture.orientar_e_escalar(malha, altura, -90.0 if bruta else 0.0)
    rgba = Image.open(os.path.join(pasta, "objeto_rgba.png"))
    malha = texture.textura_frontal(malha, rgba, "+x", tam=tam or (2048 if pers else 1024))
    saida = saida or os.path.join(pasta, "modelo.glb")
    texture.exportar_glb(malha, saida)
    return saida


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("pasta")
    ap.add_argument("--faces", type=int)
    ap.add_argument("--altura", type=float)
    ap.add_argument("--suavizar", type=int, default=0)
    ap.add_argument("--tam", type=int)
    ap.add_argument("--saida")
    a = ap.parse_args()
    print(reprocessar(a.pasta, a.faces, a.altura, a.suavizar, a.saida, a.tam))
