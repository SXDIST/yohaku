#!/usr/bin/env bash
# The environment for scripts/yohaku-lyrics-align (lyrics timed by line → word times from the song's sound):
# a uv venv in ~/.local/share/yohaku/align with torch, HT-Demucs and the MMS aligner, and the two models.
# About 6 GB for the venv (torch with CUDA), 0.6 GB for the aligner, 0.08 GB for Demucs. No sudo.
#   scripts/setup-align.sh          install or update
#   scripts/setup-align.sh remove   delete all of it (the shell then just keeps estimating)
set -euo pipefail
VENV=$HOME/.local/share/yohaku/align
MODELS=$HOME/.local/share/yohaku/align-models
HERE=$(cd "$(dirname "$0")" && pwd)

if [ "${1:-}" = remove ]; then
  rm -rf "$VENV" "$MODELS" "$HOME/.cache/huggingface/hub/models--adefossez--HTDemucs"
  echo "removed"; exit 0
fi
command -v uv >/dev/null || { echo "needs uv: sudo pacman -S uv"; exit 1; }
command -v parec >/dev/null || { echo "needs parec: sudo pacman -S libpulse"; exit 1; }
[ -x "$VENV/bin/python" ] || uv venv --python 3.12 "$VENV"
uv pip install --python "$VENV/bin/python" torch demucs ctc-forced-aligner onnx onnx2torch unidecode jeepney soundfile
# fetch both models now, so the helper never downloads while a song ends (and then works offline)
"$VENV/bin/python" - "$HERE/yohaku-lyrics-align" <<'EOF'
import sys
helper = {}
exec(open(sys.argv[1]).read().split("if __name__")[0], helper)
helper["load_net"]()
from demucs.pretrained import get_model
get_model("htdemucs")
import torch
print("ready:", "GPU" if torch.cuda.is_available() else "CPU (slower: about a minute a song)")
EOF
