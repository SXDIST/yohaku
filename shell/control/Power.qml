import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// Footer: uptime on the left, session actions on the right. Lock acts at once; suspend, log out,
// restart and power off ask for a second click within three seconds, and say so where the uptime was.
// On the dev stand nothing but lock runs; the command goes to the log.
Item {
    id: root
    height: Theme.px(56)
    property string armed: ""
    readonly property var actions: [
        { key: "lock", icon: "lock", ask: "" },
        { key: "suspend", icon: "moon", ask: "Suspend?" },
        { key: "logout", icon: "log-out", ask: "Log out?" },
        { key: "reboot", icon: "rotate-ccw", ask: "Restart?" },
        { key: "poweroff", icon: "power", ask: "Power off?" }
    ]
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }

    function run(a) {
        if (a.ask && Prefs.powerConfirm && armed !== a.key) { armed = a.key; disarm.restart(); return; }
        armed = "";
        if (a.key === "lock") { Ui.lock(); return; }
        if (a.key === "suspend") { Ui.close(); Ui.suspend(); return; }
        const cmd = a.key === "suspend" ? ["systemctl", "suspend"]
                  : a.key === "reboot" ? ["systemctl", "reboot"]
                  : a.key === "poweroff" ? ["systemctl", "poweroff"] : null;
        Ui.close();
        if (Ui.dev) { console.log("dev, not done: " + (cmd ? cmd.join(" ") : "niri quit")); return; }   // never, even with YOHAKU_LIVE
        if (a.key === "logout") Niri.action("Quit", { "skip_confirmation": true });
        else Quickshell.execDetached(cmd);
    }

    Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
    Text {
        x: Theme.px(22); anchors.verticalCenter: parent.verticalCenter
        text: root.armed ? root.actions.find(a => a.key === root.armed).ask + "  Click again." : Sys.uptimeText
        color: root.armed ? Theme.ink : Theme.ink3
        font.family: root.armed ? Theme.fUi : Theme.fMono; font.pixelSize: root.armed ? Theme.tSmall : Theme.px(11.5)
    }
    Row {
        anchors { right: parent.right; rightMargin: Theme.px(16); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(6)
        Repeater {
            model: root.actions
            Item {
                id: b
                required property var modelData
                readonly property bool armed: root.armed === modelData.key
                width: Theme.px(32); height: Theme.px(28)
                Rectangle {
                    anchors.fill: parent
                    color: b.armed ? "transparent" : Theme.raised
                    border.width: 1; border.color: b.armed ? Theme.signal : Theme.ink4
                    opacity: hit.containsMouse || b.armed ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.mFast } }
                }
                Icon { anchors.centerIn: parent; name: b.modelData.icon; color: b.armed ? Theme.signal : hit.containsMouse ? Theme.ink : Theme.ink2 }
                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.run(b.modelData) }
            }
        }
    }
}
