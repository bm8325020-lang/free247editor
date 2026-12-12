"""Manda pedidos para a GPU do Kaggle (2x T4) e baixa os modelos prontos.
Token do Kaggle em ~/.kaggle/access_token (nunca no repositorio).
Uso: python -m nuvem.rodar_gpu pedidos.json [pasta_saida] [--cpu]
pedidos.json = lista de {"nome", "texto", "altura"?, "faces"?, "semente"?}"""
import json
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from nuvem.pacote import script

RAIZ = Path(__file__).resolve().parent.parent
SLUG = "ia3d-gpu"
SLUG_CPU = "ia3d-cpu"
KAGGLE = str(Path(sys.executable).parent / "kaggle")


def _usuario():
    for l in subprocess.run([KAGGLE, "config", "view"], capture_output=True, text=True).stdout.splitlines():
        if "username" in l:
            return l.split(":")[1].strip()
    raise RuntimeError("kaggle sem usuario configurado")


def rodar(pedidos, saida: Path, limite_s=3 * 3600, cpu=False):
    """cpu=True: roda numa sessao SEM GPU do Kaggle (nao gasta a cota semanal de GPU).
    Bem mais lento (dezenas de minutos por modelo), mas continua funcionando quando a
    cota de GPU acaba."""
    usuario = _usuario()
    slug = SLUG_CPU if cpu else SLUG
    if cpu:
        limite_s = max(limite_s, 11 * 3600)
    pasta = Path(tempfile.mkdtemp())
    (pasta / "ia3d_gpu.py").write_text(script(pedidos))
    (pasta / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{usuario}/{slug}", "title": slug, "code_file": "ia3d_gpu.py", "language": "python",
        "kernel_type": "script", "is_private": True, "enable_gpu": not cpu, "enable_internet": True,
        **({} if cpu else {"machine_shape": "NvidiaTeslaT4"}), "dataset_sources": [], "competition_sources": [], "kernel_sources": []}))
    subprocess.run([KAGGLE, "kernels", "push", "-p", str(pasta)] + ([] if cpu else ["--accelerator", "NvidiaTeslaT4"]),
                   check=True)
    t0 = time.time()
    time.sleep(30)
    while True:
        st = subprocess.run([KAGGLE, "kernels", "status", f"{usuario}/{slug}"], capture_output=True, text=True).stdout
        print(f"[{time.time() - t0:5.0f}s] {st.strip().split()[-1]}", flush=True)
        if any(x in st for x in ("COMPLETE", "ERROR", "CANCEL")):
            break
        if time.time() - t0 > limite_s:
            raise TimeoutError("Kaggle demorou demais")
        time.sleep(30)
    tmp = Path(tempfile.mkdtemp())
    subprocess.run([KAGGLE, "kernels", "output", f"{usuario}/{slug}", "-p", str(tmp), "-o"], check=True,
                   capture_output=True)
    saida.mkdir(parents=True, exist_ok=True)
    for p in (tmp / "saida").glob("*") if (tmp / "saida").exists() else []:
        shutil.rmtree(saida / p.name, ignore_errors=True)
        shutil.copytree(p, saida / p.name)
    log = next(tmp.glob("*.log"), None)
    if log:
        shutil.copy(log, saida / "kaggle.log")
    shutil.rmtree(tmp, ignore_errors=True)
    shutil.rmtree(pasta, ignore_errors=True)
    return saida


if __name__ == "__main__":
    cpu = "--cpu" in sys.argv
    args = [a for a in sys.argv[1:] if a != "--cpu"]
    ped = json.load(open(args[0]))
    out = Path(args[1]) if len(args) > 1 else RAIZ / "exports" / "nuvem"
    rodar(ped, out, cpu=cpu)
    for p in ped:
        ok = (out / p["nome"] / "modelo.glb").exists()
        print(("OK   " if ok else "FALHOU ") + p["nome"])
