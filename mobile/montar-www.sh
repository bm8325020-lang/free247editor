#!/usr/bin/env bash
# Monta mobile/www/ com tudo que o app precisa para rodar OFFLINE no celular:
# Pyodide (Python no navegador) + numpy/scipy, motor do estúdio, voz Piper, fontes e biblioteca de sons.
# Uso: bash mobile/montar-www.sh   (precisa de internet só na primeira vez; guarda cache em mobile/.cache)
set -euo pipefail
cd "$(dirname "$0")"
M=$(pwd); ROOT=$(dirname "$M"); W="$M/www"; C="$M/.cache"
PYO=314.0.8; ORT=1.31.1
mkdir -p "$C" "$W/vendor/pyodide" "$W/vendor/ort" "$W/vendor/piper" "$W/voices" "$W/fonts" "$W/sons" "$W/py/studio"

get() { # url destino
  [ -s "$2" ] || { echo "baixando $(basename "$2")"; curl -fsSL --retry 3 -o "$2.tmp" "$1" && mv "$2.tmp" "$2"; }
}

# --- Pyodide + numpy + scipy
P="https://cdn.jsdelivr.net/pyodide/v$PYO/full"
for f in pyodide.js pyodide.mjs pyodide.asm.mjs pyodide.asm.wasm python_stdlib.zip pyodide-lock.json; do
  get "$P/$f" "$C/$f"; cp "$C/$f" "$W/vendor/pyodide/$f"
done
for pkg in numpy scipy; do
  f=$(python3 -c "import json,sys;print(json.load(open('$C/pyodide-lock.json'))['packages']['$pkg']['file_name'])")
  get "$P/$f" "$C/$f"; cp "$C/$f" "$W/vendor/pyodide/$f"
done

# --- onnxruntime-web (só wasm, 1 thread) e fonemizador do Piper (espeak-ng)
for f in ort.wasm.bundle.min.mjs ort-wasm-simd-threaded.wasm ort-wasm-simd-threaded.mjs; do
  get "https://cdn.jsdelivr.net/npm/onnxruntime-web@$ORT/dist/$f" "$C/$f"; cp "$C/$f" "$W/vendor/ort/"
done
PW="https://cdn.jsdelivr.net/npm/@diffusionstudio/piper-wasm@1.0.0/build"
get "$PW/piper_phonemize.wasm" "$C/piper_phonemize.wasm"
get "$PW/piper_phonemize.data" "$C/piper_phonemize.data"
get "https://cdn.jsdelivr.net/npm/@mintplex-labs/piper-tts-web@1.0.5/dist/piper-o91UDS6e.js" "$C/piper_phonemize.mjs"
cp "$C"/piper_phonemize.* "$W/vendor/piper/"
get "https://cdn.jsdelivr.net/npm/mp4-muxer@5.2.2/build/mp4-muxer.mjs" "$C/mp4-muxer.mjs"
cp "$C/mp4-muxer.mjs" "$W/vendor/"

# --- vozes Piper pt-BR (Faber é a padrão)
HF="https://huggingface.co/rhasspy/piper-voices/resolve/main/pt/pt_BR"
for v in faber; do
  get "$HF/$v/medium/pt_BR-$v-medium.onnx" "$C/pt_BR-$v-medium.onnx"
  get "$HF/$v/medium/pt_BR-$v-medium.onnx.json" "$C/pt_BR-$v-medium.onnx.json"
  cp "$C/pt_BR-$v-medium.onnx" "$C/pt_BR-$v-medium.onnx.json" "$W/voices/"
done

# --- fontes (Inter Black/Bold e Oswald)
for f in Inter-Black.otf Inter-Bold.otf Inter-Regular.otf; do
  src=$(fc-list -f '%{file}\n' | grep "/$f$" | head -1 || true)
  [ -n "$src" ] && cp "$src" "$W/fonts/" || get "https://cdn.jsdelivr.net/npm/inter-font@3.19.0/otf/$f" "$W/fonts/$f"
done
src=$(fc-list -f '%{file}\n' | grep -i "/Oswald.*\.ttf$" | head -1 || true)
[ -n "$src" ] && cp "$src" "$W/fonts/Oswald.ttf" || get "https://github.com/google/fonts/raw/main/ofl/oswald/Oswald%5Bwght%5D.ttf" "$W/fonts/Oswald.ttf"

# --- biblioteca de sons (já montada pelo studio/sonoteca.py)
cp "$ROOT"/studio/sons/catalogo.json "$ROOT"/studio/sons/musicas.json "$W/sons/"
mkdir -p "$W/sons/musica"; cp "$ROOT"/studio/sons/musica/*.wav "$W/sons/musica/" 2>/dev/null || echo "AVISO: sem músicas — rode python3 studio/sonoteca.py montar"
cp "$ROOT"/studio/sons/*.wav "$W/sons/" 2>/dev/null || echo "AVISO: sem sons .wav — rode python3 studio/sonoteca.py baixar && montar"

# --- motor do estúdio (o mesmo código Python do PC)
for f in engine fx render mix loud scenes_apoc scenes_farol scenes_livre worlds sonoteca roteirista; do
  cp "$ROOT/studio/$f.py" "$W/py/studio/"
done
python3 - "$W" <<'EOF'
import json, os, sys
W = sys.argv[1]
files = sorted(os.path.relpath(os.path.join(d, f), W) for d, _, fs in os.walk(os.path.join(W, 'py')) for f in fs if f.endswith('.py'))
json.dump(files, open(os.path.join(W, 'py', 'arquivos.json'), 'w'))
print(len(files), 'arquivos python')
EOF
du -sh "$W"

# --- tela (a mesma do PC + ponte.js) e projetos de exemplo
python3 - "$ROOT" "$W" <<'EOF2'
import json, os, sys, glob
ROOT, W = sys.argv[1:]
h = open(os.path.join(ROOT, 'studio/web/index.html'), encoding='utf-8').read()
h = h.replace('<meta name="viewport" content="width=device-width, initial-scale=1">',
              '<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n<script src="ponte.js"></script>', 1)
open(os.path.join(W, 'index.html'), 'w', encoding='utf-8').write(h)
ex = os.path.join(W, 'exemplos'); os.makedirs(ex, exist_ok=True); lista = []
for p in sorted(glob.glob(os.path.join(ROOT, 'projects/*/roteiro.json'))):
    s = os.path.basename(os.path.dirname(p)); lista.append(s)
    open(os.path.join(ex, s + '.json'), 'w', encoding='utf-8').write(open(p, encoding='utf-8').read())
json.dump(lista, open(os.path.join(ex, 'lista.json'), 'w'))
print(len(lista), 'projetos de exemplo')
EOF2
