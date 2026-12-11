"""Texto -> imagem de referencia, antes do motor 3D.
SD-Turbo (Stability AI): 1 passo, 512px, roda em CPU.
LICENCA A VERIFICAR: o repositorio ja teve licenca so nao comercial; hoje a Stability
fala em Community License (gratis abaixo de US$ 1 mi/ano). Conferir antes de vender."""
from PIL import Image


class TextoParaImagem:
    nome = "sd-turbo"

    def __init__(self):
        self._pipe = None

    def gerar(self, prompt: str, semente: int = 0) -> Image.Image:
        import torch
        from diffusers import AutoPipelineForText2Image
        if self._pipe is None:
            self._pipe = AutoPipelineForText2Image.from_pretrained("stabilityai/sd-turbo", dtype=torch.float32)
        g = torch.Generator("cpu").manual_seed(semente)
        return self._pipe(prompt=prompt, num_inference_steps=1, guidance_scale=0.0, generator=g).images[0]
