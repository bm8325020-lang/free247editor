"""Gera os sons novos da chuva variavel e do portao de ferro (agente de medo B).

Fontes (todas CC0, licenca conferida na pagina de cada uma, ver sons/CREDITOS.txt):
  iron_door.ogg                 https://opengameart.org/content/iron-door
  qubodup-DoorSet (Close07/08)  https://opengameart.org/content/door-open-door-close-set
  Rain OGG.zip (1..4.ogg)       https://opengameart.org/content/rain-loopable
  rain-gutter-loop_0.mp3        https://opengameart.org/content/rain-gutter-loop
  rain-thunder.ogg              https://opengameart.org/content/rain-long-thunder
As gotas (gota_1..4.wav) sao sintetizadas aqui.

Uso: python3 gerar_chuva_portao.py PASTA_COM_OS_DOWNLOADS
(PASTA: iron_door.ogg, doors/qubodup-DoorSet/ogg/, rain/1..4.ogg, gutter.mp3, thunder.ogg)
"""
import os
import subprocess
import sys
import wave

import numpy as np

SONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sons")
SR = 44100
rng = np.random.default_rng(73)


def ler(caminho, canais=1, sr=SR):
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", caminho, "-f", "f32le", "-ac", str(canais), "-ar", str(sr), "-"],
                       capture_output=True, check=True).stdout
    a = np.frombuffer(r, np.float32).copy()
    return a.reshape(-1, canais) if canais > 1 else a


