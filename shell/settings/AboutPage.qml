pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services

// About: this computer (read once when the page opens), what runs (versions, the shell's memory now),
// where its files are, and a reload.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 0

    property string niriV: ""
    property string qsV: ""
    property string rss: ""
    Process { running: true; command: ["niri", "--version"]; stdout: StdioCollector { onStreamFinished: root.niriV = text.trim().replace(/^niri /, "") } }
    Process { running: true; command: ["qs", "--version"]; stdout: StdioCollector { onStreamFinished: root.qsV = text.trim().replace(/^Quickshell /, "").replace(/\s*\(.*$/, "") } }
    // the shell's own memory, read now and every few seconds while this page is open
    FileView { id: status; path: "/proc/self/status"; blockLoading: true; printErrors: false }
    function readRss() { status.reload(); const m = status.text().match(/VmRSS:\s+(\d+)/); rss = m ? Math.round(+m[1] / 1024) + " MB" : ""; }
    Timer { running: true; repeat: true; triggeredOnStart: true; interval: 4000; onTriggered: root.readRss() }

    // this computer: one short shell run, tab-separated lines "name\tvalue"
    property var machine: []
    Process {
        running: true
        command: ["sh", "-c", `
            . /etc/os-release 2>/dev/null; printf 'System\t%s\n' "\${PRETTY_NAME:-Linux}"
            printf 'Kernel\t%s\n' "$(uname -r)"
            printf 'Processor\t%s · %s threads\n' "$(sed -n 's/^model name[^:]*: //p' /proc/cpuinfo | head -1 | sed 's/ *@.*//; s/([^)]*)//g; s/  */ /g')" "$(nproc)"
            g=$(lspci 2>/dev/null | grep -E 'VGA|3D controller' | sed 's/^[^:]*:[^:]*: //; s/^[^[]*\\[//; s/\\].*//' | paste -sd ',' | sed 's/,/, /g')
            printf 'Graphics\t%s\n' "\${g:-unknown}"
            awk '/MemTotal/ {printf "Memory\\t%.0f GB\\n", $2/1048576}' /proc/meminfo
            df -h --output=used,size / | awk 'NR==2 {u=$1; t=$2; sub(/[GMT]$/, " &B", u); sub(/[GMT]$/, " &B", t); printf "Disk\\t%s of %s used\\n", u, t}'
            printf 'Up\t%s\n' "$(uptime -p | sed 's/^up //')"`]
        stdout: StdioCollector { onStreamFinished: root.machine = Ui.demo ? [["System", "Arch Linux"], ["Kernel", "6.17.8-arch1-1"],
            ["Processor", "AMD Ryzen 7 7840U · 16 threads"], ["Graphics", "Radeon 780M"], ["Memory", "32 GB"], ["Disk", "214 GB of 953 GB used"], ["Up", "2 hours, 14 minutes"]]
            : text.split("\n").filter(l => l.indexOf("\t") > 0).map(l => l.split("\t")) }
    }

    readonly property string home: Quickshell.env("HOME")
    function tilde(p) { return p.replace(home, "~"); }

    Text {
        text: "余白"; color: Theme.ink; font.family: Theme.fCjk; font.pixelSize: Theme.px(56)
        bottomPadding: Theme.px(6)
    }
    Text {
        width: Math.min(parent.width, Theme.px(560)); wrapMode: Text.WordWrap
        text: "Yohaku: a shell for niri, made of the space around things. Bone on black, nothing that does not need to be there."
        color: Theme.ink2; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(17); lineHeight: 1.2
        bottomPadding: Theme.px(36)
    }

    SetGroup { width: parent.width; number: 1; group: ({ title: "This computer", rows: [] }); bottomPadding: Theme.px(6) }
    Repeater {
        model: root.machine
        Fact { required property var modelData; name: modelData[0]; value: modelData[1] }
    }
    Item { width: 1; height: Theme.px(30) }
    SetGroup {
        width: parent.width; number: 2
        group: ({ title: "Running", rows: [] }); bottomPadding: Theme.px(6)
    }
    Repeater {
        model: [["Shell memory", root.rss || "…"], ["niri", root.niriV || "…"], ["Quickshell", root.qsV || "…"],
                ["Mode", Ui.dev ? "Test stand (devices are not changed)" : "Session"]]
        Fact { required property var modelData; name: modelData[0]; value: modelData[1] }
    }
    Item { width: 1; height: Theme.px(30) }
    SetGroup { width: parent.width; number: 3; group: ({ title: "Files", rows: [] }); bottomPadding: Theme.px(6) }
    Repeater {
        model: [["Settings", root.tilde(Quickshell.statePath("prefs.json"))], ["niri part", root.tilde(NiriConf.path)],
                ["Shell", root.tilde(Quickshell.shellDir)]]
        Fact { required property var modelData; name: modelData[0]; value: modelData[1]; mono: true }
    }
    Text {
        visible: !!NiriConf.error
        width: parent.width; wrapMode: Text.WordWrap; topPadding: Theme.px(12)
        text: "niri did not take the last change: " + NiriConf.error
        color: Theme.signal; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }
    Item { width: 1; height: Theme.px(30) }

    // ── the computer's name, the settings as a file, updates ─────────────
    Component.onCompleted: Probe.need("host")
    property bool resetArmed: false
    Timer { id: disarm; interval: 3500; onTriggered: root.resetArmed = false }
    // every key back to its default, as one step for Ctrl Z
    function resetAll() {
        const v = {};
        for (const k in Prefs.defaults) if (typeof Prefs.defaults[k] !== "function" && k !== "objectName") v[k] = JSON.parse(JSON.stringify(Prefs.defaults[k]));
        Edits.setMany(v, "Everything reset");
    }
    // a settings file from another computer (or a backup): only keys this version knows are taken
    function importFrom(text) {
        let d = null;
        try { d = JSON.parse(text); } catch (e) { Run.error = "Import: not a Yohaku settings file"; return; }
        const v = {};
        for (const k in d) if (k in Prefs.defaults && typeof Prefs.defaults[k] !== "function") v[k] = d[k];
        if (!Object.keys(v).length) { Run.error = "Import: no Yohaku settings in that file"; return; }
        Edits.setMany(v, "Settings imported");
    }
    Process {
        id: exportPick
        onRunningChanged: Ui.picking = running
        command: ["sh", "-c", "zenity --file-selection --save --confirm-overwrite --title='Save Yohaku settings' --filename=yohaku-settings.json 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { const f = text.trim(); if (f) Run.sys(["cp", Quickshell.statePath("prefs.json"), f], "Export"); } }
    }
    Process {
        id: importPick
        onRunningChanged: Ui.picking = running
        command: ["sh", "-c", "f=$(zenity --file-selection --title='Yohaku settings to import' --file-filter='JSON | *.json' 2>/dev/null) && cat \"$f\""]
        stdout: StdioCollector { onStreamFinished: if (text.trim()) root.importFrom(text) }
    }
    SetGroup {
        width: parent.width; number: 4
        group: ({ title: "This computer's name and your settings", rows: [
            { t: "text", title: "Computer name", sub: "On the network and in Bluetooth; asks for your password", placeholder: "yohaku",
              get: (D, S) => S.host.hostname || "", set: (v, R, S) => { if (v && v !== S.host.hostname) R.sys(["hostnamectl", "set-hostname", v], "Computer name", () => S.again("host")); } },
            { t: "button", title: "Settings file", sub: "Everything set here, as one file: keep it, or take it to another computer", btns: () => [
                ["Import", () => importPick.running = true], ["Export", () => exportPick.running = true] ] },
            { t: "button", title: "Start over", sub: root.resetArmed ? "Every setting goes back to Yohaku's default. Ctrl Z brings them back" : "Every setting back to its default", btns: () => [
                [root.resetArmed ? "Sure? Click again" : "Reset everything", () => { if (!root.resetArmed) { root.resetArmed = true; disarm.restart(); } else { root.resetArmed = false; root.resetAll(); } }] ] },
            { t: "button", title: "Updates", sub: Alerts.updates > 0 ? Alerts.updates + " waiting" : "The system's packages and Flatpaks, in a terminal", btns: () => [
                ["Update now", () => Alerts.runUpdates()] ] },
        ] })
    }
    Item { width: 1; height: Theme.px(10) }
    Row {
        spacing: Theme.px(10)
        TextButton { text: "Reload shell"; onClicked: Quickshell.reload(false) }
        TextButton { text: "Open settings folder"; quiet: true; onClicked: Quickshell.execDetached(["xdg-open", Quickshell.statePath("")]) }
    }

    // a line of facts; a path copies on click ("Copied" for a moment)
    component Fact: Item {
        id: fact
        property string name
        property string value
        property bool mono: false
        property bool copied: false
        width: root.width; height: Theme.px(40)
        Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14); color: Theme.hover
            opacity: fact.mono && factHit.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
        Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
        Text { anchors.verticalCenter: parent.verticalCenter; text: fact.name; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13.5) }
        Row {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            spacing: Theme.px(10)
            Label { anchors.verticalCenter: parent.verticalCenter; visible: fact.mono && (factHit.containsMouse || fact.copied); text: fact.copied ? "Copied" : "Copy" }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, fact.width * 0.62); horizontalAlignment: Text.AlignRight; elide: Text.ElideMiddle
                text: fact.value; color: Theme.ink
                font.family: fact.mono ? Theme.fMono : Theme.fUi; font.pixelSize: Theme.px(fact.mono ? 12 : 13.5)
            }
        }
        Timer { id: uncopy; interval: 1500; onTriggered: fact.copied = false }
        MouseArea {
            id: factHit; anchors.fill: parent; enabled: fact.mono; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
            onClicked: { Quickshell.execDetached(["wl-copy", fact.value.replace(/^~/, root.home)]); fact.copied = true; uncopy.restart(); }
        }
    }
}
