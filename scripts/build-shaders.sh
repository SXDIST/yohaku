#!/usr/bin/env bash
# Compile shell/shaders/*.frag to .qsb (Qt Shader Baker). The .qsb files are committed, so the shell runs
# without this; rerun it after editing a shader. Keep it valid GLSL 100 es (the GL backend may run that):
# no array constructors, no integer %.
set -euo pipefail
cd "$(dirname "$0")/../shell/shaders"
for f in *.frag *.vert; do [ -e "$f" ] || continue; /usr/lib/qt6/bin/qsb --qt6 -o "$f.qsb" "$f"; echo "$f.qsb"; done
