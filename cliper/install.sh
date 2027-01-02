#!/usr/bin/env bash
# CLIPER installer: checks ffmpeg (with libass), creates .venv with Python 3.12, installs deps, prepares folders.
set -euo pipefail
cd "$(dirname "$0")"

PY="${PYTHON:-}"
if [[ -z "$PY" ]]; then
  for c in python3.12 python3; do
    if command -v "$c" >/dev/null && "$c" -c 'import sys; sys.exit(0 if sys.version_info[:2] >= (3,12) else 1)'; then PY="$c"; break; fi
  done
fi
[[ -n "$PY" ]] || { echo "ERRO: Python 3.12+ não encontrado (defina PYTHON=/caminho/python3.12)"; exit 1; }

for b in ffmpeg ffprobe; do
  command -v "$b" >/dev/null || { echo "ERRO: $b não encontrado. Instale: apt install ffmpeg | brew install ffmpeg | winget install ffmpeg"; exit 1; }
done
FILTERS="$(ffmpeg -hide_banner -filters 2>/dev/null || true)"
grep -qE '^\s*\S+\s+subtitles\s' <<<"$FILTERS" \
  || { echo "ERRO: seu ffmpeg não tem libass (filtro subtitles). Instale um build completo."; exit 1; }

echo "→ Python: $($PY --version)  |  $(ffmpeg -version | head -1)"
[[ -d .venv ]] || "$PY" -m venv .venv
./.venv/bin/python -m pip install -q --upgrade pip
./.venv/bin/python -m pip install -q -r requirements.txt
mkdir -p library/video library/music data

if [[ "${CLIPER_PREFETCH_WHISPER:-0}" == "1" ]]; then
  echo "→ baixando modelo whisper ${CLIPER_WHISPER_MODEL:-small}"
  ./.venv/bin/python -c "import os; from faster_whisper import WhisperModel; WhisperModel(os.environ.get('CLIPER_WHISPER_MODEL','small'), device='cpu', compute_type='int8')"
fi
./.venv/bin/python -c "from cliper.db import init_db; init_db(); print('→ banco pronto')"

cat <<MSG

CLIPER instalado.
  1. Coloque episódios em   $(pwd)/library/video
     e músicas em           $(pwd)/library/music
  2. Rode:                  ./.venv/bin/python -m cliper serve
  3. Abra:                  http://127.0.0.1:8787
Teste ponta a ponta:        ./.venv/bin/python tests/e2e.py
MSG
