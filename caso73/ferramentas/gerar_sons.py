"""Gera os sons do prototipo do CASO 73 (WAV 16-bit mono, 44.1 kHz).

Uso:  python3 ferramentas/gerar_sons.py
Saida: sons/*.wav

Tudo e sintetizado aqui (sem amostras de terceiros), entao nao ha problema
de licenca. Sao sons provisorios: a versao final deve trocar os principais
por gravacoes ou efeitos gerados com mais qualidade.
"""
import os
import numpy as np
from scipy import signal

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "sons")
rng = np.random.default_rng(1998)


def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def white(dur):
    return rng.standard_normal(int(dur * SR))


def brown(dur):
    x = np.cumsum(white(dur))
    x = signal.sosfilt(signal.butter(1, 20, "hp", fs=SR, output="sos"), x)
    return x / (np.max(np.abs(x)) + 1e-9)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], "bp", fs=SR, output="sos"), x)


def lp(x, f, order=2):
    return signal.sosfilt(signal.butter(order, f, "lp", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return signal.sosfilt(signal.butter(order, f, "hp", fs=SR, output="sos"), x)


def env_exp(n, tau):
    return np.exp(-np.arange(n) / SR / tau)


def reverb(x, secs=2.2, wet=0.35, damp=4000):
    n = int(secs * SR)
    ir = rng.standard_normal(n) * env_exp(n, secs / 6.5)
    ir = lp(ir, damp)
    ir[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
    ir /= np.sqrt(np.sum(ir ** 2))
    y = signal.fftconvolve(np.concatenate([x, np.zeros(n)]), ir)[: len(x) + n]
    dry = np.concatenate([x, np.zeros(n)])
    return dry * (1 - wet) + y * wet * 3.0


def seamless(x, fade=0.5):
    """Torna um loop continuo cruzando o fim com o comeco."""
    f = int(fade * SR)
    head, body, tail = x[:f], x[f:-f], x[-f:]
    ramp = np.linspace(0, 1, f)
    mixed = tail * (1 - ramp) + head * ramp
    return np.concatenate([body, mixed])


def save(name, x, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x))
    if m > 0:
        x = x / m * peak
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    import wave
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("ok", name, f"{len(x) / SR:.2f}s")

def vento():
    d = 12.5
    x = brown(d)
    t = t_axis(d)
    # rajadas lentas
    g = 0.55 + 0.45 * np.sin(2 * np.pi * t / 6.2) * np.sin(2 * np.pi * t / 2.9 + 1)
    y = lp(x, 420) * g + bp(white(d), 900, 1800) * 0.015 * (g ** 3)
    return seamless(y, 0.5)


def rua():
    d = 16.5
    t = t_axis(d)
    y = lp(brown(d), 140) * 0.8
    # um carro passando longe
    c = bp(white(d), 120, 900) * np.exp(-((t - 9) / 1.6) ** 2) * 0.35
    # cachorro latindo muito longe (pulsos filtrados)
    dog = np.zeros_like(t)
    for s in (3.1, 3.45, 3.8):
        i = int(s * SR)
        n = int(0.14 * SR)
        k = np.arange(n) / SR
        bark = np.sin(2 * np.pi * (420 + 180 * np.exp(-k * 30)) * k) * env_exp(n, 0.05)
        dog[i:i + n] += bark
    dog = lp(reverb(dog, 1.6, 0.7)[: len(t)], 1200) * 0.12
    return seamless(y + c + dog, 0.5)


def hum():
    d = 2.0  # 240 ciclos exatos de 120 Hz: loop perfeito
    t = t_axis(d)
    saw = signal.sawtooth(2 * np.pi * 120 * t)
    y = bp(saw, 200, 2500) * 0.6 + np.sin(2 * np.pi * 120 * t) * 0.4
    y += bp(white(d), 3000, 6000) * 0.05
    return y


def drone():
    d = 10.0
    t = t_axis(d)
    y = (np.sin(2 * np.pi * 49.0 * t) + np.sin(2 * np.pi * 49.3 * t)
         + 0.6 * np.sin(2 * np.pi * 73.6 * t) + 0.35 * np.sin(2 * np.pi * 98.1 * t + 0.4)
         + 0.2 * np.sin(2 * np.pi * 155.4 * t))
    y *= 0.75 + 0.25 * np.sin(2 * np.pi * 0.2 * t)
    return y


def micro_loop():
    d = 2.0
    t = t_axis(d)
    y = signal.square(2 * np.pi * 100 * t) * 0.25 + np.sin(2 * np.pi * 50 * t) * 0.6
    y = lp(y, 700) + bp(white(d), 400, 1200) * 0.08
    return y


def agua():
    d = 3.0
    x = bp(white(d), 1400, 5200)
    t = t_axis(d)
    g = 0.7 + 0.3 * np.abs(np.sin(2 * np.pi * 7.3 * t)) * (0.5 + 0.5 * np.sin(2 * np.pi * 1.1 * t))
    return seamless(x * g + lp(white(d), 300) * 0.3, 0.4)


def chiado():
    d = 1.5
    x = bp(white(d), 900, 3400) * 0.6
    crack = np.zeros(int(d * SR))
    for _ in range(14):
        i = rng.integers(0, len(crack) - 200)
        crack[i:i + 60] += rng.standard_normal(60) * 3
    return seamless(x + hp(crack, 1500), 0.2)


def coracao():
    d = 1.4
    n = int(d * SR)
    y = np.zeros(n)
    for s, a in ((0.0, 1.0), (0.24, 0.7)):
        i = int(s * SR)
        m = int(0.18 * SR)
        k = np.arange(m) / SR
        y[i:i + m] += np.sin(2 * np.pi * (55 + 30 * np.exp(-k * 25)) * k) * env_exp(m, 0.05) * a
    return lp(y, 200)


def passo(seed):
    r = np.random.default_rng(seed)
    n = int(0.12 * SR)
    x = r.standard_normal(n) * env_exp(n, 0.025)
    c = r.uniform(350, 700)
    y = bp(x, c * 0.6, c * 1.8) + lp(x, 150) * 0.8
    k = np.arange(n) / SR
    y += np.sin(2 * np.pi * 70 * k) * env_exp(n, 0.02) * 0.6
    return reverb(y, 0.9, 0.18)


def lampada():
    d = 1.3
    n = int(d * SR)
    t = t_axis(d)
    buzz = signal.sawtooth(2 * np.pi * 120 * t) * 0.3
    gate = np.zeros(n)
    for s, l in ((0.0, 0.05), (0.12, 0.04), (0.3, 0.08), (0.45, 0.85)):
        gate[int(s * SR):int((s + l) * SR)] = 1
    gate = lp(gate, 60)
    tink = np.zeros(n)
    i = int(0.45 * SR)
    m = n - i
    tink[i:] = hp(white(m / SR), 3000)[:m] * env_exp(m, 0.01)
    return bp(buzz, 150, 3000) * gate + tink * 0.6


def portao():
    d = 1.6
    t = t_axis(d)
    f = 170 + 40 * np.sin(2 * np.pi * 1.3 * t) + 25 * rng.standard_normal(len(t)).cumsum() / np.sqrt(len(t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    creak = signal.sawtooth(ph) * (np.sin(2 * np.pi * 9 * t) > 0.2)
    creak = bp(creak, 400, 2600) * np.minimum(1, t * 6) * np.clip((1.3 - t) * 4, 0, 1)
    clank = np.zeros_like(t)
    i = int(1.3 * SR)
    m = len(t) - i
    k = np.arange(m) / SR
    clank[i:] = (np.sin(2 * np.pi * 620 * k) + np.sin(2 * np.pi * 1530 * k)) * env_exp(m, 0.07) + hp(white(m / SR), 1000)[:m] * env_exp(m, 0.01)
    return reverb(creak * 0.7 + clank, 1.4, 0.3)


def sinal():
    d = 3.6
    n = int(d * SR)
    y = np.zeros(n)
    modes = ((980, 1.0, 0.09), (2410, 0.6, 0.05), (3990, 0.35, 0.03), (1530, 0.4, 0.06))
    rate = 22.0
    strikes = np.arange(0, 3.1, 1 / rate)
    for s in strikes:
        i = int(s * SR)
        m = min(int(0.25 * SR), n - i)
        k = np.arange(m) / SR
        a = 0.8 + 0.2 * rng.random()
        for f, amp, tau in modes:
            y[i:i + m] += amp * a * np.sin(2 * np.pi * f * k + rng.random()) * env_exp(m, tau)
    y = reverb(y, 2.6, 0.45)
    return y




# ---------- CASO 73: novos sons ----------

def garoa():
    """Garoa la fora: chiado fino + pingos aleatorios."""
    d = 10.0
    n = int(d * SR)
    y = bp(white(d), 1500, 9000) * 0.25 + lp(brown(d), 300) * 0.25
    pingos = np.zeros(n)
    for _ in range(900):
        i = rng.integers(0, n - 800)
        m = 600
        k = np.arange(m) / SR
        f = rng.uniform(2500, 6500)
        pingos[i:i + m] += np.sin(2 * np.pi * f * k) * env_exp(m, 0.002) * rng.uniform(0.1, 0.5)
    return seamless(y + pingos, 0.6)


def chuva_telhado():
    """Garoa no telhado ouvida de dentro: abafada."""
    d = 10.0
    return lp(garoa(), 900)


def geladeira():
    d = 3.0
    t = t_axis(d)
    y = np.sin(2 * np.pi * 60 * t) * 0.5 + np.sin(2 * np.pi * 120 * t) * 0.25
    y += bp(white(d), 200, 600) * 0.08
    y *= 0.9 + 0.1 * np.sin(2 * np.pi * 0.33333 * t)
    return y


def tv():
    """TV de tubo: zumbido de 15 kHz baixinho + estatica leve."""
    d = 2.0
    t = t_axis(d)
    y = np.sin(2 * np.pi * 15734 * t) * 0.08 + bp(white(d), 400, 6000) * 0.12
    y += np.sin(2 * np.pi * 60 * t) * 0.2
    return seamless(y, 0.2)


def pad_medo():
    """Musica de fundo: cluster dissonante que respira, com ruido de ar e rangidos distantes."""
    d = 24.0
    t = t_axis(d)
    n = len(t)
    notas = [41.2, 43.65, 61.7, 65.4, 87.3, 92.5, 123.5, 130.8]
    y = np.zeros(n)
    for j, f in enumerate(notas):
        lfo = 0.5 + 0.5 * np.sin(2 * np.pi * t / (6 + j * 1.7) + j)
        ph = 2 * np.pi * np.cumsum(f * (1 + 0.003 * np.sin(2 * np.pi * 0.11 * t + j))) / SR
        voz = np.sin(ph) + 0.3 * np.sin(2 * ph) + 0.15 * signal.sawtooth(ph)
        y += voz * lfo * (1.0 / (1 + j * 0.25))
    y = lp(y, 900)
    ar = bp(white(d), 300, 1400) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 8.0)) ** 3 * 0.25
    rang = np.zeros(n)
    for s in (5.3, 14.8, 19.9):
        i = int(s * SR)
        m = int(1.2 * SR)
        k = np.arange(m) / SR
        f = 90 + 40 * np.sin(2 * np.pi * 2.3 * k)
        c = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * (np.sin(2 * np.pi * 11 * k) > 0.3)
        rang[i:i + m] += bp(c, 300, 1800) * np.sin(np.pi * k / 1.2) * 0.25
    rang = lp(reverb(rang, 2.5, 0.8)[:n], 2000)
    return seamless(reverb(y + ar, 3.0, 0.4)[:n] + rang, 2.0)


def tensao():
    """Cordas agudas tremulando (sobe antes do susto)."""
    d = 8.0
    t = t_axis(d)
    y = np.zeros(len(t))
    for f in (987.8, 1046.5, 1108.7, 1480.0):
        vib = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t + f)
        y += signal.sawtooth(2 * np.pi * np.cumsum(f * vib) / SR)
    y = bp(y, 700, 4000) * (0.6 + 0.4 * np.sin(2 * np.pi * 13 * t))
    return seamless(reverb(y, 2.0, 0.45)[: len(t)], 1.0)


def campainha():
    """Campainha eletrica antiga (cigarra) + ding-dong."""
    d = 2.2
    n = int(d * SR)
    t = t_axis(d)
    y = np.zeros(n)
    for s, f in ((0.0, 659.3), (0.55, 523.3)):
        i = int(s * SR)
        m = n - i
        k = np.arange(m) / SR
        y[i:] += (np.sin(2 * np.pi * f * k) + 0.5 * np.sin(2 * np.pi * f * 2.76 * k)) * env_exp(m, 0.5)
    return reverb(y, 1.6, 0.3)


def toque_telefone():
    """Campainha mecanica de telefone antigo: 2 s tocando, 2 s silencio (loop de 4 s)."""
    d = 4.0
    n = int(d * SR)
    y = np.zeros(n)
    rate = 20.0
    for s in np.arange(0, 1.9, 1 / rate):
        i = int(s * SR)
        m = int(0.2 * SR)
        k = np.arange(m) / SR
        a = 0.85 + 0.15 * rng.random()
        for f, amp, tau in ((1150, 1.0, 0.07), (2730, 0.5, 0.04), (4320, 0.3, 0.02), (1440, 0.5, 0.06)):
            y[i:i + m] += amp * a * np.sin(2 * np.pi * f * k + rng.random()) * env_exp(m, tau)
    return reverb(y, 1.2, 0.25)[:n]


def disco():
    """Discar no telefone de disco: giro + cliques voltando."""
    d = 1.6
    n = int(d * SR)
    t = t_axis(d)
    giro = bp(white(d), 1500, 5000) * 0.15 * (t < 0.6)
    cl = np.zeros(n)
    for j in range(7):
        i = int((0.7 + j * 0.1) * SR)
        cl[i:i + 300] += hp(white(300 / SR), 2000)[:300] * env_exp(300, 0.002)
    return giro + cl


def fone_pega():
    n = int(0.4 * SR)
    k = np.arange(n) / SR
    y = hp(white(0.4), 1500) * env_exp(n, 0.01) + np.sin(2 * np.pi * 180 * k) * env_exp(n, 0.03) * 0.5
    return y


def porta(fecha=True):
    d = 2.0
    n = int(d * SR)
    t = t_axis(d)
    f = 230 + 80 * np.sin(2 * np.pi * 0.9 * t)
    creak = signal.sawtooth(2 * np.pi * np.cumsum(f) / SR) * (np.sin(2 * np.pi * 14 * t) > 0.1)
    creak = bp(creak, 500, 3000) * np.clip(t * 4, 0, 1) * np.clip((1.1 - t) * 3, 0, 1) * 0.5
    y = creak
    if fecha:
        i = int(1.05 * SR)
        m = n - i
        k = np.arange(m) / SR
        y[i:] += (np.sin(2 * np.pi * (70 + 60 * np.exp(-k * 30)) * k) * env_exp(m, 0.12) * 1.4
                  + lp(white(m / SR), 900)[:m] * env_exp(m, 0.04))
    return reverb(y, 1.5, 0.3)


def susto_forte():
    """O grito: guincho agudo dissonante + pancada grave + estouro de ruido."""
    d = 3.0
    n = int(d * SR)
    t = t_axis(d)
    burst = hp(white(d), 400) * env_exp(n, 0.18)
    boom = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t * 3) + 28) / SR) * env_exp(n, 1.1)
    scr = np.zeros(n)
    for f in (2093, 2217, 2489, 2960, 3136, 3729):
        glide = 1 + 0.18 * (1 - np.exp(-t * 4))
        vib = 1 + 0.02 * np.sin(2 * np.pi * (7 + rng.random() * 4) * t)
        scr += signal.sawtooth(2 * np.pi * np.cumsum(f * glide * vib) / SR)
    rm = np.sin(2 * np.pi * 173 * t)
    scr = bp(scr * (0.6 + 0.4 * rm), 1500, 9000) * env_exp(n, 0.9) * 0.22
    voz = bp(white(d) * (1 + np.sin(2 * np.pi * 37 * t)), 600, 2400) * env_exp(n, 0.6) * 0.5
    return reverb(burst * 0.7 + boom * 1.5 + scr + voz, 2.4, 0.3)


