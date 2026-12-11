"""Texto -> imagem de referencia, antes do motor 3D.
SD-Turbo (Stability AI): 1 passo, 512px, roda em CPU.
Licenca: Stability AI Community License (LICENSE.md de 05/07/2024). Uso comercial gratis
abaixo de US$ 1 mi/ano, com registro obrigatorio em stability.ai/community-license."""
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
