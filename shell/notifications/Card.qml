pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Notifications
import qs
import qs.components
import qs.services

// One notification card. A hairline timer runs along the bottom edge and pauses under the pointer;
// critical notifications and errors have no timer and stay until read.
Panel {
    id: card
    required property int nid
    readonly property Notification n: Notifs.get(nid)
    readonly property bool critical: !!n && n.urgency === NotificationUrgency.Critical
    // the app's own timeout wins; otherwise Settings → Notifications (0: until closed)
    readonly property int timeout: critical ? 0 : (n && n.expireTimeout > 0 ? Math.max(n.expireTimeout, 2500) : Prefs.notifTimeout * 1000)
    readonly property var buttons: n ? Array.from(n.actions).filter(a => a.identifier !== "default") : []
    readonly property var defaultAction: n ? Array.from(n.actions).find(a => a.identifier === "default") : undefined

    width: Theme.px(400)
    height: body.implicitHeight

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: card.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (card.defaultAction) { card.defaultAction.invoke(); Notifs.hide(card.nid); }
        }
    }

    Column {
        id: body
        width: parent.width

        Item {
            width: parent.width
            height: Theme.px(18 + 11)
            Label {
                x: Theme.px(20); y: Theme.px(18)
                width: parent.width - Theme.px(80)
                elide: Text.ElideRight
                text: (card.n ? (card.n.appName || "Notification") : "") + " · now"
                color: card.critical ? Theme.signal : Theme.ink3
            }
            Text {
                anchors { right: parent.right; rightMargin: Theme.px(20) }
                y: Theme.px(14)
                text: "×"
                color: close.containsMouse ? Theme.ink : Theme.ink3
                font.family: Theme.fMono; font.pixelSize: Theme.px(15)
                MouseArea { id: close; anchors.fill: parent; anchors.margins: -8; hoverEnabled: true; onClicked: Notifs.dismiss(card.nid) }
            }
        }
        Text {
            x: Theme.px(20); width: parent.width - Theme.px(40)
            topPadding: Theme.px(12); bottomPadding: Theme.px(6)
            text: card.n ? card.n.summary : ""
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.tTitle; font.weight: Font.Medium
        }
        Text {
            visible: text !== ""
            x: Theme.px(20); width: parent.width - Theme.px(40)
            bottomPadding: Theme.px(16)
            text: card.n ? card.n.body : ""
            textFormat: Text.PlainText
            wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
            lineHeight: 1.4
            color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.tBody
        }
        Item { width: 1; height: Theme.px(10); visible: !card.n || card.n.body === "" }

        // actions: a row of equal cells under a hairline
        Item {
            visible: card.buttons.length > 0
            width: parent.width; height: Theme.px(36)
            Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
            Row {
                anchors.fill: parent
                Repeater {
                    model: card.buttons
                    Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: parent ? parent.width / card.buttons.length : 0; height: parent ? parent.height : 0   // (no parent while it goes)
                        Rectangle { anchors.fill: parent; anchors.topMargin: 1; color: Theme.hover; opacity: hit.containsMouse ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                        Rectangle { visible: cell.index > 0; width: 1; height: parent.height; color: Theme.ink4 }
                        Label {
                            x: Theme.px(20); anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - Theme.px(28); elide: Text.ElideRight
                            text: cell.modelData.text
                            color: hit.containsMouse ? Theme.ink : Theme.ink2
                        }
                        MouseArea {
                            id: hit
                            anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { cell.modelData.invoke(); Notifs.hide(card.nid); }
                        }
                    }
                }
            }
        }
    }

    // timer: a hairline that empties, then the card leaves (the history keeps the notification)
    Rectangle {
        visible: card.timeout > 0
        anchors.bottom: parent.bottom
        height: 1; color: Theme.ink2
        width: parent.width
        NumberAnimation on width {
            id: timer
            running: card.timeout > 0
            paused: running && (hover.containsMouse || close.containsMouse)
            from: card.width; to: 0
            duration: card.timeout
            onFinished: Notifs.hide(card.nid)
        }
    }
}
