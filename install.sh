#!/usr/bin/env bash
# Yohaku installer. Run it from the clone, as yourself (not root); it asks for sudo only for what needs it.
#
#   ./install.sh            check what is missing, install the packages the session needs with your package
#                           manager (asks for sudo), then install for this user and add "Yohaku" to the login screen
#   ./install.sh --deps     also the recommended packages (parts of Settings use them); on Arch also wtype-git
#                           from the AUR through paru or yay (the repos' wtype 0.4 loses letters)
#   ./install.sh --check    only say what is missing
#   ./install.sh --no-session   everything but the login-screen entry (sudo only for missing packages)
#   ./install.sh --uninstall    remove what install.sh added (your settings in ~/.local/state stay)
#
# What it puts where: ~/.local/bin/yohaku (a link to bin/yohaku), ~/.config/systemd/user/yohaku.service,
# /usr/share/wayland-sessions/yohaku.desktop. The clone stays where it is: move it, and run this again.
# For what D-Bus and the portal start (Files and Strata from "show in folder", the file chooser):
# session/activated-env.conf as drop-ins in ~/.config/systemd/user, which change nothing unless a Yohaku
# session is running (session/session-env). The shell asks for passwords itself (its own polkit agent), so the
# units of other polkit agents get session/no-agent.conf: they do not start while a Yohaku session runs.
# For screen sharing: a D-Bus service file for scripts/yohaku-screencast in ~/.local/share/dbus-1/services,
# which only the Yohaku session's portal asks for.
# Nothing else in ~/.config is written; the session keeps its own config home in ~/.local/state/yohaku.
set -euo pipefail
YOHAKU=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
BIN=${XDG_BIN_HOME:-$HOME/.local/bin}
UNITS=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
STATE=${XDG_STATE_HOME:-$HOME/.local/state}/yohaku
SESSIONS=/usr/share/wayland-sessions
# units that get the session's environment while Yohaku runs; dbus- = every unit D-Bus activates
ACTIVATED=(dbus- xdg-desktop-portal xdg-desktop-portal-gnome xdg-desktop-portal-gtk)

say()  { printf '\033[1m%s\033[0m\n' "$*"; }
note() { printf '  %s\n' "$*"; }
[ "$(id -u)" -ne 0 ] || { echo "Run it as yourself, not as root: it installs for your user."; exit 1; }

mode=install deps=0 session=1
for a in "$@"; do
  case $a in
    --deps) deps=1 ;; --check) mode=check ;; --no-session) session=0 ;; --uninstall) mode=uninstall ;;
    -h|--help) sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 0 ;;
    *) echo "unknown option $a (./install.sh --help)"; exit 2 ;;
  esac
done

