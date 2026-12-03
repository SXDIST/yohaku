#!/usr/bin/env bash
# Yohaku test stand: headless Weston (2560×1440, nothing on your screen) → stock niri with the Yohaku
# config → the shell. Your running session, its notification daemon and ~/.config stay untouched.
#
#   dev/nested.sh start          start the stand (shell + two test windows)
#   dev/nested.sh shot [name]    screenshot of the niri output → dev/shots/<name>.png
#   dev/nested.sh msg …          niri msg against the nested niri (e.g. action focus-workspace 2)
#   dev/nested.sh perf [secs]    CPU and memory of the shell while idle
#   dev/nested.sh reload         restart only the shell (YOHAKU_ENV="VAR=x …" adds env, e.g. YOHAKU_LOCK_TEST=deny)
#   dev/nested.sh reload --private-bus   … on its own D-Bus, owning the notification name there
#   dev/nested.sh notify …       notify-send to that private bus
#   dev/nested.sh player ARTIST TITLE ALBUM SECONDS [ART] [START]   silent MPRIS player on that bus
#   dev/nested.sh log [n]        shell log (after a reload)
#   dev/nested.sh ipc FN [ARG]   qs ipc call yohaku … against the stand's shell
#   dev/nested.sh ptr X Y [click|right|scroll N]   move the stand's pointer there (wlrctl), then click…
#   dev/nested.sh key …          wtype into the stand (e.g. key -k Escape, key "words")
#   dev/nested.sh demo           a clean stand for screenshots and recordings: nothing of yours on screen
#   dev/nested.sh stop
#   (start and reload also run dev/lint.sh: shell conventions a reload would not catch)
#   dev/nested.sh window [--live]   the same, but in a window on your desktop to try by hand (see below)
#   dev/nested.sh window stop
#   YOHAKU_STAND=NAME dev/nested.sh …   a second stand of its own (run dir, sockets) beside one already up
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
RUN=${XDG_RUNTIME_DIR:?}/yohaku-dev${YOHAKU_STAND:+-$YOHAKU_STAND}
SHOTS=$REPO/dev/shots
NIRI=/usr/bin/niri
mkdir -p "$SHOTS"

nested_env() { # NIRI_SOCKET of the nested niri and its Wayland display (niri.<display>.<pid>.sock)
  local pid; pid=$(cat "$RUN/niri.pid")
  NIRI_SOCKET=$(ls "$XDG_RUNTIME_DIR"/niri.*."$pid".sock 2>/dev/null | head -1)
  STAND_DISPLAY=$(basename "$NIRI_SOCKET" | cut -d. -f2)
  export NIRI_SOCKET STAND_DISPLAY
}
# the stand's shell, not the window's (`window` below): the one whose WAYLAND_DISPLAY is the stand's.
# `qs ipc` makes the same choice by itself: it only sees instances on its own display.
qs_pid() {
  local p
  for p in $(pgrep -f "^qs -p $REPO/shell( |$)"); do
    tr '\0' '\n' < "/proc/$p/environ" 2>/dev/null | grep -qx "WAYLAND_DISPLAY=$STAND_DISPLAY" && { echo "$p"; return; }
  done
}

