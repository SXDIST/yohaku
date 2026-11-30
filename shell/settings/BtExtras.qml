pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import qs
import qs.components
import qs.services

// Settings → Bluetooth, under the devices: this computer's name as others see it, whether it can be
// found, and for each paired device whether it may connect by itself (trusted).
Column {
    id: root
    width: parent ? parent.width : 0
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var paired: adapter ? adapter.devices.values.filter(d => d.paired || d.bonded) : []
    visible: !!adapter

    SetGroup {
        width: root.width
        number: 2
        group: ({ title: "This computer", rows: [
            { t: "text", title: "Name", sub: "What phones and headphones see", placeholder: "yohaku",
              get: () => root.adapter ? root.adapter.name : "", set: (v, R) => { if (v) R.sys(["bluetoothctl", "system-alias", v], "Bluetooth name"); } },
            { t: "switch", title: "Visible to others", sub: "Other devices can find it to pair; it is visible anyway while this page searches",
              get: () => !!root.adapter && root.adapter.discoverable, set: v => Ui.act("bluetooth discoverable " + v, () => root.adapter.discoverable = v) },
        ] })
    }
    SetGroup {
        visible: root.paired.length > 0
        width: root.width
        number: 3
        group: ({ title: "Paired", rows: root.paired.map(d => ({
            t: "switch", title: d.name || d.address, sub: "Trusted: connects by itself, without asking",
            get: () => d.trusted, set: v => Ui.act("bluetooth trust " + d.address + " " + v, () => d.trusted = v) })) })
    }
}
