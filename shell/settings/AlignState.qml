import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services

// Under "Time lyrics from the audio": whether its tools are installed (scripts/setup-align.sh), and a way
// to install them in a terminal.
Item {
    id: root
    readonly property string py: Quickshell.env("HOME") + "/.local/share/yohaku/align/bin/python"
    readonly property string setup: Quickshell.shellDir + "/../scripts/setup-align.sh"
    property bool ready: false
    property bool checked: false
    width: parent ? parent.width : 0
    implicitHeight: Theme.px(46)
    Process { id: check; running: true; command: ["test", "-x", root.py]; onExited: code => { root.ready = code === 0; root.checked = true; } }

    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - btn.width - Theme.px(24); wrapMode: Text.WordWrap
        text: !root.checked ? "" : root.ready ? "Installed. It runs on the GPU for a few seconds after a track."
            : "Not installed yet: about 6.7 GB (torch, the voice separator, the aligner)."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }
    TextButton {
        id: btn
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        visible: root.checked && !root.ready
        text: "Install in a terminal"
        onClicked: Niri.spawn(Prefs.termArgv(["sh", "-c", 'sh "$0"; printf "\\nPress Enter to close. "; read _', root.setup]))
    }
    // after the install, notice it without a restart (a cheap test every few seconds, only while not ready)
    Timer { running: root.checked && !root.ready; interval: 5000; repeat: true; onTriggered: check.running = true }
}
