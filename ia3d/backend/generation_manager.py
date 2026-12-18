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
from processing import acabamento, cartoon, mesh_repair, optimization, preview, texture
from processing.imagem import cortada as _cortada, nota_isolamento as _nota_isolamento, \
    preparar_imagem as _preparar_imagem, quadrar as _quadrar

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
        self.detalhar_rosto = True   # criatura/personagem/animal: cabeca redesenhada em alta resolucao
        self.destino = "roblox"      # limita a 20 mil triangulos (MeshPart); "livre" tira o limite
        threading.Thread(target=self._trabalhar, daemon=True).start()

    def pedir(self, texto: str, motor: str = "triposr", estilo: str = "jogo",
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
            alto = spec.categoria in ("criatura", "personagem", "fantasia") or spec.altura_m >= 1.6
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
            if spec.categoria in ("criatura", "personagem", "animal", "fantasia") and self.detalhar_rosto:
                # rosto: redesenha a cabeca em alta resolucao antes de virar 3D
                banco.atualizar(id_, status="detalhando o rosto")
                img.save(pasta / "referencia_sem_rosto.png")
                from processing.rosto import detalhar_rosto
                img = detalhar_rosto(img, self._texto_imagem, spec.prompt_imagem.split(",")[0], semente, pasta=pasta)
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
        organico = spec.categoria in ("criatura", "personagem", "fantasia")
        malha = acabamento.limpar_malha(malha, organico)       # espinhos e lascas
        if faces == 6000 and organico:
            faces = 20000     # personagem precisa de mais forma (rosto, maos)
        # estilo do jogo em coisa nao organica: pintura cartoon chapada (processing/cartoon.py)
        chapado = spec.estilo == "jogo" and not organico and spec.categoria != "animal"
        if chapado:
            if faces == 6000:
                faces = 19500  # limite do MeshPart no Roblox: forma de casa precisa da resolucao
            malha = cartoon.alisar(malha, 10)      # tira o degrau do marching cubes
        malha = optimization.reduzir(malha, acabamento.limite_faces(faces, self.destino))
        malha = texture.orientar_e_escalar(malha, spec.altura_m,
                                           0 if getattr(motor, "y_para_cima", False) else -90.0)
        if spec.estilo == "ps1":
            malha = texture.estilo_ps1(malha)
        elif chapado:
            malha = cartoon.pintar(malha, img_rgba, "+x")
        elif not getattr(motor, "y_para_cima", False):
            # TripoSR: troca a cor por vertice (borrada) pela imagem projetada como textura
            tam = 1024 if spec.categoria in ("criatura", "personagem", "fantasia") else 512
            malha = texture.textura_frontal(malha, img_rgba, "+x", tam=tam)
        if spec.estilo != "ps1" and not chapado:
            malha = acabamento.finalizar_cor(malha)            # paleta cheia, contraste, sombra nas dobras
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
