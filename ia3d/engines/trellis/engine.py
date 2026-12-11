"""TRELLIS (Microsoft, MIT). Texto ou imagem -> 3D. Precisa de GPU NVIDIA (~16 GB).
Aqui so o adaptador: roda na Fase 2 (GPU do Kaggle). ATENCAO: depende do nvdiffrast,
cuja licenca da NVIDIA e so para pesquisa/avaliacao -> verificar antes de uso comercial."""
from pathlib import Path

from engines.base import Motor, MotorIndisponivel, tem_cuda


class Trellis(Motor):
    def __init__(self):
        super().__init__("trellis", "MIT (dependencia nvdiffrast: so pesquisa)", precisa_gpu=True)

    def disponivel(self):
        return (tem_cuda(), "precisa de GPU NVIDIA; use a Fase 2 (Kaggle)")

    def gerar(self, imagem, saida: Path) -> Path:
        raise MotorIndisponivel("TRELLIS precisa de GPU NVIDIA. Vai rodar pela Fase 2 (Kaggle).")
