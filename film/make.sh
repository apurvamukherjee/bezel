#!/bin/bash
# Builds the film from nothing. Every step skips what is already done.
set -euo pipefail
cd "$(dirname "$0")"
PY=${PY:-./venv/bin/python}
KEYS=${KEYS:-../keys}
WORK=${WORK:-./build}
mkdir -p tex "$WORK"
[ -f tex/legends.png ] || "$PY" textures.py tex
[ -f laptop.blend ] || "$PY" model.py
"$PY" renderkeys.py "$KEYS" --spp 10
"$PY" sound.py "$WORK/score.wav"
"$PY" film.py "$KEYS" "$WORK/frames" "$WORK/score.wav" "$WORK/bezel-film.mp4"
