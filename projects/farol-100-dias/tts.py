"""Gera a narração (Piper, voz pt_BR faber, grátis e offline) fala por fala.
Uso: python3 tts.py <voz.onnx> [roteiro_modulo]
Grava build/<modulo>/vo_XXX.wav e build/<modulo>/vo.json com as durações."""
import json, sys, wave, os, importlib
import warnings; warnings.filterwarnings("ignore")
from piper import PiperVoice, SynthesisConfig

model = sys.argv[1]
mod = sys.argv[2] if len(sys.argv) > 2 else "roteiro"
R = importlib.import_module(mod)
out = os.path.join("build", mod); os.makedirs(out, exist_ok=True)
voice = PiperVoice.load(model)
cfg = SynthesisConfig(length_scale=1.04, noise_scale=0.6, noise_w_scale=0.8, sentence_silence=0.28)
meta = []
for i, s in enumerate(R.SCRIPT):
    p = os.path.join(out, f"vo_{i:03d}.wav")
    with wave.open(p, "wb") as w:
        voice.synthesize_wav(s["t"], w, syn_config=cfg)
    with wave.open(p) as w:
        d = w.getnframes() / w.getframerate(); sr = w.getframerate()
    meta.append({"i": i, "wav": p, "dur": d, "sr": sr})
    print(i, round(d, 2), s["t"][:50])
json.dump(meta, open(os.path.join(out, "vo.json"), "w"), indent=1)
print("total", round(sum(m["dur"] for m in meta), 1), "s")