case ${1:-} in
start)
  [ -f "$RUN/niri.pid" ] && kill -0 "$(cat "$RUN/niri.pid")" 2>/dev/null && { echo "already running"; exit 0; }
  rm -rf "$RUN"; mkdir -p "$RUN/shots"
  SOCK=yohaku-dev-weston${YOHAKU_STAND:+-$YOHAKU_STAND}
  weston --backend=headless --renderer=gl --width=2560 --height=1440 --socket="$SOCK" \
    --shell=kiosk --no-config --log="$RUN/weston.log" >/dev/null 2>&1 &
  echo $! > "$RUN/weston.pid"
  for _ in $(seq 50); do [ -S "$XDG_RUNTIME_DIR/$SOCK" ] && break; sleep 0.1; done
  # dev config: the session config minus its autostart, screenshots into the run dir, no xwayland
  [ -s "$HOME/.local/state/yohaku/niri.kdl" ] || { mkdir -p "$HOME/.local/state/yohaku"; cp "$REPO/niri/settings-default.kdl" "$HOME/.local/state/yohaku/niri.kdl"; }
  # (after the include of the Settings file, so these win over its screenshot-path)
  grep -v '^spawn-at-startup' "$REPO/niri/config.kdl" > "$RUN/config.kdl"
  printf '\nxwayland-satellite { off; }\nscreenshot-path "%s/shots/%%H%%M%%S-%%N.png"\n' "$RUN" >> "$RUN/config.kdl"
  # last: what `demo` changes for recordings (the cursor hides itself); empty otherwise
  printf 'include optional=true "%s/demo.kdl"\n' "$RUN" >> "$RUN/config.kdl"
  "$NIRI" validate -c "$RUN/config.kdl" >/dev/null
  # its own config home, as `window` has: run from inside a Yohaku session the stand would inherit the
  # session's, and Settings → Fonts (services/Look.qml) would rewrite the session's fontconfig and themes.
  # No DISPLAY: it would set the stand's cursor on your desktop's X11 apps (scripts/yohaku-xcursor)
  env -u DISPLAY "$REPO/session/sync-config-home" "$RUN/config" >/dev/null
  # bin/ on PATH: the config's binds call `yohaku`
  env -u NIRI_SOCKET -u DISPLAY WAYLAND_DISPLAY="$SOCK" PATH="$REPO/bin:$PATH" \
    XDG_CONFIG_HOME="$RUN/config" DCONF_PROFILE="$RUN/dconf/profile" \
    "$NIRI" -c "$RUN/config.kdl" -- env YOHAKU_DEV=1 "$REPO/bin/yohaku" >"$RUN/niri.log" 2>&1 &
  echo $! > "$RUN/niri.pid"
  for _ in $(seq 50); do ls "$XDG_RUNTIME_DIR"/niri.*."$(cat "$RUN/niri.pid")".sock >/dev/null 2>&1 && break; sleep 0.1; done
  nested_env
  # two ordinary windows so the bar has something to describe
  "$NIRI" msg action spawn -- kitty -c "$REPO/themes/kitty/kitty.conf" -o allow_remote_control=no --title "~/Work/Yohaku — nvim shell.qml" >/dev/null
  sleep 0.6
  "$NIRI" msg action spawn -- kitty -c "$REPO/themes/kitty/kitty.conf" -o allow_remote_control=no --title "Notes" >/dev/null
  sleep 2.5
  echo "stand up: niri $(cat "$RUN/niri.pid"), shell $(qs_pid || echo '?')"
  "$REPO/dev/lint.sh" || true ;;