if [ $mode = uninstall ]; then
  say "Removing Yohaku from this user"
  [ -L "$BIN/yohaku" ] && rm -v "$BIN/yohaku"
  for u in "${ACTIVATED[@]}"; do
    [ -f "$UNITS/$u.service.d/yohaku.conf" ] && rm -v "$UNITS/$u.service.d/yohaku.conf" && rmdir --ignore-fail-on-non-empty "$UNITS/$u.service.d"
  done
  for f in "$UNITS"/*.service.d/yohaku-agent.conf; do
    [ -f "$f" ] && rm -v "$f" && rmdir --ignore-fail-on-non-empty "${f%/*}"
  done
  [ -f "$UNITS/yohaku.service" ] && rm -v "$UNITS/yohaku.service"
  f=${XDG_DATA_HOME:-$HOME/.local/share}/dbus-1/services/org.freedesktop.impl.portal.desktop.yohaku.service
  [ -f "$f" ] && rm -v "$f"
  systemctl --user daemon-reload
  [ -f "$SESSIONS/yohaku.desktop" ] && { note "the login-screen entry needs sudo:"; sudo rm -v "$SESSIONS/yohaku.desktop"; }
  note "Your settings stay in $STATE and ~/.local/state/quickshell; delete them by hand if you like."
  exit 0
fi

# ── what is needed ─────────────────────────────────────────────────────────────────────────────────
# command → package names: arch | fedora | opensuse | debian/ubuntu ("-" where the distro has none)
# Required: without these the session does not start or the shell has no sound, network, players or screen
# sharing (scripts/yohaku-screencast is Python with GObject, behind the session's own xdg-desktop-portal; the
# GNOME portal takes the rest), and GTK apps miss the session's look (dconf). install.sh installs them itself.
# A first column starting with / is a file, py: a Python module.
required=(
  "niri          niri               niri               niri               niri"
  "qs            quickshell         quickshell         quickshell         -"
  "wpctl         wireplumber        wireplumber        wireplumber        wireplumber"
  "pw-play       pipewire-audio     pipewire-utils     pipewire-tools     pipewire-bin"
  "playerctl     playerctl          playerctl          playerctl          playerctl"
  "wl-copy       wl-clipboard       wl-clipboard       wl-clipboard       wl-clipboard"
  "notify-send   libnotify          libnotify          libnotify-tools    libnotify-bin"
  "nmcli         networkmanager     NetworkManager     NetworkManager     network-manager"
  "xdg-mime      xdg-utils          xdg-utils          xdg-utils          xdg-utils"
  "fc-list       fontconfig         fontconfig         fontconfig         fontconfig"
  "qt6ct         qt6ct              qt6ct              qt6ct              qt6ct"
  "python3       python             python3            python3            python3"
  "py:gi         python-gobject     python3-gobject    python3-gobject    python3-gi"
  "dconf         dconf              dconf              dconf              dconf-cli"
  "/usr/share/dbus-1/services/org.freedesktop.portal.Desktop.service xdg-desktop-portal xdg-desktop-portal xdg-desktop-portal xdg-desktop-portal"
  "/usr/share/xdg-desktop-portal/portals/gnome.portal xdg-desktop-portal-gnome xdg-desktop-portal-gnome xdg-desktop-portal-gnome xdg-desktop-portal-gnome"
)
# Recommended: a part of Settings or the bar needs them, and says so when they are missing.
optional=(
  "kitty               kitty                 kitty                 kitty                 kitty                 the default terminal (Settings → Default apps picks another)"
  "xwayland-satellite  xwayland-satellite    xwayland-satellite    xwayland-satellite    -                     X11 apps and games (niri starts it when it is installed)"
  "/usr/share/xdg-desktop-portal/portals/gtk.portal xdg-desktop-portal-gtk xdg-desktop-portal-gtk xdg-desktop-portal-gtk xdg-desktop-portal-gtk the file chooser and settings for apps where the GNOME portal has none"
  "easyeffects         easyeffects           easyeffects           easyeffects           easyeffects           the equaliser in the mixer and the player"
  "pactl               libpulse              pulseaudio-utils      pulseaudio-utils      pulseaudio-utils      recordings with sound"
  "/usr/share/dbus-1/system-services/org.freedesktop.Accounts.service accountsservice accountsservice accountsservice accountsservice the account picture"
  "lspci               pciutils              pciutils              pciutils              pciutils              Settings → About: the graphics card"
  "checkupdates        pacman-contrib        -                     -                     -                     updates waiting on the bar; Settings → Storage: clearing old packages"
  "cava                cava                  cava                  cava                  cava                  the player's spectrum"
  "bluetoothctl        bluez-utils           bluez                 bluez                 bluez                 Bluetooth"
  "brightnessctl       brightnessctl         brightnessctl         brightnessctl         brightnessctl         laptop screen brightness"
  "ddcutil             ddcutil               ddcutil               ddcutil               ddcutil               monitor brightness over DDC/CI"
  "powerprofilesctl    power-profiles-daemon power-profiles-daemon power-profiles-daemon power-profiles-daemon power profiles"
  "zenity              zenity                zenity                zenity                zenity                file pickers (account picture, import, a game added by hand)"
  "magick              imagemagick           ImageMagick           ImageMagick           imagemagick           account picture"
  "py:numpy            python-numpy  python3-numpy  python3-numpy  python3-numpy a picture as the wallpaper (dots and ascii styles)"
  "wlsunset            wlsunset              wlsunset              wlsunset              wlsunset              night light"
  "fprintd-list        fprintd               fprintd               fprintd               fprintd               fingerprint on the lock screen"
  "nm-connection-editor network-manager-applet nm-connection-editor NetworkManager-connection-editor network-manager-gnome VPN, DNS, static addresses"
  "wl-mirror           wl-mirror             -                     -                     -                     mirroring a screen"
  "grim                grim                  grim                  grim                  grim                  screenshots (Super Shift S, Print)"
  "tesseract           tesseract-data-eng    tesseract             tesseract             tesseract-ocr         the text on screenshots (Text mode, hide private)"
  "trans               translate-shell       translate-shell       translate-shell       translate-shell       translating text from screenshots"
  "wf-recorder         wf-recorder           wf-recorder           wf-recorder           wf-recorder           screen recording (gpu-screen-recorder, if installed, is used first)"
  "gpu-screen-recorder gpu-screen-recorder   -                     -                     -                     screen recording from the GPU, next to no CPU (used first when installed)"
  "ffmpeg              ffmpeg                ffmpeg                ffmpeg                ffmpeg                recordings: pausing, the thumbnail's picture"
  "py:PIL              python-pillow python3-pillow python3-Pillow python3-pil a picture as the wallpaper, the chooser's thumbnails, better text reading on screenshots, games' pictures"
  "py:evdev            python-evdev  python3-evdev  python3-evdev  python3-evdev Super alone opens the start panel (and the input group)"
  "py:vdf              python-vdf    python3-vdf    -              python3-vdf   Settings → Games: Proton and launch options in Steam's files"
  "gamemoderun         gamemode              gamemode              gamemode              gamemode              Settings → Games: GameMode"
  "mangohud            mangohud              mangohud              mangohud              mangohud              Settings → Games: the performance overlay"
  "gamescope           gamescope             gamescope             gamescope             -                     Settings → Games: gamescope"
  "umu-run             umu-launcher          -                     umu-launcher          -                     Settings → Games: Windows games added by hand run in Proton"
  "wine                wine                  wine                  wine                  wine                  Settings → Games: Windows games added by hand, without Proton"
  "winetricks          winetricks            winetricks            winetricks            winetricks            Settings → Games: Winetricks for a game's prefix"
  "protontricks        protontricks          protontricks          -                     protontricks          Settings → Games: Winetricks for a Steam game's prefix"
  "ncdu                ncdu                  ncdu                  ncdu                  ncdu                  Settings → Storage: what takes the space (ncdu 2)"
  "fclones             fclones               -                     -                     -                     Settings → Storage: finding copies of the same file"
  "voxtype             -                     -                     -                     -                     dictation, Super D (voxtype.io; Arch: voxtype-bin from the AUR)"
  "wtype               wtype                 wtype                 wtype                 wtype                 dictation: typing the words into the window; the clipboard: pasting"
)
# Looks: GTK 3 theme the session recolours, and the cursor Yohaku is drawn with. Checked as files.
looks=(
  "/usr/share/themes/adw-gtk3-dark  adw-gtk3            adw-gtk3-theme     adw-gtk3           adw-gtk3           GTK 3 apps in the Yohaku look"
  "/usr/share/icons/phinger-cursors-light phinger-cursors -              -                  -                  the cursor (Settings → Mouse picks another)"
)

distro=other
if command -v pacman >/dev/null; then distro=arch
elif command -v dnf >/dev/null; then distro=fedora
elif command -v zypper >/dev/null; then distro=opensuse
elif command -v apt-get >/dev/null; then distro=debian; fi
col() { case $distro in arch) echo "$2";; fedora) echo "$3";; opensuse) echo "$4";; debian) echo "$5";; *) echo "-";; esac; }

missing_pkgs=() req_pkgs=() opt_pkgs=() missing_req=0
check() { # list kind
  local -n list=$1; local kind=$2 line
  for line in "${list[@]}"; do
    # shellcheck disable=SC2086
    set -- $line
    local what=$1 pkg; pkg=$(col "$@")
    local why=""; [ $# -gt 5 ] && why=$(echo "$line" | awk '{for (i=6;i<=NF;i++) printf "%s ", $i}')
    if [ "${what:0:3}" = py: ]; then python3 -c "import ${what#py:}" 2>/dev/null && continue     # a Python module
    elif [ "${what:0:1}" = / ]; then [ -e "$what" ] || [ -e "$HOME/.local/share/${what#/usr/share/}" ] && continue
    else command -v "$what" >/dev/null 2>&1 && continue; fi
    if [ "$kind" = required ]; then note "missing: $what${pkg:+ ($pkg)}"; missing_req=1
    else note "not installed: $what — ${why% }"; fi
    [ "$pkg" = - ] && continue
    missing_pkgs+=("$pkg")
    if [ "$kind" = required ]; then req_pkgs+=("$pkg"); else opt_pkgs+=("$pkg"); fi
  done
}

say "Checking ($distro)"
check required required
check optional optional
check looks optional
if command -v niri >/dev/null; then
  v=$(niri --version | grep -oE '[0-9]+\.[0-9]+' | head -1)
  [ "$(printf '%s\n25.08\n' "$v" | sort -V | head -1)" = 25.08 ] || { note "niri $v is too old: Yohaku needs 25.08 or newer"; missing_req=1; }
fi
if command -v qs >/dev/null; then
  v=$(qs --version | grep -oE '[0-9]+\.[0-9]+' | head -1)
  [ "$(printf '%s\n0.3\n' "$v" | sort -V | head -1)" = 0.3 ] || { note "Quickshell $v is too old: Yohaku needs 0.3 or newer"; missing_req=1; }
fi
# wtype before 0.5 loses letters of typed dictation (scripts/yohaku-wtype-version says why). The Arch repos
# still carry 0.4, so there the AUR's wtype-git (built from wtype's own source) takes its place.
aur=$(command -v paru || command -v yay || true)
old_wtype=0 wtype_git=0
v=$("$YOHAKU/scripts/yohaku-wtype-version")
[ -n "$v" ] && [ "$(printf '%s\n0.5\n' "$v" | sort -V | head -1)" != 0.5 ] && old_wtype=1
[ $distro = arch ] && { [ $old_wtype = 1 ] || ! command -v wtype >/dev/null; } && wtype_git=1
if [ $old_wtype = 1 ]; then
  note "wtype $v loses letters of typed dictation (Russian and other non-Latin text, in Chromium and Electron apps):"
  if [ $wtype_git = 1 ]; then note "  the AUR's wtype-git is 0.5 and takes its place"
  else note "  use 0.5 or newer (https://github.com/atx/wtype), or set Settings → Dictation → The words arrive to Pasted"; fi
fi
[ ${#missing_pkgs[@]} -eq 0 ] && [ $missing_req = 0 ] && [ $old_wtype = 0 ] && note "everything is here"
if [ $distro = arch ] && printf '%s\n' "${missing_pkgs[@]}" | grep -qx 'phinger-cursors\|wl-mirror'; then
  note "(phinger-cursors and wl-mirror come from the AUR: paru -S phinger-cursors wl-mirror)"
fi
case $distro in
  fedora) printf '%s\n' "${missing_pkgs[@]}" | grep -qx quickshell && note "(Quickshell on Fedora: sudo dnf copr enable errornointernet/quickshell)" ;;
  debian) command -v qs >/dev/null || note "(Quickshell is not packaged for Debian/Ubuntu: build it from https://quickshell.org/docs/guide/install-setup/)" ;;
esac

pkg_install() { # names… → this distro's install command (nothing where install.sh knows none)
  case $distro in
    arch) echo "sudo pacman -S --needed $*" ;; fedora) echo "sudo dnf install $*" ;;
    opensuse) echo "sudo zypper install $*" ;; debian) echo "sudo apt-get install $*" ;;
  esac
}
# What the session needs is installed right away; the recommended packages only with --deps.
req=$(printf '%s\n' "${req_pkgs[@]}" | sort -u | tr '\n' ' ')
cmd=$(pkg_install $req)
if [ -n "${req// }" ] && [ -n "$cmd" ]; then
  if [ $mode = install ]; then
    say "Installing what Yohaku needs"
    # Quickshell on Fedora comes from a COPR
    [ $distro = fedora ] && [[ " $req " == *" quickshell "* ]] && { sudo dnf copr enable -y errornointernet/quickshell || true; }
    $cmd || true
    say "Checking again"; missing_req=0 req_pkgs=()
    check required required
    [ $missing_req = 0 ] && note "everything the session needs is here"
  else note "to install what is needed: $cmd"; fi
fi
skip='phinger-cursors\|wl-mirror'; [ $wtype_git = 1 ] && [ -n "$aur" ] && skip="$skip\\|wtype"   # wtype-git below
opt=$(printf '%s\n' "${opt_pkgs[@]}" | { grep -vx "$skip" || true; } | sort -u | tr '\n' ' ')
cmd=$(pkg_install $opt)
if [ -n "${opt// }" ] && [ -n "$cmd" ]; then
  if [ $deps = 1 ] && [ $mode = install ]; then say "Installing the recommended packages"; $cmd || true
  else note "recommended, for parts of Settings: $cmd (or ./install.sh --deps)"; fi
fi
if [ $wtype_git = 1 ]; then
  if [ -n "$aur" ] && [ $deps = 1 ] && [ $mode = install ]; then
    say "Installing wtype-git from the AUR (wtype 0.5; the repos have 0.4)"; "$aur" -S --needed wtype-git || true
  elif [ -n "$aur" ]; then note "to install wtype 0.5: $(basename "$aur") -S wtype-git (or ./install.sh --deps)"
  else note "wtype 0.5 is wtype-git in the AUR: install an AUR helper (paru, yay), then paru -S wtype-git"; fi
fi
[ $mode = check ] && exit $missing_req
if [ $missing_req = 1 ] && ! { command -v niri >/dev/null && command -v qs >/dev/null; }; then
  echo; echo "niri and Quickshell are needed before Yohaku can be installed."; exit 1
fi

# ── install for this user ──────────────────────────────────────────────────────────────────────────
say "Installing from $YOHAKU"
mkdir -p "$BIN" "$UNITS" "$STATE"
ln -sfn "$YOHAKU/bin/yohaku" "$BIN/yohaku"; note "$BIN/yohaku"
case ":$PATH:" in *":$BIN:"*) ;; *) note "($BIN is not on your PATH: the session does not need it, your terminal does for \`yohaku\`)";; esac
sed "s|@YOHAKU@|$YOHAKU|g" "$YOHAKU/session/yohaku.service.in" > "$UNITS/yohaku.service"; note "$UNITS/yohaku.service"
# the session's environment for what D-Bus and the portal start (session/session-env)
for u in "${ACTIVATED[@]}"; do
  mkdir -p "$UNITS/$u.service.d"; cp "$YOHAKU/session/activated-env.conf" "$UNITS/$u.service.d/yohaku.conf"
done
note "$UNITS/{$(IFS=,; echo "${ACTIVATED[*]}")}.service.d/yohaku.conf"
# password prompts: the shell is the session's polkit agent (shell/auth), and polkitd lets one agent hold a
# session, so the units of other agents (session/no-agent.conf) do not start while a Yohaku session runs
qml=""
for q in qtpaths6 /usr/lib/qt6/bin/qtpaths6 qtpaths; do command -v "$q" >/dev/null && qml=$("$q" --query QT_INSTALL_QML 2>/dev/null) && break; done
if [ -d "${qml:-/usr/lib/qt6/qml}/Quickshell/Services/Polkit" ]; then
  agents=()
  while read -r u _; do
    case $u in yohaku*|*@*) ;; *.service) agents+=("${u%.service}") ;; esac
  done < <(systemctl --user list-unit-files --no-legend --type=service '*polkit*' '*policykit*' 2>/dev/null)
  for u in "${agents[@]}"; do
    mkdir -p "$UNITS/$u.service.d"; cp "$YOHAKU/session/no-agent.conf" "$UNITS/$u.service.d/yohaku-agent.conf"
  done
  [ ${#agents[@]} = 0 ] || note "$UNITS/{$(IFS=,; echo "${agents[*]}")}.service.d/yohaku-agent.conf (they wait outside Yohaku)"
else
  note "this Quickshell has no Polkit module: password prompts stay with your usual polkit agent"
fi
systemctl --user daemon-reload
# screen sharing: the session's ScreenCast portal is started by D-Bus when the session's portal asks for it
# (session/sync-config-home names it only for the Yohaku session; other desktops never ask for it)
DBUS_SERVICES=${XDG_DATA_HOME:-$HOME/.local/share}/dbus-1/services
mkdir -p "$DBUS_SERVICES"
printf '[D-BUS Service]\nName=org.freedesktop.impl.portal.desktop.yohaku\nExec=%s/scripts/yohaku-screencast\n' "$YOHAKU" \
  > "$DBUS_SERVICES/org.freedesktop.impl.portal.desktop.yohaku.service"
note "$DBUS_SERVICES/org.freedesktop.impl.portal.desktop.yohaku.service"
[ -s "$STATE/niri.kdl" ] || cp "$YOHAKU/niri/settings-default.kdl" "$STATE/niri.kdl"
chmod +x "$YOHAKU/bin/yohaku" "$YOHAKU/scripts/yohaku-screencast" "$YOHAKU/session/yohaku-session" "$YOHAKU/session/sync-config-home" "$YOHAKU/session/session-env"
"$YOHAKU/session/sync-config-home" "$STATE/config" >/dev/null && note "$STATE/config (the session's own config home)"
niri validate -c "$YOHAKU/niri/config.kdl" >/dev/null 2>&1 || note "niri says the config is not valid: niri validate -c $YOHAKU/niri/config.kdl"

if [ $session = 1 ]; then
  tmp=$(mktemp); sed "s|@YOHAKU@|$YOHAKU|g" "$YOHAKU/session/yohaku.desktop.in" > "$tmp"
  if cmp -s "$tmp" "$SESSIONS/yohaku.desktop" 2>/dev/null; then note "$SESSIONS/yohaku.desktop (already there)"
  else say "Adding Yohaku to the login screen (sudo)"; sudo install -Dm644 "$tmp" "$SESSIONS/yohaku.desktop" && note "$SESSIONS/yohaku.desktop"; fi
  rm -f "$tmp"
fi

echo
say "Done."
note "Log out and pick Yohaku on the login screen. Super+Space opens the launcher, Super+S Settings,"
note "Super+/ every shortcut. To try it first in a window on your current niri desktop: dev/nested.sh window"
