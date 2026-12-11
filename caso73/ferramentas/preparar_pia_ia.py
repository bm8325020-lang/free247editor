"""Prepara a pia gerada pela IA 3D (ia3d/) para a cozinha do CASO 73.
- gira a frente para +z (a IA devolveu a frente em +x)
- corta tudo acima do tampo (torneira e azulejo fundidos na malha; a torneira do
  jogo e feita a parte, para abrir de verdade)
- escala para o vao da bancada: 1.2 m x 0.92 m x 0.64 m
Uso (com o venv do ia3d): python preparar_pia_ia.py entrada.glb saida.glb [fracao_corte] [giro_y_graus]
(TripoSR: giro -90; Hunyuan3D ja sai com a frente em +z: giro 0)"""
import sys

import numpy as np
import trimesh

ent, sai = sys.argv[1], sys.argv[2]
corte = float(sys.argv[3]) if len(sys.argv) > 3 else 0.74
giro = float(sys.argv[4]) if len(sys.argv) > 4 else -90.0
m = trimesh.load(ent, force="mesh")
# frente para +z
if giro:
    m.apply_transform(trimesh.transformations.rotation_matrix(np.radians(giro), [0, 1, 0]))
y0, y1 = m.bounds[0][1], m.bounds[1][1]
limite = y0 + (y1 - y0) * corte
v = m.vertices
manter = ~(v[m.faces][:, :, 1] > limite).any(axis=1)
m.update_faces(manter)
m.remove_unreferenced_vertices()
# pedacos soltos que sobraram do corte
partes = m.split(only_watertight=False)
maior = max(len(p.faces) for p in partes)
m = trimesh.util.concatenate([p for p in partes if len(p.faces) > maior * 0.05])
alvo = np.array([1.2, 0.9, 0.64])   # o tampo de inox do jogo vai de 0.9 a 0.93
mn, mx = m.bounds
m.apply_translation([-(mn[0] + mx[0]) / 2, -mn[1], -(mn[2] + mx[2]) / 2])
m.apply_scale(alvo / (mx - mn))
# achata o topo: o corte deixou a borda de cima torta, e ela precisa encostar
# reto no tampo de inox (0.9 m)
v = m.vertices.copy()
v[v[:, 1] > 0.82, 1] = 0.9
m.vertices = v
# tira o que a IA pos dentro do vao da cuba (a cuba e feita no jogo)
c = m.triangles_center
dentro = (np.abs(c[:, 0]) < 0.31) & (np.abs(c[:, 2] + 0.0) < 0.21) & (c[:, 1] > 0.66)
m.update_faces(~dentro)
m.remove_unreferenced_vertices()
m.export(sai)
print("faces", len(m.faces), "caixa", m.bounds.round(3).tolist())
