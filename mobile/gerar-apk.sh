#!/usr/bin/env bash
# Gera o APK do Estúdio: bash mobile/gerar-apk.sh  ->  mobile/Estudio.apk
set -euo pipefail
cd "$(dirname "$0")"; M=$(pwd); C="$M/.cache"
bash montar-www.sh
A="$M/android/app/src/main/assets"; rm -rf "$A"; mkdir -p "$A"
# a tela + motor (sem a voz web: no celular a voz é nativa)
cp -r "$M/www" "$A/www"; rm -rf "$A/www/voices" "$A/www/vendor/ort" "$A/www/vendor/piper" "$A/www/voz.js"
# voz Faber nativa (sherpa-onnx) e a biblioteca Android
if [ ! -d "$C/vits-piper-pt_BR-faber-medium" ]; then
  curl -fsSL -o "$C/faber.tar.bz2" https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-pt_BR-faber-medium.tar.bz2
  tar xjf "$C/faber.tar.bz2" -C "$C"
fi
mkdir -p "$A/voz"; cp -r "$C/vits-piper-pt_BR-faber-medium" "$A/voz/"; rm -f "$A/voz/vits-piper-pt_BR-faber-medium/MODEL_CARD"
[ -s "$C/sherpa-onnx-1.13.8.aar" ] || curl -fsSL -o "$C/sherpa-onnx-1.13.8.aar" https://github.com/k2-fsa/sherpa-onnx/releases/download/v1.13.8/sherpa-onnx-1.13.8.aar
mkdir -p "$M/android/app/libs"; cp "$C/sherpa-onnx-1.13.8.aar" "$M/android/app/libs/"
# chave de assinatura local (guarde o arquivo para poder atualizar o app sem desinstalar)
K="$M/android/app/estudio.keystore"
[ -s "$K" ] || keytool -genkeypair -keystore "$K" -alias estudio -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass estudio247 -keypass estudio247 -dname "CN=Estudio Dia 100" >/dev/null
export ANDROID_HOME=${ANDROID_HOME:-/opt/android-sdk}
echo "sdk.dir=$ANDROID_HOME" > "$M/android/local.properties"
cd "$M/android" && gradle --no-daemon -q assembleRelease
cp app/build/outputs/apk/release/app-release.apk "$M/Estudio.apk"
ls -lh "$M/Estudio.apk"
