"""TRELLIS.2 (Microsoft, MIT). Imagem -> 3D com PBR. Precisa de GPU NVIDIA (relatos: 24 GB; versao da comunidade com 8 GB).
Aqui so o adaptador: roda na Fase 2 (GPU do Kaggle). ATENCAO: depende do nvdiffrast,
cuja licenca da NVIDIA e so para pesquisa/avaliacao -> verificar antes de uso comercial."""
from pathlib import Path

from engines.base import Motor, MotorIndisponivel, tem_cuda


class Trellis2(Motor):
    def __init__(self):
        super().__init__("trellis2", "MIT (dependencia nvdiffrast: so pesquisa)", precisa_gpu=True)

    def disponivel(self):
        return (tem_cuda(), "precisa de GPU NVIDIA; use a Fase 2 (Kaggle)")

    def gerar(self, imagem, saida: Path) -> Path:
        raise MotorIndisponivel("TRELLIS.2 precisa de GPU NVIDIA. Vai rodar pela Fase 2 (Kaggle).")
