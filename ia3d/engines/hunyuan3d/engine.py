"""Hunyuan3D-2mini turbo (Tencent): imagem -> forma 3D detalhada. Roda em CPU em bfloat16
(~2 min com AMX/AVX512-BF16, ~9 GB de RAM). A textura oficial do Hunyuan precisa de GPU; aqui a cor vem da projecao
da imagem de referencia nos vertices (processing.texture.projetar_cor).

Codigo em engines/hunyuan3d/repo (Tencent/Hunyuan3D-2), com um ajuste: os pesos do DINOv2
sao renomeados para o transformers 5 (engines/compat.py).

LICENCA: Tencent Hunyuan 3D 2.0 Community License. NAO vale na Uniao Europeia, no Reino
Unido e na Coreia do Sul: os modelos gerados nao podem ser usados nem exibidos la. Acima
de 1 milhao de usuarios ativos por mes precisa de licenca da Tencent. Um jogo publicado
no mundo todo com modelos deste motor tem que excluir esses paises da loja."""
import gc
import sys
from pathlib import Path

from engines.base import Motor

_REPO = Path(__file__).parent / "repo"


class Hunyuan3D(Motor):
    entrada = "rgba"          # quer a imagem com fundo transparente
    y_para_cima = True        # a malha ja sai com +Y para cima e frente em +Z
    pesado = True             # descarrega tudo entre geracoes (RAM)

    def __init__(self, passos: int = 5, resolucao: int = 128):
        super().__init__("hunyuan3d", "Tencent Hunyuan 3D 2.0 Community License (sem UE/Reino Unido/Coreia do Sul)",
                         precisa_gpu=False)
        self.passos = passos
        self.resolucao = resolucao
        self._pipe = None

    def _carregar(self):
        if self._pipe is None:
            import torch
            for p in (str(_REPO), str(Path(__file__).resolve().parents[2])):
                if p not in sys.path:
                    sys.path.insert(0, p)
            from hy3dgen.shapegen import Hunyuan3DDiTFlowMatchingPipeline
            self._pipe = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained(
                "tencent/Hunyuan3D-2mini", subfolder="hunyuan3d-dit-v2-mini-turbo",
                use_safetensors=True, device="cpu", dtype=torch.bfloat16)
            gc.collect()
        return self._pipe

    def descarregar(self):
        self._pipe = None
        gc.collect()

    def gerar(self, imagem, saida: Path, semente: int = 0) -> Path:
        import torch
        from processing.texture import projetar_cor
        pipe = self._carregar()
        malha = pipe(image=imagem, num_inference_steps=self.passos, octree_resolution=self.resolucao,
                     num_chunks=8000, generator=torch.manual_seed(semente), output_type="trimesh")[0]
        malha = projetar_cor(malha, imagem)
        saida.parent.mkdir(parents=True, exist_ok=True)
        malha.export(saida)
        return saida
