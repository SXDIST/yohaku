import QtQuick
import Quickshell
import qs
import qs.services

// Settings → Launcher & apps: the terminal, browser or file manager, chosen among the apps installed for
// that job (their .desktop category). What is kept is the command, as before, so a command typed into
// prefs.json by hand still shows (by itself, at the end of the list).
SetRow {
    id: root
    // from its row in pages.js: key, title, sub, category ("TerminalEmulator" · "WebBrowser" ·
    // "FileManager") and none (the empty value's name, "The system's default"; absent: no empty value)
    property var spec: ({})
    readonly property string key: spec.key || ""
    readonly property string category: spec.category || ""
    readonly property string none: spec.none || ""
    // a .desktop Exec without its field codes (%u, %F…)
    function cmd(e) { return (e.command || []).filter(a => !/^%[a-zA-Z]$/.test(a)).join(" "); }
    readonly property var apps: {
        const out = [], seen = {};
        for (const e of DesktopEntries.applications.values) {
            if (e.noDisplay || (e.categories || []).indexOf(category) < 0) continue;
            const c = cmd(e);
            if (!c || seen[c]) continue;
            seen[c] = true;
            out.push([c, e.name]);
        }
        return out.sort((a, b) => a[1].localeCompare(b[1]));
    }
    readonly property var opts: {
        const o = (none ? [["", none]] : []).concat(apps);
        const v = key ? Prefs.data[key] || "" : "";
        if (v && !o.some(x => x[0] === v)) o.push([v, v]);
        return o;
    }
    row: ({ t: "choice", key: root.key, title: root.spec.title || "", sub: root.spec.sub || "", opts: root.opts })
}
