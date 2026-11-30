pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services

// The Wallpaper page: what it is now, a picture to make it from, and how. Any change remakes it (half a
// second after the last one, with scripts/yohaku-wall) and the new one fades in; Ctrl Z works as anywhere.
// Dots are stored at their grid (1280×720 for 2560×1440: 2 px dots; 4 px read as blocky pixels); the grain is the shell's layer.
// Each made wallpaper is a new file (wall-<time>.png in the state dir); the one before is deleted.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: Theme.px(26)

    readonly property string dir: Quickshell.env("HOME") + "/.local/state/yohaku"
    readonly property string script: Quickshell.shellDir + "/../scripts/yohaku-wall"
    property string error: ""
    readonly property bool making: maker.running || settle.running
    // the largest output, in pixels: what to make it for
    readonly property size target: {
        let w = 2560, h = 1440;
        for (const s of Quickshell.screens) {
            const r = s.devicePixelRatio || 1;
            if (s.width * r * s.height * r > w * h) { w = Math.round(s.width * r); h = Math.round(s.height * r); }
        }
        return Qt.size(w, h);
    }

    function make() {
        error = "";
        if (!Prefs.wallSource || Prefs.wallMode === "photo") return;
        // letters need more ink than dots to read the same: the slider's middle is each one's own default
        const ink = Math.min(1, Prefs.wallMode === "ascii" ? Prefs.wallInk * 0.9 / 0.48 : Prefs.wallInk).toFixed(3);
        const stamp = Date.now(), out = dir + "/wall-" + stamp + ".png";
        maker.out = out; maker.stamp = stamp;
        maker.command = ["sh", "-c",
            'd=$1; shift; mkdir -p "$d" && "$@" && find "$d" -maxdepth 1 -name "wall-*.png" ! -name "${0##*/}" -delete',
            out, dir, script, "-m", Prefs.wallMode, "-p", Prefs.wallPlace, "--ink", String(ink),
            "--invert", Prefs.wallInvert, "-W", String(target.width), "-H", String(target.height),
            "--grain", "0"].concat(Prefs.wallMode === "dots" ? ["--grid", "-s", "2"] : []).concat([
            Prefs.wallSource, out]);
        maker.running = true;
    }
    Timer { id: settle; interval: 500; onTriggered: root.make() }
    Connections {
        target: Prefs
        function onWallSourceChanged() { settle.restart(); }
        function onWallModeChanged() { settle.restart(); }
        function onWallPlaceChanged() { settle.restart(); }
        function onWallInkChanged() { settle.restart(); }
        function onWallInvertChanged() { settle.restart(); }
    }
    Process {
        id: maker
        property string out
        property real stamp
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code === 0) { Prefs.wallFile = out; Prefs.wallStamp = stamp % 2147483647; }
            else root.error = (err.text.trim().split("\n").pop() || "it stopped (" + code + ")").replace(/^yohaku-wall: /, "");
        }
    }
    Process {
        id: chooser
        command: ["zenity", "--file-selection", "--title=Choose a picture",
                  "--file-filter=Pictures | *.png *.jpg *.jpeg *.webp *.avif *.bmp *.tif *.tiff *.gif", "--file-filter=All files | *"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) Edits.set("wallSource", p, "Picture"); } }
    }

    // ── what it looks like now ───────────────────────────────────────────
    Item {
        width: parent.width
        height: preview.height
        Rectangle {
            id: preview
            width: Math.min(parent.width, Theme.px(640)); height: width * root.target.height / root.target.width
            color: Theme.bg; border.width: 1; border.color: Theme.ink4
            clip: true
            Image {
                anchors.fill: parent; anchors.margins: 1
                source: Prefs.wallUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; cache: false
                // shrunk ~2.0x (not exactly), nearest filtering beats against the dot grid into light and dark
                // bands that read as rectangles; mipmaps average the dots, as the eye does on the desktop
                smooth: true; mipmap: !Prefs.wallPhoto
                sourceSize: Prefs.wallPhoto ? Qt.size(Theme.px(640) * 2, Theme.px(360) * 2) : undefined
            }
            Rectangle {     // while a new one is being made
                anchors.fill: parent; color: Theme.scrim
                opacity: root.making ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
                Label { anchors.centerIn: parent; text: "Making"; color: Theme.ink }
            }
            // a click on it chooses another picture
            Rectangle {
                anchors.fill: parent; color: Theme.scrim
                opacity: prevHit.containsMouse && !root.making ? 0.8 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                Row {
                    anchors.centerIn: parent; spacing: Theme.px(10)
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "image"; size: 16; color: Theme.ink }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: "Choose a picture"; color: Theme.ink }
                }
            }
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: prevHit.containsMouse ? Theme.ink2 : Theme.ink4
                Behavior on border.color { ColorAnimation { duration: Theme.mFast } } }
            MouseArea { id: prevHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !chooser.running; onClicked: chooser.running = true }
        }
        Column {
            x: preview.width + Theme.px(32)
            width: parent.width - x
            visible: width > Theme.px(160)
            spacing: Theme.px(10)
            Label { text: "Picture" }
            Text {
                width: parent.width
                text: Prefs.wallSource ? Prefs.wallSource.split("/").pop() : "The bundled one"
                color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14); elide: Text.ElideMiddle
            }
            Text {
                width: parent.width; visible: !!Prefs.wallSource
                text: Prefs.wallSource.replace(Quickshell.env("HOME"), "~").split("/").slice(0, -1).join("/")
                color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11); elide: Text.ElideMiddle
            }
            Item { width: 1; height: Theme.px(6) }
            Row {
                spacing: Theme.px(10)
                TextButton { text: "Choose…"; enabled: !chooser.running; onClicked: chooser.running = true }
                TextButton { text: "Bundled"; quiet: true; visible: !!Prefs.wallSource
                    onClicked: { Edits.set("wallSource", "", "Picture"); Prefs.wallFile = ""; } }
            }
            Text {
                width: parent.width; visible: !!root.error; wrapMode: Text.WordWrap
                text: root.error; color: Theme.signal; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
            }
        }
    }

    // ── how it is drawn ──────────────────────────────────────────────────
    SetGroup {
        width: parent.width
        number: 1
        group: ({ title: "Style", rows: [
            { t: "seg", key: "wallMode", title: "Drawn as", sub: "Dots and letters are bone ink on black; a photo stays as it is",
              opts: [["dots", "Dots"], ["ascii", "Letters"], ["photo", "Photo"]] },
            { t: "seg", key: "wallPlace", title: "Placement", sub: "On one side leaves an empty margin on the other",
              opts: [["right", "Right"], ["left", "Left"], ["fill", "Fill"], ["fit", "Fit"]], when: P => P.wallMode !== "photo" },
            { t: "slider", key: "wallInk", title: "Ink", sub: "How bright the dots or letters are", min: 0.2, max: 1, step: 0.02,
              fmt: v => Math.round(v * 100) + "%", when: P => P.wallMode !== "photo" },
            { t: "seg", key: "wallInvert", title: "Negative", sub: "Auto turns bright pictures over, so black stays the ground",
              opts: [["auto", "Auto"], ["on", "On"], ["off", "Off"]], when: P => P.wallMode !== "photo" },
            { t: "note", title: "Choose a picture first: the bundled wallpaper is made already.", when: P => !P.wallSource },
        ] })
    }
}
