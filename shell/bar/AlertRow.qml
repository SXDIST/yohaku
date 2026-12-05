pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// What matters right now, left of the tray: REC 02:14, Offline, the app listening to the microphone, a disk
// nearly full, updates, the battery. Each is there only while true (services/Alerts.qml) and fades in;
// warnings are in the one signal colour, the rest in ink.
Row {
    id: root
    property bool preview: false            // in Settings: the same, live, but nothing clickable
    spacing: Theme.px(18)
    readonly property bool any: rec.on || dict.on || off.on || mic.on || disk.on || upd.on || bat.on

    component Alert: Item {
        id: a
        property bool on: false
        property string icon: ""
        property string text: ""
        property bool warn: true
        property bool mono: false
        property bool square: false          // REC: a filled square instead of an icon
        property real maxText: 0             // > 0: a longer text ends in "…" (it must never reach the clock)
        signal clicked()
        visible: on || opacity > 0.01
        opacity: on ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        implicitWidth: row.implicitWidth; implicitHeight: row.implicitHeight
        Row {
            id: row
            spacing: a.text ? Theme.px(7) : 0
            Rectangle { visible: a.square; anchors.verticalCenter: parent.verticalCenter; width: Theme.px(6); height: width; color: Theme.signal
                SequentialAnimation on opacity { running: a.square && a.on && !root.preview; loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine } } }
            Icon { visible: !a.square && !!a.icon; anchors.verticalCenter: parent.verticalCenter; name: a.icon; size: 14; color: a.warn ? Theme.signal : hit.containsMouse ? Theme.ink : Theme.ink2 }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: a.text
                width: a.maxText > 0 ? Math.min(implicitWidth, a.maxText) : implicitWidth
                elide: Text.ElideRight
                color: a.warn ? Theme.signal : hit.containsMouse ? Theme.ink : Theme.ink2
                font.family: a.mono ? Theme.fMono : Theme.fUi; font.pixelSize: Theme.px(a.mono ? 11.5 : 12.5)
                font.weight: a.mono ? Font.Medium : Font.Normal
                renderType: Text.NativeRendering
            }
        }
        MouseArea { id: hit; anchors.fill: parent; anchors.margins: -6; hoverEnabled: !root.preview; enabled: !root.preview
            cursorShape: a.clicked.length ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: a.clicked() }
    }

    Alert { id: rec; on: Alerts.recording; square: true; mono: true; text: Alerts.recText; onClicked: Alerts.recClick() }
    // dictation (Voxtype): the time while it listens (a click writes it now), the mark alone while it writes
    Alert { id: dict; on: Prefs.data.barDictation && Dictation.active; icon: "mic"; warn: false; mono: true
        text: Dictation.listening ? Dictation.clock(Dictation.elapsed) : ""
        opacity: !on ? 0 : Dictation.busy ? 0.55 : 1
        onClicked: if (Dictation.listening) Dictation.stop() }
    Alert { id: off; on: Alerts.offline; icon: "wifi-off"; text: "Offline" }
    Alert { id: mic; on: Alerts.mic; icon: "mic"; text: Alerts.micApps.join(", "); maxText: Theme.px(200) }
    Alert { id: disk; on: Alerts.disk; icon: "hard-drive"; text: Alerts.diskText; onClicked: Ui.settingsAt("storage") }
    Alert { id: upd; on: Alerts.update; icon: "package"; warn: false; mono: true
        text: String(Alerts.updates); onClicked: Alerts.runUpdates() }
    Alert {
        id: bat
        on: Alerts.battery
        warn: Alerts.batteryLow; mono: true
        icon: Alerts.charging ? "battery-charging" : Alerts.batLevel > 0.75 ? "battery-full" : Alerts.batLevel > 0.4 ? "battery-medium" : Alerts.batLevel > 0.15 ? "battery-low" : "battery"
        text: Math.round(Alerts.batLevel * 100) + "%"
    }
}
