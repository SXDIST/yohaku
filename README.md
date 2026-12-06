<p align="center"><img src="docs/media/banner.webp" alt="Yohaku 余白: a desktop shell for niri"></p>

<p align="center">
  <a href="https://github.com/YaLTeR/niri"><img alt="niri 25.08+" src="https://img.shields.io/badge/niri-25.08%2B-cdc4ba?style=flat-square&labelColor=0b0a09"></a>
  <a href="https://quickshell.org"><img alt="Quickshell 0.3+" src="https://img.shields.io/badge/quickshell-0.3%2B-cdc4ba?style=flat-square&labelColor=0b0a09"></a>
  <img alt="Wayland" src="https://img.shields.io/badge/wayland-only-cdc4ba?style=flat-square&labelColor=0b0a09">
  <img alt="Idle memory" src="https://img.shields.io/badge/idle-~155%20MB-cdc4ba?style=flat-square&labelColor=0b0a09">
</p>

<p align="center"><i>余白 (yohaku): the white of a page, left empty on purpose.</i></p>

A desktop shell for [niri](https://github.com/YaLTeR/niri), written in [Quickshell](https://quickshell.org).
Warm bone on black, square corners, hairlines, three typefaces (Inter, Literata, JetBrains Mono), and
nothing on screen that does not need to be there.

It is a whole session, not only a bar: a launcher, a control centre, a player that sings along, a calendar
with the weather, a wallpaper chooser, screenshots that read the text on screen, dictation, notifications, a
lock screen with idle and power handling, and a Settings window where everything is set without editing a
file. Apps (GTK 3/4, Qt, kitty, Spotify, Discord, Nautilus) take on the look inside the session only; your
other desktops keep theirs.

<p align="center"><img src="docs/media/hero.png" alt="The desktop with the player open, a line of the song being sung"></p>

<p align="center">
  <a href="#a-tour">Tour</a> &nbsp;·&nbsp;
  <a href="#install">Install</a> &nbsp;·&nbsp;
  <a href="#try-it-first">Try it in a window</a> &nbsp;·&nbsp;
  <a href="#use">Keys</a> &nbsp;·&nbsp;
  <a href="#settings">Settings</a> &nbsp;·&nbsp;
  <a href="#how-it-fits-together">How it works</a> &nbsp;·&nbsp;
  <a href="#credits">Credits</a>
</p>

<br>

## A tour

### 動 &nbsp;How it moves

Words type themselves, a character at a time, behind a hairline caret: a page's title, a menu's items, the
song in the bar, a tooltip. Whatever opens closes the way it came, three times as fast. Pictures are drawn as
the shell draws everything, in square dots of bone: covers, the wallpaper, the spectrum, and, if you like, the
windows you are not looking at. A fine film grain lies over all of it, and scrolling follows the screen's own
refresh rate, not a timer.

### 起 &nbsp;Launcher

Apps and open windows in one list, ranked by how often you start them. The preview shows what Enter will do;
Tab opens the row's other actions (a new window, a private window, a profile). Arithmetic is answered as you
type, anything else can go to the web or run in a terminal.

<p align="center"><img src="docs/media/launcher.webp" alt="Typing in the launcher, moving through results, the row's actions, a sum"></p>

### 歌 &nbsp;Player

Whatever plays over MPRIS. Lyrics come from LRCLIB and others, synced word by word where the source has it;
the cover and the spectrum are drawn as dots. Tab turns to the equalizer: Easy Effects presets, the curve,
and the bands over the live spectrum.

<p align="center"><img src="docs/media/player.webp" alt="The player singing along, then the equalizer and back"></p>

### 暦 &nbsp;Calendar and weather

<table>
  <tr>
    <td width="58%" valign="top"><img src="docs/media/calendar.webp" alt="The calendar and the weather opening: the sky, the next hours rising, the week"></td>
    <td valign="top">
      A click on the clock drops the month and the weather: the sky now, the next 24 hours as a row of dots
      that rises into place, and the week unfolding from low to high.
      <br><br>
      The weather comes from Open-Meteo, with no account. The city is guessed from where you are, or set in
      Settings → Bar.
    </td>
  </tr>
</table>

### 壁 &nbsp;Wallpaper

Super+W opens a folder of pictures as dot thumbnails, the chosen one at the side exactly as it will look on
your screen. Tab turns the style: **dots**, **letters**, or the photo as it is; then placement, a negative and
how much ink. Enter, and the desktop takes it.

<p align="center"><img src="docs/media/walls.webp" alt="Moving through a folder of pictures, The Great Wave in letters, set as the wallpaper"></p>

### 写 &nbsp;Screenshots and recording

Super+Shift+S (or Print) freezes the screen. Drag a region or click a window (the one under the pointer
lights up), or switch to **Text**: the words on the screen are read in the background (tesseract), so you can
drag across them, copy, fix, translate or search them. Enter copies and saves the shot; it then waits a few
seconds as a thumbnail in the corner: click it to open the editor, drag it into any app. The editor has a
pen, marker, lines and arrows, boxes, ovals, numbers, text, pixelate, crop, turn and mirror, and an eye that
finds mail addresses, phone and card numbers, keys and IP addresses in the picture and hides them.

<p align="center"><img src="docs/media/shot.webp" alt="The frozen screen over two terminals: a window lit under the pointer, then every word on it read and selected"></p>

Super+Shift+R records: the same frozen screen in **Video** mode picks a region, a window or the whole screen,
with what you hear and the microphone each on or off (S, M), each with its level live beside it, so you see
there is sound before you take it. A frame round the region has the time, the levels, pause and stop; the
bar shows REC, and Super+Shift+R again stops. gpu-screen-recorder is used when it is installed, else
wf-recorder.

### 貼 &nbsp;Clipboard

Super+V lists what you copied, newest first, by day: text, links, colours (as a swatch), paths, code and
pictures, each with the app it came from. Type to find; Enter pastes the chosen one into the window you were
in (Shift+Enter only copies it), Ctrl+1…9 the first nine. Tab **pins** an entry: pinned ones stay through the
limit and through Clear history, and have a tab of their own. Del writes a line away; Clear history writes away
everything that is not pinned. Passwords a password manager marks as secret are never kept.
Settings → Clipboard sets how many are kept, pictures or not, and whether choosing pastes or only copies.

### 声 &nbsp;Dictation

Super+D and speak; Super+D again, and what you said is typed into the window you are in.
[Voxtype](https://voxtype.io) hears and writes on this computer (Whisper and others, on the GPU when there is
one). While it listens a small card shows your voice as a line of dots and the time; with **Words as you
speak** on, it also shows the phrase as you say it (a quick draft by a small model, sherpa-onnx) and ends on
what was typed. Music can pause, play on, or go muffled, as if it played behind a wall, until you stop.
Settings → Dictation sets the model, the language, pasted or typed, Enter after, holding a key to talk.

### 遊 &nbsp;Games

Steam's games open full screen (its tools, an SDK or a server, open as usual), with adaptive sync where the
screen allows it. While one has focus the shell keeps out of its way: notification cards wait in the list,
Super alone does nothing, the bar's visualizer rests, and while it covers the screen the bar behind it stops
counting and drawing altogether; while one is open nothing locks or sleeps (a gamepad is
no input to niri) and the power profile is held at performance. Settings → Games chooses the Proton for every
game and for each one (written into Steam's own files while Steam is closed: it waits for that, or restarts
Steam for you), and how games start: GameMode, the MangoHud overlay (what it shows, its corner and size, in
the shell's look), a frame limit, gamescope with upscaling, drawing on Wayland instead of X11, FSR 4,
variables and arguments, for all games or one. On an NVIDIA card it also takes the newest DLSS with its model,
quality and frame generation, Smooth Motion (RTX 40 and later), a larger shader cache and, on a laptop, the
NVIDIA card instead of the built-in one. Those come from `yohaku game %command%` in each game's launch
options, so changing them needs nothing from Steam. A click on a game opens it in a panel beside Settings:
every setting in one line showing what that game gets, the ones it does differently marked, one click back to
every game's, and Play, its ProtonDB page, its folder, its Wine prefix and winetricks.

Games from elsewhere (a folder downloaded from the internet, an installer's .exe, a Linux game) are added
with Add a game: pick the file and it gets a name and its icon, runs in Proton outside Steam (umu-run, a
prefix of its own), in Wine or as it is, appears in the app list, and takes every setting above, its window
too. Lutris, Heroic and Bottles get the same by putting `yohaku game` in front of their command.

### 蔵 &nbsp;Storage

Settings → Storage, in tabs. Overview shows how full each disk is (btrfs subvolumes as one disk, snapshots
counted) and what can go. Folders shows what takes the space, folder by folder, the largest first, as ncdu or
dua shows it, without asking for a password: click a folder to go in, mark lines to move them to the Trash or delete them together.
The last count stays, on the folder it showed, until you count again. Clean up gathers what can go without losing
anything of yours: the Trash, app and developer caches, AUR builds, crash dumps, the system log, old and unused
packages, Steam's leftovers of uninstalled games, unused Flatpak runtimes, Docker; caches that hold models or
saves wait to be ticked. The other tabs list the largest files, build leftovers in your projects (node_modules, Rust's
target, Python environments), downloads untouched for months, and copies of the same file. Clicking the
bar's full-disk warning opens it.

### 鍵 &nbsp;Every shortcut, on one sheet

Super+/ shows niri's binds as they are now, changed ones included, and the keys inside the shell's own
panels. Type to filter.

<p align="center"><img src="docs/media/keys.webp" alt="The shortcuts sheet typing itself in, then filtered to what moves"></p>

### 設 &nbsp;Settings

31 pages, a live preview where a row changes something you can see, search over every row (`/`), and Ctrl+Z
for the last change. A page whose hardware is missing is left out, not greyed.

<p align="center"><img src="docs/media/settings.webp" alt="Moving through Settings pages, then searching for night light"></p>

### 灯 &nbsp;Control centre, notifications, lock

<table>
  <tr>
    <td width="50%" valign="top"><img src="docs/media/control.png" alt="The control centre"></td>
    <td width="50%" valign="top">
      <img src="docs/media/notify.png" alt="Two notifications">
      <br><br>
      The control centre holds network, Bluetooth, sound, microphone and each screen's brightness, do not
      disturb, night light, what is playing and how the computer is doing. The volume sign opens a mixer with
      each app's own level. Notifications stack in a corner you choose, quietly or not, per app; the bell opens
      all of them in a column at the screen's edge. The bar can keep the processor, graphics and memory in view.
    </td>
  </tr>
</table>

<p align="center"><img src="docs/media/lock.png" alt="The lock screen: a large clock, the date, what is playing, over The Great Wave in letters"></p>

The lock screen takes a password or a fingerprint and shows the time, what plays and how many notifications
wait; the password writes itself as the Iroha poem, a brushed kana a key, instead of dots. Idle dims, locks
and suspends on the times set in Settings → Power. When a program asks for an
administrator's password (pkexec, a package manager), the shell asks in the same look: what wants the rights,
the command it will run, and the lock screen's kana line.

### 衣 &nbsp;Apps, dressed alike

Inside the session, the apps around the shell wear the same clothes: the same ground, ink, type and corners.
Your other desktops are not touched ([themes/README.md](themes/README.md)).

| App | Dressed as |
|---|---|
| GTK 4, GTK 3, Qt 6 | libadwaita's colour variables, adw-gtk3 recoloured, Fusion with a qt6ct palette |
| kitty, fastfetch | ANSI hues pulled toward bone; the logo is 余 in braille dots |
| Files, icons | Nautilus in the session's look; Lucide line icons in bone |
| Spotify | a theme of its own through Spicetify: Spotify's own CSS recast in the shell's colours, titles that type themselves, menus that type in and erase as they close, covers in dots |
| Discord (Vesktop) | a theme of its own: channels as a table of contents, the conversation as a printed column, the newest message typed line by line; menus and popouts that leave the way they came |

<p align="center"><img src="docs/media/desktop.png" alt="Two terminals in niri's scrolling columns: fastfetch's 余 in braille dots, and notes"></p>

<br>

## Install

You need niri 25.08 or newer and Quickshell 0.3 or newer. Then:

```sh
git clone https://github.com/SXDIST/yohaku ~/.local/share/yohaku-src   # anywhere you like
cd ~/.local/share/yohaku-src
./install.sh          # installs what the session needs, then Yohaku; --deps adds the recommended packages
```

Log out and pick **Yohaku** on the login screen. Missing packages the session needs are installed with your
package manager first (sudo; `--check` only lists them). Then `install.sh` adds only three things:
`~/.local/bin/yohaku`, `~/.config/systemd/user/yohaku.service` and `/usr/share/wayland-sessions/yohaku.desktop`
(sudo again; `--no-session` skips it). The session keeps its own config home in `~/.local/state/yohaku`:
your `~/.config` is linked in, never changed, so another desktop on the same computer is not affected.

Move the clone and run `./install.sh` again. `./install.sh --uninstall` removes what it added.

Packages, by distribution (the installer prints the exact line for yours):

| | needed | for parts of Settings |
|---|---|---|
| Arch | `niri quickshell wireplumber pipewire-audio playerctl wl-clipboard libnotify networkmanager xdg-utils fontconfig qt6ct python python-gobject dconf xdg-desktop-portal xdg-desktop-portal-gnome` | `kitty xwayland-satellite xdg-desktop-portal-gtk easyeffects libpulse accountsservice pciutils pacman-contrib cava bluez-utils brightnessctl ddcutil power-profiles-daemon zenity imagemagick python-numpy wlsunset fprintd network-manager-applet grim tesseract-data-eng translate-shell wf-recorder gpu-screen-recorder ffmpeg python-pillow python-evdev python-vdf gamemode mangohud gamescope umu-launcher wine winetricks protontricks ncdu fclones wtype adw-gtk3`, AUR `phinger-cursors wl-mirror voxtype-bin` |
| Fedora | the same names; Quickshell from the `errornointernet/quickshell` COPR, which the installer enables | |
| openSUSE, Debian/Ubuntu | see `./install.sh --check` | Quickshell may need building: [quickshell.org](https://quickshell.org/docs/guide/install-setup/) |

Typed dictation needs wtype 0.5 or newer: 0.4 loses letters of Russian and other non-Latin text in Chromium and
Electron apps. Most distributions still ship 0.4, so on Arch `--deps` puts in `wtype-git` from the AUR (through
paru or yay); elsewhere the installer and Settings → Dictation say so, and Pasted works with any version.

### Try it first

On a running niri desktop, `dev/nested.sh window` opens the whole session in a window. Mod is Alt in there,
and since your desktop may keep Alt+Space and Alt+Tab, the launcher is also on Alt+D and the overview on Alt+O.
Changes to sound, Bluetooth and network are only logged unless you add `--live`; power actions never run.

## Use

The keys follow three rules, so most of them can be guessed:

- **Super + a letter** opens what starts with it: **S**ettings, **C**ontrol centre, **M**usic, **W**allpaper,
  **N**otifications (do not disturb), **L**ock, **D**ictate, **T**erminal, **B**rowser, files (**E**xplorer),
  **Q**uit a window, **F**ull size; and V, as Ctrl+V pastes, the clipboard.
- **Super + an arrow or a number** goes there; **with Shift** the window goes along. Up and down go past the
  last window to the next workspace.
- **Shift on a letter** is the bigger version: F maximizes, Shift+F goes fullscreen.

| Keys | |
|---|---|
| Super+Space | launcher: apps and open windows, arithmetic, web search, a command in the terminal |
| Super+/ | every shortcut, on one sheet |
| Super+S · Super+C · Super+M | Settings · control centre · music player |
| Super+W | wallpaper: the pictures of a folder in dots, the chosen one as it will be, its style |
| Super+V | clipboard: what you copied, newest first; Enter pastes, Tab pins so it stays |
| Super+N · Super+Shift+N · Super+L | notifications · do not disturb · lock |
| Super+T (or Super+Enter) · Super+B · Super+E | terminal · browser · files |
| Super+Q · Super+Tab | close the window (over Settings, the wallpaper chooser or the shortcuts: that one) · overview of everything open |
| Super+← → ↑ ↓ · with Shift | focus there · move the window there |
| Super+1…5 · with Shift | go to a workspace · send the window there |
| Super+wheel · Super+Shift+wheel | through the workspaces · through the windows |
| Super+F · Super+Shift+F · Super+R · Super+Shift+Space | maximize · fullscreen · next width · float (again: back into its column) |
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

31 pages, in five groups. What a page cannot do on this computer (no battery, no touchpad, no Wi-Fi card)
is left out rather than greyed.

- **Look**: size, motion and its speed, high contrast, film grain; fonts of the shell and of apps (with
  smoothing and hinting); wallpaper (dots, letters or the photo, placement, negative, ink, the chooser's
  folder); the bar (each item, position, clock format, weather, which screens); the lock screen;
  notifications (position, sound, history, per app: shown, quiet or off).
- **Devices**: displays (arrangement by dragging, resolution, refresh rate, scale, rotation, flipping, VRR,
  brightness over DDC/CI or the backlight, the main screen, night light); sound; keyboard (layouts with
  variants, switching, Caps Lock, Compose, repeat); mouse, touchpad and trackpoint; tablet and touch screen;
  network (Wi-Fi, VPN, hotspot, airplane mode); Bluetooth; power (idle, battery, lid, power button, charge
  limit).
- **Windows**: gaps, columns, focus ring or border, shadows, corners, dots over the windows without focus,
  struts, the overview, the hot corner; named workspaces; window rules (float, maximize, workspace, screen,
  width, opacity, hidden from screen sharing); shortcuts; screenshots.
- **Apps**: the launcher; the clipboard (how many are kept, pictures, paste or copy); default apps for files and links; autostart; music; games (Proton for every game and each one, games added by
  hand, how they start, NVIDIA, MangoHud, X11 and Wayland, gamescope, their windows, the shell while one plays); dictation (Voxtype: the
  model and language, how the words reach the window, hold-to-talk, the microphone, the card).
- **System**: date and time, region and language, accessibility, storage (what takes the space, what can go),
  your account (picture, name, password), about (computer name, settings import and export, updates).

Settings are kept in `~/.local/state/quickshell/by-shell/…/prefs.json`; what niri needs is written to
`~/.local/state/yohaku/niri.kdl`, which `niri/config.kdl` includes. Ctrl+Z undoes the last change.

## How it fits together

<p align="center"><img src="docs/media/how.png" alt="Login screen → yohaku.service → niri → the shell; Settings writes prefs.json and niri.kdl"></p>

One `qs` process draws everything. Only the wallpaper and the bar exist all the time; every other window is
made when it opens and destroyed after it closes, and services that poll (the player's position, the
spectrum, lyrics, the weather, system stats) do it only while something on screen is watching. At idle the
whole shell is about 155 MB and uses next to no CPU; the measured cost of each part is in
[shell/README.md](shell/README.md).

| | |
|---|---|
| `shell/` | the Quickshell shell ([shell/README.md](shell/README.md)) |
| `niri/` | the session's niri config, and the defaults Settings starts from |
| `session/` | the login-screen session, its systemd unit and the config home for apps ([session/README.md](session/README.md)) |
| `themes/` | GTK, Qt, kitty, Spotify, Discord, icons and the bundled fonts ([themes/README.md](themes/README.md)) |
| `scripts/` | the shell's helpers: screenshots and their OCR, recording, wallpapers, lyrics, dictation |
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
  (MIT, `shell/launcher/fuzzysort.LICENSE`). The lone-Super detector follows
  [AngelOS](https://github.com/MixaDoDs/AngelOS-Dotfiles)' meta-tap.py by MixaDoDs (MIT, `scripts/yohaku-supertap.LICENSE`).
- The default wallpaper is made from
  [*Full Moon 2010*](https://commons.wikimedia.org/wiki/File:FullMoon2010.jpg) by Gregory H. Revera,
  [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/); `shell/assets/wall.png` is shared under the
  same licence.
- In the pictures: the cover and the wallpaper chooser's folder are public-domain works from Wikimedia Commons
  (Hokusai's *The Great Wave off Kanagawa*, *Fine Wind, Clear Morning* and *Kajikazawa in Kai Province*,
  Hiroshige's *Sudden Shower over Shin-Ōhashi Bridge*, NASA's *Earthrise* and *The Blue Marble*); the song is *Amazing Grace* (John Newton,
  1779, to the tune *New Britain*), in the public domain, synthesised by `dev/demo/song.py`; the weather is
  Kyoto's; the people and the computer are made up.
