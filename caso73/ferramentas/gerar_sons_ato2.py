"""Sons sintetizados do Ato 2 (mesmo estilo de gerar_sons.py).

Uso:  python3 ferramentas/gerar_sons_ato2.py
"""
import os
import sys
import numpy as np
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gerar_sons import (SR, white, brown, bp, lp, hp, env_exp, reverb, seamless,
                        save, t_axis, rng)


def _impacto_pedra(m):
    k = np.arange(m) / SR
    corpo = np.sin(2 * np.pi * (90 + 60 * np.exp(-k * 40)) * k) * env_exp(m, 0.06)
    estalo = bp(white(m / SR), 1200, 6000)[:m] * env_exp(m, 0.008)
    telha = bp(white(m / SR), 500, 2500)[:m] * env_exp(m, 0.05) * 0.5
    return corpo + estalo * 0.8 + telha


def pedras():
    """Pedras caindo no telhado, cada vez mais (e uma rolando)."""
    d = 7.0
    y = np.zeros(int(d * SR))
    s = 0.0
    gap = 1.1
    while s < d - 0.6:
        i = int(s * SR)
        m = int(0.5 * SR)
        y[i:i + m] += _impacto_pedra(m) * rng.uniform(0.6, 1.0)
        s += gap * rng.uniform(0.6, 1.2)
        gap = max(0.18, gap * 0.82)
    # uma rolando pelo telhado
    i = int(2.4 * SR)
    m = int(1.2 * SR)
    rol = bp(white(1.2), 300, 1800)[:m] * (np.abs(np.sin(np.arange(m) / SR * 2 * np.pi * 7)) ** 3)
    y[i:i + m] += rol * np.linspace(0.5, 0, m)
    return reverb(lp(y, 5000), 1.4, 0.25)


def pedra():
    """Uma pedra so batendo no telhado."""
    m = int(0.8 * SR)
    return reverb(_impacto_pedra(m), 1.2, 0.25)


def prato_quebra():
    """Prato de louca se espatifando no chao."""
    d = 1.4
    m = int(d * SR)
    k = np.arange(m) / SR
    y = bp(white(d), 2000, 9000)[:m] * env_exp(m, 0.09)
    for f in (2350, 3120, 4410, 5870):
        y += np.sin(2 * np.pi * f * k + rng.uniform(0, 6)) * env_exp(m, 0.15) * 0.15
    # cacos pulando
    for s in (0.18, 0.31, 0.45, 0.62):
        i = int(s * SR)
        n = int(0.1 * SR)
        y[i:i + n] += bp(white(0.1), 3000, 9000)[:n] * env_exp(n, 0.015) * 0.5
    y[:int(0.05 * SR)] += np.sin(2 * np.pi * 120 * k[:int(0.05 * SR)]) * 0.6
    return reverb(y, 1.2, 0.25)


def fogo():
    """Fogo estalando (loop)."""
    d = 6.0
    base = lp(brown(d), 600) * 1.4 + bp(white(d), 300, 1500) * 0.25
    base *= 1 + 0.3 * np.sin(2 * np.pi * 0.4 * t_axis(d))
    y = base
    n = int(d * SR)
    for _ in range(70):
        i = rng.integers(0, n - int(0.05 * SR))
        m = int(rng.uniform(0.004, 0.03) * SR)
        y[i:i + m] += bp(white(m / SR + 0.01), 1500, 7000)[:m] * env_exp(m, 0.004) * rng.uniform(0.6, 2.2)
    return seamless(y)


def apagar():
    """Agua jogada no fogo: chiado de vapor."""
    d = 2.8
    t = t_axis(d)
    y = hp(white(d), 2500) * np.exp(-t * 1.1) * np.clip(t * 20, 0, 1)
    splash = bp(white(d), 300, 2000) * np.exp(-t * 6)
    return reverb(y + splash * 1.2, 0.8, 0.2)


def agua_balde():
    """Balde enchendo na torneira do tanque."""
    d = 2.6
    t = t_axis(d)
    f = 400 + 500 * t / d
    y = bp(white(d), 600, 4000) * 0.6
    y += np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.05
    return y * np.clip(t * 6, 0, 1) * np.clip((d - t) * 4, 0, 1)


def mao_agarra():
    """A mao agarrando o pulso: estalo de osso + respiro."""
    d = 1.6
    m = int(d * SR)
    k = np.arange(m) / SR
    y = np.zeros(m)
    for s in (0.0, 0.07, 0.11):
        i = int(s * SR)
        n = int(0.06 * SR)
        y[i:i + n] += bp(white(0.06), 1500, 6000)[:n] * env_exp(n, 0.006)
    y += np.sin(2 * np.pi * (55 + 20 * np.exp(-k * 8)) * k) * env_exp(m, 0.35) * 0.7
    return reverb(y, 1.5, 0.3)


def sussurro():
    """Sussurro grave e ininteligivel (por baixo da fala da vizinha)."""
    d = 3.0
    t = t_axis(d)
    env = np.zeros_like(t)
    for s, l in ((0.1, 0.6), (0.8, 0.5), (1.4, 0.9), (2.4, 0.5)):
        m = (t >= s) & (t < s + l)
        env[m] = np.sin(np.pi * (t[m] - s) / l)
    y = bp(white(d), 1800, 6000) * env + bp(white(d), 500, 1500) * env * 0.3
    return reverb(y, 1.8, 0.4)


def lanterna_click():
    """Clique da lanterna de pilha."""
    m = int(0.12 * SR)
    return bp(white(0.12), 1500, 6000)[:m] * env_exp(m, 0.006)


def lanterna_morre():
    """Lanterna falhando: zumbido de pilha fraca e o clique final."""
    d = 1.8
    t = t_axis(d)
    y = np.sin(2 * np.pi * 120 * t) * 0.15 * (rng.random(len(t)) > 0.5)
    y = lp(y, 2000)
    i = int(1.6 * SR)
    m = int(0.12 * SR)
    y[i:i + m] += bp(white(0.12), 1500, 6000)[:m] * env_exp(m, 0.006) * 3
    return y


def voz_outra():
    """Camada grave e distorcida para a 'outra voz' do Rafa."""
    d = 2.6
    t = t_axis(d)
    f = 70 + 8 * np.sin(2 * np.pi * 3 * t)
    y = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * 0.5
    y = bp(y, 80, 900) * (0.6 + 0.4 * np.sin(2 * np.pi * 4.5 * t) ** 2)
    y *= np.clip(t * 3, 0, 1) * np.clip((d - t) * 2, 0, 1)
    return reverb(y + bp(white(d), 1500, 5000) * 0.08, 2.5, 0.45)


if __name__ == "__main__":
    save("pedras", pedras(), 0.9)
    save("pedra", pedra(), 0.85)
    save("prato_quebra", prato_quebra(), 0.85)
    save("fogo", fogo(), 0.6)
    save("apagar", apagar(), 0.75)
    save("agua_balde", agua_balde(), 0.5)
    save("mao_agarra", mao_agarra(), 0.9)
    save("sussurro", sussurro(), 0.6)
    save("lanterna_click", lanterna_click(), 0.6)
    save("lanterna_morre", lanterna_morre(), 0.6)
    save("voz_outra", voz_outra(), 0.7)
    print("ok")
