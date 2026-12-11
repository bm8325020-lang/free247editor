"""Roda NO KAGGLE (GPU gratis): imagem -> modelo 3D com textura de verdade.
Forma: Hunyuan3D-2mini turbo. Textura: Hunyuan3D-Paint (turbo).
Nao rode este arquivo direto: o kaggle/rodar.py coloca a imagem aqui dentro e envia.
LICENCA dos modelos gerados: Tencent Hunyuan 3D 2.0 Community License
(nao vale na Uniao Europeia, no Reino Unido e na Coreia do Sul)."""
import base64, io, os, subprocess, sys, time

IMAGEM_B64 = "__IMAGEM__"
FACES = int("__FACES__")
T0 = time.time()


def sh(c):
    print("$", c, flush=True)
    subprocess.run(c, shell=True, check=True)


def passo(t):
    print(f"[{time.time() - T0:6.0f}s] {t}", flush=True)


passo("instalando")
sh("git clone --depth 1 https://github.com/Tencent/Hunyuan3D-2 /kaggle/working/h3d")
os.chdir("/kaggle/working/h3d")
sh("pip install -q ninja pybind11 diffusers==0.31.0 transformers==4.46.3 'huggingface_hub<0.26' "
   "einops omegaconf trimesh pymeshlab pygltflib xatlas accelerate opencv-python-headless")
sh("cd hy3dgen/texgen/custom_rasterizer && pip install -q --no-build-isolation .")
sh("cd hy3dgen/texgen/differentiable_renderer && pip install -q --no-build-isolation .")
sys.path.insert(0, ".")

import torch
from PIL import Image
passo(f"GPU: {torch.cuda.get_device_name(0)}")
img = Image.open(io.BytesIO(base64.b64decode(IMAGEM_B64))).convert("RGBA")
img.save("/kaggle/working/entrada.png")

from hy3dgen.shapegen import Hunyuan3DDiTFlowMatchingPipeline, FaceReducer, FloaterRemover, DegenerateFaceRemover
passo("forma")
forma = Hunyuan3DDiTFlowMatchingPipeline.from_pretrained(
    "tencent/Hunyuan3D-2mini", subfolder="hunyuan3d-dit-v2-mini-turbo", use_safetensors=True)
malha = forma(image=img, num_inference_steps=5, octree_resolution=380, num_chunks=20000,
              generator=torch.manual_seed(0), output_type="trimesh")[0]
malha = FloaterRemover()(malha)
malha = DegenerateFaceRemover()(malha)
malha = FaceReducer()(malha, max_facenum=FACES)
malha.export("/kaggle/working/forma.glb")
del forma
torch.cuda.empty_cache()

from hy3dgen.texgen import Hunyuan3DPaintPipeline
passo("textura")
pintor = Hunyuan3DPaintPipeline.from_pretrained("tencent/Hunyuan3D-2", subfolder="hunyuan3d-paint-v2-0-turbo")
malha = pintor(malha, image=img)
malha.export("/kaggle/working/modelo.glb")
os.chdir("/kaggle/working")
sh("rm -rf /kaggle/working/h3d")
passo("PRONTO modelo.glb")
