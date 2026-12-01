pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs
import qs.components
import qs.services

// Each app that plays, its own level: one row per app (Spotify opens two streams, you want one slider), with the
// app's icon; a click on the icon mutes the app. PipeWire's streams are bound only while this is shown.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: Theme.px(12)

    readonly property var streams: Pipewire.nodes.values.filter(n => n.audio && n.isSink && n.isStream && !(n.name || "").startsWith("ee_")
                                                                   && (n.properties["application.name"] || n.name))
    readonly property var apps: {
        const by = {}, out = [];
        for (const s of streams) {
            const p = s.properties || {}, name = p["application.name"] || s.name;
            if (!by[name]) {
                // the theme's icon: the stream's own, else its app's desktop entry (by the program, then by the name)
                const e = DesktopEntries.heuristicLookup(p["application.process.binary"] || name) || DesktopEntries.heuristicLookup(name);
                // its own name, unless that is only the program's ("vesktop"): then the entry's
                by[name] = { name: e && e.name && name === name.toLowerCase() ? e.name : name, icon: p["application.icon-name"] || (e ? e.icon : "") || "", nodes: [] };
                out.push(by[name]);
            }
            by[name].nodes.push(s);
        }
        return out;
    }
    PwObjectTracker { objects: root.streams }

    Text {
        visible: root.apps.length === 0
        x: Theme.px(22)
        text: "Nothing is playing."
        color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
    }
    Repeater {
        model: root.apps
        LevelRow {
            id: app
            required property var modelData
            readonly property var first: modelData.nodes[0]
            readonly property bool ok: first.ready && !!first.audio
            icon: "music-2"; appIcon: modelData.icon
            value: ok ? first.audio.volume : 0
            dim: ok && first.audio.muted
            device: modelData.name; chevron: ""
            onIconClicked: { const m = !app.dim; for (const n of app.modelData.nodes) Audio.setNodeMuted(n, m); }
            onMoved: v => { for (const n of app.modelData.nodes) Audio.setNodeVolume(n, v); }
        }
    }
}
