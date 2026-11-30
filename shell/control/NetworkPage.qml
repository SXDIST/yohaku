pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Networking
import qs
import qs.components
import qs.services

// Network: wired links, and Wi-Fi networks when there is a Wi-Fi card (scanning only while open).
// A secured network you have not used before asks for its password in the row itself.
Column {
    id: root
    signal back()
    property bool embedded: false       // a page of Settings: no back, no title of its own
    property string asking: ""          // name of the network whose password row is open

    readonly property var wifi: Net.wifi
    readonly property var networks: wifi ? wifi.networks.values.slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)) : []
    Component.onCompleted: if (wifi) wifi.scannerEnabled = true
    Component.onDestruction: if (wifi) wifi.scannerEnabled = false

    function stateText(n) {
        return n.state === ConnectionState.Connecting ? "Connecting…" : n.connected ? "Connected" : n.known ? "Saved" : "";
    }

    PageHead {
        // in Settings this head is only the Wi-Fi switch: without a Wi-Fi card there is nothing to say there
        visible: !root.embedded || !!root.wifi
        title: root.embedded ? "Wi-Fi" : "Network"; noBack: root.embedded
        hasSwitch: !!root.wifi; checked: Net.wifiOn
        onBack: root.back()
        onToggled: on => Net.setWifi(on)
    }

    Group {
        visible: Net.wired.length > 0
        title: "Wired"; first: true
        Repeater {
            model: Net.wired
            ListRow {
                required property var modelData
                icon: "ethernet-port"; name: modelData.name
                sub: modelData.connected ? "Connected" + (modelData.linkSpeed > 0 ? " · " + Net.speed(modelData.linkSpeed) : "") : modelData.hasLink ? "Cable in, not connected" : "No cable"
                clickable: false
            }
        }
    }
    Text {
        visible: root.embedded && !root.wifi
        x: Theme.px(22); topPadding: Theme.px(14); bottomPadding: Theme.px(32)
        text: "No Wi-Fi card on this machine."
        color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
    }
    Group {
        visible: !!root.wifi
        title: "Wi-Fi"; first: Net.wired.length === 0
        note: root.wifi && Net.wifiOn ? "searching ···" : ""
        bottomPadding: Theme.px(10)
        Text {
            visible: !Net.wifiOn
            x: Theme.px(22); bottomPadding: Theme.px(8)
            text: "Wi-Fi is off."
            color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
        }
        Repeater {
            model: Net.wifiOn ? root.networks : []
            Column {
                id: wn
                required property var modelData
                readonly property bool open: modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe
                width: root.width
                ListRow {
                    icon: wn.modelData.signalStrength > 0.66 ? "wifi" : wn.modelData.signalStrength > 0.33 ? "wifi-high" : "wifi-low"
                    name: wn.modelData.name
                    sub: [root.stateText(wn.modelData), wn.open ? "Open" : ""].filter(s => s).join(" · ")
                    value: Math.round(wn.modelData.signalStrength * 100) + "%"
                    action: wn.modelData.connected ? "Disconnect" : "Connect"
                    busy: wn.modelData.stateChanging
                    onActed: {
                        if (wn.modelData.connected) Ui.act("disconnect " + wn.modelData.name, () => wn.modelData.disconnect());
                        else if (wn.modelData.known || wn.open) Ui.act("connect " + wn.modelData.name, () => wn.modelData.connect());
                        else root.asking = root.asking === wn.modelData.name ? "" : wn.modelData.name;
                    }
                }
                // password, only for the row asked
                Item {
                    visible: root.asking === wn.modelData.name
                    width: parent.width; height: visible ? Theme.px(44) : 0
                    Rectangle { x: Theme.px(54); y: Theme.px(30); width: parent.width - x - Theme.px(22); height: 1; color: wn.modelData.connectionFailed ? Theme.signal : Theme.ink2 }
                    TextInput {
                        id: psk
                        x: Theme.px(54); y: Theme.px(8); width: parent.width - x - Theme.px(22)
                        focus: parent.visible
                        echoMode: TextInput.Password
                        color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(14)
                        onVisibleChanged: if (visible) forceActiveFocus()
                        Keys.onReturnPressed: { const psk = text; Ui.act("connect " + wn.modelData.name + " with a password", () => wn.modelData.connectWithPsk(psk)); text = ""; root.asking = ""; }
                        Keys.onEscapePressed: root.asking = ""
                        Text { visible: !parent.text; text: "Password, then ↵"; color: Theme.ink3; font.family: Theme.fUi; font.italic: true; font.pixelSize: Theme.tSmall; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }
}
