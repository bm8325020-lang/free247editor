"""Fila de geracao: texto -> interpretacao -> imagem -> 3D -> conserto -> otimizacao -> GLB.
Uma geracao por vez (CPU). Tudo fica registrado em database/geracoes.db."""
import gc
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
CANDIDATAS = 4


def _motor(nome: str):
    if nome == "triposr":
        from engines.triposr.engine import TripoSR
        return TripoSR()
    if nome == "triposg":
        from engines.triposg.engine import TripoSG
        return TripoSG()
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
              faces: int = 6000, altura_m: float | None = None, semente: int = 0,
              imagem: str | None = None) -> int:
        """imagem: caminho de uma foto/imagem pronta; pula o texto->imagem."""
        if motor not in self._motores:
            self._motores[motor] = _motor(motor)       # so constroi; o peso carrega na hora de gerar
        vista = getattr(self._motores[motor], "vista", None)
        spec = interpretar(texto, estilo, altura_m, vista)
        id_ = banco.criar(texto, spec.dict(), motor)
        self._fila.put((id_, spec, motor, faces, semente, imagem))
        return id_

    def gerar_agora(self, *a, **k) -> dict:
        """Versao sincrona (linha de comando e testes)."""
        id_ = self.pedir(*a, **k)
        while banco.obter(id_)["status"] not in ("pronto", "erro"):
            time.sleep(0.5)
        return banco.obter(id_)

    def _trabalhar(self):
        while True:
            id_, spec, nome_motor, faces, semente, imagem = self._fila.get()
            t0 = time.time()
            try:
                self._uma(id_, spec, nome_motor, faces, semente, t0, imagem)
            except Exception as e:
                banco.atualizar(id_, status="erro", erro=f"{type(e).__name__}: {e}",
                                segundos=round(time.time() - t0, 1))
                if not isinstance(e, MotorIndisponivel):
                    traceback.print_exc()

    def _uma(self, id_, spec, nome_motor, faces, semente, t0, imagem=None):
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
        if imagem:
            from PIL import Image
            img = Image.open(imagem).convert("RGB")
            img.save(pasta / "referencia.png")
        else:
            if self._texto_imagem is None:
                from engines.texto_imagem.engine import TextoParaImagem
                self._texto_imagem = TextoParaImagem()
            # gera algumas candidatas (1 passo cada, rapido) e fica com a mais "isolada":
            # fundo liso, objeto inteiro no meio. Imagem ruim aqui = modelo 3D ruim.
            # coisa alta (gente, criatura, poste) em quadro retrato: no quadrado o gerador
            # corta cabeca e pe. Depois completa com branco ate ficar quadrado.
            alto = spec.categoria in ("criatura", "personagem") or spec.altura_m >= 1.6
            lh = (512, 768) if alto else (512, 512)
            candidatas = [_quadrar(self._texto_imagem.gerar(spec.prompt_imagem, semente * 100 + k, *lh))
                          for k in range(CANDIDATAS)]
            # se TODAS sairam cortadas (busto, pe fora do quadro), tenta de novo com
            # enquadramento mais aberto: o SDXL da zoom quando o prompt tem muito detalhe
            if all(_cortada(c) for c in candidatas):
                aberto = "wide shot from far away, entire figure small in center with empty margin, " + spec.prompt_imagem
                candidatas += [_quadrar(self._texto_imagem.gerar(aberto, semente * 100 + 50 + k, *lh))
                               for k in range(CANDIDATAS)]
            notas = [_nota_isolamento(c) for c in candidatas]
            for k, c in enumerate(candidatas):
                c.save(pasta / f"candidata{k}.png")
            img = candidatas[max(range(len(candidatas)), key=lambda k: notas[k])]
            img.save(pasta / "referencia.png")
            if getattr(motor, "pesado", False):
                self._texto_imagem = None      # libera a RAM do texto->imagem antes do motor pesado
                gc.collect()
        # 2. tira o fundo e centraliza (formato que o TripoSR espera)
        banco.atualizar(id_, status="removendo fundo", imagem=str((pasta / "referencia.png").relative_to(RAIZ)))
        img_obj, img_rgba = _preparar_imagem(img)
        img_obj.save(pasta / "objeto.png")
        # 3. imagem -> 3D
        banco.atualizar(id_, status="gerando 3D")
        img_rgba.save(pasta / "objeto_rgba.png")
        if getattr(motor, "entrada", "rgb") == "rgba":
            bruto = motor.gerar(img_rgba, pasta / "bruto.glb", semente)
        else:
            bruto = motor.gerar(img_obj, pasta / "bruto.glb")
        if getattr(motor, "pesado", False):
            motor.descarregar()
        malha = trimesh.load(bruto, force="mesh")
        # 4. pos-processamento
        banco.atualizar(id_, status="pos-processando")
        malha = mesh_repair.consertar(malha)
        if faces == 6000 and spec.categoria in ("criatura", "personagem"):
            faces = 20000     # personagem precisa de mais forma (rosto, maos)
        malha = optimization.reduzir(malha, faces)
        malha = texture.orientar_e_escalar(malha, spec.altura_m,
                                           0 if getattr(motor, "y_para_cima", False) else -90.0)
        if spec.estilo == "ps1":
            malha = texture.estilo_ps1(malha)
        elif not getattr(motor, "y_para_cima", False):
            # TripoSR: troca a cor por vertice (borrada) pela imagem projetada como textura
            tam = 1024 if spec.categoria in ("criatura", "personagem") else 512
            malha = texture.textura_frontal(malha, img_rgba, "+x", tam=tam)
        final = pasta / "modelo.glb"
        malha.export(final)
        try:
            preview.miniatura(malha, pasta / "miniatura.png")
        except Exception:
            traceback.print_exc()
        trimesh.load(final, force="mesh")   # confere se o GLB abre
        banco.atualizar(id_, status="pronto", segundos=round(time.time() - t0, 1),
                        faces=len(malha.faces), vertices=len(malha.vertices),
                        arquivo=str(final.relative_to(RAIZ)),
                        miniatura=str((pasta / "miniatura.png").relative_to(RAIZ)))


