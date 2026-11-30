#!/usr/bin/env bash
# Download the mockup fonts (OFL, from github.com/google/fonts) into ./fonts. Nothing is installed system-wide.
set -euo pipefail
cd "$(dirname "$0")"; mkdir -p fonts
for f in literata piazzolla inter jetbrainsmono brygada1918 spectral geologica onest golostext manrope martianmono geistmono ibmplexmono spacemono; do
  s=$(curl -fsS "https://raw.githubusercontent.com/google/fonts/main/ofl/$f/METADATA.pb")
  for fn in $(grep -o 'filename: "[^"]*"' <<<"$s" | cut -d'"' -f2); do
    case "$f" in spectral|ibmplexmono|spacemono) grep -qE -- '-(Regular|Light|Italic|LightItalic|Medium)\.ttf$' <<<"$fn" || continue;; esac
    [ -f "fonts/$fn" ] || curl -fsSL -o "fonts/$fn" "https://raw.githubusercontent.com/google/fonts/main/ofl/$f/$(sed "s/\[/%5B/g; s/\]/%5D/g" <<<"$fn")" 
  done
done
