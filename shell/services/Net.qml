pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

// One line about the connection for the control centre tile, plus the devices for its page.
Singleton {
    id: root
    readonly property var devices: Networking.devices ? Networking.devices.values : []
    readonly property var wired: devices.filter(d => d.type === DeviceType.Wired)
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var active: wired.find(d => d.connected) || (wifi && wifi.connected ? wifi : null)
    readonly property bool online: !!active
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property var wifiNetwork: wifi && wifi.connected ? (wifi.networks.values.find(n => n.connected) || null) : null

    readonly property string icon: !online ? (wifi ? "wifi-off" : "ethernet-port") : active === wifi ? "wifi" : "ethernet-port"
    readonly property string summary: {
        if (!online) return wifi && !wifiOn ? "Wi-Fi off" : "Offline";
        if (active === wifi) return wifiNetwork ? wifiNetwork.name : "Wi-Fi";
        return "Wired" + (active.linkSpeed > 0 ? " · " + speed(active.linkSpeed) : "");
    }
    function speed(mbit) { return mbit >= 1000 ? (mbit / 1000) + " Gbps" : mbit + " Mbps"; }
    function setWifi(on) { Ui.act("wifi " + on, () => Networking.wifiEnabled = on); }
}
