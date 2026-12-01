pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// How often and when each launcher item was opened, and the apps pinned to the start panel, in the shell's
// state dir. A singleton, so the write outlives the launcher window, which is destroyed right after Enter.
// Created on first use.
Singleton {
    id: root
    property var uses: ({})                  // {key: times opened}, ranks the search
    property var last: ({})                  // {key: ms since epoch}, shown in the launcher's preview
    property var pins: []                    // [key]: apps kept first in the start panel, in the order pinned

    function count(key) {
        const u = uses; u[key] = (u[key] || 0) + 1; uses = u;
        const l = last; l[key] = Date.now(); last = l;
        _save();
    }
    function pinned(key) { return pins.indexOf(key) >= 0; }
    function togglePin(key) {
        pins = pinned(key) ? pins.filter(k => k !== key) : pins.concat([key]);
        _save();
    }
    function _save() { file.setText(JSON.stringify({ uses: uses, last: last, pins: pins })); }

    FileView {
        id: file
        path: Quickshell.statePath("launcher.json")
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (d && typeof d.uses === "object") { root.uses = d.uses; root.last = d.last || {}; root.pins = d.pins || []; }
                else { root.uses = d || {}; root.last = {}; }      // the first format: only the counts
            } catch (e) { root.uses = {}; root.last = {}; }
        }
    }
}
