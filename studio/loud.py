"""Volume final do vídeo (norma ITU-R BS.1770 / EBU R128, a mesma régua do YouTube).
  lufs(x, sr)         -> loudness integrado em LUFS
  masterizar(x, sr)   -> leva o áudio ao alvo e segura os picos num limitador suave
Só numpy/scipy, para rodar também no celular."""
import numpy as np
from scipy.signal import lfilter

ALVO_LUFS = -16.0      # YouTube nivela tudo acima de -14 para baixo; -16 fica um pouco abaixo (nunca "alto demais")
TETO_DB = -1.5         # pico máximo depois do limitador

def _kweight(x, sr):
    f0, G, Q = 1681.974450955533, 3.999843853973347, 0.7071752369554196
    K = np.tan(np.pi * f0 / sr); Vh = 10 ** (G / 20); Vb = Vh ** 0.4996667741545416
    a0 = 1 + K / Q + K * K
    b = [(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0]
    a = [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0]
    x = lfilter(b, a, x)
    f0, Q = 38.13547087602444, 0.5003270373238773
    K = np.tan(np.pi * f0 / sr); a0 = 1 + K / Q + K * K
    return lfilter([1, -2, 1], [1, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0], x)

def lufs(x, sr):
    y = _kweight(np.asarray(x, np.float64), sr)
    n, hop = int(0.4 * sr), int(0.1 * sr)
    if len(y) < n:
        return -70.0
    c = np.concatenate([[0], np.cumsum(y * y)])
    idx = np.arange(0, len(y) - n + 1, hop)
    z = (c[idx + n] - c[idx]) / n
    l = -0.691 + 10 * np.log10(z + 1e-12)
    z1 = z[l > -70]
    if not len(z1):
        return -70.0
    rel = -0.691 + 10 * np.log10(z1.mean()) - 10
    z2 = z[l > rel]
    return float(-0.691 + 10 * np.log10(z2.mean() + 1e-12)) if len(z2) else -70.0

def limitar(x, teto_db=TETO_DB):
    c = 10 ** (teto_db / 20); thr = c * 0.62
    a = np.abs(x)
    over = a > thr
    out = x.copy()
    out[over] = np.sign(x[over]) * (thr + (c - thr) * np.tanh((a[over] - thr) / (c - thr)))
    return out

def masterizar(x, sr, alvo=ALVO_LUFS, teto_db=TETO_DB):
    """duas passadas: ganho para o alvo, limitador, e corrige o que o limitador tirou."""
    x = np.asarray(x, np.float32)
    atual = lufs(x, sr)
    if atual <= -69:
        return x, atual, atual
    y = x * 10 ** ((alvo - atual) / 20)
    y = limitar(y, teto_db)
    perda = alvo - lufs(y, sr)
    if perda > 0.1:
        y = limitar(x * 10 ** ((alvo - atual + perda) / 20), teto_db)
    return y.astype(np.float32), atual, lufs(y, sr)
