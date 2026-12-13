"""Narração grátis e offline (Piper, voz pt_BR faber), fala por fala.
  python3 studio/tts.py <projeto>   -> <projeto>/build/vo_XXX.wav + vo.json
A voz é baixada na primeira vez para studio/voices/."""
import json, sys, wave, os, urllib.request
import warnings; warnings.filterwarnings("ignore")

HERE = os.path.dirname(os.path.abspath(__file__))
VOICE = os.path.join(HERE, 'voices', 'pt_BR-faber-medium.onnx')
URL = 'https://huggingface.co/rhasspy/piper-voices/resolve/main/pt/pt_BR/faber/medium/'

def ensure_voice():
    os.makedirs(os.path.dirname(VOICE), exist_ok=True)
    for f in ('pt_BR-faber-medium.onnx', 'pt_BR-faber-medium.onnx.json'):
        p = os.path.join(os.path.dirname(VOICE), f)
        if not os.path.exists(p):
            urllib.request.urlretrieve(URL + f, p)

def run(project, progress=None):
    from piper import PiperVoice, SynthesisConfig
    ensure_voice()
    R = json.load(open(os.path.join(project, 'roteiro.json'), encoding='utf-8'))
    out = os.path.join(project, 'build'); os.makedirs(out, exist_ok=True)
    voice = PiperVoice.load(VOICE)
    cfg = SynthesisConfig(length_scale=1.08, noise_scale=0.6, noise_w_scale=0.8, sentence_silence=0.28)
    meta = []
    n = len(R['script'])
    for i, s in enumerate(R['script']):
        p = os.path.abspath(os.path.join(out, f"vo_{i:03d}.wav"))
        with wave.open(p, "wb") as w:
            voice.synthesize_wav(s["t"], w, syn_config=cfg)
        with wave.open(p) as w:
            d = w.getnframes() / w.getframerate()
        meta.append({"i": i, "wav": p, "dur": d})
        if progress:
            progress((i + 1) / n)
    json.dump(meta, open(os.path.join(out, "vo.json"), "w"), indent=1)
    return sum(m["dur"] for m in meta)

if __name__ == '__main__':
    print("fala total", round(run(sys.argv[1]), 1), "s")
