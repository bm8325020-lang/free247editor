"""Sons sintetizados do Ato 3 (mesmo estilo de gerar_sons.py).

Uso:  python3 ferramentas/gerar_sons_ato3.py
"""
import os
import sys
import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gerar_sons import (SR, white, brown, bp, lp, hp, env_exp, reverb, seamless,
                        save, t_axis, rng)


def respiracao_coisa():
    """Respiracao grave e molhada da Coisa (loop, toca nela em 3D)."""
    d = 4.0
    t = t_axis(d)
    env = np.zeros_like(t)
    for s, l, a in ((0.2, 1.3, 1.0), (1.9, 1.6, 0.8)):
        m = (t >= s) & (t < s + l)
        env[m] = a * np.sin(np.pi * (t[m] - s) / l) ** 1.5
    ronco = signal.sawtooth(2 * np.pi * np.cumsum(48 + 6 * np.sin(2 * np.pi * 9 * t)) / SR)
    y = bp(white(d), 250, 1800) * env * 0.8 + bp(ronco, 60, 500) * env * 0.6
    y += bp(white(d), 2500, 6000) * env * 0.1
    return seamless(y, 0.3)


def grito_coisa():
    """Guincho da Coisa quando a luz acende em cima dela."""
    d = 1.5
    t = t_axis(d)
    f = 900 + 500 * np.sin(2 * np.pi * 11 * t) + 400 * t
    y = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * 0.5
    y += signal.sawtooth(2 * np.pi * np.cumsum(f * 1.47) / SR) * 0.3
    y = bp(y, 500, 6000) * np.clip(t * 25, 0, 1) * np.exp(-t * 1.6)
    return reverb(y + bp(white(d), 2000, 8000) * np.exp(-t * 3) * 0.3, 1.6, 0.35)


def interruptor():
    """Interruptor antigo de tecla."""
    m = int(0.15 * SR)
    k = np.arange(m) / SR
    y = bp(white(0.15), 1200, 7000)[:m] * env_exp(m, 0.004)
    y[int(0.03 * SR):] += bp(white(0.15), 800, 4000)[:m - int(0.03 * SR)] * env_exp(m - int(0.03 * SR), 0.003) * 0.5
    return y + np.sin(2 * np.pi * 300 * k) * env_exp(m, 0.01) * 0.2


def lampada():
    """Zumbido de lampada acendendo (estalo + hum de 60 Hz)."""
    d = 1.2
    t = t_axis(d)
    y = (np.sin(2 * np.pi * 120 * t) + 0.4 * np.sin(2 * np.pi * 240 * t)) * 0.2 * np.exp(-t * 2.5)
    y[:int(0.02 * SR)] += bp(white(0.02), 2000, 8000)[:int(0.02 * SR)]
    return y


def pancadas():
    """Pancadas pesadas vindo de longe (a Coisa batendo nas paredes)."""
    d = 3.0
    y = np.zeros(int(d * SR))
    for s in (0.0, 0.7, 1.25, 1.7, 2.05, 2.35):
        i = int(s * SR)
        m = int(0.6 * SR)
        k = np.arange(m) / SR
        y[i:i + m] += np.sin(2 * np.pi * (45 + 40 * np.exp(-k * 30)) * k) * env_exp(m, 0.12)
        y[i:i + m] += lp(white(0.6), 900)[:m] * env_exp(m, 0.03) * 0.6
    return reverb(y, 1.8, 0.3)


if __name__ == "__main__":
    # a respiracao da Coisa foi trocada por rosnados reais (sons/rosnado_coisa.wav, CC0)
    # save("respiracao_coisa", respiracao_coisa(), 0.8)
    save("grito_coisa", grito_coisa(), 0.85)
    save("interruptor", interruptor(), 0.7)
    save("lampada", lampada(), 0.5)
    save("pancadas", pancadas(), 0.9)
    print("ok")
