pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// The notification daemon. Owns org.freedesktop.Notifications only in a real session: in dev mode
// (YOHAKU_DEV=1) the running desktop keeps its daemon, unless YOHAKU_NOTIFY=1 on a private bus.
//
// Every notification is tracked into the history (the notifications column lists it); a card is shown
// for it unless Do not disturb holds it. Cards are a ListModel of ids so that delegates, and their
// running animations, survive other cards coming and going.
Singleton {
    id: root
    readonly property bool enabled: !Ui.dev || Quickshell.env("YOHAKU_NOTIFY") === "1"
    readonly property int keep: Math.max(10, Prefs.data.notifHistory || 100)   // history length (Settings)
    // every app that has sent something since the start, for Settings → Notifications → Per app
    property var apps: []

    readonly property bool dnd: Prefs.dnd         // kept across restarts; Settings → Notifications
    property int held: 0                        // arrived during Do not disturb, not yet seen
    onDndChanged: if (!dnd) held = 0
    readonly property var history: server.item ? server.item.trackedNotifications.values : []

    readonly property ListModel cards: ListModel {}
    property var _byId: ({})
    property var _time: ({})
    function get(id) { return _byId[id] || null; }
    function time(id) { return _time[id] || 0; }    // ms since epoch, when it arrived
    function ago(id, now) {                     // "now", "4m", "2h", "3d"
        const s = Math.max(0, (now - time(id)) / 1000);
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
    }
    function clear() {                          // the history's CLEAR: everything goes
        const all = history.slice();
        for (const n of all) dismiss(n.id);
    }

    function hide(id) {                         // card goes, history keeps it
        for (let i = 0; i < cards.count; i++) if (cards.get(i).nid === id) { cards.remove(i); break; }
    }
    function dismiss(id) {                      // gone everywhere
        const n = _byId[id];
        hide(id);
        if (n) n.dismiss();
    }

    // Settings → Notifications → a sound for each card (a sound theme event, played by pw-play or canberra)
    function _sound() {
        const ev = Prefs.data.notifSound;
        if (!ev || Ui.dev) return;
        Quickshell.execDetached(["sh", "-c", "f=$(ls /usr/share/sounds/*/stereo/" + ev + ".* $HOME/.local/share/sounds/*/stereo/" + ev + ".* 2>/dev/null | head -1); "
                                 + "[ -n \"$f\" ] && { command -v pw-play >/dev/null && exec pw-play \"$f\"; command -v canberra-gtk-play >/dev/null && exec canberra-gtk-play -f \"$f\"; }"]);
    }

    function _add(n) {
        // per app: "off" drops it, "mute" keeps it in the list without a card
        const app = n.appName || "";
        if (app && apps.indexOf(app) < 0) apps = apps.concat([app]).sort((a, b) => a.localeCompare(b));
        const rule = (Prefs.data.notifApps || {})[app] || "";
        if (rule === "off") { n.dismiss(); return; }
        n.tracked = true;
        const id = n.id;
        _byId[id] = n;
        _time[id] = Date.now();
        n.closed.connect(() => { root.hide(id); delete root._byId[id]; delete root._time[id]; });
        const all = server.item.trackedNotifications.values;
        if (all.length > keep) all[0].dismiss();
        // Do not disturb, or a game has focus (Settings → Games → While playing)
        if ((dnd || Games.quiet) && !(Prefs.notifCritical && n.urgency === NotificationUrgency.Critical)) { held++; return; }
        if (rule === "mute") { held++; return; }
        if (Ui.open === "notifs") return;           // it appears in the open column instead
        if (n.urgency !== NotificationUrgency.Low) _sound();
        hide(id);                                // a replacement (same id) moves back to the top
        cards.insert(0, { nid: id });
        while (cards.count > Prefs.notifMax) cards.remove(cards.count - 1);
    }

    LazyLoader {
        id: server
        active: root.enabled
        NotificationServer {
            keepOnReload: true
            persistenceSupported: true
            bodySupported: true
            bodyMarkupSupported: false
            bodyHyperlinksSupported: false
            actionsSupported: true
            imageSupported: false
            onNotification: n => root._add(n)
        }
    }
}
