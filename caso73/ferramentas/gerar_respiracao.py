"""Respiracao de susto: ofegante no comeco e acalmando (12 s, sem loop).
Substitui o loop antigo de 3,2 s (chiado repetido). Sintetizado aqui, sem amostras.
Uso: python3 ferramentas/gerar_respiracao.py"""
import numpy as np
from scipy import signal

from gerar_sons import SR, bp, lp, reverb, save

rng = np.random.default_rng(73)


def ruido(n):
    return rng.standard_normal(n)


def formantes(x, f, ganho):
    """Filtra o sopro em ressonancias de boca (vogal 'a/e' sussurrada)."""
    y = np.zeros_like(x)
    for fc, g in zip(f, ganho):
        y += bp(x, fc * 0.82, fc * 1.18) * g
    return y


def folego(dur, inspira, forca):
    n = int(dur * SR)
    t = np.arange(n) / SR
    # envelope assimetrico: inspira sobe rapido, expira cai devagar
    pico = 0.35 if inspira else 0.2
    env = np.where(t / dur < pico, (t / dur / pico) ** 1.5, ((1 - t / dur) / (1 - pico)) ** 2.2)
    # tremor nervoso
    env *= 1 + 0.25 * np.sin(2 * np.pi * rng.uniform(7, 11) * t) * (forca > 0.6)
    if inspira:   # ar entrando: mais agudo e apertado
        s = formantes(ruido(n), (1150, 2300, 3400), (0.6, 1.0, 0.5))
    else:         # ar saindo: mais grave e aberto, com um fio de voz tremida
        s = formantes(ruido(n), (700, 1250, 2600), (1.0, 0.7, 0.35))
        f0 = rng.uniform(95, 125) * (1 + 0.03 * np.sin(2 * np.pi * 6 * t))
        voz = signal.sawtooth(2 * np.pi * np.cumsum(f0) / SR)
        s += formantes(voz, (700, 1250), (1, 0.5)) * 0.12 * forca
    return s * env * forca


def respiracao():
    partes, t = [], 0.0
    total = 12.0
    while t < total:
        p = t / total                      # 0 = panico, 1 = mais calmo
        forca = 1.0 - 0.65 * p
        ritmo = 0.32 + 0.55 * p            # duracao de cada folego
        for inspira in (True, False):
            d = ritmo * rng.uniform(0.85, 1.15) * (0.9 if inspira else 1.15)
            partes.append(folego(d, inspira, forca * rng.uniform(0.85, 1.0)))
            pausa = int(SR * rng.uniform(0.02, 0.08 + 0.35 * p))
            partes.append(np.zeros(pausa))
            t += d + pausa / SR
    y = np.concatenate(partes)
    # engole seco no meio
    k = int(SR * 5.2)
    n = int(0.09 * SR)
    y[k:k + n] += lp(ruido(n), 400) * np.hanning(n) * 0.8
    y = lp(y, 6500)
    # fade final
    f = int(SR * 2.0)
    y[-f:] *= np.linspace(1, 0, f) ** 2
    return reverb(y, 0.9, 0.12)


if __name__ == "__main__":
    save("respiracao", respiracao(), 0.7)
    print("ok")