def stinger():
    """Pancada grave curta (relance)."""
    d = 3.0
    n = int(d * SR)
    t = t_axis(d)
    y = np.sin(2 * np.pi * np.cumsum(48 * np.exp(-t * 1.5) + 30) / SR) * env_exp(n, 0.8)
    y += bp(white(d), 200, 1200) * env_exp(n, 0.3) * 0.3
    hi = bp(signal.sawtooth(2 * np.pi * np.cumsum(1760 * (1 - 0.1 * t)) / SR), 1000, 4000) * env_exp(n, 0.7) * 0.08
    return reverb(y + hi, 3.0, 0.45)


def respiracao():
    """Respiracao ofegante (loop de 3,2 s)."""
    d = 3.2
    t = t_axis(d)
    env = np.zeros(len(t))
    for s, l, a in ((0.0, 0.7, 1.0), (0.9, 0.9, 0.7), (1.8, 0.6, 1.0), (2.5, 0.65, 0.7)):
        m = (t >= s) & (t < s + l)
        env[m] = np.sin(np.pi * (t[m] - s) / l) * a
    y = bp(white(d), 500, 2600) * env + bp(white(d), 150, 500) * env * 0.4
    return y


def zumbido():
    d = 4.0
    t = t_axis(d)
    return np.sin(2 * np.pi * 6400 * t) * np.exp(-t * 0.9) * np.minimum(1, t * 50)


