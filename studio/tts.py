"""Narração grátis e offline, fala por fala. Escolha a voz no roteiro.json: "voz": "<id>" (veja VOZES).
  python3 studio/tts.py <projeto>   -> <projeto>/build/vo_XXX.wav + vo.json
Os modelos são baixados na primeira vez para studio/voices/."""
import json, sys, wave, os, urllib.request
import warnings; warnings.filterwarnings("ignore")
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
VDIR = os.path.join(HERE, 'voices')
PIPER = 'https://huggingface.co/rhasspy/piper-voices/resolve/main/pt/pt_BR/'
KOKORO = 'https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/'

# id -> (motor, voz, nome amigável)
VOZES = {
    'kokoro-alex':  ('kokoro', 'pm_alex',  'Alex (masculina, Kokoro)'),
    'kokoro-santa': ('kokoro', 'pm_santa', 'Santa (masculina grave, Kokoro)'),
    'kokoro-dora':  ('kokoro', 'pf_dora',  'Dora (feminina, Kokoro)'),
    'piper-cadu':   ('piper', 'cadu',  'Cadu (masculina, Piper)'),
    'piper-jeff':   ('piper', 'jeff',  'Jeff (masculina, Piper)'),
    'piper-faber':  ('piper', 'faber', 'Faber (masculina, Piper — a antiga)'),
}
PADRAO = 'piper-faber'

def _get(url, path):
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        urllib.request.urlretrieve(url, path + '.part'); os.replace(path + '.part', path)

class Piper:
    def __init__(self, name):
        from piper import PiperVoice, SynthesisConfig
        fn = f'pt_BR-{name}-medium'
        for ext in ('.onnx', '.onnx.json'):
            _get(f'{PIPER}{name}/medium/{fn}{ext}', os.path.join(VDIR, fn + ext))
        self.v = PiperVoice.load(os.path.join(VDIR, fn + '.onnx'))
        self.cfg = SynthesisConfig(length_scale=1.06, noise_scale=0.6, noise_w_scale=0.8, sentence_silence=0.28)

    def say(self, text, path):
        with wave.open(path, 'wb') as w:
            self.v.synthesize_wav(text, w, syn_config=self.cfg)

# correções de pronúncia do Kokoro (fonemizador espeak). Adicione aqui palavras que ele erra.
PRONUNCIA = [(r'\b[Ee]x-', 'éks-')]

def _corrige(text):
    import re
    for a, b in PRONUNCIA:
        text = re.sub(a, b, text)
    return text

class KokoroTTS:
    def __init__(self, voice, speed=1.0):
        from kokoro_onnx import Kokoro
        d = os.path.join(VDIR, 'kokoro')
        for f in ('kokoro-v1.0.onnx', 'voices-v1.0.bin'):
            _get(KOKORO + f, os.path.join(d, f))
        self.k = Kokoro(os.path.join(d, 'kokoro-v1.0.onnx'), os.path.join(d, 'voices-v1.0.bin'))
        self.voice, self.speed = voice, speed

    def say(self, text, path):
        s, sr = self.k.create(_corrige(text), voice=self.voice, speed=self.speed, lang='pt-br')
        pcm = (np.clip(s, -1, 1) * 32767).astype(np.int16)
        with wave.open(path, 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes(pcm.tobytes())

def engine(voz_id):
    motor, v, _ = VOZES.get(voz_id) or VOZES[PADRAO]
    return KokoroTTS(v) if motor == 'kokoro' else Piper(v)

def run(project, progress=None):
    R = json.load(open(os.path.join(project, 'roteiro.json'), encoding='utf-8'))
    out = os.path.join(project, 'build'); os.makedirs(out, exist_ok=True)
    eng = engine(R.get('voz', PADRAO))
    meta = []
    n = len(R['script'])
    for i, s in enumerate(R['script']):
        p = os.path.abspath(os.path.join(out, f"vo_{i:03d}.wav"))
        eng.say(s["t"], p)
        with wave.open(p) as w:
            d = w.getnframes() / w.getframerate()
        meta.append({"i": i, "wav": p, "dur": d})
        if progress:
            progress((i + 1) / n)
    json.dump(meta, open(os.path.join(out, "vo.json"), "w"), indent=1)
    return sum(m["dur"] for m in meta)

if __name__ == '__main__':
    print("fala total", round(run(sys.argv[1]), 1), "s")
