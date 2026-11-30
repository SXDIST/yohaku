import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services

// Cursor theme: a choice among the themes installed (folders with a cursors/ inside, in the usual places).
SetRow {
    id: root
    property var themes: []
    row: ({ t: "choice", key: "cursorTheme", title: "Cursor", sub: "Apps started from now on use it too",
            opts: (themes.length ? themes : [Prefs.cursorTheme]).map(n => [n, n]) })
    Process {
        running: true
        command: ["sh", "-c", 'for d in "$HOME"/.icons/* "$HOME"/.local/share/icons/* /usr/share/icons/*; do [ -d "$d/cursors" ] && basename "$d"; done | sort -fu']
        stdout: StdioCollector { onStreamFinished: root.themes = text.split("\n").filter(s => s) }
    }
}
