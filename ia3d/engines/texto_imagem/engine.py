"""Texto -> imagem de referencia, antes do motor 3D.

Dois modelos da Stability AI, os dois com 1 passo e rodando em CPU:
  - sdxl-turbo (padrao): obedece bem melhor o texto ("objeto sozinho, fundo liso").
    Roda em bfloat16 (~7 GB de RAM); rapido em CPU com AMX/AVX512-BF16.
  - sd-turbo: menor e mais rapido, mas costuma desenhar a cena inteira em volta.
Licenca dos dois: Stability AI Community License (LICENSE.md de 05/07/2024). Uso comercial
gratis abaixo de US$ 1 mi/ano, com registro obrigatorio em stability.ai/community-license."""
from PIL import Image

MODELOS = {
    "sdxl-turbo": ("stabilityai/sdxl-turbo", "fp16"),
    "sd-turbo": ("stabilityai/sd-turbo", None),
}


class TextoParaImagem:
    def __init__(self, modelo: str = "sdxl-turbo"):
        self.nome = modelo
        self._pipe = None

    def _carregar(self):
        if self._pipe is None:
            import torch
            from diffusers import AutoPipelineForText2Image
            repo, variante = MODELOS[self.nome]
            tipo = torch.bfloat16 if self.nome == "sdxl-turbo" else torch.float32
            self._pipe = AutoPipelineForText2Image.from_pretrained(repo, dtype=tipo, variant=variante)
        return self._pipe

    def gerar(self, prompt: str, semente: int = 0, largura: int = 512, altura: int = 512) -> Image.Image:
        import torch
        pipe = self._carregar()
        g = torch.Generator("cpu").manual_seed(semente)
        return pipe(prompt=prompt, num_inference_steps=1, guidance_scale=0.0, generator=g,
                    width=largura, height=altura).images[0]
