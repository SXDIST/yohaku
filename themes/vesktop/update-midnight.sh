#!/bin/sh
# Take midnight-discord's current build (github.com/refact0r/midnight-discord, MIT) into midnight.css, without
# what it fetches from the web: the Figtree font (Yohaku sets its own) and the moon icon. midnight follows
# Discord's renamed classes; run this when Discord has moved something and Vesktop looks off.
set -eu
here=$(dirname "$(readlink -f "$0")")
src=https://raw.githubusercontent.com/refact0r/midnight-discord/master
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
curl -fsSL "$src/build/midnight.css" -o "$tmp"
curl -fsSL "$src/LICENSE" -o "$here/LICENSE.midnight"
rev=$(curl -fsSL https://api.github.com/repos/refact0r/midnight-discord/commits/master | sed -n 's/^  "sha": "\(.\{7\}\).*/\1/p' | head -1)
{ echo "/* midnight-discord ${rev:-?} (MIT, refact0r, LICENSE.midnight), taken by update-midnight.sh: web imports removed */"
  sed -e "/@import url('https:\/\/fonts.googleapis.com/d" \
      -e "s#url('https://refact0r.github.io/midnight-discord/assets/[^']*')#none#g" "$tmp"; } > "$here/midnight.css"
grep -n "https://" "$here/midnight.css" | grep -v 'discord.com/assets' || true
echo "midnight.css updated"
