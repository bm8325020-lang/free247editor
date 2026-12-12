"""Gera sons/arfar.wav: o ar que escapa depois de prender a respiracao.
Inspiracao rapida e rouca, depois duas expiracoes curtas. Ruido filtrado, sem material de terceiros."""
import wave
import numpy as np

SR = 44100
rng = np.random.default_rng(73)


def ruido_filtrado(n, centro, largura):
    x = rng.standard_normal(n)
    esp = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    esp *= np.exp(-0.5 * ((f - centro) / largura) ** 2)
    y = np.fft.irfft(esp, n)
    return y / (np.abs(y).max() + 1e-9)


def env(n, ataque, queda):
    t = np.linspace(0, 1, n)
    a = np.clip(t / ataque, 0, 1)
    d = np.clip((1 - t) / queda, 0, 1)
    return a * d


partes = []
# inspiracao em panico: 0.55 s, sobe de tom (ruido mais agudo no fim)
n = int(0.55 * SR)
i1 = ruido_filtrado(n, 1400, 700) * np.linspace(0.6, 1, n)
i2 = ruido_filtrado(n, 2600, 900) * np.linspace(0, 0.8, n)
voz = np.sin(2 * np.pi * np.cumsum(np.linspace(260, 420, n)) / SR) * 0.12
partes.append((i1 + i2 + voz) * env(n, 0.08, 0.1))
partes.append(np.zeros(int(0.12 * SR)))
# duas expiracoes ofegantes, mais graves
for dur, amp in ((0.32, 0.8), (0.42, 0.55)):
    n = int(dur * SR)
    e = ruido_filtrado(n, 700, 450) + 0.4 * ruido_filtrado(n, 1600, 600)
    partes.append(e * env(n, 0.05, 0.7) * amp)
    partes.append(np.zeros(int(0.1 * SR)))
s = np.concatenate(partes)
s = s / np.abs(s).max() * 0.85
with wave.open("sons/arfar.wav", "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((s * 32767).astype(np.int16).tobytes())
print("ok", len(s) / SR)