shot)
  nested_env; name=${2:-bar}
  # niri refuses its own screenshot while the session is locked; grim (screencopy) still works
  if WAYLAND_DISPLAY=$STAND_DISPLAY grim -t png "$SHOTS/$name.png" 2>/dev/null; then echo "dev/shots/$name.png"; exit 0; fi
  rm -f "$RUN"/shots/*.png
  "$NIRI" msg action screenshot-screen --write-to-disk true --show-pointer false >/dev/null
  for _ in $(seq 30); do f=$(ls "$RUN"/shots/*.png 2>/dev/null | head -1 || true); [ -n "$f" ] && break; sleep 0.1; done
  mv "$f" "$SHOTS/$name.png"; echo "dev/shots/$name.png" ;;
msg) nested_env; shift; "$NIRI" msg "$@" ;;
ipc) nested_env; shift; WAYLAND_DISPLAY=$STAND_DISPLAY qs -p "$REPO/shell" ipc call yohaku "$@" ;;
ptr) # wlrctl only moves relatively: to the far corner first, then back. Bottom-right, because the
     # top-left corner is niri's hot corner and would open the overview on the way.
  nested_env; command -v wlrctl >/dev/null || { echo "needs wlrctl (github.com/Ferdi265/wlrctl)"; exit 1; }
  w() { WAYLAND_DISPLAY=$STAND_DISPLAY wlrctl pointer "$@"; }
  w move 6000 6000; w move $(( $2 - 2559 )) $(( $3 - 1439 ))
  case ${4:-} in click) w click left ;; right) w click right ;; scroll) w scroll "${5:-1}" 0 ;; esac ;;
key) nested_env; shift; WAYLAND_DISPLAY=$STAND_DISPLAY wtype "$@" ;;
perf)
  nested_env; secs=${2:-10}; pid=$(qs_pid); hz=$(getconf CLK_TCK)
  t0=$(awk '{print $14+$15}' /proc/$pid/stat); sleep "$secs"; t1=$(awk '{print $14+$15}' /proc/$pid/stat)
  awk -v a="$t0" -v b="$t1" -v hz="$hz" -v s="$secs" 'BEGIN{printf "shell CPU: %.2f %% of one core over %ss\n", (b-a)/hz/s*100, s}'
  grep -E 'VmRSS|Threads' /proc/$pid/status | tr -s ' ' ;;
reload)
  case "${YOHAKU_ENV:-}" in *YOHAKU_DEMO=1*) ;; *) pkill -f "$RUN/demo/audio.fifo" 2>/dev/null || true; rm -f "$RUN/demo.kdl" ;; esac
  nested_env; old=$(qs_pid || true); [ -n "$old" ] && kill "$old"; sleep 0.3
  cmd="YOHAKU_DEV=1 ${YOHAKU_ENV:-} exec '$REPO/bin/yohaku' >'$RUN/qs.log' 2>&1"
  rm -f "$RUN/bus"
  if [ "${2:-}" = --private-bus ]; then   # own session bus: the shell may own the notification name there
    "$NIRI" msg action spawn -- dbus-run-session -- sh -c "echo \$DBUS_SESSION_BUS_ADDRESS > '$RUN/bus'; YOHAKU_NOTIFY=1 $cmd" >/dev/null
  else
    "$NIRI" msg action spawn -- sh -c "$cmd" >/dev/null
  fi
  sleep 2; echo "shell $(qs_pid || echo "not running: dev/nested.sh log")"
  "$REPO/dev/lint.sh" || true ;;
notify) # dev/nested.sh notify [notify-send args…]  (after reload --private-bus)
  [ -f "$RUN/bus" ] || { echo "run: dev/nested.sh reload --private-bus"; exit 1; }
  shift; DBUS_SESSION_BUS_ADDRESS=$(cat "$RUN/bus") notify-send "$@" ;;
demo) # a clean stand for screenshots and recordings (docs/): nothing of this computer or of you on screen.
  # Its own bus (no tray, players or notifications of your session), its own state (fresh settings, no
  # launch counts; your stand settings and niri.kdl stay as they are), a made-up computer and person
  # (YOHAKU_DEMO), laptop hardware, two neutral terminals and a silent player with a public-domain hymn.
  nested_env
  for id in $("$NIRI" msg -j windows | jq -r '.[].id'); do "$NIRI" msg action close-window --id "$id"; done
  D=$RUN/demo; pkill -f "$D/audio.fifo" 2>/dev/null || true; rm -rf "$D"; mkdir -p "$D/state" "$D/data" "$D/cache"
  grep -q demo.kdl "$RUN/config.kdl" || printf 'include optional=true "%s/demo.kdl"\n' "$RUN" >> "$RUN/config.kdl"
  printf 'cursor {\n    hide-after-inactive-ms 400\n}\n' > "$RUN/demo.kdl"
  # the launcher lists a few well-known apps, not the ones installed here (their icons stay reachable)
  mkdir -p "$D/share/applications"; ln -s /usr/share/icons /usr/share/pixmaps "$D/share/"
  for a in org.gnome.Nautilus firefox kitty mpv btop blender org.gnome.Loupe org.kde.ark nvim yazi chromium \
           spotify-launcher steam org.telegram.desktop gimp org.inkscape.Inkscape org.gnome.Calculator; do
    [ -f "/usr/share/applications/$a.desktop" ] && cp "/usr/share/applications/$a.desktop" "$D/share/applications/"
  done
  # the song, for the spectrum only: synthesised, and piped into cava, never into PipeWire (nobody hears it)
  python3 "$REPO/dev/demo/song.py" "$D/song.wav" && mkfifo "$D/audio.fifo"
  setsid sh -c "while :; do ffmpeg -v quiet -re -stream_loop -1 -i '$D/song.wav' -f s16le -ar 44100 -ac 2 -y '$D/audio.fifo'; sleep 0.2; done" \
    >/dev/null 2>&1 < /dev/null &
  # a folder of public-domain pictures for the wallpaper chooser (Wikimedia Commons; fetched once, kept in the cache)
  WALLS=${XDG_CACHE_HOME:-$HOME/.cache}/yohaku-demo/Wallpapers
  if [ ! -f "$WALLS/.done" ]; then
    mkdir -p "$WALLS"
    while read -r name file; do
      curl -sfL -A "yohaku-demo/1.0" -o "$WALLS/$name" "https://commons.wikimedia.org/wiki/Special:FilePath/$file?width=1920" || true
    done <<'LIST'
great-wave.jpg Katsushika_Hokusai_-_Thirty-Six_Views_of_Mount_Fuji-_The_Great_Wave_Off_the_Coast_of_Kanagawa_-_Google_Art_Project.jpg
red-fuji.jpg Red_Fuji_southern_wind_clear_morning.jpg
sudden-shower.jpg Hiroshige_Atake_sous_une_averse_soudaine.jpg
kajikazawa.jpg Kajikazawa_in_Kai_province.jpg
earthrise.jpg NASA-Apollo8-Dec24-Earthrise.jpg
blue-marble.jpg The_Blue_Marble_(remastered).jpg
LIST
    touch "$WALLS/.done"
  fi
  # somewhere else than here: Kyoto's time and weather (the weather is otherwise guessed from this address)
  YOHAKU_ENV="YOHAKU_DEMO=1 TZ=Asia/Tokyo YOHAKU_FAKE_HW=laptop YOHAKU_LOCK_TEST=permit YOHAKU_EE_DIR=$REPO/dev/demo/easyeffects YOHAKU_CAVA_FIFO=$D/audio.fifo XDG_DATA_DIRS=$D/share XDG_STATE_HOME=$D/state XDG_DATA_HOME=$D/data XDG_CACHE_HOME=$D/cache ${YOHAKU_ENV:-}" \
    "$0" reload --private-bus
  term() { "$NIRI" msg action spawn -- kitty -c "$REPO/themes/kitty/kitty.conf" -o allow_remote_control=no --title "$1" \
             "$REPO/dev/demo/term.sh" ${2:-} >/dev/null; sleep 0.8; }
  "$0" ipc pref weatherPlace '"Kyoto"' >/dev/null; "$0" ipc pref wallDir "\"$WALLS\"" >/dev/null
  term "~/yohaku"; term "notes.md" notes
  "$NIRI" msg action focus-column-left >/dev/null
  FAKE_LYRICS=$REPO/dev/demo/amazing-grace.lrc FAKE_PLAYER_NAME=Music \
    "$0" player "The Lantern Choir" "Amazing Grace" "Old Hymns" 92 "$REPO/mockup/assets/art-lg.png" 3 >/dev/null
  echo "demo stand ready (dev/nested.sh reload brings your own back)" ;;
player) # silent test player on the private bus (dev/fake-player.py), replaces the previous one
  [ -f "$RUN/bus" ] || { echo "run: dev/nested.sh reload --private-bus"; exit 1; }
  pkill -f "fake-player.py" 2>/dev/null || true
  shift; DBUS_SESSION_BUS_ADDRESS=$(cat "$RUN/bus") setsid python3 "$REPO/dev/fake-player.py" "$@" >/dev/null 2>&1 &
  echo "player $!" ;;
log) grep -v '^$' "$RUN/qs.log" | tail -${2:-40} ;;
stop)
  pkill -f "$RUN/demo/audio.fifo" 2>/dev/null || true; pkill -f "fake-player.py" 2>/dev/null || true
  for p in niri weston; do [ -f "$RUN/$p.pid" ] && kill "$(cat "$RUN/$p.pid")" 2>/dev/null || true; done
  sleep 0.5; rm -rf "$RUN"; echo stopped ;;      # the shell goes with its compositor
window)
  # Yohaku in a window on your desktop: nested niri (winit) with the Yohaku config, the shell, and the
  # Yohaku session's own config home (kitty, fastfetch, GTK, Qt themes), built in the run dir, not in
  # ~/.config. Inside the window Mod is Alt (niri's rule for a nested window): Alt+D launcher, Alt+O overview,
  # Alt+C control centre, Alt+S Settings, Alt+M player, Alt+Return kitty, Alt+Q close. Changes to sound, Bluetooth and
  # network are only logged unless --live; power actions never run.
  W=$XDG_RUNTIME_DIR/yohaku-window
  if [ "${2:-}" = stop ]; then
    [ -f "$W/niri.pid" ] && kill "$(cat "$W/niri.pid")" 2>/dev/null || true
    sleep 0.5; rm -rf "$W"; echo "window closed"; exit 0
  fi
  [ -f "$W/niri.pid" ] && kill -0 "$(cat "$W/niri.pid")" 2>/dev/null && { echo "already open"; exit 0; }
  : "${WAYLAND_DISPLAY:?run it from your Wayland session}"
  rm -rf "$W"; mkdir -p "$W"
  env -u DISPLAY "$REPO/session/sync-config-home" "$W/config" >/dev/null   # no DISPLAY: see start
  # the host desktop may keep Alt+Space (a window menu) and Alt+Tab (switching) for itself, so in here the
  # launcher also gets Alt+D and the overview Alt+O
  [ -s "$HOME/.local/state/yohaku/niri.kdl" ] || { mkdir -p "$HOME/.local/state/yohaku"; cp "$REPO/niri/settings-default.kdl" "$HOME/.local/state/yohaku/niri.kdl"; }
  grep -v '^spawn-at-startup' "$REPO/niri/config.kdl" \
    | sed -e '/^ *Mod+Space .*"launcher"/{p;s/Mod+Space/Mod+D/}' -e '/^ *Mod+Tab .*toggle-overview/{p;s/Mod+Tab/Mod+O/}' > "$W/config.kdl"
  printf '\nxwayland-satellite { off; }\n' >> "$W/config.kdl"
  "$NIRI" validate -c "$W/config.kdl" >/dev/null 2>&1 || { echo "config invalid: niri validate -c $W/config.kdl"; exit 1; }
  live=; [ "${2:-}" = --live ] && live=YOHAKU_LIVE=1
  (
    set -a; . "$REPO/session/yohaku.env"; set +a
    export XDG_CONFIG_HOME=$W/config DCONF_PROFILE=$W/dconf/profile
    # the session's data dir first, as yohaku.service does: app entries (Spotify, Files) and the icon theme
    export XDG_DATA_DIRS=$W/data:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}
    SHELL=$(getent passwd "$USER" | cut -d: -f7); export SHELL        # kitty opens your login shell
    # LD_PRELOAD: a hook the host desktop preloads into its apps (wrapping libwayland) stays out of here
    # YOHAKU_HOST_NIRI: your desktop's niri, so Settings → Displays shows the real screens (read only;
    # the window itself has one pretend screen)
    host=${NIRI_SOCKET:-}
    exec env -u NIRI_SOCKET -u LD_PRELOAD PATH="$REPO/bin:$PATH" setsid "$NIRI" -c "$W/config.kdl" -- \
      env YOHAKU_DEV=1 ${host:+YOHAKU_HOST_NIRI=$host} $live ${YOHAKU_ENV:-} "$REPO/bin/yohaku"
  ) >"$W/niri.log" 2>&1 &
  echo $! > "$W/niri.pid"
  for _ in $(seq 50); do ls "$XDG_RUNTIME_DIR"/niri.*."$(cat "$W/niri.pid")".sock >/dev/null 2>&1 && break; sleep 0.1; done
  sock=$(ls "$XDG_RUNTIME_DIR"/niri.*."$(cat "$W/niri.pid")".sock 2>/dev/null | head -1)
  [ -n "$sock" ] || { echo "niri did not start, see $W/niri.log"; exit 1; }
  sleep 1.5
  NIRI_SOCKET=$sock "$NIRI" msg action spawn -- kitty >/dev/null   # fish greets with the Yohaku fastfetch
  echo "window open (niri $(cat "$W/niri.pid"))${live:+, live: sound/bluetooth/network changes are real}" ;;
*) sed -n '2,17p' "$0"; exit 1 ;;
esac
