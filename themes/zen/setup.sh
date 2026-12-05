#!/usr/bin/env bash
# setup.sh [--remove] [ZEN_DIR]: put Yohaku's loader (autoconfig.js) into Zen's autoconfig, once per install.
#
# Zen reads one autoconfig file from its install folder (general.config.filename, usually config.js; Sine puts
# its own loader there too). This appends autoconfig.js to it, or creates it with the prefs that turn it on. The
# loader does nothing outside the Yohaku session (see autoconfig.js). The install folder belongs to root, so the
# writes go through sudo; pacman leaves both files alone on updates (no package owns them).
#   --remove   take the Yohaku block out again
set -euo pipefail
sudo() { if [[ -w ${dir:-/} && -w ${dir:-/}/defaults/pref ]]; then "$@"; else command sudo "$@"; fi; }   # a folder of your own needs none
here=$(dirname "$(readlink -f "$0")")
MARK="// Yohaku (themes/zen"
remove=0
[[ ${1:-} == --remove ]] && { remove=1; shift; }

dir=${1:-}
if [[ -z $dir ]]; then
  for d in /opt/zen-browser-bin /opt/zen-browser /opt/zen /usr/lib/zen-browser /usr/lib/zen; do
    [[ -x $d/zen-bin || -x $d/zen ]] && { dir=$d; break; }
  done
fi
[[ -n $dir && -d $dir ]] || { echo "Zen's install folder was not found; give it: setup.sh /path/to/zen" >&2; exit 1; }

# the autoconfig file this install reads, if one is set up already
cfg=$(grep -ho 'general.config.filename", *"[^"]*"' "$dir"/defaults/pref/*.js 2>/dev/null | sed 's/.*"\([^"]*\)"$/\1/' | head -1) || true

if [[ $remove == 1 ]]; then
  [[ -n $cfg && -f $dir/$cfg ]] && grep -qF "$MARK" "$dir/$cfg" || { echo "nothing to remove"; exit 0; }
  tmp=$(mktemp)
  # the block runs from the blank line before the mark to the end of the file (it is always appended last)
  awk -v m="$MARK" 'index($0, m) { cut = 1 } !cut { lines[++n] = $0 } END { while (n && lines[n] == "") n--; for (i = 1; i <= n; i++) print lines[i] }' "$dir/$cfg" > "$tmp"
  sudo install -m 644 "$tmp" "$dir/$cfg"; rm -f "$tmp"
  echo "removed from $dir/$cfg; restart Zen"
  exit 0
fi

if [[ -z $cfg ]]; then
  # no autoconfig yet: turn it on (the sandbox must be off for the loader to reach Services and ChromeUtils)
  cfg=config.js
  printf '%s\n' '// Yohaku: Zen reads config.js from its install folder (themes/zen/setup.sh)' \
    'pref("general.config.filename", "config.js");' 'pref("general.config.obscure_value", 0);' \
    'pref("general.config.sandbox_enabled", false);' | sudo tee "$dir/defaults/pref/yohaku-config-prefs.js" >/dev/null
  printf '// Autoconfig for Zen (the first line of this file is skipped).\n' | sudo tee "$dir/$cfg" >/dev/null
fi
if grep -qF "$MARK" "$dir/$cfg" 2>/dev/null; then
  echo "already in $dir/$cfg"
else
  sudo tee -a "$dir/$cfg" < "$here/autoconfig.js" >/dev/null
  echo "added to $dir/$cfg; restart Zen (in the Yohaku session) to see the theme"
fi
