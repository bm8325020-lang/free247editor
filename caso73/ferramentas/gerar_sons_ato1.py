"""Sons sintetizados do Ato 1 (mesmo estilo de gerar_sons.py).

Uso:  python3 ferramentas/gerar_sons_ato1.py
"""
import os
import sys
import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gerar_sons import (SR, white, brown, bp, lp, hp, env_exp, reverb, seamless,
                        save, t_axis, rng)


def chuveiro():
    """Chuveiro ligado atras da porta (loop)."""
    d = 6.0
    x = bp(white(d), 900, 6000) * 0.7 + bp(white(d), 200, 900) * 0.4
    x *= 1 + 0.08 * np.sin(2 * np.pi * 0.7 * t_axis(d))
    return seamless(lp(x, 3500))


def batida_porta():
    """Tres batidas de no do dedo numa porta de madeira."""
    d = 1.6
    y = np.zeros(int(d * SR))
    for s in (0.0, 0.32, 0.64):
        i = int(s * SR)
        m = int(0.25 * SR)
        k = np.arange(m) / SR
        y[i:i + m] += (np.sin(2 * np.pi * 150 * k) * env_exp(m, 0.03)
                       + bp(white(0.25), 300, 2500)[:m] * env_exp(m, 0.012) * 0.6)
    return reverb(y, 0.9, 0.2)


def rangido():
    """Porta abrindo sozinha, bem devagar (rangido longo)."""
    d = 4.0
    t = t_axis(d)
    f = 140 + 120 * t / d + 25 * np.sin(2 * np.pi * 0.6 * t)
    pulsos = (np.sin(2 * np.pi * np.cumsum(9 + 6 * np.sin(t)) / SR) > 0.2)
    y = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * pulsos
    y = bp(y, 400, 3500) * np.clip(t * 2, 0, 1) * np.clip((d - t) * 1.5, 0, 1)
    return reverb(y, 2.0, 0.35)


def passos_forro():
    """Alguem andando no forro, abafado (5 passos pesados)."""
    d = 3.4
    y = np.zeros(int(d * SR))
    for s in (0.0, 0.62, 1.25, 1.9, 2.5):
        i = int(s * SR)
        m = int(0.5 * SR)
        k = np.arange(m) / SR
        y[i:i + m] += (np.sin(2 * np.pi * (60 + 30 * np.exp(-k * 25)) * k) * env_exp(m, 0.09)
                       + lp(white(0.5), 400)[:m] * env_exp(m, 0.03) * 0.5)
    return reverb(lp(y, 700), 1.2, 0.25)


def estatica():
    """Chiado de TV (curto, para o quadro estranho)."""
    d = 1.2
    return hp(white(d), 800) * (0.7 + 0.3 * np.sign(np.sin(2 * np.pi * 60 * t_axis(d))))


def fita():
    """Fita cassete tocando: clique do play + chiado e ronco do motor (loop)."""
    d = 5.0
    t = t_axis(d)
    y = hp(white(d), 3000) * 0.25 + np.sin(2 * np.pi * 50 * t) * 0.05
    y *= 1 + 0.15 * np.sin(2 * np.pi * 0.9 * t)
    return seamless(y)


def clique():
    n = int(0.15 * SR)
    k = np.arange(n) / SR
    return bp(white(0.15), 1000, 6000)[:n] * env_exp(n, 0.006) + np.sin(2 * np.pi * 300 * k) * env_exp(n, 0.02) * 0.6


def ventilador():
    d = 4.0
    t = t_axis(d)
    y = lp(white(d), 500) * (1 + 0.3 * np.sin(2 * np.pi * 4.5 / 2 * t)) + np.sin(2 * np.pi * 120 * t) * 0.05
    return seamless(y)


def chute():
    n = int(0.3 * SR)
    k = np.arange(n) / SR
    return np.sin(2 * np.pi * (90 + 120 * np.exp(-k * 40)) * k) * env_exp(n, 0.05) + bp(white(0.3), 500, 3000)[:n] * env_exp(n, 0.01)


def torcida():
    """Torcida de videogame antigo (loop)."""
    d = 6.0
    t = t_axis(d)
    y = bp(white(d), 300, 2500) * (1 + 0.4 * np.sin(2 * np.pi * 0.3 * t))
    return seamless(y)


def gol():
    d = 2.5
    t = t_axis(d)
    y = bp(white(d), 300, 3000) * np.clip(t * 5, 0, 1) * np.exp(-t * 1.2) * 2
    y += signal.square(2 * np.pi * 523 * t) * (t < 0.15) * 0.3 + signal.square(2 * np.pi * 784 * t) * ((t > 0.15) & (t < 0.4)) * 0.3
    return y


def apito():
    d = 0.6
    t = t_axis(d)
    return np.sin(2 * np.pi * 2900 * t + 3 * np.sin(2 * np.pi * 40 * t)) * np.clip(t * 30, 0, 1) * np.clip((d - t) * 10, 0, 1)


def queda_luz():
    """A energia cai: zumbido eletrico que desce e um estalo."""
    d = 2.5
    t = t_axis(d)
    f = 120 * np.exp(-t * 1.6) + 15
    y = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 1.2) * 0.5
    n = int(0.08 * SR)
    y[:n] += bp(white(0.08), 1500, 8000)[:n] * 1.5
    return reverb(y, 1.5, 0.3)


def batida_parede():
    """Duas pancadas secas dentro da parede (susto de som)."""
    d = 1.4
    y = np.zeros(int(d * SR))
    for s in (0.0, 0.45):
        i = int(s * SR)
        m = int(0.4 * SR)
        k = np.arange(m) / SR
        y[i:i + m] += np.sin(2 * np.pi * (55 + 40 * np.exp(-k * 30)) * k) * env_exp(m, 0.07) * 1.2 \
            + lp(white(0.4), 900)[:m] * env_exp(m, 0.02) * 0.5
    return reverb(y, 1.3, 0.3)


def linha_muda():
    """Telefone: a ligacao cai (tu-tu-tu)."""
    d = 3.0
    t = t_axis(d)
    tom = np.sin(2 * np.pi * 425 * t) * (np.sin(2 * np.pi * 2.0 * t) > 0)
    return tom * 0.5


def respiracao_tel():
    """Respiracao lenta e rouca pelo telefone (caso o arquivo do ElevenLabs nao exista)."""
    d = 8.0
    t = t_axis(d)
    env = np.zeros(len(t))
    for s in (0.3, 2.6, 4.9):
        l = 1.6
        m = (t >= s) & (t < s + l)
        env[m] = np.sin(np.pi * (t[m] - s) / l)
    y = bp(white(d), 400, 2400) * env + bp(white(d), 100, 400) * env * 0.5
    y += hp(white(d), 2500) * 0.05
    return bp(y, 300, 3400)


if __name__ == "__main__":
    save("chuveiro", chuveiro(), 0.6)
    save("batida_porta", batida_porta(), 0.85)
    save("rangido", rangido(), 0.8)
    save("passos_forro", passos_forro(), 0.85)
    save("estatica", estatica(), 0.6)
    save("fita", fita(), 0.5)
    save("clique", clique(), 0.7)
    save("ventilador", ventilador(), 0.5)
    save("chute", chute(), 0.8)
    save("torcida", torcida(), 0.5)
    save("gol", gol(), 0.7)
    save("apito", apito(), 0.5)
    save("queda_luz", queda_luz(), 0.85)
    save("batida_parede", batida_parede(), 0.9)
    save("linha_muda", linha_muda(), 0.5)
    save("respiracao_tel", respiracao_tel(), 0.7)
    print("ok")
