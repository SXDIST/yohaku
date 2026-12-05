# Yohaku shell

Quickshell config for the Yohaku session: one `qs` process with every window inside it.
The look comes from `Theme.qml`, which maps `mockup/tokens.css` one to one.

## What is always there and what is not

| Part | Lives | Cost |
|---|---|---|
| Wallpaper, bar (per output) | always | ~155 MB Pss for the whole process at idle |
| Launcher | while open | +29 MB while open; ~+12 MB stays after the first close (compiled QML, icons). The app list is read at idle 2 s after start (no measurable cost), so the first open takes one frame (~65 ms), not ~0.5 s |
| OSD | ~1.5 s after a change | +7 MB while visible |
| Notification cards | while a card is shown | one small window |
| Lock screen | while locked | destroyed on unlock |
| Password prompt (polkit) | while a program asks | the agent (`auth/Agent.qml`) is one D-Bus object, nothing measurable; the panel +10 MB while open, nothing stays after it closes. A kana being written holds one small layer (the brush and its glow in `shaders/brush.frag`) for about a second: up to +24 MB while sixteen are typed at once, back to idle when it closes |
| Control centre | while open | ~+10 MB while open, nothing stays after it closes (notifications moved to their own column) |
| Mixer, notifications column | while open | ~+10 MB each while open, nothing stays after it closes; the mixer binds PipeWire's devices and streams only while open |
| Player | while open | +30 MB while open (60 fps spectrum, ~7 % CPU while music plays) |
| Calendar | while open | +10 MB while open, nothing stays after it closes |
| Clipboard | while open | +14 MB while open, nothing stays after it closes; the history (`index.json`) is read only while it is open. Keeping the history: one `wl-paste --watch` (~0.2 MB) and a ~75 ms Python run per copy (`scripts/yohaku-clip`) |
| Load panel | while open | Sys samples its page's extras only while it shows: processes (one `sh` loop reading `/proc/*/stat` every 2 s, ~10 ms), `nvidia-smi pmon` on the Graphics page, `df` on the Disk page; no CPU change measurable against the panel closed |
| Weather | while the bar shows it or the calendar is open | one request every 30 minutes; the last answer is cached |
| Settings | while open (a normal window) | +34 MB open on one page, up to +80 MB after visiting all 16; ~+37 MB RSS stays after the first close, flat over further open/close cycles; 0 % CPU of its own while idle |
| Dictation card | while Voxtype listens or writes, and ~1.5 s after | one small window; while it listens `voxtype-audio-bridge` (the mic level, ~100 lines a second, read 25 times a second into a 64-dot line) |
| Words as you speak | while Voxtype listens, when turned on | `scripts/yohaku-live-text`, its own process: ~25 % of one core and ~130 MB while it listens, nothing after |
| Music behind a wall | while Voxtype listens, when chosen | `scripts/yohaku-muffle` for a second at each start and stop; a small filter graph (a bass shelf, three low-pass biquads, a crossfade) inside each music stream while the setting is on, idle (dry) between dictations |
| Games | always (`services/Games`: which windows are games, from niri's window events; no process of its own) | Steam is read once 4 s after start (`scripts/yohaku-games list`, ~0.2 s of one core) and when Settings → Games opens; while that page shows, `pgrep -x steam` every 3 s. While Proton choices or launch options wait for Steam to close, one sleeping Python helper (~10 MB) checks `/proc` every 2 s. While a game is open: `powerprofilesctl launch … sleep infinity` holds the performance profile. Games added by hand: `yohaku-games desktop` (~0.1 s) when the list changes; a watched file in `$XDG_RUNTIME_DIR` (no process) learns a window, with one short `sh` up `/proc` per new window for 2 min after a start from here |
| Settings → Storage | while its page shows | +11 MB over Settings on another page (only the open tab is built); `scripts/yohaku-disk` (~70 MB, the count of folders in memory) lives only while the page does, or until a count under way when it closed is finished and saved. Counting the home folder (1.7 M files) takes ~4 s: ncdu with 8 threads under `nice`, read as it streams; the count is kept in `~/.cache/yohaku/disk`, so the page opens on the last one at once, in the folder it showed, and counts again only when asked. The whole system disk with a btrfs home (2.3 M files) takes ~6 s. Clean up's sizes (`du` of a dozen places, `paccache -d`, `pacman -Qi`) take a few seconds in the background |
| Music in the bar | while a track exists | +0 MB; ~2.4 % CPU while playing (cava + one bar redraw per frame, 20 fps). `Spectrum` hands new values to its shader only when a dot would change, so a frame that lights the same dots is not drawn (the wide visualizer skips ~1 in 10, the narrow one ~6 in 7, silence all) |
| Bar under a fullscreen window | while a fullscreen window covers its screen (`Niri.covered`: a game, a video) | 0 % CPU: niri draws the window over the top layer, so the bar stops its load meters (and with them `nvidia-smi`), its visualizer (cava) and its lyric line, and takes them up again the moment it shows (the overview, another column, the window leaving fullscreen) |

`components/Lazy.qml` is the pattern: a window is created when wanted, kept for its exit animation, then
destroyed. Services that poll or run a process (`Media` position, `Cava`, `Lyrics`, `Eq`, `Sys`)
do it only while something on screen asks for them: `watch()` / `unwatch()`. `qs ipc call yohaku state`
shows who is watching what. Child processes get `setpriv --pdeathsig`, so none outlive the shell. Measured on the dev stand (`dev/nested.sh`), NVIDIA, 2560×1440. The `QSG_ATLAS_*` pragmas in
`shell.qml` matter: −34 MB.

Three more that `bin/yohaku` sets up, measured 2026-11-30 (A/B on the stand, the same tour of every window):

- **jemalloc** (Quickshell's allocator) by default makes 4 arenas per CPU and keeps freed pages a while; on a
  12-thread CPU the shell held ~120 MB of its own at idle and ~185 MB after every window had been open.
  `MALLOC_CONF=narenas:1,dirty_decay_ms:1000,muzzy_decay_ms:0,background_thread:true`: ~82 and ~130, no
  measurable CPU. `YOHAKU_MALLOC_CONF=` (empty) turns it off for a comparison. `gc()` (`yohaku ipc collect`)
  frees next to nothing: the memory is not JS objects.
- **EGL on NVIDIA alone**: when every graphics card runs NVIDIA's driver, `__EGL_VENDOR_LIBRARY_FILENAMES`
  names only NVIDIA's EGL. Otherwise libglvnd loads Mesa's beside it, and with it libgallium and LLVM, which
  draw nothing here: −34 MB RSS, −6 MB Pss (2026-12-05). A card on another driver (a laptop's Intel or AMD)
  leaves the choice to libglvnd.
- **Priority**: CachyOS's ananicy runs niri at nice −12 and the shell inherits it. Anything heavy the shell
  starts must not: the lyrics aligner runs under `nice -n 19 ionice -c 3` with 4 threads, so its model
  loading after a track does not hold up the apps in use.

`yohaku restart` starts the shell anew from niri (only the one on this display); on a stand use
`dev/nested.sh reload`, which keeps `YOHAKU_DEV`.

## Layout

```
shell.qml            outputs → Wallpaper + Bar (+ its Control centre, Mixer, notifications column, Player, Calendar, music menu); Launcher, Osd,
                     Popups, Lock; IPC
Theme.qml            tokens: colour, type, space, motion
services/            Niri (IPC socket), Audio (PipeWire), Time, Notifs (daemon), Ui (open popup, lock),
                     Launches (launcher counts), Prefs (state/prefs.json), Media (MPRIS), Cava (spectrum),
                     Lyrics (LRCLIB, NetEase…), Eq (Easy Effects presets), Sys (stats), Weather (Open-Meteo),
                     Net (NetworkManager), NightLight (wlsunset), Dictation (Voxtype: its state, the mic level,
                     its settings), Games (game windows, Steam, games.json), Alerts (what the bar raises: offline,
                     recording, microphone, disk, updates, battery), Disk (Settings → Storage: the disks, the
                     count, what can go; scripts/yohaku-disk), PrefsData (every setting and its default)
components/          Panel, Ticks, Rail, Slider, Switch, Seg, Radio, Key, Label, Icon (+ icons.js, generated),
                     IconButton, Grain, Lazy, Spectrum (shader), Cover (shader: the cover as dots), AppIcon (shader:
                     icon in bone, or as dots), Scroll / ScrollList (+ SmoothWheel: see Scrolling below), Unwrite
                     (a caret backspaces any Text away, wrapped or elided: the notifications column's Clear)
shaders/             spectrum.frag (dot-matrix spectrum, one quad), picture.frag (covers, wallpaper thumbnails), wallswap.frag (the desktop wallpaper changing), icon.frag (app icons), fade.frag; .qsb built by
                     scripts/build-shaders.sh
services/NiriConf    what niri gets from Settings → ~/.local/state/yohaku/niri.kdl (see Settings below)
services/binds.js    the shortcuts Settings can change, as niri/config.kdl binds them
settings/            the Settings sheet: pages.js (every page and row), SetRow / SetGroup / PageView, Edits (undo),
                     ChoiceList (a choice's list, drawn over the window), Aside (the panel beside the sheet for one
                     game), BarPreview (the Bar page's live bar),
                     pictures of what rows do: WindowsPreview, IdlePreview, NightPreview, NotifPreview,
                     ClockPreview, RepeatTry; rows of their own: AppRow, PowerRow, NotifActions, ActionRow,
                     custom parts: WallpaperPage, DisplaysPage, LayoutsRow, CursorRow, BindKeys, AboutPage, AlignState,
                     SteamState, GamesList and OwnGames (Settings → Games), StoragePage + StorageClean, StorageTree,
                     StorageFind, StorageLine, StorageMarks, storage.js (Settings → Storage)
bar/Bar.qml          the bar's window; what it draws is bar/BarBody.qml (also drawn, scaled down, in Settings → Bar)
capture/             screenshots (services/Shot): Capture (the frozen screen: area, window, text), ShotCard (the
                     thumbnail), Editor + Mark + marks.js (the editor); scripts/yohaku-shot does the OCR, finds
                     private words, translates, and places tiled windows on the frame for a niri that does not
                     report where they are (stock niri gives tiled windows no position); RecFrame (the frame
                     round a region being recorded); SoundToggle + Level (the recording's sounds and their live
                     levels: yohaku-shot levels, two parec, only while shown); scripts/yohaku-record runs the
                     recorder apart from the shell
calendar/            the calendar under the clock: Calendar (the window), Month, WeatherView
load/                the Load panel under the bar's meters: Load (the window, one page each for processor,
                     graphics, memory, disk), LoadPage; services/Sys samples what it shows (Sys.detail)
start/               the start panel under 余: Start (the window), DayDots (the day left), IndexRow (a line of its index)
clipboard/           the clipboard's history on Super+V: Clipboard (the window), ClipRow (a line: a chapter or an entry),
                     ClipPreview (the chosen entry whole; a picture arrives in dots, shaders/dotreveal.frag), clip.js
                     (what an entry is: text, link, colour, path, code, picture); services/Clip runs the watcher and
                     scripts/yohaku-clip keeps the history
walls/               the wallpaper chooser on Super+W: Walls (the window), Tile (a thumbnail in dots); services/Wall
                     makes the wallpaper and lists the folder (scripts/yohaku-walls: freedesktop thumbnails)
share/               screen sharing: Share (the chooser an app's request opens), Source (a screen or window as a
                     dot thumbnail); services/Cast talks to scripts/yohaku-screencast, the session's ScreenCast portal
osd/                 Osd (volume, layout…), DictationCard (Voxtype listening and writing)
auth/                the session's polkit agent: Auth (the password panel, and the agent's retries), Agent (Quickshell's
                     PolkitAgent, loaded by path so a Quickshell without the module only loses this)
bar/ wallpaper/ launcher/ hotkeys/ notifications/ lock/ control/ player/
```

## Scrolling

Anything that scrolls is `Scroll` (a Flickable) or `ScrollList` (a ListView), never a bare one. Their wheel
(`components/SmoothWheel.qml`) follows a target on a spring and steps once per frame of its own window: Qt
ticks every animation of a shell with several windows from a 6 ms timer that drifts against vsync, so a
bare Flickable's wheel, or anything animated on that clock, judders on a 165 Hz screen. A touchpad keeps the
view's own scrolling. `scrollBy(d)` / `scrollTo(y)` glide the same way (keys); `notch` sets one wheel step.
A view that never scrolls by hand says so on its line (`ListView {   // wheel: none — why`).
`dev/lint.sh` (run by every `dev/nested.sh start|reload`) lists any other.

## Settings

Mod+S, the gear in the control centre, or "More settings" in the bar's music menu. One sheet over the dimmed
screen (an overlay layer, opened as the wallpaper chooser is), created when opened and destroyed when closed;
it steps aside while a page's file dialog or a polkit agent's password prompt is open (both are ordinary
windows, under the overlay; `Niri.asking` spots the agent by its app id). Opened from the wallpaper chooser
or the shortcuts sheet (or either from it), the scrim (`walls/Dim`, one for the three) stays: the old sheet's words fade at once
and the sheet fades under the new one, which opens as it always does, its words typing in.
32 pages in five groups (Look · Devices · Windows · Apps · System); a page or group whose hardware is missing
(battery, touchpad, tablet, lid, Wi-Fi) is left out, as `Probe` finds it. Every row is in `settings/pages.js`;
search (/ or Ctrl F) reads the same list, so every row, shortcut included, is findable and works in the results.
Changes apply at once; Ctrl Z takes them back (newest first; a dragged slider is one step). ↑↓ or Ctrl PgUp/PgDn
change page, PgUp/PgDn/Home/End scroll, Esc leaves the search, then closes (a click beside the sheet too).

One thing of a page may open in a panel beside the sheet (`settings/Aside`, a game of Settings → Games): the
sheet steps left by half of it and the panel comes out from under its right edge (where the screen has no room
for both, over the sheet's right part). A page part offers it by setting `Ui.settingsAside` to itself, with
`aside` (the head: title, a line, icon, buttons, how many settings are its own and a way back) and
`asideGroups` (rows, as a page's); it goes with the part (another page, the search) or with Esc, × or the same
line again. Its rows are built again only when what they come from differs, since new rows would close a list
open in one. A row there may follow another value until set: `def()`, `own()` and `reset()` instead of a key (a
game's GameMode shows every game's until it has its own; the mark and ↺ then mean "its own", `defName` names
what it follows).

The whole row answers the pointer: it lifts (`Theme.hover`, ink at 5 % — `Theme.raised` alone disappears on the
grain), a click anywhere on it flips a switch, opens a choice's list (↑↓ ↵ Esc there too), starts typing or
listening. A value that is not its default has a small mark before its name; hovering the row shows ↺, which says
the default and goes back to it (defaults: `services/PrefsData.qml`, kept untouched as `Prefs.defaults`). A row
that cannot apply here says why and greys out ("No battery on this machine"). A segmented control too wide for
its column goes under the name instead of squeezing it. Under the last group, "Reset this page" (asks for a
second click; one Ctrl Z step) puts the page's own keys back to their defaults. Search also reads a query typed
with the Russian layout on ("ифк" finds the Bar page).

Pictures beside the rows, all following the settings as they change (they exist only while their page does):
the Windows page draws niri's strip at the screen's proportions (gaps, column width, focus ring at its real
width, where "Centre focus" scrolls; click a column), Lock & power a line of time (last input → dims, locks →
screen off → sleeps), Night light the day with its warm hours in the colour bone takes at that warmth,
Notifications the screen with its cards in their corner (click a corner to move them), the timer running out
and the OSD blinking, Appearance the bar's clock, Keyboard a line to hold a key down in.

Where things go: everything is `Prefs` (`~/.local/state/quickshell/by-shell/<id>/prefs.json`). What belongs to
niri (keyboard, pointer, outputs, layout knobs, cursor, animations, screenshot folder, changed shortcuts) is
turned by `services/NiriConf.qml` into `~/.local/state/yohaku/niri.kdl`, which `niri/config.kdl` includes last;
niri reloads it by itself. Besides the obvious knobs it owns `prefer-no-csd` (Windows → Apps without title bars) and
`preset-column-widths` (Windows → Mod R steps through); the touchpad's click method, tap-and-drag,
`disabled-on-external-mouse` and both scroll factors (Mouse & touchpad). niri flags cannot be switched off by a later file (`tap false` is an error), so
those settings live **only** in the generated file; `niri/settings-default.kdl` seeds it on a first start
(`yohaku.service`, `dev/nested.sh`). It is written only when its text changes, then checked with
`niri validate`; a complaint shows on the About and Displays pages. A changed shortcut binds the new key and
rebinds the old one to `spawn "true"` (a later bind wins; niri cannot remove one).

- **Displays**: from `niri msg -j outputs`. Resolution, refresh rate, scale, rotation and turning an output off
  ask "Keep these display settings?" and go back after 15 s without an answer.
- **Shortcuts**: click, press the keys. While it listens a Wayland shortcuts inhibitor lets niri's own binds
  through, so Super Q can be taken. Esc cancels, Backspace clears; a key another action had moves here (that
  one is left without a key). Letters and digits are named by their place, so a Russian layout or Shift gives
  `Mod+Shift+1`, as niri wants. Media keys only show.
- **Wallpaper**: a picture (zenity file chooser), drawn as dots, letters or the photo itself; placement, ink,
  negative. Any change remakes it with `scripts/yohaku-wall` half a second later (`--grid`: dots stay at the
  dot grid, 1280×720 in shaded 2 px dots, ~150 KB). A photo is decoded at screen size. The lock screen uses the same.
  The file's name carries a hash of what it was made from, so a shell that starts or reloads does not make it again.
  **Super+W** chooses among the pictures of a folder (chosen on this page, else `~/Pictures/Wallpapers`): thumbnails
  in dots (the covers' shader), the chosen one as `yohaku-wall` really draws it (small, cached in `~/.cache/yohaku/walls`),
  the style as tabs; nothing changes until Enter, which is one step of Settings' undo.
- **Bar**: a live preview of the bar on top (the real `BarBody`, laid out at 1100 px and scaled, no cava of its
  own). Position top or bottom: panels, menus and the tray's menus then open upward. "When it matters" items
  show only while true: offline (after 4 s), REC with the time (niri screencasts), the app using the microphone
  (PipeWire capture streams, visualizers left out), a local disk ≥ 90 % full (`df` every 10 min), updates
  (`checkupdates` + Flatpak, daily; off by default; a click runs them in a terminal), battery when low.
  The bar's three groups never overlap, whatever the output's scale or width: the right group keeps its size, the
  clock leaves the centre line to the left when the right group reaches it, the track narrows (wide visualizer →
  narrow, artist, then title cut) or goes, and the window title takes what is left. The launcher and the clipboard
  history likewise narrow and shorten to fit a small screen.
- **Notifications**: the corner (`notifPos`), "Send a test" (only to Yohaku's own daemon; on the stand only
  after `reload --private-bus`), "Clear the list".
- **Lock & power**: dim 20 s before the lock (`dimFirst`, a black layer per screen, any input stops it), lock
  before sleep (`lockOnSleep`: idle sleep and the power menu go through `Ui.suspend()`, which gives the lock
  half a second), the power profile (power-profiles-daemon through `PowerProfiles`; the system's, not ours).
- **Clipboard**: `clipHistory` runs the watcher (`services/Clip`: `wl-paste --watch scripts/yohaku-clip store`, with
  `setpriv --pdeathsig`); `clipKeep` and `clipImages` reach the script in its environment, so a change starts the
  watcher anew, which trims at once. The history is a folder: `~/.local/state/yohaku/clipboard` (mode 700;
  the stand keeps its own in `$XDG_RUNTIME_DIR/yohaku-stand-clipboard`, `YOHAKU_CLIP_DIR` names another),
  `index.json` newest first and a file per entry, a 256 px thumbnail beside a picture (Pillow).
  `clipPaste`: choosing pastes (`wl-copy`, then `wtype` Ctrl+V, Ctrl+Shift+V into a terminal) or only copies.
- **Launcher & apps**: terminal, browser and file manager are chosen among installed apps of that .desktop
  category; the command is what is stored, so a hand-written one still shows.
- **Keyboard**: layouts as chips (the first is the default), added from xkb's list (`evdev.lst`), up to four.
- **Dictation**: Voxtype's own settings, in its `config.toml` (`~/.config/voxtype`, the file its user service
  reads), written with `voxtype config set` (checked by voxtype, comments kept); the typing tools' order
  (`driver_order`, an array `config set` does not take) by `scripts/yohaku-voxtype-drivers`. Every change is
  applied by one `systemctl --user try-restart voxtype.service` 1.2 s after the last one, never while it
  listens or writes. A model not on disk downloads in a terminal (`voxtype setup --download --activate`).
  Voice typing on/off is the user service (`enable --now` / `disable --now`); the card, its place and the
  bar's mark are the shell's own (`dictCard`, `dictPlace`, `barDictation`). What Voxtype is doing comes from
  the files it keeps in `$XDG_RUNTIME_DIR/voxtype` (state, recording.json, outcome.json), watched, never
  polled; on a stand the real daemon is only watched (`YOHAKU_VOXTYPE_RUNTIME` / `YOHAKU_VOXTYPE_CONFIG` /
  `YOHAKU_VOXTYPE_DATA` point the shell at a test daemon, which it may drive).
  Two things Voxtype does not do are the shell's: Words as you speak (`dictLive`: Voxtype gives no text until
  it has typed it, so `scripts/yohaku-live-text` hears the default microphone with a streaming sherpa-onnx
  model, Russian or English, from a venv and models in `~/.local/share/yohaku`, installed from the page; the
  card then ends on the last entry of Voxtype's history) and music behind a wall (`dictMuffle`:
  `scripts/yohaku-muffle` gives each music stream a filter graph inside its own node
  (`audioconvert.filter-graph.5`): the bass raised and everything above ~280 Hz cut, crossfaded in and out
  with audio-rate gains, so nothing clicks. Nothing is rerouted: EasyEffects takes every app back to its own
  sink within milliseconds, and changing the default sink made apps stop and the volume OSD jump. A graph put
  on a playing stream clicks once, so streams get it as they appear (`prep`, ids from the shell's PipeWire
  view) and keep it, dry, while they live; a reload that kills a run is undone by `--restore` at the start.
  Voxtype's own pause is off then).
- **Games**: `services/Games` decides which windows are games: `steam_app_<id>` (Steam's tools left out: their
  ids come from Steam's `appinfo.vdf` through the last scan, kept as `steam.json` in the state dir), `gamescope`,
  the games added by hand, and `gameMatch` (More games, a regular expression). NiriConf writes one window rule for them (full screen,
  screen, workspace, `variable-refresh-rate`, which needs the screen's VRR set to When asked) and one per game
  with its own window. While a game has focus, notification cards wait (`Games.quiet`, like Do not disturb),
  Super alone does nothing (`keepSuper`) and cava rests (`calm`, unless a panel is open); full screen, it covers
  the bar, which then samples and draws nothing (`Niri.covered`, any fullscreen window); while one is open
  the idle timers stop (`holdAwake`: a gamepad is no input to niri) and `powerprofilesctl launch` holds the
  performance profile (released when the game closes or the shell dies). On angel-niri (it has
  `set-tearing`, asked once) the game's output may tear and the other outputs draw at `gameBgFps`.
  Steam keeps two things the page edits in its own files and writes them back as it quits, so
  `scripts/yohaku-games` (python-vdf; python-steam, when there, names Valve's Proton builds from `appinfo.vdf`)
  writes them only while Steam is closed: the Proton per game and for every game (`config.vdf`,
  CompatToolMapping, `"0"` for every game) and the launch options (`userdata/<user>/config/localconfig.vdf`),
  where `<clone>/bin/yohaku game` goes before `%command%`, the rest kept. Choices wait in `gamePending`
  (Ctrl Z works on them); a helper waits for Steam to close and writes them then, or "Restart Steam" closes it
  (`steam -shutdown`), writes and starts it in the tray. Both files are backed up beside themselves
  (`*.yohaku.bak`); only the changed keys differ. How a game starts is not in Steam at all: `games.json`
  beside `niri.kdl` holds every game's and each game's choices, and `scripts/yohaku-game` (what
  `yohaku game` runs) reads it at each start (`SteamAppId`): GameMode, MangoHud (`--mangoapp` inside
  gamescope), gamescope at the focused output's size with an upscaler, `DXVK_FRAME_RATE`/`VKD3D_FRAME_RATE`,
  Wayland (`PROTON_ENABLE_WAYLAND`; for Wine `DISPLAY` unset, for SDL `SDL_VIDEODRIVER=wayland,x11`),
  `PROTON_FSR4_UPGRADE`, variables, arguments. NVIDIA (the page shows when the GPU is one): the newest DLSS
  (`PROTON_ENABLE_NGX_UPDATER`, `PROTON_DLSS_UPGRADE`) with its model, quality, render scale and frame
  generation as DXVK-NVAPI driver settings (`DXVK_NVAPI_DRS_NGX_DLSS_SR_OVERRIDE`, `…_RENDER_PRESET_SELECTION`,
  `…_SR_MODE`, `…_SCALING_RATIO`, `…_DLSSG_MULTI_FRAME_COUNT`; 3×/4× only on RTX 50), the DLSS indicator
  (`DXVK_NVAPI_SET_NGX_DEBUG_OPTIONS`, written as 0 when off since the prefix keeps it), Smooth Motion
  (`NVPRESENT_ENABLE_SMOOTH_MOTION`, RTX 40 and later, Vulkan), a larger shader cache
  (`__GL_SHADER_DISK_CACHE_SIZE`) and, on a hybrid laptop, PRIME offload. MangoHud gets a config written per
  start (`mangohud-<id>.conf` beside `games.json`) in the Yohaku look: what it shows, corner, size, hidden at
  start, the frame limit for Linux games; "As my MangoHud.conf" leaves the user's own. It never stops a game
  from starting: anything it cannot read is left out. `games.log` beside it keeps the last starts.
  Each game opens in the panel beside the sheet: Proton (or how a game added by hand runs) and its file, then
  Starts, Picture (DLSS, Smooth Motion, FSR), Window and More, each row showing what the game gets (its own
  value or every game's, marked when its own); "As every game" at the top drops all of its own at once. A game's
  own "the game's DLSS model" is kept as `"game"` (an empty value means none of its own).
  Games added by hand (Other games: `gameOwn`, `{id: {name, exe, runner, proton, icon, appId}}`, ids `y` + 7
  hex) start with `yohaku game --own ID`: a Windows program through `umu-run` (`GAMEID=umu-<id>`,
  `PROTONPATH` from the chosen tool, a prefix of its own in `~/.local/share/yohaku/prefixes/<id>`, made at
  the first real start) or Wine, a Linux one as it is, from its own folder. Adding one runs `yohaku-games
  probe` (a name from the nearest folder that is not `bin`, `x64`, `Binaries`…, the icon from the .exe's
  resources, PIL), and `yohaku-games desktop` keeps one `yohaku-game-<id>.desktop` per game in the app list
  (on the stand only `--dry`). Proton names the window of `GAMEID=umu-<id>` `steam_app_<id>`, which the game
  rule matches; any other window is learnt at its first
  start from here: the wrapper writes `$XDG_RUNTIME_DIR/yohaku/game-start.json` and the next new window within
  2 min whose process descends from it (or comes through xwayland-satellite) gives its app id, kept as
  `appId` and matched case-insensitively. Lutris, Heroic or Bottles get the same with `yohaku game` as their
  command prefix (a Copy button), read by the start's own variables (`STEAM_COMPAT_DATA_PATH`, `WINEPREFIX`).
  On the stand (not `YOHAKU_LIVE`) the Steam writer runs with `--dry` and only logs; the stand shares the
  live prefs, so a Proton choice made there is the live shell's too. `YOHAKU_STEAM_ROOT` points the helper at
  a copy of a Steam folder (a file `running` in it pretends Steam is open); `YOHAKU_GAMES=… YOHAKU_GAME_DRY=1
  yohaku game cmd` prints what a start would run.

- **Storage**: one level of tabs, only the open one built (`Disk.tab`, kept while the shell runs): Overview
  (disks, Clean up), Folders, Largest files, Build leftovers, Old downloads, Copies; a click on a disk or the
  home folder goes to Folders. `services/Disk` runs `scripts/yohaku-disk serve` while the page is open (JSON lines both ways;
  stdin closed, it ends, and fclones with it: it gets `PR_SET_PDEATHSIG`; a count under way is finished and saved
  first, and what the page asks meanwhile waits for the next helper). Disks come from `findmnt`
  and `lsblk`, one per device, so a btrfs filesystem mounted as `/`, `/home`, `/var/log` is one disk; snapper's
  snapshots are only counted. **Folders** counts with `ncdu -0 -x -t 8 -o -` and reads the JSON as
  it streams: only folders are kept (`path → bytes, items, flags`: a cache by `CACHEDIR.TAG`, node_modules,
  unreadable inside), files only as the largest 300, hard links once. A disk's mount point counts its other
  mount points of the same device too and folds them in (never `/.snapshots`), and so does a folder `-x` left
  out that is no mount point: a btrfs subvolume inside it, such as a home folder made one; a folder of another
  disk shows as such and is not counted. It counts as the user, as dua does: a folder only root may read (/root,
  /etc/sudoers.d, a service's private state: megabytes) counts as empty, and nothing asks for a password. `ls` lists the folder as it is now (files by `lstat`, folders' sizes from the
  count, 400 at most). Sizes are blocks on disk, before btrfs compression. `load` opens a path inside the count on
  view when it holds it (the home folder inside the system disk's), else that path's own kept count. **Clean up** (`junk`) asks each place in its own thread and
  sends each as it is known; a category is `{title, sub, size, items?, clean: argv}`, its items' paths (or
  package names) appended to `clean`. The user's own go through `yohaku-disk empty` (the folder stays, its
  contents go; read-only trees such as Go's modules are made writable first), the system's through pkexec
  (`find /var/lib/systemd/coredump … -delete`, `journalctl --vacuum-size=100M`, `paccache -rk2; paccache -ruk0`,
  `pacman -Rns`), Flatpak and Docker in a terminal (they ask themselves). In ~/.cache the known caches are
  chosen at first (a list in the script); what holds models or work in progress (huggingface, torch, …) and
  anything unknown waits to be ticked; Steam's Wine prefixes of uninstalled games may hold saves, so they
  are not chosen either. The list tabs: the largest files, build leftovers (node_modules beside a package.json,
  Rust's `target` beside a Cargo.toml, a project's Python environment, other `CACHEDIR.TAG` folders; only in
  projects: never under a hidden folder such as `~/.config` or `~/.local`, where apps keep their own
  modules), what in `~/Downloads` has not changed for a month to a year, copies (`fclones group`, files of
  1 MB and more). Removing is `yohaku-disk trash|rm PATH…` through `settings/Run` (only logged on the stand);
  it refuses the home folder, a mount point and what is not the user's outside home, then the helper
  `forget`s the paths so the sizes above shrink without counting again (on the stand the count on disk is
  left as it was). Delete asks for a second click; the Trash keeps the space until it is emptied, and the
  page says so. The bar's full-disk warning opens this page.

How a page reaches the system:
- `settings/Probe.qml` asks the computer once, when a page first needs it: devices (touchpad, tablet, lid,
  backlight, battery), installed tools, fonts, time zones, locales, icon and cursor themes, the host. A page
  hides what is missing instead of showing a dead switch.
- `settings/Run.qml` runs what changes the system (`timedatectl`, `localectl`, `hostnamectl`, `nmcli`,
  `xdg-mime`, `ddcutil`, `pkexec` …). On a test stand it only logs `dev, not done: …` unless the shell was
  started with `YOHAKU_LIVE=1` (`dev/nested.sh window --live`). `YOHAKU_FAKE_HW=laptop` makes Probe pretend a
  touchpad, tablet, touch screen, lid, battery and backlight, to see those pages on a desktop.
- `services/NiriConf.qml` writes niri's part; `services/Look.qml` writes `look.env` (fonts, icons, cursor for
  apps) and re-runs `session/sync-config-home --look`, only inside the Yohaku session.

From a script: `yohaku pref <key> [json]` (`bin/yohaku`, i.e. `qs -p <clone>/shell ipc call yohaku pref …`) reads or sets one setting
(through the same undo list), `settings <page>` opens a page, `settings "/words"` opens it searching.
After changing `PrefsData.qml` or `NiriConf.qml`, `node dev/gen-niri-default.js shell > niri/settings-default.kdl`
regenerates the seed (and `niri validate` it: KDL proportions must be floats, `1.0`, never `1`).

## Keys and IPC

niri binds call `yohaku <fn>` (`bin/yohaku`, on the session's `PATH`). What needs no answer goes as one line
(`toggle<TAB>launcher`) into the shell's FIFO, `$XDG_RUNTIME_DIR/yohaku/<WAYLAND_DISPLAY>.in`, read by one `cat` the shell
keeps (`shell.qml`): a `qs ipc` client takes 40-90 ms just to start, which a key press feels. With no shell reading
it, and for what answers (`pref`, `ipc state`), it runs `qs -p <clone>/shell ipc call yohaku …`:

| Bind | Call |
|---|---|
| Mod+Space | `launcher` |
| Mod+S | `settings` (Settings; `settings <page>`, `settings "/words"`) |
| Mod+C | `control` (control centre; also a click on the four dots at the bar's right end) |
| none | `mixer` (the output's level, each app's own, the microphone; also a click on the bar's volume sign, whose middle click mutes) |
| Mod+N | `notifs` (the notifications column at the right edge; also a click on the bell, whose middle click is Do not disturb) |
| Mod+M | `player` (also a click on the track in the bar; right-click: what the bar shows) |
| none (set one in Settings → Shortcuts) | `calendar` (also a click on the clock, date or weather in the bar) |
| none | `load cpu\|gpu\|mem\|disk` (the Load panel at that page; also a click on a meter in the bar or on a number in the control centre) |
| Super alone (pressed and let go) | `start` (the start panel; also a click on 余 in the bar). niri cannot bind a bare modifier: `services/SuperTap.qml` runs `scripts/yohaku-supertap`, which reads the keyboards read-only (the `input` group, python-evdev) and the pointers only while Super is held; Settings → Shortcuts → Super alone turns it off. Off on the dev stand unless `YOHAKU_SUPERTAP=1` |
| Mod+V | `clipboard` (the clipboard's history; see below) |
| Mod+Shift+Space | niri's `toggle-window-floating` (Mod+V's before the clipboard took it) |
| Mod+Shift+N | `dnd` (Do not disturb) |
| Mod+L | `lock` |
| Mod+/ (and Mod+?) | `toggle keys`: every shortcut on one sheet (`hotkeys/Hotkeys.qml`), changed keys included; typing filters, Esc clears then closes. A sheet like Settings and the wallpaper chooser, over the same scrim |
| Mod+B, Mod+E | `yohaku browser`, `yohaku files`: the apps chosen in Settings → Apps, else the system's defaults |
| Mod+D | `dictate` (`dictate cancel`, `dictate again`: no key until given one in Settings → Shortcuts) |
| volume / mute / mic keys | `wpctl …`; the OSD follows PipeWire by itself |
| brightness keys | `yohaku brightness up|down`: `brightStep` moves the focused screen's dial 5 % (`services/Bright.qml`: a backlight, or a monitor over DDC/CI) and shows the OSD; without the shell, brightnessctl |

The default keys follow three rules, written at the top of the binds in `niri/config.kdl` and at the foot of
the shortcuts sheet: Super + a letter opens what starts with it; Super + arrows or a number goes there, and
with Shift the window goes along (up and down go on to the next workspace); Shift on a letter is the bigger
version (F maximize, Shift+F fullscreen). Keep new defaults inside them.

Also `pref <key> [json]` (read or set one setting), `close`, `page <sound|bluetooth|network>` (control centre on that page), `state` (what is open, who
watches which service), and `osd <volume|output|mic|layout|dnd|brightness>` to show an OSD without changing anything.

Launcher: ↵ open · ⇥ actions of the selected row · ↑↓ move · Ctrl+Tab apps/windows · Esc close. Rows show
the app's icon in bone; the right side previews the selected item: its icon as a halftone of dots (they
switch on in Bayer order when the selection moves), what it is, where it is open, how often and when you
last opened it, and its actions.
With no match, ↵ searches the web (the engine and the browser: Settings → Launcher & apps; off makes ↵ run it)
and Shift+↵ runs the query in the chosen terminal. Arithmetic in the query line
(`2*(3+4)`) gives a result row; ↵ copies it.

Control centre, mixer, player, calendar, start panel and notifications column: Esc closes (or goes back from a page); a click anywhere off the panel closes.
Bar, right cluster: each sign opens its own (layout: the next one; volume: the mixer; bell: the notifications column;
the four dots: the control centre); the wheel anywhere over it changes the volume. The control centre's levels
include each screen's brightness (`services/Bright.qml`, shared with Settings → Displays): DDC is told only when the
hand rests on the slider, one exchange at a time, since on NVIDIA each one can hold the desktop for a few frames.
Notifications column: the start panel's mirror at the right edge: how many and since when, Do not disturb, then the
history by app (the one that spoke last first), newest first; a click does the notification's default action, its
actions are words under it, × or Del throws one away, "Clear" beside an app clears that app. All of these write
the lines away first: a caret backspaces each one from its end, the lowest in view first, and each emptied line
closes on its own and goes then (lines out of view go at once); Del's choice moves on to the next one. While it is
open the apps keep their order; a notification that comes grows in, one its app closes folds away.
The lines are a ListModel changed line by line, never rebuilt, so a line keeps its animation while others come and go;
each line that goes has its own deadline (a watchdog drops it should it never close). ↑↓ move · ↵ open.
Player: ⇥ lyrics ⇄ equalizer · Space play/pause · ←→ seek 5 s (the step and the opening tab: Settings → Music). On the equalizer: drag a knob (frequency
and gain), scroll on it to nudge the gain, double-click empty space to add a band, right-click to remove.
Calendar: ←→ (or the wheel over the month) other months · Home this month · R fetch the weather again.
Clipboard (Super+V): the launcher's frame. Tabs All · Pinned · Text · Pictures (Ctrl+Tab), a query line (every word must
be in the entry, its app's name or its kind), the list in chapters by day (a query or the Pinned tab drops them; a
search puts the pinned first), the chosen entry whole on the right with what can be done with it. ↵ paste (or copy,
Settings → Clipboard) · ⇧↵ the other · ⇥ pin · Del remove · ⇧Del Clear history (asks once more; pinned stay) ·
Ctrl+1…9 · Ctrl+O open the link, path or picture · Ctrl+E draw on a picture (the screenshot editor) · Esc clears
the query, then closes. The list follows the history through a ListModel that is inserted into, moved and removed
from, so a line being written away keeps its delegate; Del and Clear write lines away as the notifications column does.
Start panel: the page's margin, a column the height of the screen at its left edge. On top "Tuesday morning,
Arima." beside `~/.face` in dots as a frontispiece (a click: Settings → Account), then what is left of the day
(one dot per half hour, brighter while the sun is up, from the weather) and the file used last ("Left off at …").
Then the day's index, not the apps (those are the launcher's; typing opens it with the words): what is open now
(each window, its app's icon in the margin, its workspace at the end of the dotted line), the files used today,
yesterday, this week and earlier (`~/.local/share/recently-used.xbel`, only those still on disk; more than three
from one folder in a day fold into "+N more in …"), and the home folders (`user-dirs.dirs`). At the foot the
session, the same `Ui.session()` as the control centre. ↑↓ move · ↵ open (a window: go to it) · Esc close ·
right-click a file to open its folder.

Weather (`services/Weather.qml`): Open-Meteo, no account or key. The city is Settings → Bar → Weather's;
left empty, GeoJS guesses it from the public address, kept only when that is in the system's time zone (a
VPN's exit elsewhere is not where you are), else it is the time zone's city (Europe/Moscow → Moscow).
Only the place is sent to Open-Meteo.

## Control centre and player

Both are full-screen transparent layers under the bar with exclusive keyboard, created on open: an xdg
popup grab needs a fresh click (a key could not open one), and niri's focus-follows-mouse takes focus
from an on-demand surface as soon as the pointer rests on a window.

- **Lyrics** (`services/lyrics.js`, tested from node with `dev/test-lyrics.js`): the player's own text
  (`xesam:asText`), then LRCLIB, NetEase, Kugou, lrc.cx, and lyrics.ovh for plain text, asked one at a time
  and stopping at the first fit. The name the player gives is cleaned first (video noise, "Artist - Song"
  titles in browsers, feat.), then a found song must agree in title, artist and length. Of those, the one
  taken is the same version (slowed, super slowed, sped up, remix, tiktok… from title and album), names all
  the artists, has the closest length, and carries the words most of the found ones agree on (LRCLIB holds
  uploads from many players, now and then another song's words under the same name). Another version is
  only kept in reserve while the other sources are asked; a sped up / slowed track gets the original's
  lyrics with their times stretched only when no source has its own — and then rather than plain text. The
  stores' slowed / sped up releases often carry no lyrics of their own: NetEase and Kugou are asked down
  their list of fitting songs (up to four) instead of giving up on the first; instrumental releases are
  never taken for a sung track. Credit lines (also NetEase's JSON rows) and a "Title - Artist" header in the first seconds are dropped. `dev/test-lyrics.js` holds the hard cases. A second round tries the plain name and the
  first artist. Found lyrics are cached per track, "none" for a day; "Search again" skips the cache; plain text
  without times is looked for again after a week. Those
  services receive title, artist, album and length only; the client header names the shell, nothing about you.
  Every line carries word times: the song's own where a source has them (LRCLIB's `lyricsfile`, NetEase's
  YRC with each word's length, enhanced-LRC stamps; lyrics found with line times only are upgraded from
  NetEase when it has the words), else estimated (syllables at the pace the song is sung around that line —
  a line before an instrumental break is not stretched over the break). The player says which: "Word by word" or "Synced".
  Lines that only have line times, and plain text, are timed from the song itself, once: `scripts/yohaku-lyrics-align`
  (environment: `scripts/setup-align.sh`, ~6.7 GB; off in the music menu, "Time lyrics from the audio")
  records only that player's stream while the track plays (a passive monitor of its sink input, held in
  memory, placed by the MPRIS position, seeks and pauses handled), and after the track separates the voice
  (HT-Demucs) and force-aligns each fully heard line inside its own window (MMS CTC model, Cyrillic through
  unidecode). Lines it is unsure of keep the estimate; a word ends where the voice falls quiet. The times go
  into the lyrics cache, so the next play is exact ("· timed from the audio"); a partly heard song fills in
  over later plays (three tries). Plain text is aligned through the whole song at once, so it needs the
  song heard from the start to the end; it then becomes synced lyrics. Cost: while recording a pipe read and one D-Bus call a second (~60 MB);
  after the track ~7 s on the GPU (peak 2.3 GB RAM, freed on exit). Measured against hand-made word times
  (Кино, «Группа крови»): words within a line 0.11 s off on average (83% under 0.2 s), against 0.33 s for the
  estimate. Its log: `lyrics-align.log` beside the cache. Nothing is sent anywhere. The player runs its own clock between position polls, frame by frame only
  while the lyrics are shown: the view follows a monotone cubic through the moments the lines begin, so
  the drift has no seams in place or speed; lines keep a fixed layout (the sung one is enlarged by a scale,
  nothing below it moves). One fill runs through the sung line (in letters, each word spread over its time
  — a word lasts until the next starts, the last one is held a little longer — then a critically damped
  spring), so no source's times or clock correction can snap it. The word being sung fills left to right
  with a soft front (`shaders/wipe.frag`),
  glows (a blurred copy) and lifts, then settles; only the word in progress has a layer. The bar
  needs no frames: a timer wakes it when the next word is due, and the word rises into place.
- **Covers**: drawn as the spectrum's dot matrix by one shader: square dots with the picture's shading,
  black left as the faint unlit grid; a new cover replaces the old one dot by dot (Bayer order, 700 ms).
  2 px dots with a 1 px gap (112 across in the player): the image is decoded at one pixel per dot (112²,
  ≈ 50 KB), sharpened against neighbouring dots and set on an S-curve so faces and lettering stay legible.
- **Equalizer**: Easy Effects output presets. Edits go to a working copy `<preset> · edited` that Easy
  Effects loads, so each change is heard on release; SAVE backs the original up to
  `<cache>/eq-backup/` and replaces it, REVERT drops the copy. Any band type is drawn (RBJ biquads at
  48 kHz), not only a 10-band graphic EQ.
- **Night light**: wlsunset on a schedule (Prefs: from 21:00 to 07:00, 3400 K). Needs a compositor with
  gamma control: niri on a TTY has it; the nested stand does not ("Unavailable here").
- **Power**: lock acts at once; suspend, log out, restart and power off ask for a second click.

## Lock and idle

`WlSessionLock` + PAM (`/etc/pam.d/login`). Idle (Settings → Lock & power): lock after 10 min, monitors
off a minute after, no suspend by default (`systemctl suspend` when set; it locks first); apps that inhibit
idle are respected. If the shell dies while locked, niri stays locked (by design). The password line writes
kana instead of dots, as the password prompt below does (`components/Iroha.qml`).

## Password prompts

The shell is the session's polkit agent (`auth/`): pkexec, Settings → Storage cleaning the system's caches, a
package manager or `systemctl` asking for an administrator's password get one panel in the middle of the
focused screen. It shows what asks, the command when there is one (pkexec's `` `COMMAND' `` taken out of its
sentence, whole up to six lines), the action id, and a password line. Instead of dots it writes the Iroha
poem (いろはにほへと…, each kana once), one kana a key, so it shows how long the password is and nothing more
(`components/Iroha.qml`): each kana is brushed on from the top left with a ragged, soaking front
(`shaders/brush.frag`), glows, lifts a little and settles, the way a sung word does in the player; the line dims
while polkit checks. ↵ answers, Esc says no; a wrong password lets the kana go from the end back and asks
again. Popups close when it comes; Settings, a tray menu
or the screenshot overlay stay under it and let go of the keyboard (`Ui.auth`).

polkitd lets one agent hold a login session. If another holds it, the shell asks again after 5 s, 15 s and
then every minute (`yohaku ipc state` → `polkit`), and while that other agent's window asks, the sheets step
aside (`Niri.asking`). `install.sh` keeps the units of other agents from starting in a Yohaku session
(`session/no-agent.conf`). The stand never runs the real agent unless `YOHAKU_LIVE=1`.

## Dev stand

```sh
dev/nested.sh start                         # headless weston → nested niri → this shell
dev/nested.sh reload                        # restart the shell only
dev/nested.sh reload --private-bus          # own D-Bus: the shell owns the notification name there
dev/nested.sh notify -a App "Title" "Body"  # notify-send to that bus
YOHAKU_ENV="YOHAKU_LOCK_TEST=permit" dev/nested.sh reload   # lock accepts any password (dev/pam)
YOHAKU_ENV="YOHAKU_LOCK_TEST=deny"   dev/nested.sh reload   # lock rejects every password
YOHAKU_ENV="YOHAKU_POLKIT_TEST=deny" dev/nested.sh reload   # a pretend password request: permit | deny
dev/nested.sh ipc authTest ""                # … opens it (or a message of your own, with `COMMAND' in it)
dev/nested.sh shot name                     # screenshot (works while locked, via grim)
dev/nested.sh window [--live]               # the same in a window on your desktop, to try by hand
dev/nested.sh window stop
```

The window is a nested niri with the Yohaku session's own config home (kitty, fastfetch, GTK, Qt), built
in the run dir. Inside it Mod is Alt: Alt+D launcher and Alt+O overview (the host desktop may keep Alt+Space and Alt+Tab for itself),
Alt+C control centre, Alt+S Settings, Alt+M player, Alt+Return kitty. The window and the headless stand can run together:
`qs ipc` only sees the shell on its own display (`dev/nested.sh ipc …` calls the stand's). Without
`--live`, sound, Bluetooth and network changes are only logged.

`YOHAKU_DEV=1` (set by the stand): no notification daemon on the real bus, idle off, no power actions, and
changes to PipeWire, Bluetooth, NetworkManager and Easy Effects are logged instead of done (the stand
shares them with your session) unless `YOHAKU_LIVE=1`. `YOHAKU_LOCK_TEST` works only together with it.

```sh
dev/nested.sh reload --private-bus
dev/nested.sh player "Artist" "Title" "Album" 287 art.png 60   # silent MPRIS player on that bus (dev/fake-player.py)
YOHAKU_ENV="YOHAKU_EE_DIR=/tmp/ee" dev/nested.sh reload        # equalizer edits a copy of the presets
YOHAKU_ENV="YOHAKU_CAVA_FIFO=/path/fifo" …                      # cava reads s16 stereo 44.1 kHz from a pipe
```

Typing into the stand: `WAYLAND_DISPLAY=wayland-2 wtype …` (the first key after a focus change can arrive
as Esc; `wlrctl keyboard type` does not have that problem). Pointer: `wlrctl pointer move|click|scroll`;
keep it off the top-left hot corner.

### The pictures in the README

```sh
dev/nested.sh start
dev/nested.sh demo              # a made-up computer on the stand (what record.sh does first)
dev/demo/record.sh [scene…]     # hero desktop launcher player keys settings control notify lock → docs/media/
docs/render.sh                  # the banner and the diagram, from docs/src/*.html
dev/nested.sh reload            # your own stand shell back
```

`dev/nested.sh demo` closes the stand's windows and restarts the shell with `YOHAKU_DEMO=1` and a private bus,
its own `XDG_STATE_HOME`/`XDG_DATA_HOME`/`XDG_CACHE_HOME` (fresh settings, a settings-owned `niri.kdl` of its
own) and a short list of apps in `XDG_DATA_DIRS`. `Ui.demo` (only together with `YOHAKU_DEV`) swaps in a
made-up host, user and devices where the real ones would show (`Probe`, `AboutPage`, `LockSurface`,
`AccountPage`, `Audio`, `Sys`, `Eq`), and the stand's niri hides the pointer. The music is
`dev/demo/song.py` (Amazing Grace, synthesised) fed to cava through a pipe, never to the speakers; the lyrics
are `dev/demo/amazing-grace.lrc`, the presets `dev/demo/easyeffects/`, the terminals `dev/demo/term.sh`.
`record.sh` needs `wf-recorder`, `ffmpeg`, ImageMagick and `gifski` (`cargo install gifski`).

## Third-party code

`launcher/fuzzysort.js`: fuzzysort 3.1.0 (MIT), see `launcher/fuzzysort.LICENSE`. `scripts/yohaku-supertap`: after
AngelOS's meta-tap.py (MIT), see `scripts/yohaku-supertap.LICENSE`. Icons: Lucide (ISC).
Runtime tools (not bundled): cava, wlsunset, easyeffects, nvidia-smi (optional), setpriv
(util-linux); for Settings → Games python-vdf (and python-steam), gamemode, mangohud, gamescope, protontricks,
umu-launcher, wine, winetricks, python-pillow (icons of games added by hand),
all optional; for Settings → Storage ncdu 2 (counting) and fclones (copies), paccache (pacman-contrib).
