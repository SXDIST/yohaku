# Yohaku session

An entry on the login screen: niri with the Yohaku config and the Yohaku look for apps. Another desktop on
the same computer (another niri setup, GNOME, Plasma) keeps its own session, configs and themes; nothing here
changes them. `../install.sh` sets it up; this is how it works.

## How it stays separate

| What | Your other desktop | Yohaku session |
|---|---|---|
| compositor | its own | `yohaku.service` → `niri --session`, `NIRI_CONFIG=<clone>/niri/config.kdl`, `<clone>/bin` first on `PATH` |
| config home | `~/.config` | `~/.local/state/yohaku/config`: a link to every entry of `~/.config`, except `gtk-3.0`, `gtk-4.0`, `qt6ct`, `kitty`, `fastfetch`, `fontconfig`, `strata` (from `themes/`) and `mimeapps.list` (a copy, so default apps chosen in Settings stay in this session) |
| fonts | yours | `themes/fonts` (bundled): Inter, Literata, JetBrains Mono as sans-serif, serif, monospace; Noto for CJK and emoji. Settings → Fonts picks others |
| gsettings | your dconf | your dconf **plus** a read-only layer on top (`themes/dconf`, `DCONF_PROFILE`): fonts, hinting, cursor, dark scheme locked, their values in a dconf database of the session's own (`~/.config/dconf/yohaku`, so running GTK 3 apps follow a change at once); every other key is shared and saved as usual |
| environment | the user manager's | `yohaku.env` + the unit's `Environment=` lines, **unit-local**: only niri and its children get them |
| autostart | `xdg-desktop-autostart.target` | Settings → Autostart: its own list, and `~/.config/autostart` only when you switch it on |

Why a unit-local environment: when the systemd user manager lingers, anything imported into it would survive
into the next login of another desktop. `niri --session` itself only exports `WAYLAND_DISPLAY DISPLAY
XDG_CURRENT_DESKTOP XDG_SESSION_TYPE NIRI_SOCKET`.

`sync-config-home` rebuilds the config home before each start (idempotent), and again with `--look` when
Settings changes fonts, icons or the cursor for apps (`look.env`, written by `shell/services/Look.qml`). If an
app creates a brand-new config folder while in Yohaku, it lands only in the session's config home; the script
prints a note so you can merge it.

## Files

| | |
|---|---|
| `yohaku.service.in` | the systemd user unit; `install.sh` writes it to `~/.config/systemd/user/yohaku.service` with `@YOHAKU@` set to the clone |
| `yohaku.desktop.in` | the login-screen entry, to `/usr/share/wayland-sessions/yohaku.desktop` |
| `yohaku-session` | what the login screen runs: imports the environment, starts the unit and waits for it, as `niri-session` does |
| `yohaku.env` | the session's environment (Qt through qt6ct, GTK 3 theme, cursor, Wayland for Electron) |
| `sync-config-home` | the session's config home and the look for apps |
| `../scripts/yohaku-xcursor` | a cursor change for X11 apps already running (XWayland): XSETTINGS, X resources, the root window's arrow |
| `pam/` | the lock screen's fingerprint stack (`pam_fprintd`); the password goes through your system's `login` stack |

`niri/config.kdl` includes `~/.local/state/yohaku/niri.kdl`, the part the Settings window writes (keyboard,
pointer, outputs, layout, cursor, window rules, workspaces, autostart, changed shortcuts); `yohaku.service`
copies `niri/settings-default.kdl` there before the first start.
Spotify opens in the Yohaku look in this session (a separate patched copy, built on first start; see
`themes/README.md` → Spotify). Your own Spotify and its theme are left alone.
Files (Nautilus) and Strata open in the Yohaku look too, with the Yohaku line icons; their settings outside the
session are not touched (Strata gets its own `settings.toml` in the session, started as a copy of yours).

## Remove

```sh
./install.sh --uninstall
rm -rf ~/.local/state/yohaku ~/.local/share/yohaku     # your Yohaku settings and the Spotify copy, if you like
rm -f ~/.config/dconf/yohaku ~/.config/dconf/yohaku_*  # the session's look in dconf (yohaku_*: dev stands)
```

## Known limits

- Programs started by D-Bus activation or by systemd (not by niri) don't get the Yohaku environment: the
  portal file chooser (xdg-desktop-portal-gtk) and apps woken by a notification click look as they do
  elsewhere.
- GTK 4 reads its settings through the portal (xdg-desktop-portal runs outside the session), above
  settings.ini and the dconf layer. `gtk-4.0/gtk.css` sets the font family and size, which wins; the cursor
  is drawn by niri (cursor-shape protocol). Turning portals off for GTK 4 would fix the rest but break file
  choosers in Flatpak apps, so it is not done.
- Flatpak apps see your usual fonts and cursor: their settings come only through the portal.
- A cursor change reaches every app at once: niri draws it for Wayland apps that ask by name (GTK 4, Qt 6,
  Chromium and Electron, kitty), running GTK 3 apps (Firefox too) follow the dconf layer, and running X11
  apps get it through XWayland (XSETTINGS, X resources): GTK and Qt ones switch at once, and so does the
  arrow over X windows that set none. Apps that load their cursor images once at start (Qt 5 on Wayland,
  plain Xlib/SDL/Wine games, Java) keep the old one until restarted; started again, they get the new one.
- `XDG_CURRENT_DESKTOP` stays `niri` on purpose: polkit agents and niri helpers check for it.
