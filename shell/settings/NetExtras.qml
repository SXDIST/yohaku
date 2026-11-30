pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import qs
import qs.components
import qs.services

// Settings → Network, under the networks: airplane mode, VPN and WireGuard connections, sharing this
// computer's connection as a Wi-Fi hotspot, a hidden network, and NetworkManager's own editor for the rest
// (static addresses, DNS, proxies, 802.1X). Everything through nmcli; on the stand only logged.
Column {
    id: root
    width: parent ? parent.width : 0
    Component.onCompleted: { scan(); Probe.need("has"); Probe.need("host"); }

    property var conns: []                 // [{name, type, active}] VPN, WireGuard, the hotspot
    function scan() {
        Run.read(["nmcli", "-t", "-f", "NAME,TYPE,ACTIVE", "connection", "show"], (code, out) => {
            root.conns = out.split("\n").filter(l => l).map(l => { const p = l.replace(/\\:/g, "\u0001").split(":").map(x => x.replace(/\u0001/g, ":"));
                                                                   return { name: p[0], type: p[1], active: p[2] === "yes" }; })
                            .filter(c => /vpn|wireguard/.test(c.type) || c.name === "Hotspot");
        });
    }
    Timer { id: rescan; interval: 1500; onTriggered: root.scan() }
    readonly property var vpns: conns.filter(c => c.name !== "Hotspot")
    readonly property bool hotspotOn: conns.some(c => c.name === "Hotspot" && c.active)
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool airplane: !Networking.wifiEnabled && !(adapter && adapter.enabled)
    property string hotspotKey: ""

    function setAirplane(on) {
        Ui.act("airplane " + on, () => { Networking.wifiEnabled = !on; if (root.adapter) root.adapter.enabled = !on; });
    }
    function setVpn(c, on) { Run.sys(["nmcli", "connection", on ? "up" : "down", "id", c.name], c.name, () => rescan.restart()); }
    function setHotspot(on) {
        if (!on) { Run.sys(["nmcli", "connection", "down", "id", "Hotspot"], "Hotspot", () => rescan.restart()); return; }
        const chars = "abcdefghijkmnpqrstuvwxyz23456789";
        let k = ""; for (let i = 0; i < 10; i++) k += chars[Math.floor(Math.random() * chars.length)];
        hotspotKey = k;
        Run.sys(["nmcli", "device", "wifi", "hotspot", "ssid", Probe.host.hostname || "yohaku", "password", k], "Hotspot", () => rescan.restart());
    }

    SetGroup {
        width: root.width
        number: 2
        group: ({ title: "More", rows: [
            { t: "switch", title: "Airplane mode", sub: "Wi-Fi and Bluetooth off; a wired connection stays", get: () => root.airplane, set: v => root.setAirplane(v), kw: "flight offline radio" },
            { t: "switch", title: "Share this connection", sub: root.hotspotOn && root.hotspotKey ? "Wi-Fi “" + (Probe.host.hostname || "yohaku") + "”, password " + root.hotspotKey
                                                                                                  : "A Wi-Fi hotspot others can join; needs a second connection (wired) to share",
              when: () => !!Net.wifi, get: () => root.hotspotOn, set: v => root.setHotspot(v), kw: "hotspot tether" },
            { t: "button", title: "A hidden network", sub: "One that does not show its name", btns: () => [
                ["Join", R => R.inTerminal(["sh", "-c", "printf 'Network name: '; read s; nmcli --ask device wifi connect \"$s\" hidden yes; printf '\\nPress Enter to close. '; read _"])] ],
              when: () => !!Net.wifi },
            { t: "button", title: "Everything else", sub: "Fixed addresses, DNS, proxies, company Wi-Fi: NetworkManager's own editor", btns: (P, S) => [
                [S.has["nm-connection-editor"] ? "Open editor" : "Open nmtui", R => S.has["nm-connection-editor"] ? R.detached(["nm-connection-editor"]) : R.inTerminal(["nmtui"])] ] },
        ] })
    }
    SetGroup {
        visible: root.vpns.length > 0
        width: root.width
        number: 3
        group: ({ title: "VPN", rows: root.vpns.map(c => ({ t: "switch", title: c.name, sub: c.type === "wireguard" ? "WireGuard" : "VPN",
                                                           get: () => (root.conns.find(x => x.name === c.name) || {}).active, set: v => root.setVpn(c, v) })) })
    }
    Text {
        visible: !root.vpns.length
        width: parent.width; wrapMode: Text.WordWrap
        bottomPadding: Theme.px(24)
        text: "No VPN connections. Import one (a .ovpn or WireGuard .conf) with the editor above, or nmcli connection import."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }
}
