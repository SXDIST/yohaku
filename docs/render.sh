#!/usr/bin/env bash
# The drawn pictures of README.md: docs/src/*.html → docs/media/*.png with headless Chromium at 2× (nothing
# opens on screen, a throwaway profile). The page's size is <meta name="shot" content="WxH"> in CSS pixels.
# The recorded ones (GIFs, screenshots) come from dev/demo/record.sh.
#   docs/render.sh              every page
#   docs/render.sh banner       some
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d "${TMPDIR:-/tmp}/yohaku-docs.XXXXXX"); trap 'rm -rf "$work"' EXIT
shot() {
  local page=src/$1.html size
  size=$(grep -oP '<meta name="shot" content="\K[0-9]+x[0-9]+' "$page")
  env -u TMPDIR chromium --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files \
    --force-device-scale-factor=2 --user-data-dir="$work/$1" --window-size="${size/x/,}" \
    --screenshot="$work/$1.png" "file://$PWD/$page" >"$work/log" 2>&1 || { tail -5 "$work/log"; return 1; }
  # a few colours are all these pages have: a palette PNG is a fraction of the size
  magick "$work/$1.png" -strip -colors 64 PNG8:"media/$1.png"
  printf '  %-14s %s\n' "$1.png" "$(du -h "media/$1.png" | cut -f1)"
}
if [ $# -eq 0 ]; then set -- $(basename -s .html src/*.html); fi
for p in "$@"; do shot "${p%.html}"; done
