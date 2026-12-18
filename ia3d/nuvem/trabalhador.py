"""Roda NA GPU (Kaggle T4): texto -> imagem SDXL -> recorte u2net -> TripoSG -> textura -> GLB.
Tudo com licenca comercial:
  - SDXL base 1.0 (CreativeML Open RAIL++-M) + VAE fp16-fix (MIT)
  - rembg u2net (Apache 2.0)
  - TripoSG (MIT)
Uso (o lancador chama): python trabalhador.py pedidos.json pasta_saida
Cada pedido: {"nome", "texto", "altura"?, "faces"?, "estilo"?, "semente"?, "candidatas"?}"""
import gc
import json
import os
import sys
import time
import traceback

AQUI = os.path.dirname(os.path.abspath(__file__))
for p in (AQUI, os.path.join(AQUI, "triposg_repo")):
    if p not in sys.path:
        sys.path.insert(0, p)

import numpy as np
import torch
import trimesh
from PIL import Image

from backend.prompt_parser import interpretar
from processing import imagem, mesh_repair, optimization, preview, texture

T0 = time.time()
DEV = "cuda" if torch.cuda.is_available() else "cpu"
NEGATIVO = ("cropped, out of frame, cut off, close-up, head only, bust, multiple objects, "
            "two, pair, group, crowd, collection, set, many, duplicate, pattern, collage, "
            "text, watermark, blurry, scenery, room, landscape, frame, border")


def passo(t):
    print(f"[{time.time() - T0:6.0f}s] {t}", flush=True)


def _fotos(pedidos, saida):
    """Pedidos que ja trazem a FOTO (tirada no celular): pula a IA de imagem."""
    import base64
    import io
    from PIL import Image, ImageOps
    for p in pedidos:
        if not p.get("imagem"):
            continue
        try:
            pasta = os.path.join(saida, p["nome"])
            os.makedirs(pasta, exist_ok=True)
            spec = interpretar(p.get("texto") or "objeto", p.get("estilo", "realista"), p.get("altura"))
            p["_spec"] = spec
            foto = ImageOps.exif_transpose(Image.open(io.BytesIO(base64.b64decode(p["imagem"])))).convert("RGB")
            foto = imagem.quadrar(foto)
            foto.save(os.path.join(pasta, "referencia.png"))
            _, rgba = imagem.preparar_imagem(foto)
            rgba.save(os.path.join(pasta, "objeto_rgba.png"))
            p["_rgba"] = rgba
            passo(f"{p['nome']}: foto recortada ({spec.categoria}, {spec.altura_m} m)")
        except Exception:
            traceback.print_exc()
            p["_erro"] = traceback.format_exc()


def _imagens(pedidos, saida):
    pedidos = [p for p in pedidos if not p.get("imagem")]
    if not pedidos:
        return
    from diffusers import AutoencoderKL, StableDiffusionXLPipeline
    # na CPU (modo sem GPU do Kaggle) meia precisao nao roda: float32, menos passos
    meia = torch.float16 if DEV == "cuda" else torch.float32
    vae = AutoencoderKL.from_pretrained("madebyollin/sdxl-vae-fp16-fix", torch_dtype=meia)
    pipe = StableDiffusionXLPipeline.from_pretrained(
        "stabilityai/stable-diffusion-xl-base-1.0", vae=vae, torch_dtype=meia,
        variant="fp16", use_safetensors=True).to(DEV)
    pipe.set_progress_bar_config(disable=True)
    for p in pedidos:
        try:
            pasta = os.path.join(saida, p["nome"])
            os.makedirs(pasta, exist_ok=True)
            spec = interpretar(p["texto"], p.get("estilo", "realista"), p.get("altura"))
            p["_spec"] = spec
            alto = spec.categoria in ("criatura", "personagem", "fantasia") or spec.altura_m >= 1.6
            lh = (832, 1216) if alto else (1024, 1024)
            semente = int(p.get("semente", 3))
            n = int(p.get("candidatas", 4 if DEV == "cuda" else 1))
            passos = 30 if DEV == "cuda" else 20

            def gera(prompt, base):
                out = []
                for k in range(n):
                    g = torch.Generator(DEV).manual_seed(semente * 100 + base + k)
                    im = pipe(prompt=prompt, negative_prompt=NEGATIVO, width=lh[0], height=lh[1],
                              num_inference_steps=passos, guidance_scale=6.5, generator=g).images[0]
                    out.append(imagem.quadrar(im))
                return out

            cands = gera(spec.prompt_imagem, 0)
            if all(imagem.cortada(c) for c in cands):
                passo(f"{p['nome']}: todas cortadas, tentando quadro aberto")
                cands += gera("wide shot from far away, entire figure small in center with empty margin, "
                              + spec.prompt_imagem, 50)
            notas = [imagem.nota_isolamento(c) for c in cands]
            melhor = cands[int(np.argmax(notas))]
            for k, c in enumerate(cands):
                c.resize((256, 256)).save(os.path.join(pasta, f"candidata{k}.jpg"), quality=85)
            melhor.save(os.path.join(pasta, "referencia.png"))
            _, rgba = imagem.preparar_imagem(melhor)
            rgba.save(os.path.join(pasta, "objeto_rgba.png"))
            p["_rgba"] = rgba
            passo(f"{p['nome']}: imagem pronta ({spec.categoria}, {spec.altura_m} m)")
        except Exception:
            traceback.print_exc()
            p["_erro"] = traceback.format_exc()
    del pipe, vae
    gc.collect()
    torch.cuda.empty_cache()


