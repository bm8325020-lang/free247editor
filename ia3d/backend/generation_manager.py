"""Fila de geracao: texto -> interpretacao -> imagem -> 3D -> conserto -> otimizacao -> GLB.
Uma geracao por vez (CPU). Tudo fica registrado em database/geracoes.db."""
import queue
import threading
import time
import traceback
from pathlib import Path

import trimesh

from backend import banco
from backend.prompt_parser import interpretar
from engines.base import MotorIndisponivel
from processing import mesh_repair, optimization, preview, texture

RAIZ = Path(__file__).resolve().parent.parent
EXPORTS = RAIZ / "exports"


def _motor(nome: str):
    if nome == "triposr":
        from engines.triposr.engine import TripoSR
        return TripoSR()
    if nome == "trellis":
        from engines.trellis.engine import Trellis
        return Trellis()
    if nome == "trellis2":
        from engines.trellis2.engine import Trellis2
        return Trellis2()
    if nome == "hunyuan3d":
        from engines.hunyuan3d.engine import Hunyuan3D
        return Hunyuan3D()
    raise ValueError(f"motor desconhecido: {nome}")


class Gerenciador:
    def __init__(self):
        self._fila: queue.Queue = queue.Queue()
        self._motores: dict = {}
        self._texto_imagem = None
        threading.Thread(target=self._trabalhar, daemon=True).start()

    def pedir(self, texto: str, motor: str = "triposr", estilo: str = "realista",
              faces: int = 6000, altura_m: float | None = None, semente: int = 0) -> int:
        spec = interpretar(texto, estilo, altura_m)
        id_ = banco.criar(texto, spec.dict(), motor)
        self._fila.put((id_, spec, motor, faces, semente))
        return id_

    def gerar_agora(self, *a, **k) -> dict:
        """Versao sincrona (linha de comando e testes)."""
        id_ = self.pedir(*a, **k)
        while banco.obter(id_)["status"] not in ("pronto", "erro"):
            time.sleep(0.5)
        return banco.obter(id_)

    def _trabalhar(self):
        while True:
            id_, spec, nome_motor, faces, semente = self._fila.get()
            t0 = time.time()
            try:
                self._uma(id_, spec, nome_motor, faces, semente, t0)
            except Exception as e:
                banco.atualizar(id_, status="erro", erro=f"{type(e).__name__}: {e}",
                                segundos=round(time.time() - t0, 1))
                if not isinstance(e, MotorIndisponivel):
                    traceback.print_exc()

    def _uma(self, id_, spec, nome_motor, faces, semente, t0):
        pasta = EXPORTS / f"{id_:05d}"
        pasta.mkdir(parents=True, exist_ok=True)
        if nome_motor not in self._motores:
            self._motores[nome_motor] = _motor(nome_motor)
        motor = self._motores[nome_motor]
        ok, motivo = motor.disponivel()
        if not ok:
            raise MotorIndisponivel(motivo)
        # 1. texto -> imagem de referencia
        banco.atualizar(id_, status="gerando imagem")
        if self._texto_imagem is None:
            from engines.texto_imagem.engine import TextoParaImagem
            self._texto_imagem = TextoParaImagem()
        img = self._texto_imagem.gerar(spec.prompt_imagem, semente)
        img.save(pasta / "referencia.png")
        # 2. tira o fundo e centraliza (formato que o TripoSR espera)
        banco.atualizar(id_, status="removendo fundo", imagem=str((pasta / "referencia.png").relative_to(RAIZ)))
        img_obj = _preparar_imagem(img)
        img_obj.save(pasta / "objeto.png")
        # 3. imagem -> 3D
        banco.atualizar(id_, status="gerando 3D")
        bruto = motor.gerar(img_obj, pasta / "bruto.glb")
        malha = trimesh.load(bruto, force="mesh")
        # 4. pos-processamento
        banco.atualizar(id_, status="pos-processando")
        malha = mesh_repair.consertar(malha)
        malha = optimization.reduzir(malha, faces)
        malha = texture.orientar_e_escalar(malha, spec.altura_m)
        if spec.estilo == "ps1":
            malha = texture.estilo_ps1(malha)
        final = pasta / "modelo.glb"
        malha.export(final)
        preview.miniatura(malha, pasta / "miniatura.png")
        trimesh.load(final, force="mesh")   # confere se o GLB abre
        banco.atualizar(id_, status="pronto", segundos=round(time.time() - t0, 1),
                        faces=len(malha.faces), vertices=len(malha.vertices),
                        arquivo=str(final.relative_to(RAIZ)),
                        miniatura=str((pasta / "miniatura.png").relative_to(RAIZ)))


def _preparar_imagem(img):
    import numpy as np
    import rembg
    from PIL import Image
    sem_fundo = rembg.remove(img)   # RGBA
    a = np.asarray(sem_fundo)
    alfa = a[:, :, 3]
    ys, xs = np.where(alfa > 10)
    if len(xs) == 0:
        raise RuntimeError("o removedor de fundo apagou a imagem inteira")
    recorte = sem_fundo.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
    lado = int(max(recorte.size) / 0.85)
    quadro = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    quadro.paste(recorte, ((lado - recorte.width) // 2, (lado - recorte.height) // 2))
    # TripoSR espera fundo cinza 0.5 sem alfa
    fundo = Image.new("RGBA", quadro.size, (127, 127, 127, 255))
    return Image.alpha_composite(fundo, quadro).convert("RGB").resize((512, 512))
