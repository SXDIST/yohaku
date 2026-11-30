pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Settings → Notifications → Per app: every app that has sent something since the shell started (and
// every app with a rule), each Shown, Quiet (into the list, no card, no sound) or Off (dropped).
Column {
    id: root
    width: parent ? parent.width : 0
    readonly property var rules: Prefs.data.notifApps || {}
    readonly property var apps: {
        const s = {};
        for (const a of Notifs.apps) s[a] = true;
        for (const a in rules) s[a] = true;
        return Object.keys(s).sort((a, b) => a.localeCompare(b));
    }
    function set(app, v) {
        const r = Object.assign({}, rules);
        if (v) r[app] = v; else delete r[app];
        Edits.set("notifApps", r, app);
    }
    Text {
        visible: !root.apps.length
        width: parent.width; wrapMode: Text.WordWrap
        topPadding: Theme.px(8); bottomPadding: Theme.px(16)
        text: "Apps appear here once they have sent a notification."
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
    }
    Repeater {
        model: root.apps
        SetRow {
            required property string modelData
            width: root.width
            row: ({ t: "seg", title: modelData, opts: [["", "Shown"], ["mute", "Quiet"], ["off", "Off"]],
                    get: () => root.rules[modelData] || "", set: v => root.set(modelData, v) })
        }
    }
}
