#!/usr/bin/env bash
# The drawn pictures of README.md: docs/src/*.html → docs/media/*.png with headless Chromium at 2× (nothing
# opens on screen, a throwaway profile). The page's size is <meta name="shot" content="WxH"> in CSS pixels.
# A page with <meta name="anim" content="SECONDS"> is also recorded, frame by frame (docs/anim.mjs), into an
# animated WebP that plays once; its PNG is then the last frame (the page's ?still).
# The recorded ones (the shell's animations and screenshots) come from dev/demo/record.sh.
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
    --screenshot="$work/$1.png" "file://$PWD/$page?still" >"$work/log" 2>&1 || { tail -5 "$work/log"; return 1; }
  # a few colours are all these pages have: a palette PNG is a fraction of the size
  magick "$work/$1.png" -strip -colors 64 PNG8:"media/$1.png"
  printf '  %-14s %s\n' "$1.png" "$(du -h "media/$1.png" | cut -f1)"
  local secs; secs=$(grep -oP '<meta name="anim" content="\K[0-9.]+' "$page" || true)
  [ -n "$secs" ] || return 0
  env -u TMPDIR node anim.mjs "$page" "$work/$1-frames" "${size%x*}" "${size#*x}" "$secs" 25 >/dev/null
  ffmpeg -v error -y -framerate 25 -i "$work/$1-frames/f%04d.png" -vf "scale=1600:-1:flags=lanczos" \
    -c:v libwebp_anim -lossless 0 -quality 82 -compression_level 6 -loop 1 "media/$1.webp"
  printf '  %-14s %s\n' "$1.webp" "$(du -h "media/$1.webp" | cut -f1)"
}
if [ $# -eq 0 ]; then set -- $(basename -s .html src/*.html); fi
for p in "$@"; do shot "${p%.html}"; done
