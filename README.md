<p align="center"><img src="docs/media/banner.png" alt="Yohaku 余白: a desktop shell for niri"></p>

<p align="center">
  <a href="https://github.com/YaLTeR/niri"><img alt="niri 25.08+" src="https://img.shields.io/badge/niri-25.08%2B-cdc4ba?style=flat-square&labelColor=0b0a09"></a>
  <a href="https://quickshell.org"><img alt="Quickshell 0.3+" src="https://img.shields.io/badge/quickshell-0.3%2B-cdc4ba?style=flat-square&labelColor=0b0a09"></a>
  <img alt="Wayland" src="https://img.shields.io/badge/wayland-only-cdc4ba?style=flat-square&labelColor=0b0a09">
  <img alt="Idle memory" src="https://img.shields.io/badge/idle-~155%20MB-cdc4ba?style=flat-square&labelColor=0b0a09">
</p>

A desktop shell for [niri](https://github.com/YaLTeR/niri), written in [Quickshell](https://quickshell.org).
余白 is the empty space left on a page: warm bone on black, square corners, hairlines, three typefaces
(Inter, Literata, JetBrains Mono), and nothing on screen that does not need to be there.

It is a whole session, not only a bar: a bar, a launcher, a control centre, a music player with synced
lyrics and a spectrum, notifications, an on-screen display, a lock screen with idle and power handling, and a
Settings window where everything is set without editing a file. Apps (GTK 3/4, Qt, kitty, Spotify,
Nautilus) follow the look inside the session only; your other desktops keep theirs.

<p align="center"><img src="docs/media/hero.png" alt="The desktop with the player open, a line of the song being sung"></p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#try-it-first">Try it in a window</a> ·
  <a href="#use">Keys</a> ·
  <a href="#settings">Settings</a> ·
  <a href="#how-it-fits-together">How it works</a> ·
  <a href="#credits">Credits</a>
</p>

## A tour

### Launcher

Apps and open windows in one list, ranked by how often you start them. The preview shows what Enter will do;
Tab opens the row's other actions (a new window, a private window, a profile). Arithmetic is answered as
you type, anything else can go to the web or run in a terminal.

<p align="center"><img src="docs/media/launcher.gif" alt="Typing in the launcher, moving through results, the row's actions, a sum"></p>

### Player

Whatever plays over MPRIS. Lyrics come from LRCLIB and others, synced word by word where the source has it;
the cover and the spectrum are drawn as dots. Tab turns to the equalizer: Easy Effects presets, the curve,
and the bands over the live spectrum.

<p align="center"><img src="docs/media/player.gif" alt="The player singing along, then the equalizer and back"></p>

### Calendar and weather

A click on the clock drops the month and the weather: now, the next 24 hours as a row of dots, and the week
from low to high. The weather comes from Open-Meteo (no account); the city is guessed, or set in Settings → Bar.

### Settings

29 pages, a live preview where a row changes something you can see, search over every row (`/`), and Ctrl+Z
for the last change. A page whose hardware is missing is left out, not greyed.

<p align="center"><img src="docs/media/settings.gif" alt="Moving through Settings pages, then searching for night light"></p>

### Every shortcut, on one sheet

Super+/ shows niri's binds as they are now, changed ones included, and the keys inside the shell's own
panels. Type to filter.

<p align="center"><img src="docs/media/keys.gif" alt="The shortcuts sheet, then filtered to what moves windows"></p>

### Screenshots

Super+Shift+S (or Print) freezes the screen. Drag a region or click a window (the one under the pointer
lights up), or switch to **Text**: the words on the screen are read in the background (tesseract), so you can
drag across them, copy, fix, translate or search them. Enter copies and saves the shot; it then waits a few
seconds as a thumbnail in the corner: click it to open the editor, drag it into any app. The editor has a
pen, marker, lines and arrows, boxes, ovals, numbers, text, pixelate, crop, turn and mirror, and an eye that
finds mail addresses, phone and card numbers, keys and IP addresses in the picture and hides them.
Shift+Print keeps the whole screen at once, Alt+Print the focused window.

Super+Shift+R records: the same frozen screen in **Video** mode picks a region, a window or the whole screen,
with what you hear and the microphone each on or off (S, M), each with its level live beside it, so you see
there is sound before you take it. A frame round the region has the time, the levels, pause and stop; the
bar shows REC, and Super+Shift+R again stops. The video then waits in the corner like a shot:
click to play it, drag it into a chat. gpu-screen-recorder is used when it is installed, else wf-recorder.

### Dictation

Super+D and speak; Super+D again, and what you said is typed into the window you are in.
[Voxtype](https://voxtype.io) hears and writes on this computer (Whisper and others, on the GPU when there
is one). While it listens a small card shows your voice as a line of dots, the time and a way to throw it
away; then a moment of how it went ("42 characters"). With Words as you speak on, the card also shows the
phrase you are saying as you say it (a quick draft by a small model on this computer, sherpa-onnx), and ends on
what was typed. Music can pause, play on, or go muffled, as if it played behind a wall, until you stop. The
bar keeps a mark and the time. Settings → Dictation sets Voxtype itself: the model, the language, pasted or
typed (wtype, dotool, ydotool), Enter after, holding a key to talk, the microphone, history.

### Control centre, notifications, lock

<table>
  <tr>
    <td width="50%" valign="top"><img src="docs/media/control.png" alt="The control centre"></td>
    <td width="50%" valign="top">
      <img src="docs/media/notify.png" alt="Two notifications">
      <br><br>
      The control centre holds network, Bluetooth, sound and microphone (each with its own page), do not
      disturb, night light, what is playing and how the computer is doing. Notifications stack in a corner
      you choose, quietly or not, per app.
    </td>
  </tr>
</table>

<p align="center"><img src="docs/media/lock.png" alt="The lock screen: a large clock, the date, what is playing"></p>

The lock screen takes a password or a fingerprint and shows the time, what plays and how many
notifications wait. Idle dims, locks and suspends on the times set in Settings → Power.

<p align="center"><img src="docs/media/desktop.png" alt="Two terminals in niri's scrolling columns"></p>

## Install

You need niri 25.08 or newer and Quickshell 0.3 or newer. Then:

```sh
git clone https://github.com/SXDIST/yohaku ~/.local/share/yohaku-src   # anywhere you like
cd ~/.local/share/yohaku-src
./install.sh          # says what is missing; add --deps to install it with your package manager
```

Log out and pick **Yohaku** on the login screen. `install.sh` adds only three things: `~/.local/bin/yohaku`,
`~/.config/systemd/user/yohaku.service` and `/usr/share/wayland-sessions/yohaku.desktop` (the one step that
asks for sudo; `--no-session` skips it). The session keeps its own config home in `~/.local/state/yohaku`:
your `~/.config` is linked in, never changed, so another desktop on the same computer is not affected.

Move the clone and run `./install.sh` again. `./install.sh --uninstall` removes what it added.

Packages, by distribution (the installer prints the exact line for yours):

| | needed | for parts of Settings |
|---|---|---|
| Arch | `niri quickshell wireplumber pipewire playerctl wl-clipboard libnotify networkmanager xdg-utils fontconfig qt6ct` | `kitty cava bluez-utils brightnessctl ddcutil power-profiles-daemon zenity imagemagick wlsunset fprintd grim tesseract-data-eng translate-shell python-pillow wf-recorder ffmpeg adw-gtk3`, AUR `phinger-cursors wl-mirror` |
| Fedora | the same names; Quickshell from the `errornointernet/quickshell` COPR | |
| openSUSE, Debian/Ubuntu | see `./install.sh --check` | Quickshell may need building: [quickshell.org](https://quickshell.org/docs/guide/install-setup/) |

### Try it first

On a running niri desktop, `dev/nested.sh window` opens the whole session in a window. Mod is Alt in there,
and since your desktop may keep Alt+Space and Alt+Tab, the launcher is also on Alt+D and the overview on Alt+O.
Changes to sound, Bluetooth and network are only logged unless you add `--live`; power actions never run.

## Use

The keys follow three rules, so most of them can be guessed:

- **Super + a letter** opens what starts with it: **S**ettings, **C**ontrol centre, **M**usic, **N**otifications
  (do not disturb), **L**ock, **T**erminal, **B**rowser, files (**E**xplorer), **Q**uit a window, **F**ull size.
- **Super + an arrow or a number** goes there; **with Shift** the window goes along. Up and down go past the
  last window to the next workspace.
- **Shift on a letter** is the bigger version: F maximizes, Shift+F goes fullscreen.

| Keys | |
|---|---|
| Super+Space | launcher: apps and open windows, arithmetic, web search, a command in the terminal |
| Super+/ | every shortcut, on one sheet |
| Super+S · Super+C · Super+M | Settings · control centre · music player |
| Super+W | wallpaper: the pictures of a folder in dots, the chosen one as it will be, its style |
| Super+N · Super+L | do not disturb · lock |
| Super+T (or Super+Enter) · Super+B · Super+E | terminal · browser · files |
| Super+Q · Super+Tab | close the window · overview of everything open |
| Super+← → ↑ ↓ · with Shift | focus there · move the window there |
| Super+1…5 · with Shift | go to a workspace · send the window there |
| Super+wheel · Super+Shift+wheel | through the workspaces · through the windows |
| Super+F · Super+Shift+F · Super+R · Super+V | maximize · fullscreen · next width · float |
| Super+Shift+S or Print · Shift+Print · Alt+Print | screenshot: a region, a window or its text · the screen · the window |
| Super+Shift+R | record the screen (again: stop) |
| Super+D | dictate: speak, Super+D again, the words are typed where you are (Voxtype) |
| Ctrl+Alt+Delete | log out (asks first) |

Volume, microphone, media and brightness keys work as printed, on the lock screen too.
All of them can be changed in Settings → Shortcuts. From a terminal:

```sh
yohaku settings displays      # open a page (yohaku settings "/night" searches)
yohaku pref gaps 8            # read or set one setting
yohaku help
```

## Settings

29 pages, in five groups. What a page cannot do on this computer (no battery, no touchpad, no Wi-Fi card)
is left out rather than greyed.

- **Look**: size, motion and its speed, high contrast, film grain; fonts of the shell and of apps (with
  smoothing and hinting); wallpaper; the bar (each item, position, clock format, which screens); the lock
  screen; notifications (position, sound, history, per app: shown, quiet or off).
- **Devices**: displays (arrangement by dragging, resolution, refresh rate, scale, rotation, flipping, VRR,
  brightness over DDC/CI or the backlight, the main screen, night light); sound; keyboard (layouts with
  variants, switching, Caps Lock, Compose, repeat); mouse, touchpad and trackpoint; tablet and touch screen;
  network (Wi-Fi, VPN, hotspot, airplane mode); Bluetooth; power (idle, battery, lid, power button, charge
  limit).
- **Windows**: gaps, columns, focus ring or border, shadows, corners, struts, the overview, the hot corner;
  named workspaces; window rules (float, maximize, workspace, screen, width, opacity, hidden from screen
  sharing); shortcuts; screenshots.
- **Apps**: the launcher; default apps for files and links; autostart; music; dictation (Voxtype: the
  model and language, how the words reach the window, hold-to-talk, the microphone, the card).
- **System**: date and time, region and language, accessibility, your account (picture, name, password),
  about (computer name, settings import and export, updates).

Settings are kept in `~/.local/state/quickshell/by-shell/…/prefs.json`; what niri needs is written to
`~/.local/state/yohaku/niri.kdl`, which `niri/config.kdl` includes. Ctrl+Z undoes the last change.

## How it fits together

<p align="center"><img src="docs/media/how.png" alt="Login screen → yohaku.service → niri → the shell; Settings writes prefs.json and niri.kdl"></p>

One `qs` process draws everything. Only the wallpaper and the bar exist all the time; every other window is
made when it opens and destroyed after it closes, and services that poll (the player's position, the
spectrum, lyrics, system stats) do it only while something on screen is watching. At idle the whole shell is
about 155 MB and uses next to no CPU; the measured cost of each part is in [shell/README.md](shell/README.md).

| | |
|---|---|
| `shell/` | the Quickshell shell ([shell/README.md](shell/README.md)) |
| `niri/` | the session's niri config, and the defaults Settings starts from |
| `session/` | the login-screen session, its systemd unit and the config home for apps ([session/README.md](session/README.md)) |
| `themes/` | GTK, Qt, kitty, Spotify, icons and the bundled fonts ([themes/README.md](themes/README.md)) |
| `bin/yohaku` | the one command |
| `dev/` | test stands: the session headless or in a window, without touching yours; `dev/demo/` makes the pictures here |
| `docs/` | this page's pictures: `docs/render.sh` draws the banner and the diagram, `dev/demo/record.sh` records the rest |
| `mockup/` | the HTML mockups the shell was drawn from |

## Credits

- [niri](https://github.com/YaLTeR/niri) by Ivan Molodetskikh and [Quickshell](https://quickshell.org) by
  outfoxxed, which all of this stands on.
- Fonts: [Inter](https://github.com/rsms/inter), [Literata](https://github.com/googlefonts/literata) and
  [JetBrains Mono](https://github.com/JetBrains/JetBrainsMono),
  under the SIL Open Font License (`themes/fonts/OFL-*.txt`).
- Icons: [Lucide](https://lucide.dev) (ISC). Fuzzy search: [fuzzysort](https://github.com/farzher/fuzzysort)
  (MIT, `shell/launcher/fuzzysort.LICENSE`).
- The default wallpaper is made from
  [*Full Moon 2010*](https://commons.wikimedia.org/wiki/File:FullMoon2010.jpg) by Gregory H. Revera,
  [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/); `shell/assets/wall.png` is shared under the
  same licence.
- In the pictures: the cover is Hokusai's *The Great Wave off Kanagawa* and the song is *Amazing Grace*
  (John Newton, 1779, to the tune *New Britain*), both in the public domain; the music is synthesised by
  `dev/demo/song.py`, the people and the computer are made up.
