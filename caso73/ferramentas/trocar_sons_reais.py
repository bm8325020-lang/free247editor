"""Troca sons sintetizados ruins por gravacoes reais CC0 (candidatos em um diretorio de busca).
Casa o nivel (RMS dos trechos com som) com o do arquivo antigo e limita o pico em -1 dBFS.
Uso: python3 ferramentas/trocar_sons_reais.py DIRETORIO_DOS_CANDIDATOS"""
import sys, os, wave
import numpy as np

CAND = sys.argv[1]
SONS = os.path.join(os.path.dirname(__file__), "..", "sons")
# som do jogo <- candidato
MAPA = {
    "porta_abre": "porta_abrindo/door_open_longa.wav",
    "porta_fecha": "porta_fechando/starninjas_close4.wav",
    "rangido": "porta_abrindo/hinge_assombrada.wav",
    "batida_porta": "batidas/wood_hits_1.wav",
    "batida_parede": "batidas/wood_slam02.wav",
    "cadeira": "cadeira_arrastando/scrape5.wav",
    "prato_quebra": "vidro_prato/glass_breaking.wav",
    "interruptor": "interruptor/light_switch_off.wav",
    "pedra": "pedra_pancada/rock_falling01.wav",
    "passos_forro": "passos_madeira/steps_wood_floor.wav",
}


def ler(p):
    w = wave.open(p)
    a = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float64) / 32768.0
    if w.getnchannels() > 1:
        a = a.reshape(-1, w.getnchannels()).mean(axis=1)
    return a, w.getframerate()


def rms_ativo(a):
    jan = 441
    n = len(a) // jan
    if n == 0:
        return float(np.sqrt(np.mean(a ** 2))) + 1e-9
    r = np.sqrt(np.mean(a[: n * jan].reshape(n, jan) ** 2, axis=1))
    ativo = r[r > 10 ** (-45 / 20)]
    return float(np.sqrt(np.mean(ativo ** 2))) if len(ativo) else float(r.mean()) + 1e-9


for jogo, cand in MAPA.items():
    dest = os.path.join(SONS, jogo + ".wav")
    antigo, sr0 = ler(dest)
    novo, sr = ler(os.path.join(CAND, cand))
    ganho = rms_ativo(antigo) / rms_ativo(novo)
    saida = novo * ganho
    pico = np.abs(saida).max()
    if pico > 0.89:
        saida *= 0.89 / pico
    w = wave.open(dest, "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(sr)
    w.writeframes((np.clip(saida, -1, 1) * 32767).astype(np.int16).tobytes())
    w.close()
    print("%-14s <- %-42s ganho %+.1f dB  pico %.2f" % (jogo, cand, 20 * np.log10(ganho), np.abs(saida).max()))
