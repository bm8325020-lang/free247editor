"""Sons dos sustos aleatorios (diretor): passos atras, cadeira arrastando,
cachorro uivando longe, torneira abrindo sozinha.

Uso:  python3 ferramentas/gerar_sons_diretor.py
"""
import os
import sys
import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gerar_sons import (SR, white, brown, bp, lp, hp, env_exp, reverb, seamless,
                        save, t_axis, rng)


def passos_atras():
    """Passos descalcos no piso, chegando perto e parando de repente."""
    d = 3.0
    y = np.zeros(int(d * SR))
    for k, s in enumerate((0.0, 0.55, 1.05, 1.5, 1.9)):
        i = int(s * SR)
        m = int(0.25 * SR)
        g = 0.4 + k * 0.15
        y[i:i + m] += bp(white(0.25), 150, 1500)[:m] * env_exp(m, 0.025) * g
        y[i:i + m] += lp(white(0.25), 300)[:m] * env_exp(m, 0.05) * g * 0.8
    return reverb(y, 1.0, 0.2)


def cadeira():
    """Cadeira de madeira arrastando no piso."""
    d = 1.4
    t = t_axis(d)
    f = 90 + 40 * np.sin(2 * np.pi * 1.3 * t)
    pulsos = (np.sin(2 * np.pi * np.cumsum(f) / SR) > 0.6).astype(float)
    y = bp(white(d) * (0.4 + pulsos), 300, 3000)
    y *= np.clip(t * 8, 0, 1) * np.clip((d - t) * 6, 0, 1)
    return reverb(y, 1.2, 0.25)


def uivo():
    """Cachorro uivando longe na rua."""
    d = 3.2
    t = t_axis(d)
    f = 520 + 180 * np.sin(np.pi * t / d) - 120 * (t / d) ** 2
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.3 * np.sin(2 * np.pi * np.cumsum(f * 2) / SR)
    y *= np.sin(np.pi * t / d) ** 1.5 * (1 + 0.1 * np.sin(2 * np.pi * 6 * t))
    return reverb(lp(y, 2500) * 0.6, 2.5, 0.55)


def torneira():
    """Torneira da pia abrindo sozinha (agua caindo na cuba)."""
    d = 3.0
    t = t_axis(d)
    y = bp(white(d), 500, 5000) * 0.5 + bp(white(d), 150, 600) * 0.3
    y *= np.clip(t * 4, 0, 1) * np.clip((d - t) * 3, 0, 1)
    y[:int(0.12 * SR)] += signal.sawtooth(2 * np.pi * 180 * t[:int(0.12 * SR)]) * 0.2
    return y


if __name__ == "__main__":
    save("passos_atras", passos_atras(), 0.85)
    save("cadeira", cadeira(), 0.8)
    save("uivo", uivo(), 0.6)
    save("torneira", torneira(), 0.6)
    print("ok")
