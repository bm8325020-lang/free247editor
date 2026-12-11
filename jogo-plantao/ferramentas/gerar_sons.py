"""Gera os sons do prototipo do PLANTAO (WAV 16-bit mono, 44.1 kHz).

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


# ---------- ambientes (loops) ----------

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


# ---------- efeitos ----------

def passo(seed):
    r = np.random.default_rng(seed)
    n = int(0.12 * SR)
    x = r.standard_normal(n) * env_exp(n, 0.025)
    c = r.uniform(350, 700)
    y = bp(x, c * 0.6, c * 1.8) + lp(x, 150) * 0.8
    k = np.arange(n) / SR
    y += np.sin(2 * np.pi * 70 * k) * env_exp(n, 0.02) * 0.6
    return reverb(y, 0.9, 0.18)


def ponto():
    n = int(0.6 * SR)
    k = np.arange(n) / SR
    thunk = np.sin(2 * np.pi * (60 + 80 * np.exp(-k * 40)) * k) * env_exp(n, 0.06)
    click = hp(white(0.6), 2000) * env_exp(n, 0.004)
    ring = np.sin(2 * np.pi * 2210 * k) * env_exp(n, 0.08) * 0.15
    return reverb(thunk + click * 0.5 + ring, 0.8, 0.2)


def disjuntor():
    n = int(0.5 * SR)
    k = np.arange(n) / SR
    clack = hp(white(0.5), 900) * env_exp(n, 0.008)
    thunk = np.sin(2 * np.pi * (80 + 60 * np.exp(-k * 50)) * k) * env_exp(n, 0.05)
    return reverb(clack + thunk * 0.8, 1.2, 0.3)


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


def ding():
    n = int(1.6 * SR)
    k = np.arange(n) / SR
    y = (np.sin(2 * np.pi * 1568 * k) + 0.4 * np.sin(2 * np.pi * 3136 * k)) * env_exp(n, 0.35)
    return reverb(y, 1.0, 0.2)


def radio_click():
    n = int(0.35 * SR)
    click = np.zeros(n)
    click[:40] = 1
    squelch = bp(white(0.35), 800, 3500) * env_exp(n, 0.06)
    return click * 0.6 + squelch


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


def susto():
    d = 2.4
    n = int(d * SR)
    t = t_axis(d)
    burst = hp(white(d), 600) * env_exp(n, 0.25)
    boom = np.sin(2 * np.pi * np.cumsum(55 * np.exp(-t * 0.8) + 22) / SR) * env_exp(n, 0.9)
    scr = np.zeros(n)
    for f in (1510, 1597, 1733, 2049, 2311, 2597):
        vib = 1 + 0.012 * np.sin(2 * np.pi * (6 + rng.random() * 3) * t)
        scr += signal.sawtooth(2 * np.pi * np.cumsum(f * vib) / SR)
    scr = bp(scr, 1200, 5000) * env_exp(n, 0.5) * 0.18
    return reverb(burst * 0.6 + boom * 1.2 + scr, 2.2, 0.35)


def crianca():
    d = 1.6
    n = int(d * SR)
    y = np.zeros(n)
    for j in range(7):
        i = int((0.08 + j * 0.19) * SR)
        m = int(0.05 * SR)
        y[i:i + m] += hp(white(0.05), 900)[:m] * env_exp(m, 0.012)
    return lp(reverb(y, 1.8, 0.6), 2500)


def subida():
    d = 2.0
    t = t_axis(d)
    x = bp(white(d), 300, 3000) * (t / d) ** 3
    tone = np.sin(2 * np.pi * np.cumsum(60 + 40 * t) / SR) * (t / d) ** 2
    y = x * 0.5 + tone
    y[-int(0.05 * SR):] *= np.linspace(1, 0, int(0.05 * SR))
    return y


# ---------- musica: tema do Leo (piano solitario) ----------

def nota_piano(midi, dur, vel=1.0, detune=0.0):
    f = 440 * 2 ** ((midi - 69) / 12) * (1 + detune)
    n = int(dur * SR)
    k = np.arange(n) / SR
    y = np.zeros(n)
    B = 0.0004
    for h in range(1, 9):
        fh = f * h * np.sqrt(1 + B * h * h)
        if fh > 9000:
            break
        y += np.sin(2 * np.pi * fh * k + h) * (0.7 ** h) * env_exp(n, 1.8 / h ** 0.7)
    y *= np.minimum(1, k / 0.004)
    hammer = lp(white(dur), 2500) * env_exp(n, 0.006) * 0.08
    return (y + hammer) * vel


def tema():
    bpm_s = 0.75
    mel = [(0, 76, 1.0), (1, 81, 0.9), (2.5, 79, 0.8), (3, 76, 0.8), (4.5, 74, 0.8), (5.5, 76, 0.9),
           (7, 72, 0.8), (8.5, 71, 0.7), (10, 69, 0.9), (12, 76, 0.7), (13, 72, 0.6), (14, 71, 0.6),
           (15.5, 69, 0.8)]
    bass = [(0, 45), (4.5, 41), (8.5, 40), (12, 45), (15.5, 33)]
    d = 18 * bpm_s + 4
    out = np.zeros(int(d * SR))
    for b, m, v in mel:
        x = nota_piano(m, 4.0, v, detune=0.003 * rng.standard_normal())
        i = int(b * bpm_s * SR)
        out[i:i + len(x)] += x[: len(out) - i]
    for b, m in bass:
        x = nota_piano(m, 5.0, 0.55) + nota_piano(m + 7, 5.0, 0.25)
        i = int(b * bpm_s * SR)
        out[i:i + len(x)] += x[: len(out) - i]
    return reverb(lp(out, 5000), 3.2, 0.42)


if __name__ == "__main__":
    save("amb_vento", vento(), 0.7)
    save("amb_rua", rua(), 0.7)
    save("hum_fluorescente", hum(), 0.6)
    save("drone", drone(), 0.7)
    for i in range(4):
        save(f"passo_{i + 1}", passo(100 + i), 0.6)
    save("ponto", ponto())
    save("disjuntor", disjuntor())
    save("lampada", lampada(), 0.6)
    save("micro_loop", micro_loop(), 0.6)
    save("micro_ding", ding(), 0.7)
    save("agua_loop", agua(), 0.6)
    save("radio_chiado", chiado(), 0.5)
    save("radio_click", radio_click(), 0.6)
    save("coracao", coracao(), 0.8)
    save("portao", portao(), 0.7)
    save("sinal", sinal(), 0.9)
    save("susto", susto(), 0.95)
    save("crianca_passos", crianca(), 0.5)
    save("subida", subida(), 0.7)
    save("tema_leo", tema(), 0.75)
