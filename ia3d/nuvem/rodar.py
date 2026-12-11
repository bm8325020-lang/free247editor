"""Manda uma imagem para o Kaggle gerar o modelo 3D com textura na GPU e baixa o resultado.
Precisa do token do Kaggle em ~/.kaggle/access_token (nunca no repositorio).
Uso: python -m nuvem.rodar imagem_rgba.png pasta_saida [faces]"""
import base64, io, json, shutil, subprocess, sys, tempfile, time
from pathlib import Path

from PIL import Image

AQUI = Path(__file__).parent
NOME = "caso73-ia3d-gpu"


def main():
    imagem, saida = Path(sys.argv[1]), Path(sys.argv[2])
    faces = int(sys.argv[3]) if len(sys.argv) > 3 else 40000
    usuario = [l.split(":")[1].strip() for l in subprocess.run(
        ["kaggle", "config", "view"], capture_output=True, text=True).stdout.splitlines() if "username" in l][0]
    buf = io.BytesIO()
    Image.open(imagem).convert("RGBA").resize((512, 512)).save(buf, "PNG", optimize=True)
    codigo = (AQUI / "gerar_gpu.py").read_text().replace("__IMAGEM__", base64.b64encode(buf.getvalue()).decode()) \
        .replace("__FACES__", str(faces))
    pasta = Path(tempfile.mkdtemp())
    (pasta / "gerar_gpu.py").write_text(codigo)
    (pasta / "kernel-metadata.json").write_text(json.dumps({
        "id": f"{usuario}/{NOME}", "title": NOME, "code_file": "gerar_gpu.py", "language": "python",
        "kernel_type": "script", "is_private": True, "enable_gpu": True, "enable_internet": True,
        "dataset_sources": [], "competition_sources": [], "kernel_sources": []}))
    subprocess.run(["kaggle", "kernels", "push", "-p", str(pasta)], check=True)
    t0 = time.time()
    while True:
        time.sleep(30)
        st = subprocess.run(["kaggle", "kernels", "status", f"{usuario}/{NOME}"], capture_output=True, text=True).stdout
        print(f"{time.time() - t0:5.0f}s {st.strip()}", flush=True)
        if any(s in st.lower() for s in ("complete", "error", "cancel")):
            break
    saida.mkdir(parents=True, exist_ok=True)
    subprocess.run(["kaggle", "kernels", "output", f"{usuario}/{NOME}", "-p", str(saida)])
    shutil.rmtree(pasta)


if __name__ == "__main__":
    main()
