# Yohaku 余白

A desktop shell for [niri](https://github.com/YaLTeR/niri), written in [Quickshell](https://quickshell.org).
余白 is the empty space left on a page: warm bone on black, square corners, hairlines, three typefaces
(Geologica, Literata, Geist Mono), and nothing on screen that does not need to be there.

It is a whole session, not only a bar: a bar, a launcher, a control centre, a music player with synced
lyrics and a spectrum, notifications, an on-screen display, a lock screen with idle and power handling, and a
Settings window where everything is set without editing a file. Apps (GTK 3/4, Qt, kitty, Spotify,
Nautilus) follow the look inside the session only; your other desktops keep theirs.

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
| Arch | `niri quickshell wireplumber pipewire playerctl wl-clipboard libnotify networkmanager xdg-utils fontconfig qt6ct` | `kitty cava bluez-utils brightnessctl ddcutil power-profiles-daemon zenity imagemagick wlsunset fprintd adw-gtk3`, AUR `phinger-cursors wl-mirror` |
| Fedora | the same names; Quickshell from the `errornointernet/quickshell` COPR | |
| openSUSE, Debian/Ubuntu | see `./install.sh --check` | Quickshell may need building: [quickshell.org](https://quickshell.org/docs/guide/install-setup/) |

### Try it first

On a running niri desktop, `dev/nested.sh window` opens the whole session in a window (Mod is Alt in there).
Changes to sound, Bluetooth and network are only logged unless you add `--live`; power actions never run.

## Use

| Keys | |
|---|---|
| Super+Space | launcher: apps and open windows, arithmetic, web search, a command in the terminal |
| Super+Comma | Settings |
| Super+S | control centre |
| Super+M | player |
| Super+Alt+L | lock |
| Super+N | do not disturb |
| Super+Shift+/ (Super+?) | every shortcut, on one sheet |

All of them can be changed in Settings → Shortcuts. From a terminal:

```sh
yohaku settings displays      # open a page (yohaku settings "/night" searches)
yohaku pref gaps 8            # read or set one setting
yohaku help
```

## Settings

28 pages, in five groups. What a page cannot do on this computer (no battery, no touchpad, no Wi-Fi card)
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
- **Apps**: the launcher; default apps for files and links; autostart; music.
- **System**: date and time, region and language, accessibility, your account (picture, name, password),
  about (computer name, settings import and export, updates).

Settings are kept in `~/.local/state/quickshell/by-shell/…/prefs.json`; what niri needs is written to
`~/.local/state/yohaku/niri.kdl`, which `niri/config.kdl` includes. Ctrl+Z undoes the last change.

## Layout of the repository

| | |
|---|---|
| `shell/` | the Quickshell shell ([shell/README.md](shell/README.md)) |
| `niri/` | the session's niri config, and the defaults Settings starts from |
| `session/` | the login-screen session, its systemd unit and the config home for apps ([session/README.md](session/README.md)) |
| `themes/` | GTK, Qt, kitty, Spotify, icons and the bundled fonts ([themes/README.md](themes/README.md)) |
| `bin/yohaku` | the one command |
| `dev/` | test stands: the session headless or in a window, without touching yours |
| `mockup/` | the HTML mockups the shell was drawn from |

Fonts are under the SIL Open Font License (`themes/fonts/OFL-*.txt`); third-party code is listed at the end
of [shell/README.md](shell/README.md).
