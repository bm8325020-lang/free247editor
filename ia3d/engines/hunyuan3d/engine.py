"""Hunyuan3D 2.1 (Tencent). Imagem -> 3D com textura PBR. Precisa de GPU NVIDIA.
Licenca: Tencent Hunyuan Community License (licenca propria, NAO e MIT). Ler os
termos de territorio e de uso comercial antes de usar no jogo."""
from pathlib import Path

from engines.base import Motor, MotorIndisponivel, tem_cuda


class Hunyuan3D(Motor):
    def __init__(self):
        super().__init__("hunyuan3d", "Tencent Hunyuan Community License", precisa_gpu=True)

    def disponivel(self):
        return (tem_cuda(), "precisa de GPU NVIDIA; use a Fase 2 (Kaggle)")

    def gerar(self, imagem, saida: Path) -> Path:
        raise MotorIndisponivel("Hunyuan3D precisa de GPU NVIDIA. Vai rodar pela Fase 2 (Kaggle).")
