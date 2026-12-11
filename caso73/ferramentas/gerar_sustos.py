"""Sons dos sustos fortes (rodada 12). Tudo sintetizado aqui, sem amostras.

Por que estes assustam mais que o grito antigo (acorde de dente-de-serra):
- aspereza: modulacao de amplitude entre 40 e 120 Hz, a mesma "aspereza" que
  faz grito humano soar alarmante;
- fonte de voz com formantes de boca aberta, distorcida (garganta rasgando);
- ataque instantaneo com pancada grave e estouro de ruido.
Uso: python3 ferramentas/gerar_sustos.py"""
import numpy as np
from scipy import signal

from gerar_sons import SR, bp, hp, lp, reverb, save, t_axis, env_exp

rng = np.random.default_rng(1973)


def pulso(f0):
    """Trem de pulsos glotais com tremor (fonte de voz rouca)."""
    fase = np.cumsum(f0 * (1 + 0.04 * rng.standard_normal(len(f0)).cumsum() / np.sqrt(len(f0)))) / SR
    s = signal.sawtooth(2 * np.pi * fase, 0.15)
    return s + 0.35 * rng.standard_normal(len(f0))   # ar passando


def formantes(x, fs, bw=0.16, ganhos=None):
    y = np.zeros_like(x)
    for i, f in enumerate(fs):
        g = 1.0 if ganhos is None else ganhos[i]
        y += bp(x, f * (1 - bw), f * (1 + bw)) * g
    return y


def ataque(n, a=0.004):
    k = int(a * SR)
    e = np.ones(n)
    e[:k] = np.linspace(0, 1, k)
    return e


def grito(d, f0_ini, f0_pico, f0_fim, forms, aspereza, dist, semente):
    global rng
    rng = np.random.default_rng(semente)
    n = int(d * SR)
    t = t_axis(d)
    # pitch: sobe rapido, segura, cai no fim
    f0 = np.interp(t, [0, 0.08, d * 0.55, d], [f0_ini, f0_pico, f0_pico * 0.94, f0_fim])
    voz = formantes(pulso(f0), forms, ganhos=(1.0, 0.8, 0.55, 0.3))
    am = 1 - 0.55 * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(aspereza + 25 * np.sin(2 * np.pi * 3 * t)) / SR))
    voz = np.tanh(voz * dist * am) * env_exp(n, d * 0.55) * ataque(n)
    sub = np.sin(2 * np.pi * np.cumsum(62 * np.exp(-t * 2.5) + 30) / SR) * env_exp(n, 0.7)
    estouro = hp(rng.standard_normal(n), 900) * env_exp(n, 0.07)
    y = voz * 0.9 + sub * 1.4 + estouro * 0.8
    return reverb(y, 1.8, 0.22)


def susto1():   # grito agudo rasgado
    return grito(2.6, 700, 1150, 520, (950, 1650, 2900, 4100), 78, 5.0, 1)


def susto2():   # urro grave que vira guincho
    a = grito(2.8, 180, 260, 140, (600, 1050, 2400, 3500), 52, 7.0, 2)
    b = grito(2.8, 900, 1400, 800, (1200, 2100, 3300, 4600), 95, 4.0, 3)
    t = np.arange(len(b)) / SR
    return a * 1.0 + b * np.clip((t - 0.35) / 0.3, 0, 1) * 0.7


def susto3():   # guincho com estalos (articulacoes)
    y = grito(2.4, 1300, 1900, 900, (1400, 2500, 3600, 5000), 110, 3.5, 4)
    n = len(y)
    for _ in range(14):
        k = rng.integers(0, int(SR * 1.6))
        m = int(0.012 * SR)
        y[k:k + m] += hp(rng.standard_normal(m), 2000) * np.hanning(m) * 1.2
    return y


def pos_susto():
    """Depois do susto: zumbido grave + ouvido tinindo baixo (no lugar do apito de 6,4 kHz)."""
    d = 6.0
    n = int(d * SR)
    t = t_axis(d)
    grave = np.sin(2 * np.pi * 46 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.7 * t))
    tinido = np.sin(2 * np.pi * 2750 * t) * 0.07
    y = (grave + tinido) * env_exp(n, 2.2) * np.minimum(1, t * 8)
    return lp(y, 4000)


def recuo():
    """A Coisa se escondendo: zunido rapido + estalo."""
    d = 0.9
    n = int(d * SR)
    t = t_axis(d)
    w = bp(np.random.default_rng(9).standard_normal(n), 300, 2500) * np.sin(np.pi * np.clip(t / 0.35, 0, 1)) ** 2
    m = int(0.02 * SR)
    k = int(0.3 * SR)
    w[k:k + m] += hp(np.random.default_rng(10).standard_normal(m), 1500) * np.hanning(m) * 2.5
    return reverb(w, 0.8, 0.2)


def rugido():
    """O susto do forro: ESTRONDO grave + rugido de garganta rasgada colado no ouvido.
    Camadas: pancada sub (a caixa toracica sente), rugido grave distorcido, guincho por cima
    entrando 0,15 s depois, e estalos de mandibula."""
    d = 3.2
    n = int(d * SR)
    t = t_axis(d)
    g = np.random.default_rng(73)
    boom = np.sin(2 * np.pi * np.cumsum(48 * np.exp(-t * 4) + 28) / SR) * env_exp(n, 0.9) * 2.2
    boom += lp(g.standard_normal(n), 180) * env_exp(n, 0.25) * 3.0
    urro = grito(d, 95, 150, 70, (420, 900, 2200, 3300), 46, 9.0, 11)
    guincho = grito(d, 1100, 1700, 700, (1300, 2300, 3400, 4800), 105, 4.5, 12)
    m = max(len(urro), len(guincho))
    pad = lambda a: np.pad(a, (0, m - len(a)))
    tt = np.arange(m) / SR
    entra = np.clip((tt - 0.15) / 0.2, 0, 1)
    y = pad(boom) + pad(urro) * 1.2 + pad(guincho) * entra * 0.55
    for _ in range(10):
        k = g.integers(int(0.1 * SR), int(SR * 1.8))
        m = int(0.01 * SR)
        y[k:k + m] += hp(g.standard_normal(m), 1800) * np.hanning(m) * 1.5
    return y


if __name__ == "__main__":
    save("rugido", rugido())
    import sys
    if "--so-rugido" in sys.argv:
        raise SystemExit
    save("susto_forte", susto1())
    save("susto_forte2", susto2())
    save("susto_forte3", susto3())
    save("pos_susto", pos_susto(), 0.5)
    save("recuo", recuo(), 0.8)
