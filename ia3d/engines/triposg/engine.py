"""TripoSG (VAST AI, licenca MIT): imagem -> forma 3D bem detalhada (dente, dedo, costela).
Muito melhor que o TripoSR, mas mais lento: em CPU com bfloat16 leva minutos por modelo.

Codigo em engines/triposg/repo, com ajustes para CPU:
  - sem `diso` (so CUDA): a malha sai pelo marching cubes do scikit-image;
  - sem float16/cuda fixos no codigo;
  - a faixa perto da superficie reproduz a saturacao do float16 (senao refina o volume todo);
  - o recorte de fundo BriaRMBG do repositorio original foi removido (licenca nao comercial):
    a imagem chega aqui ja recortada pelo rembg/u2net do pipeline.
Pesos: VAST-AI/TripoSG no Hugging Face (MIT)."""
import gc
import sys
import time
from pathlib import Path

import numpy as np

from engines.base import Motor

_REPO = Path(__file__).parent / "repo"


class TripoSG(Motor):
    entrada = "rgba"          # quer o recorte com alfa; compoe em branco aqui
    # o TripoSG devolve +Y para cima e frente em +Z; aqui a malha e girada para o mesmo
    # jeito do TripoSR (+Z para cima, frente em +X), e o resto do pipeline e do jogo
    # (orientar -90, textura_frontal "+x", PS1.FRENTE_X no Godot) vale igual
    pesado = True             # ~7 GB de pesos: descarrega entre geracoes

    def __init__(self, passos: int = 15, profundidade: int = 8, bf16: bool = True):
        super().__init__("triposg", "MIT", precisa_gpu=False)
        self.passos = passos
        self.profundidade = profundidade
        self.bf16 = bf16
        self._pipe = None

    def _carregar(self):
        if self._pipe is None:
            import torch
            if str(_REPO) not in sys.path:
                sys.path.insert(0, str(_REPO))
            # o diffusers so carrega componentes de modulos ja importados
            import triposg.models.autoencoders.autoencoder_kl_triposg  # noqa: F401
            import triposg.models.transformers.triposg_transformer  # noqa: F401
            import triposg.schedulers.scheduling_rectified_flow  # noqa: F401
            from huggingface_hub import snapshot_download
            from triposg.pipelines.pipeline_triposg import TripoSGPipeline
            tipo = torch.bfloat16 if self.bf16 else torch.float32
            self._pipe = TripoSGPipeline.from_pretrained(snapshot_download("VAST-AI/TripoSG")).to("cpu", tipo)
            gc.collect()
        return self._pipe

    def descarregar(self):
        self._pipe = None
        gc.collect()

    @staticmethod
    def _entrada(rgba):
        """Recorta pelo alfa, compoe em fundo branco e deixa quadrado com 10% de margem
        (o mesmo preparo do script oficial)."""
        from PIL import Image
        im = rgba.convert("RGBA")
        a = np.asarray(im)
        ys, xs = np.where(a[..., 3] > 20)
        if len(xs):
            im = im.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
        w, h = im.size
        s = int(max(w, h) * 1.2)
        fundo = Image.new("RGBA", (s, s), (255, 255, 255, 255))
        fundo.alpha_composite(im, ((s - w) // 2, (s - h) // 2))
        return fundo.convert("RGB").resize((512, 512), Image.LANCZOS)

    def gerar(self, imagem, saida: Path, semente: int = 0) -> Path:
        import torch
        import trimesh
        pipe = self._carregar()
        t = time.time()
        with torch.no_grad():
            r = pipe(image=self._entrada(imagem), generator=torch.Generator().manual_seed(semente),
                     num_inference_steps=self.passos, guidance_scale=7.0, use_flash_decoder=False,
                     dense_octree_depth=self.profundidade - 1, hierarchical_octree_depth=self.profundidade)
        v, f = r.samples[0]
        if v is None:
            raise RuntimeError("TripoSG nao achou superficie")
        malha = trimesh.Trimesh(v.astype(np.float32), np.ascontiguousarray(f))
        # X->Y, Y->Z, Z->X (rotacao de verdade, det +1: nao espelha)
        rot = np.eye(4)
        rot[:3, :3] = [[0, 0, 1], [1, 0, 0], [0, 1, 0]]
        malha.apply_transform(rot)
        print(f"triposg: {len(malha.faces)} faces em {time.time() - t:.0f}s", flush=True)
        saida.parent.mkdir(parents=True, exist_ok=True)
        malha.export(saida)
        return saida
