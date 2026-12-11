#!/bin/bash
# Uso: baixar_modelo.sh nome tamanho_textura "url"
# Baixa o GLB exportado do Tripo, descomprime (meshopt/quantizacao, que o Godot
# nao le) e reduz a textura para o tamanho pedido (estilo PS1).
set -e
NOME="$1"; TEX="$2"; URL="$3"
G=${GLTF_TRANSFORM:-gltf-transform}
DIR="$(cd "$(dirname "$0")/.." && pwd)/modelos"
TMP=$(mktemp -d)
curl -s -o "$TMP/orig.glb" "$URL"
$G dequantize "$TMP/orig.glb" "$TMP/a.glb" >/dev/null
$G resize "$TMP/a.glb" "$DIR/$NOME.glb" --width "$TEX" --height "$TEX" >/dev/null
rm -rf "$TMP"
ls -la "$DIR/$NOME.glb"
