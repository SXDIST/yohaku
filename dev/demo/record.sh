#!/usr/bin/env bash
# The pictures in README.md, made on the demo stand: dev/nested.sh start, then dev/demo/record.sh [scene…].
# Every scene is played by the script itself (IPC, wtype), recorded with wf-recorder and turned into a GIF
# with gifski (cargo install gifski), or shot as a PNG. Writes docs/media/. Nothing of this computer shows:
# `dev/nested.sh demo` runs first (own bus and state, a made-up computer, a public-domain song).
#
#   scenes: hero desktop launcher player keys settings control notify lock   (default: all)
# Everything but `desktop` happens on the empty second workspace, over the wallpaper.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$REPO/docs/media
T=${XDG_RUNTIME_DIR:?}/yohaku-dev/record
N=$REPO/dev/nested.sh
mkdir -p "$OUT" "$T"
command -v gifski >/dev/null || PATH=$HOME/.cargo/bin:$PATH
command -v gifski >/dev/null || { echo "needs gifski: cargo install gifski"; exit 1; }

ipc() { "$N" ipc "$@" >/dev/null; }
# the pointer to the bottom-right corner, out of every picture (niri warps it to a newly focused window)
away() { "$N" ptr 2556 1436 >/dev/null 2>&1 || true; }
key() { "$N" key "$@" >/dev/null 2>&1; }
type_slow() { local s=$1 i; for ((i = 0; i < ${#s}; i++)); do key "${s:i:1}"; sleep "${2:-0.11}"; done; }
# the demo song from a given second (it is 92 s long and stops at the end)
song() { FAKE_LYRICS=$REPO/dev/demo/amazing-grace.lrc FAKE_PLAYER_NAME=Music "$N" player "The Lantern Choir" "Amazing Grace" "Old Hymns" 92 \
           "$REPO/mockup/assets/art-lg.png" "$1" >/dev/null; sleep 0.8; }
display() { basename "$(ls "$XDG_RUNTIME_DIR"/niri.*."$(cat "$XDG_RUNTIME_DIR/yohaku-dev/niri.pid")".sock)" | cut -d. -f2; }

# rec NAME: start recording the whole stand (2560×1440, 30 fps); stop: end it
rec() { away; sleep 0.5; rm -f "$T/$1.mp4"; WAYLAND_DISPLAY=$(display) wf-recorder -D -r 30 -c libx264 -p preset=ultrafast -p crf=10 -f "$T/$1.mp4" >/dev/null 2>&1 & RP=$!; sleep 0.8; }
stop() { sleep "${1:-0.6}"; kill -INT "$RP"; wait "$RP" 2>/dev/null || true; }
# gif NAME W H X Y WIDTH [FPS] [QUALITY] [SKIP_SECONDS]: crop the recording, scale it, make the GIF
gif() {
  local n=$1 w=$2 h=$3 x=$4 y=$5 width=$6 fps=${7:-25} q=${8:-92} skip=${9:-0.4}
  rm -rf "${T:?}/$n"; mkdir -p "$T/$n"
  ffmpeg -v error -ss "$skip" -i "$T/$n.mp4" -vf "crop=$w:$h:$x:$y,fps=$fps,scale=$width:-1:flags=lanczos" "$T/$n/f%04d.png"
  gifski --quiet --fps "$fps" --quality "$q" -o "$OUT/$n.gif" "$T/$n"/f*.png
  printf '  %-14s %s\n' "$n.gif" "$(du -h "$OUT/$n.gif" | cut -f1)"
}
# png NAME [W H X Y] [WIDTH]: a still of the stand
png() {
  local n=$1; "$N" shot "rec-$n" >/dev/null
  local src=$REPO/dev/shots/rec-$n.png
  if [ $# -ge 5 ]; then magick "$src" -crop "$2x$3+$4+$5" +repage -resize "${6:-$2}x" -strip "$OUT/$n.png"
  else magick "$src" -resize "${2:-1600}x" -strip "$OUT/$n.png"; fi
  printf '  %-14s %s\n' "$n.png" "$(du -h "$OUT/$n.png" | cut -f1)"
}

scene_hero() {          # the desktop with the player open, a line of the song being sung
  song 37; ipc player; sleep 7.5; png hero 1600; ipc close; sleep 0.6
}
scene_desktop() {       # the first workspace: two terminals in niri's columns
  "$N" msg action focus-workspace 1 >/dev/null; sleep 1.2; png desktop 1600
  "$N" msg action focus-workspace 2 >/dev/null; sleep 1
}
scene_launcher() {      # open, type, move through results (the preview's dots), the row's actions, close
  rec launcher
  ipc toggle launcher; sleep 1.0
  type_slow "fi" 0.25; sleep 1.0
  key -k Down; sleep 0.9; key -k Down; sleep 0.9; key -k Tab; sleep 1.3; key -k Escape; sleep 0.5
  key -k BackSpace; key -k BackSpace; sleep 0.3; type_slow "2*(3+4)" 0.12; sleep 1.4
  key -k Escape; stop 0.8
  gif launcher 1360 900 600 160 1088
}
scene_player() {        # synced words, then the equalizer and back
  song 4
  rec player
  ipc player; sleep 7.0
  key -k Tab; sleep 2.6; key -k Tab; sleep 1.6
  ipc close; stop 0.7
  gif player 1300 940 630 0 860 15 90      # the spectrum moves in every frame: fewer of them
}
scene_keys() {          # every shortcut, then filtered to what moves windows
  rec keys
  ipc toggle keys; sleep 1.8
  type_slow "move" 0.18; sleep 1.6      # the Shift rule, all in one list
  key -k Escape; sleep 0.9; key -k Escape; stop 0.7
  gif keys 1300 1010 630 215 1000
}
scene_settings() {      # pages in a row, then search
  rec settings
  ipc settings appearance; sleep 0.3; away; sleep 1.1
  for p in fonts displays keyboard pointer windows rules; do ipc settings "$p"; sleep 1.25; done
  key -k slash; sleep 0.4; type_slow "night" 0.15; sleep 1.8
  key -k Escape; sleep 0.4; ipc settings appearance; sleep 0.3; ipc settings ""; stop 0.8
  gif settings 1360 900 600 270 1088 25
}
scene_control() {       # the control centre, still
  ipc control; sleep 1.6; png control 860 760 1700 0 860; ipc close; sleep 0.5
}
scene_notify() {        # two notifications as they arrive
  "$N" notify -a Mail "Kenji Mori" "The proofs for chapter three are in. Margins look right this time." >/dev/null; sleep 0.6
  "$N" notify -a Calendar "Reading group" "In 15 minutes · the long room upstairs" >/dev/null; sleep 1.4
  png notify 980 330 1580 30 735
  ipc close
}
scene_lock() {          # the lock screen (the demo stand's lock takes any password)
  ipc lock; sleep 2.2; png lock 1600
  type_slow "demo" 0.05; key -k Return; sleep 1.5
}

[ -f "$XDG_RUNTIME_DIR/yohaku-dev/niri.pid" ] || { echo "start the stand first: dev/nested.sh start"; exit 1; }
"$N" demo >/dev/null
away
"$N" msg action focus-workspace 2 >/dev/null
sleep 2
scenes=${*:-hero desktop launcher player keys settings control notify lock}
for s in $scenes; do echo "· $s"; "scene_$s"; sleep 0.6; done
echo "done: $OUT  (dev/nested.sh reload brings your own shell back)"
