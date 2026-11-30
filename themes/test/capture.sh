#!/usr/bin/env bash
# Screenshot themed apps inside a headless Weston: nothing opens on your screen, your session is untouched.
# The apps get the same environment the Yohaku session gives them (session/yohaku.env) and a throwaway
# overlay config home built by session/sync-config-home.
#   ./capture.sh            all previews → ../previews/<name>.png
#   ./capture.sh kitty gtk4 one or more of: kitty gtk4 gtk3 qt qt6ct
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
OUT=$REPO/themes/previews; mkdir -p "$OUT"
RUN=$(mktemp -d "${TMPDIR:-/tmp}/yohaku-theme.XXXXXX")
SOCK=yohaku-theme-$$
"$REPO/session/sync-config-home" "$RUN/config" >/dev/null

start_weston() {
  weston --backend=headless --renderer=gl --width=1400 --height=900 --socket="$SOCK" \
    --shell=kiosk --debug --no-config --log="$RUN/weston.log" >/dev/null 2>&1 &
  WPID=$!
  for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$SOCK" ] && break; sleep 0.1; done
}
stop_weston() { kill "$WPID" 2>/dev/null || true; wait "$WPID" 2>/dev/null || true; rm -f "$XDG_RUNTIME_DIR/$SOCK" "$XDG_RUNTIME_DIR/$SOCK.lock"; }
WPID=
trap 'stop_weston; rm -rf "$RUN"' EXIT

# the session environment, with paths pointed at this run
set -a; . "$REPO/session/yohaku.env"; set +a
export XDG_CONFIG_HOME=$RUN/config WAYLAND_DISPLAY=$SOCK DCONF_PROFILE=$RUN/dconf/profile
unset DISPLAY

shoot() { # name delay cmd...
  local name=$1 delay=$2; shift 2
  start_weston                     # one compositor per app: kiosk-shell does not like app hand-overs
  "$@" >"$RUN/$name.log" 2>&1 & local pid=$!
  sleep "$delay"
  rm -f "$RUN"/wayland-screenshot-*.png
  (cd "$RUN" && weston-screenshooter >/dev/null 2>&1) || true
  local f; f=$(ls -t "$RUN"/wayland-screenshot-*.png 2>/dev/null | head -1 || true)
  # weston's GL headless readback is bottom-up
  if [ -n "$f" ]; then magick "$f" -flip "$OUT/$name.png"; rm -f "$f"; echo "previews/$name.png"; else echo "$name: no screenshot"; fi
  grep -iE 'warn|error|critical' "$RUN/$name.log" | grep -v 'Unable to acquire session bus' | head -5 | sed "s/^/  $name: /" || true
  kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true
  stop_weston
}

want=("$@"); [ ${#want[@]} -eq 0 ] && want=(kitty gtk4 gtk3 qt qt6ct)
for w in "${want[@]}"; do
  case $w in
    kitty) shoot kitty 3 kitty -o initial_window_width=1400 -o initial_window_height=900 \
             bash --norc "$HERE/kitty-sample.sh" ;;
    gtk4)  shoot gtk4 3 python3 "$HERE/gtk4_demo.py" ;;
    gtk3)  shoot gtk3 3 python3 "$HERE/gtk3_demo.py" ;;
    qt)    shoot qt 3 python3 "$HERE/qt_demo.py" ;;
    qt6ct) shoot qt6ct 3 qt6ct ;;
  esac
done
