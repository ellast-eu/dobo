#!/usr/bin/env bash
# Télécharge le modèle de voix Supertonic 3 (sherpa-onnx) dans .voice/ (ignoré par git).
# Même modèle et même version que Kotoba Michi. ~140 Mo, une seule fois.
set -euo pipefail
MODEL="sherpa-onnx-supertonic-3-tts-int8-2026-05-11"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/.voice"
if [ -f "$DEST/$MODEL/voice.bin" ]; then echo "Modèle déjà présent : $DEST/$MODEL"; exit 0; fi
mkdir -p "$DEST"
curl -fL --retry 4 -o "$DEST/model.tar.bz2" \
  "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/$MODEL.tar.bz2"
tar xjf "$DEST/model.tar.bz2" -C "$DEST" && rm "$DEST/model.tar.bz2"
du -sh "$DEST/$MODEL"
