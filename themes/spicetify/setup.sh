#!/usr/bin/env bash
# Yohaku's own Spotify: a copy of the spotify-launcher install, patched by Spicetify with the Yohaku theme.
# Your normal Spotify (and any Spicetify theme it has) is not touched: separate install copy, separate
# Spicetify config and state (SPICETIFY_CONFIG / SPICETIFY_STATE). Login, cache and prefs are shared.
#
#   setup.sh              (re)build the copy and patch it
#   setup.sh --if-needed  only when spotify-launcher has updated Spotify since (yohaku-spotify runs this)
#   setup.sh --theme      re-apply the theme only (after editing Yohaku/user.css or color.ini)
#
# The copy is hard links to the launcher's files (no second 430 MB on disk) except Apps/, the one folder
# Spicetify rewrites, which is a real copy restored to the original app bundles. All paths can be
# overridden for a dry run, e.g. YOHAKU_SPOTIFY_HOME=/tmp/x ./setup.sh
set -euo pipefail
THEMES=$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)
SRC=${SPOTIFY_SRC:-$HOME/.local/share/spotify-launcher/install/usr/share/spotify}
DST=${YOHAKU_SPOTIFY_HOME:-$HOME/.local/share/yohaku/spotify}
ST=${YOHAKU_SPICETIFY_HOME:-$HOME/.local/state/yohaku/spicetify}
# when your own Spicetify has patched Spotify, it keeps the untouched app bundles here; they are taken from there
ORIG=${SPICETIFY_ORIG_BACKUP:-$HOME/.local/state/spicetify/Backup}
export SPICETIFY_CONFIG=$ST/config SPICETIFY_STATE=$ST/state

[ -x "$SRC/spotify" ] || { echo "no Spotify at $SRC (start spotify-launcher once)" >&2; exit 1; }
stamp() { stat -c '%s %Y' "$SRC/spotify" "$SRC/libcef.so" | tr '\n' ' '; }

if [ "${1:-}" = --if-needed ] && [ -f "$DST/.yohaku-source" ] && [ "$(cat "$DST/.yohaku-source")" = "$(stamp)" ]; then
  exit 0
fi
if pgrep -f "^$DST/spotify" >/dev/null; then
  echo "Yohaku's Spotify is running; close it first" >&2; exit 1
fi

theme() {
  mkdir -p "$SPICETIFY_CONFIG/Themes" "$SPICETIFY_STATE"
  ln -sfn "$THEMES/spicetify/Yohaku" "$SPICETIFY_CONFIG/Themes/Yohaku"
  spicetify -c >/dev/null                      # creates config-xpui.ini on first run
  spicetify config spotify_path "$DST" prefs_path "$HOME/.config/spotify/prefs" \
    current_theme Yohaku color_scheme Yohaku inject_css 1 replace_colors 1 overwrite_assets 0 \
    inject_theme_js 0 check_spicetify_update 0 >/dev/null
}

if [ "${1:-}" = --theme ]; then
  theme
  spicetify -q refresh --no-restart
  echo "theme applied: restart Yohaku's Spotify (or Ctrl Shift R in it)"
  exit 0
fi

echo "· linking Spotify → $DST"
rm -rf "${DST:?}"
mkdir -p "$(dirname "$DST")"
cp -al "$SRC" "$DST"
rm -rf "${DST:?}/Apps"
mkdir "$DST/Apps"
# the app bundles: the source's own when it is unpatched, else the originals your Spicetify kept
for name in xpui login; do
  if [ -f "$SRC/Apps/$name.spa" ]; then cp "$SRC/Apps/$name.spa" "$DST/Apps/"
  elif [ -f "$ORIG/$name.spa" ]; then cp "$ORIG/$name.spa" "$DST/Apps/"
  else echo "no original $name.spa (neither in $SRC/Apps nor in $ORIG)" >&2; exit 1
  fi
done

theme
rm -rf "${SPICETIFY_STATE:?}/Backup" "${SPICETIFY_STATE:?}/Extracted"   # a new Spotify needs a new backup
echo "· patching the copy"
spicetify -q backup apply --no-restart
stamp > "$DST/.yohaku-source"
echo "done: $DST (start with $THEMES/spicetify/yohaku-spotify)"
