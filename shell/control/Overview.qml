pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.Notifications
import qs
import qs.components
import qs.services

// The control centre's one column: date · toggles · sound · now playing · system · notifications · power.
Column {
    id: root
    signal openPage(string name)

    readonly property var bt: Bluetooth.defaultAdapter
    readonly property var btConnected: bt ? bt.devices.values.filter(d => d.connected) : []

    Component.onCompleted: { Sys.watch(); Media.watch(); }
    // the opening is over: a list refilled later (a notification closed) is there at once
    property bool settled: false
    Timer { running: true; interval: 1000; onTriggered: root.settled = true }
    Component.onDestruction: { Sys.unwatch(); Media.unwatch(); }

    // ── header
    Item {
        width: parent.width; height: Theme.px(60)
        // the date types itself as the panel drops (components/TypeOn, the OSD's way)
        TypeOn {
            x: Theme.px(22); anchors.verticalCenter: parent.verticalCenter
            to: Qt.locale("en_GB").toString(Time.now, "dddd, d MMMM")
            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(22), italic: true, weight: Font.Light, variableAxes: { "wght": 300, "opsz": 24 } })
            caret: true; delay: 40; step: 36
        }
        IconButton {
            anchors { right: parent.right; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
            name: "settings"; color: Theme.ink3
            onClicked: Ui.showSettings("")
        }
    }

    // ── toggles, 2×2 sharing hairlines
    Item {
        width: parent.width; height: grid.height + 1
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Grid {
            id: grid
            y: 1; columns: 2; width: parent.width
            Tile {
                width: grid.width / 2
                icon: Net.icon; name: "Network"; detail: Net.summary
                hasPage: true
                onToggled: { if (Net.wifi) Net.setWifi(!Net.wifiOn); else root.openPage("network"); }
                onOpenPage: root.openPage("network")
            }
            Tile {
                width: grid.width / 2
                icon: "bluetooth"; name: "Bluetooth"
                on: !!root.bt && root.bt.enabled
                detail: !root.bt ? "No adapter" : !root.bt.enabled ? "Off"
                    : root.btConnected.length ? root.btConnected.map(d => d.name).join(", ") : "On"
                hasPage: !!root.bt
                onToggled: if (root.bt) { const on = !root.bt.enabled; Ui.act("bluetooth " + on, () => root.bt.enabled = on); }
                onOpenPage: root.openPage("bluetooth")
            }
            Tile {
                width: grid.width / 2
                icon: Notifs.dnd ? "bell-off" : "bell"; name: "Do not disturb"
                on: Notifs.dnd
                detail: Notifs.dnd ? (Notifs.held > 0 ? Notifs.held + " held" : "On") : "Off"
                onToggled: Prefs.dnd = !Prefs.dnd
            }
            Tile {
                width: grid.width / 2
                icon: NightLight.active ? "moon" : "sunset"; name: "Night light"
                on: NightLight.on
                detail: NightLight.state
                onToggled: NightLight.toggle()
            }
        }
        // the shared hairlines of the grid
        Rectangle { x: grid.width / 2; y: 1; width: 1; height: grid.height; color: Theme.ink4 }
        Rectangle { y: 1 + grid.height / 2; width: parent.width; height: 1; color: Theme.ink4 }
        Rectangle { y: grid.height; width: parent.width; height: 1; color: Theme.ink4 }
    }

    // ── sound
    Column {
        width: parent.width
        topPadding: Theme.px(18); bottomPadding: Theme.px(16)
        spacing: Theme.px(14)
        LevelRow {
            icon: Audio.muted ? "volume-x" : "volume-2"
            value: Audio.volume; dim: Audio.muted; enabled: Audio.ready
            device: Audio.device || "No output"
            onIconClicked: Audio.setMuted(!Audio.muted)
            onMoved: v => Audio.setVolume(v)
            onDeviceClicked: root.openPage("sound")
        }
        LevelRow {
            icon: Audio.micMuted ? "mic-off" : "mic"
            value: Audio.micReady ? Audio.source.audio.volume : 0; dim: Audio.micMuted; enabled: Audio.micReady
            device: Audio.micDevice || "No microphone"
            onIconClicked: Audio.setMicMuted(!Audio.micMuted)
            onMoved: v => Audio.setMicVolume(v)
            onDeviceClicked: root.openPage("sound")
        }
    }

    // ── now playing (only when there is a track)
    Item {
        visible: Media.has
        width: parent.width; height: visible ? Theme.px(80 + 36) : 0
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Cover {
            x: Theme.px(22); y: Theme.px(18)
            width: Theme.px(80); height: width
            source: Media.artUrl
            dotSize: Theme.px(2); gap: Theme.px(1); texels: 27   // one texel per dot
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ui.show("player") }
        }
        Column {
            x: Theme.px(22 + 80 + 18); y: Theme.px(18)
            width: parent.width - x - Theme.px(22)
            Text {
                width: parent.width; elide: Text.ElideRight
                text: Media.title; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14); font.weight: Font.Medium
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Ui.show("player") }
            }
            Text {
                topPadding: Theme.px(3)
                width: parent.width; elide: Text.ElideRight
                text: [Media.artist, Media.album].filter(s => s).join(" · ")
                color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
            }
            Row {
                topPadding: Theme.px(12)
                width: parent.width; spacing: Theme.px(10)
                Text { anchors.verticalCenter: prog.verticalCenter; text: Media.fmt(Media.position); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11) }
                Slider {
                    id: prog
                    width: parent.width - Theme.px(10) * 2 - Theme.px(32) * 2
                    value: Media.length > 0 ? Media.position / Media.length : 0
                    onReleased: v => Media.seek(v * Media.length)
                }
                Text { anchors.verticalCenter: prog.verticalCenter; text: Media.fmt(Media.length); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11) }
            }
            Row {
                topPadding: Theme.px(10)
                spacing: Theme.px(22)
                IconButton { name: "skip-back"; onClicked: Media.previous() }
                IconButton { name: Media.playing ? "pause" : "play"; color: Theme.ink; onClicked: Media.toggle() }
                IconButton { name: "skip-forward"; onClicked: Media.next() }
            }
        }
    }

    // ── system
    Item {
        width: parent.width; height: Theme.px(18 + 52 + 18)
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Row {
            x: Theme.px(22); y: Theme.px(18)
            width: parent.width - Theme.px(44)
            Repeater {
                model: [
                    { num: Math.round(Sys.cpu * 100), unit: "%", cap: "Processor", v: Sys.cpu, key: "cpu" },
                    { num: Math.round(Sys.mem * 100), unit: "%", cap: "Memory", v: Sys.mem, key: "mem" },
                    { num: Sys.gpuTemp < 0 ? "—" : Sys.gpuTemp, unit: Sys.gpuTemp < 0 ? "" : "°", cap: "Graphics", v: Math.max(0, Sys.gpuTemp) / 100, key: "gpu" },
                    { num: Math.round(Sys.disk * 100), unit: "%", cap: "Disk", v: Sys.disk, key: "disk" }
                ]
                Item {
                    id: stat
                    required property var modelData
                    required property int index
                    width: parent.width / 4; height: Theme.px(52)
                    // a click: the Load panel at this page (load/Load.qml)
                    Rectangle {
                        x: stat.index > 0 ? 1 : -Theme.px(8); y: -Theme.px(6)
                        width: parent.width - x + (stat.index < 3 ? 0 : Theme.px(8)); height: parent.height + Theme.px(12)
                        color: statHit.pressed ? Theme.press : Theme.hover; opacity: statHit.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                    }
                    MouseArea {
                        id: statHit
                        anchors.fill: parent; anchors.topMargin: -Theme.px(6); anchors.bottomMargin: -Theme.px(6)
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { Ui.load = stat.modelData.key; Ui.show("load"); }
                    }
                    Rectangle { visible: stat.index > 0; width: 1; height: parent.height; color: Theme.ink4 }
                    Column {
                        x: stat.index > 0 ? Theme.px(14) : 0
                        width: parent.width - x - Theme.px(14)
                        Row {
                            Text { text: stat.modelData.num; color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(22); font.weight: Font.Light }
                            Text { anchors.baseline: parent.children[0].baseline; leftPadding: 2; text: stat.modelData.unit; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tSmall }
                        }
                        Text { topPadding: Theme.px(8); text: stat.modelData.cap; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
                        Item {
                            width: parent.width; height: Theme.px(11)
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
                            Rectangle {
                                anchors.bottom: parent.bottom; height: 1; color: Theme.ink2
                                width: parent.width * Math.max(0, Math.min(1, stat.modelData.v))
                                Behavior on width { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── notifications
    Column {
        width: parent.width
        bottomPadding: Theme.px(10)
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Item {
            width: parent.width; height: Theme.px(44)
            TypeOn { label: true; x: Theme.px(22); y: Theme.px(20); to: "Notifications"; delay: 260; step: 26 }
            TypeOn {
                label: true
                visible: Notifs.history.length > 0
                anchors { right: parent.right; rightMargin: Theme.px(22) } y: Theme.px(20)
                to: "Clear"; delay: 420; step: 30
                color: clearHit.containsMouse ? Theme.ink : Theme.ink2
                MouseArea { id: clearHit; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.clear() }
            }
        }
        Item {
            visible: Notifs.history.length === 0
            width: parent.width; height: nothing.height + Theme.px(2 + 12)
            TypeOn {
                id: nothing
                x: Theme.px(22); y: Theme.px(2)
                to: "Nothing new."; delay: 380; step: 34
                color: Theme.ink3; font: Qt.font({ family: Theme.fDisplay, italic: true, pixelSize: Theme.px(15) })
            }
        }
        Repeater {
            // newest first, at most five
            model: Notifs.history.slice(-5).reverse()
            Item {
                id: nt
                required property var modelData
                required property int index
                readonly property var defaultAction: Array.from(modelData.actions).find(a => a.identifier === "default")
                width: root.width; height: Theme.px(62)
                Arrive { on: !root.settled; delay: 360 + nt.index * 50 }
                Rectangle { anchors.fill: parent; color: Theme.hover; opacity: ntHit.containsMouse ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                Rectangle { visible: nt.index > 0; x: Theme.px(22); width: parent.width - Theme.px(44); height: 1; color: Theme.ink5 }
                MouseArea {
                    id: ntHit
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: nt.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (nt.defaultAction) { nt.defaultAction.invoke(); Ui.close(); }
                }
                Row {
                    x: Theme.px(22); y: Theme.px(12)
                    width: parent.width - Theme.px(44) - when.width - Theme.px(12)
                    spacing: Theme.px(8)
                    Text {
                        width: Math.min(implicitWidth, parent.width - src.implicitWidth - Theme.px(8))
                        elide: Text.ElideRight
                        text: nt.modelData.summary
                        color: nt.modelData.urgency === NotificationUrgency.Critical ? Theme.signal : Theme.ink
                        font.family: Theme.fUi; font.pixelSize: Theme.px(13); font.weight: Font.Medium
                    }
                    Text { id: src; text: nt.modelData.appName; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
                }
                Text {
                    id: when
                    anchors { right: parent.right; rightMargin: Theme.px(22) } y: Theme.px(13)
                    text: Notifs.ago(nt.modelData.id, Time.now.getTime())
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11)
                }
                Text {
                    x: Theme.px(22); y: Theme.px(33)
                    width: parent.width - Theme.px(44 + 20)
                    elide: Text.ElideRight; maximumLineCount: 1
                    text: nt.modelData.body.replace(/\s+/g, " ")
                    textFormat: Text.PlainText
                    color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                }
                Text {
                    anchors { right: parent.right; rightMargin: Theme.px(20) } y: Theme.px(32)
                    visible: ntHit.containsMouse || xHit.containsMouse
                    text: "×"; color: xHit.containsMouse ? Theme.ink : Theme.ink3
                    font.family: Theme.fMono; font.pixelSize: Theme.px(15)
                    MouseArea { id: xHit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Notifs.dismiss(nt.modelData.id) }
                }
            }
        }
    }

    // ── footer: uptime, power. Everything but lock asks twice.
    Power { width: parent.width }
}
