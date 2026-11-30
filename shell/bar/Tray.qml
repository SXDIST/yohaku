pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.services

// Tray icons drawn in one ink. The tint is rendered once into a cached layer texture per icon,
// not per frame; nothing here animates.
Row {
    id: root
    property var barWindow
    readonly property bool any: rep.count > 0
    spacing: Theme.px(16)

    Repeater {
        id: rep
        model: SystemTray.items
        delegate: Item {
            id: item
            required property SystemTrayItem modelData
            width: Theme.px(15)
            height: Theme.px(15)
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            visible: modelData.status !== Status.Passive

            Image {
                id: img
                anchors.fill: parent
                source: item.modelData.icon
                sourceSize: Qt.size(Theme.px(30), Theme.px(30))   // 2× for crisp downscale, cached by the image provider
                asynchronous: true
                smooth: true
                // Settings → Bar: in bone (one cached layer per icon) or in their own colours (no layer at all)
                layer.enabled: Prefs.trayTint === "bone"
                opacity: layer.enabled || mouse.containsMouse ? 1 : 0.8
                // grey, warmed toward bone, dimmed to the label strength; full ink on hover
                layer.effect: MultiEffect {
                    saturation: -1
                    colorization: 0.35
                    colorizationColor: Theme.ink
                    brightness: mouse.containsMouse ? 0 : -0.38
                }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: ev => {
                    const m = item.modelData;
                    if (ev.button === Qt.MiddleButton) m.secondaryActivate();
                    else if (ev.button === Qt.RightButton || m.onlyMenu) {
                        if (m.hasMenu) {
                            // under the icon, or over it when the bar is at the bottom (the menu flips itself)
                            const p = item.mapToItem(null, 0, Theme.barBottom ? 0 : item.height);
                            m.display(root.barWindow, p.x, Theme.barBottom ? p.y - Theme.px(10) : p.y + Theme.px(10));
                        }
                    } else m.activate();
                }
            }
        }
    }
}
