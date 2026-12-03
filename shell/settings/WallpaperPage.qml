pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services
import qs.wallpaper

// The Wallpaper page: what it is now, a picture to make it from, and how. Any change remakes it (services/Wall,
// half a second after the last one) and the new one fades in; Ctrl Z works as anywhere. Super+W chooses among
// the pictures of a folder (walls/Walls.qml); which folder is chosen here.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: Theme.px(26)

    readonly property string error: Wall.error
    readonly property bool making: Wall.making
    readonly property size target: Wall.target

    Process {
        id: chooser
        onRunningChanged: Ui.picking = running
        command: ["zenity", "--file-selection", "--title=Choose a picture",
                  "--file-filter=Pictures | *.png *.jpg *.jpeg *.webp *.avif *.bmp *.tif *.tiff *.gif", "--file-filter=All files | *"]
        // a picture chosen while the eye is up is wanted on the desktop: drawn in dots
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) Edits.setMany(Prefs.wallEye ? { wallSource: p, wallMode: "dots" } : { wallSource: p }, "Picture"); } }
    }
    Process {
        id: folderChooser
        onRunningChanged: Ui.picking = running
        command: ["zenity", "--file-selection", "--directory", "--title=The folder Super+W chooses from", "--filename=" + Wall.folder + "/"]
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) Edits.set("wallDir", p, "Folder"); } }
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
            // the live eye, alive here too: it follows the pointer over the preview and blinks at a click
            Loader {
                anchors.fill: parent; anchors.margins: 1
                active: Prefs.wallEye
                sourceComponent: Eye {
                    id: small
                    alive: true
                    dpr: small.Window.window ? small.Window.window.devicePixelRatio : 1
                    pitch: 3
                    hasTarget: look.hovered
                    target: look.point.position
                    HoverHandler { id: look }
                    TapHandler { onTapped: small.blink() }
                }
            }
            Image {
                anchors.fill: parent; anchors.margins: 1
                visible: !Prefs.wallEye
                source: Prefs.wallEye ? "" : Prefs.wallUrl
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
                opacity: prevHit.containsMouse && !root.making && !Prefs.wallEye ? 0.8 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                Row {
                    anchors.centerIn: parent; spacing: Theme.px(10)
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "image"; size: 16; color: Theme.ink }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: "Choose a picture"; color: Theme.ink }
                }
            }
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: prevHit.containsMouse ? Theme.ink2 : Theme.ink4
                Behavior on border.color { ColorAnimation { duration: Theme.mFast } } }
            MouseArea { id: prevHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; enabled: !chooser.running && !Prefs.wallEye; onClicked: chooser.running = true }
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
            // the folder of the chooser on Super+W
            Item { width: 1; height: Theme.px(14) }
            Label { text: "Folder" }
            Text {
                width: parent.width
                text: Wall.folder.replace(Quickshell.env("HOME"), "~")
                color: Theme.ink2; font.family: Theme.fMono; font.pixelSize: Theme.px(11); elide: Text.ElideMiddle
            }
            Text {
                width: parent.width; wrapMode: Text.WordWrap
                text: Ui.modKey + " W chooses among its pictures"
                color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
            }
            Item { width: 1; height: Theme.px(2) }
            Row {
                spacing: Theme.px(10)
                TextButton { text: "Folder…"; quiet: true; enabled: !folderChooser.running; onClicked: folderChooser.running = true }
                TextButton { text: "Open"; quiet: true; onClicked: { Ui.settings = false; Ui.show("walls"); } }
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
            { t: "seg", key: "wallMode", title: "Drawn as", sub: "The eye is ours and alive: it watches the pointer and blinks at a click on the desktop. Dots and letters are a picture in bone ink; a photo stays as it is",
              opts: [["eye", "Eye"], ["dots", "Dots"], ["ascii", "Letters"], ["photo", "Photo"]] },
            { t: "seg", key: "wallPlace", title: "Placement", sub: "On one side leaves an empty margin on the other",
              opts: [["right", "Right"], ["left", "Left"], ["fill", "Fill"], ["fit", "Fit"]], when: P => P.wallMode !== "photo" && P.wallMode !== "eye" },
            { t: "slider", key: "wallInk", title: "Ink", sub: "How bright the dots or letters are", min: 0.2, max: 1, step: 0.02,
              fmt: v => Math.round(v * 100) + "%", when: P => P.wallMode !== "photo" },
            { t: "seg", key: "wallInvert", title: "Negative", sub: "Auto turns bright pictures over, so black stays the ground",
              opts: [["auto", "Auto"], ["on", "On"], ["off", "Off"]], when: P => P.wallMode !== "photo" && P.wallMode !== "eye" },
            { t: "note", title: "Choose a picture first: the bundled wallpaper is made already.", when: P => !P.wallSource && P.wallMode !== "eye" },
        ] })
    }
}
