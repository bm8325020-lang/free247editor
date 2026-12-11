"""Contrato comum dos motores de geracao 3D."""
from dataclasses import dataclass
from pathlib import Path

from PIL import Image


class MotorIndisponivel(RuntimeError):
    """O motor existe no projeto, mas nao roda nesta maquina (ex.: precisa de GPU)."""


@dataclass
class Motor:
    nome: str
    licenca: str
    precisa_gpu: bool

    def disponivel(self) -> tuple[bool, str]:
        return True, ""

    def gerar(self, imagem: Image.Image, saida: Path) -> Path:
        """Recebe a imagem de referencia (fundo removido) e grava uma malha GLB em `saida`."""
        raise NotImplementedError


def tem_cuda() -> bool:
    try:
        import torch
        return torch.cuda.is_available()
    except ImportError:
        return False
