"""Monta o script que roda no Kaggle (GPU): o codigo da ia3d vai embutido (tar.gz em base64)
e os pedidos entram no lugar de __PEDIDOS__. O app Android usa o mesmo modelo de script.

  python -m nuvem.pacote modelo caminho.py     -> grava o script com __PEDIDOS__ em aberto
"""
import base64
import io
import json
import sys
import tarfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent

ARQUIVOS = {
    "backend/__init__.py": RAIZ / "backend/__init__.py",
    "backend/prompt_parser.py": RAIZ / "backend/prompt_parser.py",
    "trabalhador.py": RAIZ / "nuvem/trabalhador.py",
}
for p in (RAIZ / "processing").glob("*.py"):
    ARQUIVOS[f"processing/{p.name}"] = p
_TSG = RAIZ / "engines/triposg/repo/triposg"
for p in _TSG.rglob("*.py"):
    ARQUIVOS[f"triposg_repo/triposg/{p.relative_to(_TSG)}"] = p

LANCADOR = r'''# ia3d na GPU do Kaggle (gerado por nuvem/pacote.py; nao edite a mao)
import base64, io, json, os, subprocess, sys, tarfile, time
PEDIDOS = json.loads(base64.b64decode("__PEDIDOS__").decode())
PACOTE = "__PACOTE__"
T0 = time.time()
def passo(t): print(f"[{time.time() - T0:6.0f}s] {t}", flush=True)
COD = "/tmp/ia3d"
tarfile.open(fileobj=io.BytesIO(base64.b64decode(PACOTE))).extractall(COD)
passo("instalando")
subprocess.run("pip install -q diffusers==0.43.0 einops omegaconf jaxtyping typeguard trimesh "
               "fast_simplification 'rembg[cpu]' opencv-python-headless scikit-image", shell=True, check=True)
import torch
n = max(1, torch.cuda.device_count())
SAIDA = "/kaggle/working/saida"
os.makedirs(SAIDA, exist_ok=True)
grupos = [PEDIDOS[i::n] for i in range(n)]
procs = []
for i, g in enumerate(grupos):
    if not g:
        continue
    arq = f"/tmp/pedidos{i}.json"
    json.dump(g, open(arq, "w"))
    env = dict(os.environ, CUDA_VISIBLE_DEVICES=str(i))
    procs.append(subprocess.Popen([sys.executable, f"{COD}/trabalhador.py", arq, SAIDA], env=env))
    time.sleep(20)   # nao baixam os mesmos pesos ao mesmo tempo
for p in procs:
    p.wait()
passo("FIM")
'''


def pacote_b64() -> str:
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tar:
        for nome, caminho in sorted(ARQUIVOS.items()):
            tar.add(str(caminho), arcname=nome)
    return base64.b64encode(buf.getvalue()).decode()


def modelo() -> str:
    return LANCADOR.replace("__PACOTE__", pacote_b64())


def script(pedidos: list) -> str:
    return modelo().replace("__PEDIDOS__", base64.b64encode(json.dumps(pedidos).encode()).decode())


if __name__ == "__main__":
    if sys.argv[1] == "modelo":
        Path(sys.argv[2]).write_text(modelo())
        print(f"{sys.argv[2]}: {len(modelo()) // 1024} KB")
