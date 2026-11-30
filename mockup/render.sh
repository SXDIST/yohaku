#!/usr/bin/env bash
# Render mockup pages to shots/*.png with headless Chromium (nothing opens on screen,
# throwaway profile, does not touch the running session).
# Size comes from <meta name="shot" content="WxH"> in the page, default 2560x1440 (DP-1).
#   ./render.sh            all pages
#   ./render.sh media lock some pages
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d "${TMPDIR:-/tmp}/yohaku-chrome.XXXXXX"); trap 'rm -rf "$work"' EXIT
mkdir -p shots
shot() { # page.html
  local page=$1 size prof
  size=$(grep -oP '<meta name="shot" content="\K[0-9]+x[0-9]+' "$page" || echo 2560x1440)
  prof=$(mktemp -d "$work/p.XXXX")
  env -u TMPDIR chromium --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files \
    --user-data-dir="$prof" --window-size="${size/x/,}" --screenshot="shots/${page%.html}.png" \
    "file://$PWD/$page" >"$work/log" 2>&1 || { tail -5 "$work/log"; return 1; }
  echo "shots/${page%.html}.png  $size"
}
if [ $# -eq 0 ]; then set -- *.html; fi
for p in "$@"; do shot "${p%.html}.html"; done