def _entrada_triposg(rgba):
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


def _formas(pedidos, saida):
    import triposg.models.autoencoders.autoencoder_kl_triposg  # noqa: F401
    import triposg.models.transformers.triposg_transformer  # noqa: F401
    import triposg.schedulers.scheduling_rectified_flow  # noqa: F401
    from huggingface_hub import snapshot_download
    from triposg.pipelines.pipeline_triposg import TripoSGPipeline
    tipo = torch.float16 if DEV == "cuda" else torch.float32
    pipe = TripoSGPipeline.from_pretrained(snapshot_download("VAST-AI/TripoSG")).to(DEV, tipo)
    for p in pedidos:
        if "_rgba" not in p:
            continue
        try:
            pasta = os.path.join(saida, p["nome"])
            spec = p["_spec"]
            with torch.no_grad():
                r = pipe(image=_entrada_triposg(p["_rgba"]),
                         generator=torch.Generator(DEV).manual_seed(int(p.get("semente", 3))),
                         num_inference_steps=int(p.get("passos", 50 if DEV == "cuda" else 30)), guidance_scale=7.0,
                         use_flash_decoder=False, dense_octree_depth=8, hierarchical_octree_depth=9)
            v, f = r.samples[0]
            malha = trimesh.Trimesh(np.asarray(v, dtype=np.float32), np.ascontiguousarray(f))
            # TripoSG: +Y para cima, frente +Z. Gira para o jeito do TripoSR (+Z cima, frente +X)
            rot = np.eye(4)
            rot[:3, :3] = [[0, 0, 1], [1, 0, 0], [0, 1, 0]]
            malha.apply_transform(rot)
            passo(f"{p['nome']}: forma com {len(malha.faces)} faces")
            # guarda a forma BRUTA (antes de consertar/reduzir) em boa resolucao: com ela e o
            # objeto_rgba.png, o processing/reprocessar.py refaz o modelo so na CPU, sem GPU
            try:
                b = optimization.reduzir(malha.copy(), 150000)
                np.savez_compressed(os.path.join(pasta, "bruto.npz"), v=b.vertices.astype(np.float32),
                                    f=b.faces.astype(np.int32))
            except Exception:
                traceback.print_exc()
            malha = mesh_repair.consertar(malha)
            pers = spec.categoria in ("criatura", "personagem", "fantasia")
            malha = optimization.reduzir(malha, int(p.get("faces") or (30000 if pers else 10000)))
            malha = texture.orientar_e_escalar(malha, spec.altura_m, -90.0)
            malha = texture.textura_frontal(malha, p["_rgba"], "+x", tam=2048 if pers else 1024)
            texture.exportar_glb(malha, os.path.join(pasta, "modelo.glb"))
            try:
                preview.miniatura(malha, os.path.join(pasta, "miniatura.png"))
            except Exception:
                traceback.print_exc()
            with open(os.path.join(pasta, "info.json"), "w") as fh:
                json.dump({"nome": p["nome"], "texto": p["texto"], "categoria": spec.categoria,
                           "altura_m": spec.altura_m, "faces": len(malha.faces),
                           "prompt": spec.prompt_imagem, "segundos": round(time.time() - T0)}, fh)
            passo(f"{p['nome']}: PRONTO")
        except Exception:
            traceback.print_exc()
            p["_erro"] = traceback.format_exc()
    del pipe
    gc.collect()
    torch.cuda.empty_cache()


def main():
    pedidos = json.load(open(sys.argv[1]))
    saida = sys.argv[2]
    os.makedirs(saida, exist_ok=True)
    passo(f"{len(pedidos)} pedido(s) em {torch.cuda.get_device_name(0) if DEV == 'cuda' else 'CPU'}")
    _fotos(pedidos, saida)
    _imagens(pedidos, saida)
    _formas(pedidos, saida)
    for p in pedidos:
        if "_erro" in p:
            with open(os.path.join(saida, p["nome"], "ERRO.txt"), "w") as fh:
                fh.write(p["_erro"])


if __name__ == "__main__":
    main()