def blip():
    n = int(0.03 * SR)
    k = np.arange(n) / SR
    return signal.square(2 * np.pi * 880 * k) * env_exp(n, 0.01)


def notificacao():
    n = int(0.6 * SR)
    k = np.arange(n) / SR
    y = np.sin(2 * np.pi * 1318 * k) * env_exp(n, 0.08)
    i = int(0.12 * SR)
    y[i:] += np.sin(2 * np.pi * 1760 * k[: n - i]) * env_exp(n - i, 0.12)
    return y


def passo_molhado(seed):
    r = np.random.default_rng(seed)
    n = int(0.18 * SR)
    x = r.standard_normal(n)
    y = bp(x, 1500, 7000) * env_exp(n, 0.04) * 0.6 + lp(x, 200) * env_exp(n, 0.02)
    return y


def pisca():
    """Lampada falhando: estalos eletricos."""
    d = 1.2
    n = int(d * SR)
    y = np.zeros(n)
    for s in (0.0, 0.18, 0.31, 0.6, 0.72):
        i = int(s * SR)
        m = int(0.06 * SR)
        y[i:i + m] += bp(white(0.06), 2000, 8000)[:m] * env_exp(m, 0.01) + signal.sawtooth(2 * np.pi * 120 * np.arange(m) / SR) * 0.3
    return y