def _nota_isolamento(img) -> float:
    """0 a 1: quanto a imagem parece um objeto sozinho num fundo liso de estudio.
    Mede as bordas (Canny) na moldura da imagem: fundo liso ou degrade quase nao tem
    bordas; parede de tijolo, armario do lado ou objeto cortado tem muitas. Tambem quer
    o objeto ocupando um bom pedaco do meio."""
    import cv2
    import numpy as np
    g = cv2.cvtColor(np.asarray(img.convert("RGB")), cv2.COLOR_RGB2GRAY)
    bordas = cv2.Canny(cv2.GaussianBlur(g, (5, 5), 0), 40, 120) > 0
    b = max(8, g.shape[0] // 10)
    m = np.ones_like(bordas)
    m[b:-b, b:-b] = False
    na_moldura = bordas[m].mean()
    no_meio = bordas[~m].mean()
    limpo = np.clip(1 - na_moldura / 0.02, 0, 1)
    tem_objeto = np.clip(no_meio / 0.04, 0, 1)
    # objeto cortado pela borda (cabeca ou braco para fora do quadro) estraga o 3D:
    # conta quantos lados da imagem o objeto encosta (fundo = quase branco)
    lados = _lados_tocados(img)
    cortes = sum(1.0 for f in lados if f > 0.04) + sum(f for f in lados)
    return float(limpo * 0.75 + tem_objeto * 0.25 - 0.3 * cortes)


def _lados_tocados(img):
    """Fracao de pixels de objeto (nao-branco) em cada faixa da borda: cima, baixo, esq, dir."""
    import numpy as np
    rgb = np.asarray(img.convert("RGB")).astype(np.int16)
    objeto = (255 - rgb.min(2)) > 40
    t = max(3, rgb.shape[0] // 50)
    return [float(objeto[:t].mean()), float(objeto[-t:].mean()),
            float(objeto[:, :t].mean()), float(objeto[:, -t:].mean())]


def _quadrar(img):
    """Completa com branco ate ficar quadrado (o motor 3D e a nota esperam quadrado)."""
    from PIL import Image
    w, h = img.size
    if w == h:
        return img
    s = max(w, h)
    q = Image.new("RGB", (s, s), (255, 255, 255))
    q.paste(img, ((s - w) // 2, (s - h) // 2))
    return q


def _cortada(img) -> bool:
    """Cabeca ou lado para fora do quadro. Embaixo aceita pe e sombra encostando
    (gente em pe sempre toca o chao); so conta corte se a faixa de baixo for larga."""
    cima, baixo, esq, dir_ = _lados_tocados(img)
    return cima > 0.04 or esq > 0.04 or dir_ > 0.04 or baixo > 0.3


def _preparar_imagem(img):
    import numpy as np
    import rembg
    from PIL import Image
    # u2net (Apache 2.0). O padrao novo do rembg e o BRIA RMBG, que NAO permite uso
    # comercial sem acordo com a BRIA, e ainda gasta varios GB de RAM.
    sem_fundo = rembg.remove(img, session=rembg.new_session("u2net"))   # RGBA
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
    rgb = Image.alpha_composite(fundo, quadro).convert("RGB").resize((512, 512))
    # o RGBA sai em 1024: e dele que vem a textura (o dobro de detalhe do que o motor ve)
    return rgb, quadro.resize((1024, 1024), Image.LANCZOS)
