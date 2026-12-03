import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.calendar
import qs.control
import qs.load
import qs.notifications
import qs.player
import qs.services
import qs.start

// The bar. Left: mark (a click opens the start panel), workspaces, window title. Centre: clock, date and weather (a click opens the
// calendar). Right: load meters (a click opens the Load panel), tray, layout, volume (the mixer), notifications
// (their column), the control centre's dots.
// Only what matters right now; no "LABEL value" pairs.
PanelWindow {
    id: bar
    anchors { top: !Theme.barBottom; bottom: Theme.barBottom; left: true; right: true }
    implicitHeight: Theme.barH
    exclusiveZone: Theme.barH
    color: "transparent"
    WlrLayershell.namespace: "yohaku-bar"
    WlrLayershell.layer: WlrLayer.Top

    // the live eye also sees the pointer over the bar (Settings → Wallpaper → Eye)
    HoverHandler {
        enabled: Prefs.wallEye
        onPointChanged: if (hovered && bar.screen) Wall.gaze(bar.screen.x + point.position.x,
            bar.screen.y + (Theme.barBottom ? bar.screen.height - bar.height : 0) + point.position.y)
    }

    BarBody { id: body; anchors.fill: parent; win: bar; onMenu: menu.open = !menu.open; onTrayMenu: (h, x) => trayMenu.show(h, x) }

    Control { bar: bar }
    Mixer { bar: bar; from: body.volumeItem }
    Inbox { bar: bar }
    Player { bar: bar }
    Calendar { bar: bar }
    Load { bar: bar; from: body.metersItem }
    Start { bar: bar }
    MusicMenu { id: menu; bar: bar; from: body.musicItem }
    TrayMenu { id: trayMenu; bar: bar }
}
