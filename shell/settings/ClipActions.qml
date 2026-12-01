import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services

// Settings → Clipboard: how much is kept, and emptying it (the pinned entries stay; a second click within 4 s).
ActionRow {
    id: root
    title: "The history"
    sub: !items ? "Empty" : items + (items === 1 ? " entry" : " entries") + (pinned ? ", " + pinned + " pinned" : "") + (bytes ? " · " + size(bytes) : "")
    property int items: 0
    property int pinned: 0
    property real bytes: 0
    property bool arming: false
    function size(n) { return n < 1048576 ? Math.max(1, Math.round(n / 1024)) + " KB" : (n / 1048576).toFixed(1) + " MB"; }

    FileView {
        path: Clip.index
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let d = null;
            try { d = JSON.parse(text()); } catch (e) { return; }
            const l = d.items || [];
            root.items = l.length;
            root.pinned = l.filter(it => it.pinned).length;
            root.bytes = l.reduce((a, it) => a + (it.bytes || 0), 0);
        }
        onLoadFailed: { root.items = 0; root.pinned = 0; root.bytes = 0; }
    }
    Timer { id: disarm; interval: 4000; onTriggered: root.arming = false }

    TextButton { text: "Open"; onClicked: Ui.show("clipboard") }
    TextButton {
        text: root.arming ? "Sure? Pinned stay" : "Clear the history"
        quiet: true
        enabled: root.items > root.pinned
        onClicked: {
            if (!root.arming) { root.arming = true; disarm.restart(); return; }
            root.arming = false; disarm.stop();
            Clip.clear();
        }
    }
}
