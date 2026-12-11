"""TripoSR (MIT, Tripo AI e Stability AI): imagem -> 3D. Roda em CPU.
Codigo em engines/triposr/repo (torchmcubes trocado por scikit-image)."""
import sys
from pathlib import Path

from PIL import Image

from engines.base import Motor

_REPO = Path(__file__).parent / "repo"


class TripoSR(Motor):
    def __init__(self, resolucao_malha: int = 192):
        super().__init__("triposr", "MIT", precisa_gpu=False)
        self.resolucao = resolucao_malha
        self._modelo = None

    def _carregar(self):
        if self._modelo is None:
            if str(_REPO) not in sys.path:
                sys.path.insert(0, str(_REPO))
            from tsr.system import TSR
            m = TSR.from_pretrained("stabilityai/TripoSR", config_name="config.yaml", weight_name="model.ckpt")
            m.renderer.set_chunk_size(8192)
            self._modelo = m
        return self._modelo

    def gerar(self, imagem: Image.Image, saida: Path) -> Path:
        import torch
        modelo = self._carregar()
        with torch.no_grad():
            cenas = modelo([imagem], device="cpu")
            malhas = modelo.extract_mesh(cenas, True, resolution=self.resolucao)
        malha = malhas[0]
        saida.parent.mkdir(parents=True, exist_ok=True)
        malha.export(saida)
        return saida
