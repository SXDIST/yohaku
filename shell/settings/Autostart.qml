pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// Settings → Autostart: what starts with the session. Yohaku's own list (Prefs.autostart, niri's
// spawn-sh-at-startup, so it runs once per login, not on every change) and, when turned on, the
// freedesktop entries in ~/.config/autostart and /etc/xdg/autostart, each with its own switch (an entry
// turned off gets a copy with Hidden=true in ~/.config/autostart, as every desktop does it).
Column {
    id: root
    width: parent ? parent.width : 0

    readonly property var list: Prefs.data.autostart || []
    function add(cmd, name) { Edits.set("autostart", list.concat([{ cmd: cmd, name: name || "" }]), "Autostart"); }

    ListRows {
        width: root.width
        spec: ({ key: "autostart", title: "Autostart", add: "Add a command",
                 empty: "Nothing yet. Programs listed here start each time you log in, in this order.",
                 fields: [{ k: "cmd", placeholder: "a command: telegram-desktop -startintray", mono: true, width: 0.7 },
                          { k: "name", placeholder: "name (optional)", width: 0.3 }] })
    }
    // an installed app, by its menu entry
    SetRow {
        width: root.width
        row: ({ t: "choice", title: "Add an app", sub: "Starts it as its menu entry does",
                opts: () => [["", "Choose…"]].concat(DesktopEntries.applications.values.filter(e => !e.noDisplay)
                       .map(e => [(e.command || []).filter(a => !/^%[a-zA-Z]$/.test(a)).join(" "), e.name])
                       .filter(o => o[0]).sort((a, b) => a[1].localeCompare(b[1]))),
                get: () => "", set: v => { if (v) { const e = DesktopEntries.applications.values.find(x => (x.command || []).filter(a => !/^%[a-zA-Z]$/.test(a)).join(" ") === v);
                                                     root.add(v, e ? e.name : ""); } } })
    }
    Item { width: 1; height: Theme.px(30) }

    SetGroup {
        width: root.width
        number: 2
        group: ({ title: "Other desktops' autostart", rows: [
            { t: "switch", key: "xdgAutostart", title: "Start ~/.config/autostart too",
              sub: "The freedesktop entries other desktops share. Off by default: another desktop on this computer may keep its own helpers there" } ] })
    }
    // the entries, when that is on
    property var entries: []               // [{id, name, hidden, user}]
    function scan() {
        Run.read(["sh", "-c", "for d in ${XDG_CONFIG_DIRS:-/etc/xdg} $HOME/.config; do for f in \"$d\"/autostart/*.desktop; do [ -f \"$f\" ] || continue; "
                 + "printf '%s\\t%s\\t%s\\t%s\\n' \"$(basename \"$f\")\" \"$(grep -m1 '^Name=' \"$f\" | cut -d= -f2)\" \"$(grep -m1 '^Hidden=' \"$f\" | cut -d= -f2)\" \"$f\"; done; done"], (code, out) => {
            const by = {};
            for (const l of out.split("\n")) {
                const [id, name, hidden, path] = l.split("\t");
                if (!id) continue;
                by[id] = { id: id, name: name || id, hidden: hidden === "true", user: path.indexOf("/.config/") >= 0, path: path };   // the user's copy wins
            }
            root.entries = Object.values(by).sort((a, b) => a.name.localeCompare(b.name));
        });
    }
    Connections { target: Prefs.data; function onXdgAutostartChanged() { if (Prefs.data.xdgAutostart) root.scan(); } }
    Component.onCompleted: if (Prefs.data.xdgAutostart) scan()
    function toggle(e, on) {
        const user = Quickshell.env("HOME") + "/.config/autostart/" + e.id;
        const cmd = e.user ? "sed -i '/^Hidden=/d' " + JSON.stringify(user) + (on ? "" : " && echo Hidden=true >> " + JSON.stringify(user))
                           : "mkdir -p ~/.config/autostart && cp " + JSON.stringify(e.path) + " " + JSON.stringify(user) + (on ? "" : " && echo Hidden=true >> " + JSON.stringify(user));
        Run.sys(["sh", "-c", cmd], "Autostart", () => root.scan());
    }
    Repeater {
        model: Prefs.data.xdgAutostart ? root.entries : []
        SetRow {
            required property var modelData
            width: root.width
            row: ({ t: "switch", title: modelData.name, sub: modelData.id, get: () => !modelData.hidden, set: v => root.toggle(modelData, v) })
        }
    }
    Item { width: 1; height: Theme.px(20) }
}
