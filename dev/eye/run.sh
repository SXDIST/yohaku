#!/bin/sh
# run.sh LOG args... : gen.py in its own memory-capped scope, so an OOM kills only it
log=$1; shift
exec systemd-run --user --scope -q -p MemoryMax=13G -p MemorySwapMax=2G \
  env PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True "$HOME/.cache/yohaku-gen/.venv/bin/python" "$(dirname "$0")/gen.py" "$@" >"$log" 2>&1
