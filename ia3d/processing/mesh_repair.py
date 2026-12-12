"""Conserto de malha: junta vertices, tira faces quebradas e pedacos soltos, acerta normais."""
import trimesh


def consertar(malha: trimesh.Trimesh, fracao_min: float = 0.10) -> trimesh.Trimesh:
    malha.merge_vertices()
    malha.update_faces(malha.nondegenerate_faces())
    malha.update_faces(malha.unique_faces())
    malha.remove_unreferenced_vertices()
    # pedacos soltos pequenos (poeira do marching cubes)
    partes = malha.split(only_watertight=False)
    if len(partes) > 1:
        maior = max(len(p.faces) for p in partes)
        partes = [p for p in partes if len(p.faces) >= maior * fracao_min]
        malha = trimesh.util.concatenate(partes)
    trimesh.repair.fix_normals(malha)
    trimesh.repair.fill_holes(malha)
    return malha


def suavizar(malha: trimesh.Trimesh, iteracoes: int = 5) -> trimesh.Trimesh:
    """So para criaturas/formas organicas: em movel de quina reta (geladeira, armario) ARREDONDA
    e estraga. Suaviza a superficie (Taubin: tira o 'calombo' do marching cubes sem encolher
    o objeto como o Laplaciano puro encolhe)."""
    trimesh.smoothing.filter_taubin(malha, lamb=0.5, nu=-0.53, iterations=iteracoes)
    return malha