if __name__ == "__main__":
    save("garoa", garoa(), 0.6)
    save("chuva_telhado", chuva_telhado(), 0.5)
    save("geladeira", geladeira(), 0.5)
    save("tv", tv(), 0.4)
    save("pad_medo", pad_medo(), 0.8)
    # tensao.wav agora e musica de verdade (CC0, ver sons/CREDITOS.txt): nao sobrescrever
    # save("tensao", tensao(), 0.7)
    save("drone", drone(), 0.7)
    save("rua", rua(), 0.7)
    save("coracao", coracao(), 0.85)
    save("agua", agua(), 0.6)
    for i in range(4):
        save(f"passo_{i + 1}", passo(100 + i), 0.6)
        save(f"passo_molhado_{i + 1}", passo_molhado(200 + i), 0.5)
    save("portao", portao(), 0.7)
    save("campainha", campainha(), 0.8)
    save("toque_telefone", toque_telefone(), 0.8)
    save("disco", disco(), 0.6)
    save("fone", fone_pega(), 0.6)
    save("porta_fecha", porta(True), 0.9)
    save("porta_abre", porta(False), 0.6)
    save("susto_forte", susto_forte(), 0.99)
    save("stinger", stinger(), 0.9)
    save("respiracao", respiracao(), 0.7)
    save("zumbido", zumbido(), 0.25)
    save("blip", blip(), 0.3)
    save("notificacao", notificacao(), 0.6)
    save("pisca", pisca(), 0.7)
