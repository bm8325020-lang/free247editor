"""Mixa narração + ambiência sintetizada (mar, chuva, trovão) + pad musical. Gera build/<mod>/audio.wav"""
import sys, json, wave, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from render import timeline

SR = 44100

def run(project):
  shots, total = timeline(project)
  vo = json.load(open(os.path.join(project, 'build', 'vo.json')))
  N = int((total + 1) * SR)
  global rng
  rng = np.random.default_rng(1)

  def readwav(p):
      with wave.open(p) as w:
          sr = w.getframerate(); x = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768
      t = np.arange(int(len(x) * SR / sr)) / SR
      return np.interp(t, np.arange(len(x)) / sr, x)

  def lowpass(x, a):
      # one-pole, vectorised via cumulative filter in chunks
      from scipy.signal import lfilter
      return lfilter([a], [1, a - 1], x)

  voice = np.zeros(N, np.float32)
  for s, v in zip(shots, vo):
      x = readwav(v['wav']); i0 = int((s['start'] + s['lead']) * SR)
      voice[i0:i0 + len(x)] += x[:N - i0] * 0.95

  # ambience envelopes per shot
  sea_g = np.zeros(N, np.float32); rain_g = np.zeros(N, np.float32)
  thunder = np.zeros(N, np.float32)
  for s in shots:
      i0, i1 = int(s['start'] * SR), int((s['start'] + s['dur']) * SR)
      tod = s.get('tod', 'day'); k = s['k']
      indoor = k in ('room', 'stairs', 'card_math', 'card_list', 'diary', 'lens_diagram', 'face')
      sea_g[i0:i1] = 0.10 if indoor else 0.22
      r = s.get('rain', 0.8 if tod == 'storm' else 0)
      if k == 'face' and s.get('mood') == 'storm':
          r = 0.7
      rain_g[i0:i1] = r * (0.5 if indoor else 1.0) * 0.16
      if s.get('lightning') or s.get('megawave'):
          j = int((s['start'] + s['dur'] * 0.35) * SR)
          L = int(2.5 * SR)
          env = np.exp(-np.arange(L) / SR * 1.6)
          n = lowpass(rng.standard_normal(L), 0.02) * env * 6
          thunder[j:j + L] += n[:max(0, min(L, N - j))]
  # smooth envelopes
  from scipy.ndimage import uniform_filter1d
  sea_g = uniform_filter1d(sea_g, int(0.6 * SR)); rain_g = uniform_filter1d(rain_g, int(0.6 * SR))
  t = np.arange(N) / SR
  brown = lowpass(rng.standard_normal(N), 0.015)
  brown /= np.abs(brown).max() + 1e-9
  swell = 0.6 + 0.4 * np.sin(2 * np.pi * t / 7.0)
  sea = brown * swell * 2.2
  white = rng.standard_normal(N)
  rainn = white - lowpass(white, 0.15)
  rainn /= np.abs(rainn).max() + 1e-9
  amb = sea * sea_g + rainn * rain_g * 2.5 + thunder * 0.5

  # music pad: slow minor chords
  chords = [(110.0, 130.8, 164.8), (98.0, 123.5, 146.8), (87.3, 110.0, 130.8), (82.4, 98.0, 123.5)]
  pad = np.zeros(N, np.float32)
  seg = 8.0
  for ci in range(int(total / seg) + 2):
      ch = chords[ci % 4]; a0 = int(ci * seg * SR); L = int(seg * 1.5 * SR)
      tt = np.arange(L) / SR
      env = np.sin(np.pi * np.clip(tt / (seg * 1.5), 0, 1)) ** 2
      sig = sum(np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2 * tt + 0.5) for f in ch)
      seglen = max(0, min(L, N - a0))
      pad[a0:a0 + seglen] += (sig * env)[:seglen]
  pad = pad / (np.abs(pad).max() + 1e-9) * 0.07
  # duck music & ambience under voice
  from scipy.ndimage import maximum_filter1d
  venv = uniform_filter1d(maximum_filter1d(np.abs(voice), int(0.15 * SR)), int(0.3 * SR))
  duck = 1 - 0.45 * np.clip(venv * 6, 0, 1)
  # música de fundo por clima (params.musica); sem isso, mantém o pad sintetizado de antes
  import sonoteca as _son
  segs = [(s['start'], s['musica']) for s in shots if 'musica' in s]
  musica = np.zeros(N, np.float32)
  if segs:
      pad = pad * 0
      usados = {}
      for i, (t0, cl) in enumerate(segs):
          if cl in (None, '', 'nenhuma'):
              continue
          t1 = segs[i + 1][0] if i + 1 < len(segs) else total
          k = usados.get(cl, 0); usados[cl] = k + 1
          y = _son.musica_audio(cl, k)
          if y is None:
              continue
          a0 = int(t0 * SR); a1 = min(N, int((t1 + 1.5) * SR))
          L = a1 - a0
          if L <= 0:
              continue
          y = y * (0.12 / (float(np.sqrt((y ** 2).mean())) + 1e-9))   # mesmo volume percebido em todas as trilhas
          y = np.tile(y, int(np.ceil(L / len(y))))[:L].copy()
          fi, fo = min(L, int(1.5 * SR)), min(L, int(2.0 * SR))
          y[:fi] *= np.linspace(0, 1, fi); y[-fo:] *= np.linspace(1, 0, fo)
          musica[a0:a1] += y * 0.25
  mix = voice + (amb + pad) * duck + musica * (1 - 0.72 * np.clip(venv * 8, 0, 1))
  # efeitos sonoros: biblioteca (studio/sons) quando existir, senão sintetizado
  import fx, sonoteca
  fxr = np.random.default_rng(5)
  LIB = {'knock': 'porta_batida', 'growl': 'zumbi_rosnado', 'alarm': 'alarme', 'static': 'estatica',
         'whoosh': 'whoosh', 'thump': 'impacto', 'heli': 'helicoptero'}
  vv = voice[np.abs(voice) > 0.01]
  voz_rms = float(np.sqrt((vv ** 2).mean())) if len(vv) else 0.07
  voz_pico = float(np.percentile(np.abs(voice), 99.9)) if len(vv) else 0.3
  cache, count = {}, {}
  # dois barramentos: sons longos (sirene, multidão, chuva...) abaixam bastante sob a voz;
  # batidas curtas abaixam pouco, para continuar dando o "soco" sem cobrir palavras.
  longos = np.zeros(N, np.float32); curtos = np.zeros(N, np.float32)
  for tt, kind, g in fx.sfx_events(shots):
      lib = kind[4:] if kind.startswith('lib:') else LIB.get(kind)
      y = None
      if lib:
          count[lib] = count.get(lib, 0) + 1
          y = sonoteca.audio(lib, count[lib] - 1)
          if y is not None:
              g = g * 0.75
      if y is None and kind.startswith('lib:') and lib in fx.MEME:
          kind = lib            # efeito de meme: sintetizado
      if y is None:
          if kind.startswith('lib:'):
              continue
          if kind not in cache:
              cache[kind] = fx.synth(kind, SR, fxr)
          y = cache[kind]
      i0 = int(tt * SR)
      if i0 >= N or i0 < 0:
          continue
      # nenhum efeito passa de ~1,6x a energia média da fala (+4 dB) nem de 0,9x o pico da voz:
      # soa como "soco" sem estourar o ouvido nem cobrir a narração
      act = np.abs(y) > 0.05 * (np.abs(y).max() + 1e-9)
      er = float(np.sqrt((y[act] ** 2).mean())) * g if act.any() else 0.0
      if er > 1e-6:
          g = g * min(1.0, (1.6 * voz_rms) / er, (0.9 * voz_pico) / (float(np.abs(y).max()) * g + 1e-9))
      seg = y[:N - i0]
      (longos if len(y) > 0.8 * SR else curtos)[i0:i0 + len(seg)] += seg * g
  vfala = np.clip(venv * 6, 0, 1)
  mix += longos * (1 - 0.7 * vfala) + curtos * (1 - 0.35 * vfala)
  import loud
  mix, _antes, _depois = loud.masterizar(mix, SR)     # volume final: -16 LUFS, pico máx. -1,5 dB
  print(f'volume: {_antes:.1f} -> {_depois:.1f} LUFS')
  out = os.path.join(project, 'build', 'audio.wav')
  with wave.open(out, 'wb') as w:
      w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
      w.writeframes((mix * 32767).astype(np.int16).tobytes())
  return out


if __name__ == '__main__':
    print(run(sys.argv[1]))