def salvar_wav(nome, a, sr=SR):
    a = np.clip(a, -1, 1)
    with wave.open(os.path.join(SONS, nome), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((a * 32767).astype(np.int16).tobytes())


def salvar_ogg(nome, a, sr, q=2):
    """a: (n,) ou (n,2) float. Vorbis."""
    canais = 1 if a.ndim == 1 else a.shape[1]
    bruto = np.clip(a, -1, 1).astype(np.float32).tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(sr), "-ac", str(canais), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", str(q), os.path.join(SONS, nome)], input=bruto, check=True)


def velocidade(a, f):
    """Toca a f vezes a velocidade (f<1: mais grave e mais longo)."""
    n = int(len(a) / f)
    return np.interp(np.arange(n) * f, np.arange(len(a)), a).astype(np.float32)


def pos(mix, a, t, ganho=1.0):
    i = int(t * SR)
    if i + len(a) > len(mix):
        mix = np.pad(mix, (0, i + len(a) - len(mix)))
    mix[i:i + len(a)] += a * ganho
    return mix


def fade(a, entrada=0.004, saida=0.03):
    a = a.copy()
    ni, no = int(entrada * SR), int(saida * SR)
    a[:ni] *= np.linspace(0, 1, ni)
    a[-no:] *= np.linspace(1, 0, no)
    return a


def eco_metal(a, cauda=0.45, molhado=0.16):
    """Um pouco de ressonancia de metal (cauda curta de ruido filtrado)."""
    n = int(cauda * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / (0.12 * SR))
    # so as frequencias de metal: banda 700..4500 Hz
    esp = np.fft.rfft(ir)
    f = np.fft.rfftfreq(n, 1 / SR)
    esp *= ((f > 700) & (f < 4500))
    ir = np.fft.irfft(esp, n)
    ir /= np.abs(ir).max()
    wet = np.convolve(a, ir)[: len(a) + n - 1] * 0.05
    wet = np.pad(wet, (0, len(a) + n - len(wet)))
    out = np.pad(a, (0, n)) * (1 - molhado) + wet * molhado * 4
    return out


def limitar(a, pico_db=-4.0):
    """Limitador suave (tanh) + ajuste final de pico: sem clip."""
    a = np.tanh(a * 1.2) / np.tanh(1.2)
    return a / np.abs(a).max() * 10 ** (pico_db / 20)


def portao(base):
    squeal = ler(os.path.join(base, "iron_door.ogg")) * 0.8
    d = os.path.join(base, "doors/qubodup-DoorSet/ogg/")
    bate8 = ler(d + "qubodup-DoorClose08.ogg") * 0.6
    bate7 = ler(d + "qubodup-DoorClose07.ogg") * 0.6
    bate1 = ler(d + "qubodup-DoorClose01.ogg") * 0.6
    # ABRIR (2,8 s): trinco, tres rangidos de dobradica que sobem e descem, batente no fim
    m = np.zeros(int(3.0 * SR), np.float32)
    m = pos(m, fade(velocidade(bate8, 0.85)), 0.0, 0.7)                 # a tranca solta
    m = pos(m, fade(velocidade(squeal, 0.72), 0.01, 0.15), 0.18, 1.0)   # rangido grave, longo
    m = pos(m, fade(velocidade(squeal, 0.92), 0.01, 0.12), 0.8, 0.8)    # dobradica mais aguda
    m = pos(m, fade(velocidade(squeal, 1.15), 0.01, 0.1), 1.15, 0.45)   # fiapo agudo
    m = pos(m, fade(velocidade(bate7, 0.8)), 1.42, 0.95)                # a barra bate no batente
    m = pos(m, fade(velocidade(bate1, 1.3)), 1.5, 0.28)                 # e ressoa
    m = pos(m, fade(velocidade(squeal, 0.6), 0.05, 0.4), 1.6, 0.35)     # o portao assenta rangendo baixo
    m = eco_metal(m)
    salvar_wav("portao.wav", limitar(m)[: int(3.0 * SR)])
    # FECHAR (2,0 s): rangido curto e a batida forte
    c = np.zeros(int(2.2 * SR), np.float32)
    c = pos(c, fade(velocidade(squeal, 0.85), 0.01, 0.1), 0.0, 0.85)
    c = pos(c, fade(velocidade(squeal, 1.05), 0.01, 0.08), 0.5, 0.5)
    c = pos(c, fade(velocidade(bate8, 0.7)), 0.95, 1.0)                 # a batida
    c = pos(c, fade(velocidade(bate7, 1.2)), 1.0, 0.5)
    c = pos(c, fade(velocidade(bate1, 1.6)), 1.12, 0.3)                 # a tranca balanca
    c = pos(c, fade(velocidade(bate1, 1.9)), 1.25, 0.18)
    c = eco_metal(c, 0.55, 0.2)
    salvar_wav("portao_fecha.wav", limitar(c)[: int(2.2 * SR)])


def loop_sem_emenda(a, xf=0.6):
    """Faz o fim se misturar com o comeco (potencia constante): o loop nao estala."""
    n = int(xf * SR)
    t = np.linspace(0, np.pi / 2, n)[:, None] if a.ndim > 1 else np.linspace(0, np.pi / 2, n)
    meio = a[n:-n].copy()
    cabeca, cauda = a[:n], a[-n:]
    mix = cauda * np.cos(t) + cabeca * np.sin(t)
    # o fim vira a mistura (termina igual ao comeco de a); o loop volta para a[n]: sem emenda
    return np.concatenate([meio, mix])


def normalizar_rms(a, alvo_db=-24.0):
    rms = np.sqrt((a.astype(np.float64) ** 2).mean())
    return (a * (10 ** (alvo_db / 20) / rms)).astype(np.float32)


def chuva(base):
    sr = 32000
    camadas = {"chuva_fraca": "rain/4.ogg", "chuva_media": "rain/3.ogg", "chuva_forte": "rain/1.ogg",
               "chuva_rajada": "rain/2.ogg", "chuva_calha": "gutter.mp3"}
    for nome, arq in camadas.items():
        a = ler(os.path.join(base, arq), 2, SR)
        a = loop_sem_emenda(a)
        # 44100 -> 32000
        n = int(len(a) * sr / SR)
        a = np.stack([np.interp(np.arange(n) * SR / sr, np.arange(len(a)), a[:, c]) for c in (0, 1)], 1)
        a = normalizar_rms(a, -24.0 if nome != "chuva_calha" else -26.0)
        a = np.clip(a, -0.98, 0.98)
        salvar_ogg(nome + ".ogg", a, sr)
        print(nome, round(len(a) / sr, 1), "s")
    # trovao: do estalo (19 s) ate o fim, so o trovao
    t = ler(os.path.join(base, "thunder.ogg"), 2, 32000)
    t = t[int(18.5 * 32000):]
    ni = int(0.8 * 32000)
    t[:ni] *= np.linspace(0, 1, ni)[:, None]
    t[-int(2.0 * 32000):] *= np.linspace(1, 0, int(2.0 * 32000))[:, None]
    # o estalo da fonte estoura (pico 1.0): comprime e normaliza
    t = np.tanh(t * 1.4) / np.tanh(1.4)
    t = t / np.abs(t).max() * 0.8
    salvar_ogg("trovao.ogg", t, 32000)
    print("trovao", round(len(t) / 32000, 1), "s")
    # gotas (sintetizadas): "plic" de agua caindo em poca, 4 variacoes
    for k in range(4):
        n = int(0.28 * SR)
        tt = np.arange(n) / SR
        f0 = rng.uniform(900, 1700)
        f = f0 * (1 + 2.4 * np.exp(-tt * 38))               # o tom sobe rapido (bolha)
        fase = 2 * np.pi * np.cumsum(f) / SR
        g = np.sin(fase) * np.exp(-tt * rng.uniform(28, 45)) * 0.7
        g += rng.standard_normal(n) * np.exp(-tt * 220) * 0.18       # o toque
        g[:40] *= np.linspace(0, 1, 40)
        salvar_wav(f"gota_{k + 1}.wav", g / np.abs(g).max() * 0.5)


if __name__ == "__main__":
    base = sys.argv[1]
    portao(base)
    chuva(base)
    print("ok")
