pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import qs
import qs.components
import qs.services

// Bluetooth: connected, paired, nearby. The adapter searches only while this page is open.
Column {
    id: root
    signal back()
    property bool embedded: false       // a page of Settings: no back, no title of its own
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var all: adapter ? adapter.devices.values : []
    readonly property var connected: all.filter(d => d.connected)
    readonly property var paired: all.filter(d => !d.connected && (d.paired || d.bonded))
    readonly property var nearby: all.filter(d => !d.connected && !d.paired && !d.bonded && d.name && d.name !== d.address.replace(/:/g, "-"))

    // searching is harmless (and stops when the page closes), so it runs on the dev stand too
    Component.onCompleted: if (adapter && adapter.enabled) adapter.discovering = true
    Component.onDestruction: if (adapter) adapter.discovering = false
    Connections { target: root.adapter; function onEnabledChanged() { if (root.adapter.enabled) root.adapter.discovering = true; } }

    function icon(d) {
        const i = d.icon || "";
        return i.includes("headset") || i.includes("headphone") ? "headphones"
             : i.includes("keyboard") ? "keyboard" : i.includes("mouse") ? "mouse"
             : i.includes("gaming") ? "gamepad-2" : i.includes("phone") ? "smartphone"
             : i.includes("computer") ? "laptop" : i.includes("audio") || i.includes("speaker") ? "speaker"
             : i.includes("watch") ? "watch" : i.includes("printer") ? "printer" : "bluetooth";
    }
    function kind(d) {
        const i = d.icon || "";
        return i.includes("headset") || i.includes("headphone") ? "Headphones" : i.includes("keyboard") ? "Keyboard"
             : i.includes("mouse") ? "Mouse" : i.includes("gaming") ? "Controller" : i.includes("phone") ? "Phone"
             : i.includes("computer") ? "Computer" : i.includes("audio") ? "Audio" : "Device";
    }
    function busy(d) { return d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting; }

    PageHead {
        title: "Bluetooth"; noBack: root.embedded; hasSwitch: !!root.adapter; checked: !!root.adapter && root.adapter.enabled
        onBack: root.back()
        onToggled: on => Ui.act("bluetooth " + on, () => root.adapter.enabled = on)
    }

    Text {
        visible: !root.adapter || !root.adapter.enabled
        x: Theme.px(22); topPadding: Theme.px(18); bottomPadding: Theme.px(22)
        text: root.adapter ? "Bluetooth is off." : "No Bluetooth adapter."
        color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
    }
    Group {
        visible: root.connected.length > 0
        title: "Connected"; first: true
        Repeater {
            model: root.connected
            ListRow {
                required property var modelData
                icon: root.icon(modelData); name: modelData.name
                sub: root.kind(modelData) + (Audio.device && Audio.sink && (Audio.sink.name || "").includes(modelData.address.replace(/:/g, "_")) ? " · audio output" : "")
                value: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : ""
                action: "Disconnect"; busy: root.busy(modelData)
                onActed: Ui.act("disconnect " + modelData.name, () => modelData.disconnect())
            }
        }
    }
    Group {
        visible: root.paired.length > 0 && root.adapter.enabled
        title: "Paired"; first: root.connected.length === 0
        Repeater {
            model: root.paired
            ListRow {
                required property var modelData
                icon: root.icon(modelData); name: modelData.name; sub: root.kind(modelData)
                action: "Connect"; busy: root.busy(modelData)
                onActed: Ui.act("connect " + modelData.name, () => modelData.connect())
            }
        }
    }
    Group {
        visible: !!root.adapter && root.adapter.enabled
        title: "Nearby"; first: root.connected.length === 0 && root.paired.length === 0
        note: root.adapter && root.adapter.discovering ? "searching ···" : ""
        bottomPadding: Theme.px(10)
        Text {
            visible: root.nearby.length === 0
            x: Theme.px(22); bottomPadding: Theme.px(8)
            text: "Nothing yet."
            color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
        }
        Repeater {
            model: root.nearby
            ListRow {
                required property var modelData
                icon: root.icon(modelData); name: modelData.name; sub: root.kind(modelData)
                action: "Pair"; busy: root.busy(modelData)
                onActed: Ui.act("pair " + modelData.name, () => { modelData.trusted = true; modelData.pair(); })
            }
        }
    }
}
