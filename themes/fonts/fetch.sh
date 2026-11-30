#!/usr/bin/env bash
# Yohaku fonts (SIL OFL 1.1, licences in OFL-*.txt) are bundled in this folder, so the shell and the session
# work from a fresh clone. This script only refreshes them from github.com/google/fonts: delete a .ttf and run it.
# Nothing is installed system-wide: the shell loads them itself (Theme.qml) and only the Yohaku session's
# fontconfig (session/sync-config-home) points at this folder.
set -euo pipefail
cd "$(dirname "$0")"
get() { # family-dir file
  [ -f "$2" ] && return 0
  local mock="../../mockup/fonts/$2"
  if [ -f "$mock" ]; then cp "$mock" "$2"; return 0; fi
  curl -fsSL -o "$2" "https://raw.githubusercontent.com/google/fonts/main/ofl/$1/$(sed 's/\[/%5B/g; s/\]/%5D/g' <<<"$2")"
}
get inter 'Inter[opsz,wght].ttf'
get inter 'Inter-Italic[opsz,wght].ttf'
get jetbrainsmono 'JetBrainsMono[wght].ttf'
get jetbrainsmono 'JetBrainsMono-Italic[wght].ttf'
get literata  'Literata[opsz,wght].ttf'
get literata  'Literata-Italic[opsz,wght].ttf'
ls -1 *.ttf
