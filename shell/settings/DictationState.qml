import QtQuick
import Quickshell
import qs
import qs.services

// The top of Settings → Dictation: what Voxtype is doing now, in one line, and the one thing to do about it
// (install it, set up its service, look at its own check). A refused change is said here too.
Item {
    id: root
    readonly property var vox: Dictation
    width: parent ? parent.width : 0
    implicitHeight: Math.max(Theme.px(52), col.implicitHeight + Theme.px(24))
    Component.onCompleted: { vox.need("svc"); vox.need("info"); vox.need("cfg"); }

    // the model and where it runs, as the daemon says (the config's until it has said)
    readonly property string model: vox.info.model || vox.cfg[(vox.cfg.engine || "whisper") + ".model"] || ""
    readonly property string where: vox.info.backend ? " · " + String(vox.info.backend).replace(/^GPU \((.*)\)$/, "GPU, $1") : ""
    readonly property string line: !vox.checked ? ""
        : !vox.has ? "Voxtype is not installed. It hears and writes on this computer, nothing is sent anywhere."
        : vox.pending ? "Applying: Voxtype starts again once you stop changing things."
        : vox.listening ? "Listening · " + vox.clock(vox.elapsed)
        : vox.busy ? "Writing what it heard…"
        : vox.up ? "Ready · " + model + where
        : !vox.svc.unit ? "Installed, but not set up to run in the background."
        : vox.svc.failed ? "Voxtype stopped with an error. Start tries again."
        : "Off. Voice typing below turns it on."
    // the one fix: install (Arch: the AUR package), set up the service, or Voxtype's own check
    readonly property var action: !vox.checked ? null
        : !vox.has ? ["Install in a terminal", () => Niri.spawn(Prefs.termArgv(["sh", "-c",
              'if command -v paru >/dev/null; then paru -S voxtype-bin; elif command -v yay >/dev/null; then yay -S voxtype-bin; '
              + 'else echo "Install Voxtype from https://voxtype.io (packages for Arch, Debian, Fedora, Nix)."; xdg-open https://voxtype.io; fi; '
              + 'printf "\\nPress Enter to close. "; read _']))]
        : vox.svc.failed && !vox.up ? ["Start", () => vox.setService(true)]
        : !vox.svc.unit && !vox.up ? ["Set up", () => Niri.spawn(Prefs.termArgv(["sh", "-c", 'voxtype setup systemd; printf "\\nPress Enter to close. "; read _']))]
        : ["Check", () => Niri.spawn(Prefs.termArgv(["sh", "-c", 'voxtype -c "$1" doctor; printf "\\nPress Enter to close. "; read _', "sh", vox.config]))]

    Column {
        id: col
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - (btn.visible ? btn.width + Theme.px(24) : 0)
        spacing: Theme.px(4)
        Text {
            width: parent.width; wrapMode: Text.WordWrap
            text: root.line
            color: root.vox.up ? Theme.ink : Theme.ink2
            font.family: Theme.fUi; font.pixelSize: Theme.px(14)
        }
        Text {
            visible: !!root.vox.error
            width: parent.width; wrapMode: Text.WordWrap
            text: root.vox.error
            color: Theme.signal
            font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
        }
    }
    TextButton {
        id: btn
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        visible: !!root.action
        text: root.action ? root.action[0] : ""
        onClicked: {
            if (!Ui.live) { console.log("dev, not done (terminal): " + text); return; }
            root.action[1]();
        }
    }
    // installed meanwhile (in that terminal): noticed without a restart, a cheap look every few seconds until then
    Timer { running: root.vox.checked && !root.vox.has; interval: 5000; repeat: true; onTriggered: root.vox.recheck() }
}
