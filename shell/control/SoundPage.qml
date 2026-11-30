pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs
import qs.components
import qs.services

// Sound: where the sound goes (outputs), where it comes from (inputs), and each app's own level.
// All PipeWire nodes are bound only while this page is open.

Column {
    id: root
    signal back()
    property bool embedded: false       // a page of Settings: no back, no title of its own

    readonly property var nodes: Pipewire.nodes.values
    readonly property var sinks: nodes.filter(n => n.audio && n.isSink && !n.isStream && !(n.name || "").startsWith("easyeffects"))
    readonly property var sources: nodes.filter(n => n.audio && !n.isSink && !n.isStream && !(n.name || "").startsWith("easyeffects") && !(n.name || "").endsWith(".monitor"))
    readonly property var streams: nodes.filter(n => n.audio && n.isSink && n.isStream && !(n.name || "").startsWith("ee_") && (n.properties["application.name"] || n.name))
    // one row per app: Spotify opens two streams, you want one slider
    readonly property var apps: {
        const by = {}, out = [];
        for (const s of streams) {
            const name = s.properties["application.name"] || s.name;
            if (!by[name]) { by[name] = { name: name, icon: s.properties["application.icon-name"] || "", nodes: [] }; out.push(by[name]); }
            by[name].nodes.push(s);
        }
        return out;
    }
    PwObjectTracker { objects: root.sinks.concat(root.sources, root.streams) }

    function label(n) { return n.nickname || n.description || n.name; }
    function detail(n) {
        const p = n.properties || {};
        const bus = p["device.api"] === "bluez5" ? "Bluetooth" + (p["api.bluez5.codec"] ? " · " + String(p["api.bluez5.codec"]).toUpperCase() : "")
                  : p["device.bus"] === "usb" ? "USB" : (n.name || "").includes("hdmi") ? "HDMI" : p["device.bus"] === "pci" ? "Internal" : "";
        const ff = p["device.form-factor"] || "";
        return [bus, ff].filter(s => s).join(" · ");
    }
    function pick(n, sink) {
        Ui.act("default " + (sink ? "output" : "input") + " → " + n.name, () => {
            if (sink) Pipewire.preferredDefaultAudioSink = n; else Pipewire.preferredDefaultAudioSource = n;
        });
    }

    PageHead { visible: !root.embedded; title: "Sound"; onBack: root.back() }

    Group {
        title: "Output"; first: true
        Repeater {
            model: root.sinks
            ListRow {
                required property var modelData
                radio: true; checked: modelData === Pipewire.defaultAudioSink
                name: root.label(modelData); sub: root.detail(modelData)
                value: modelData.ready && modelData.audio ? (modelData.audio.muted ? "muted" : Math.round(modelData.audio.volume * 100) + "%") : ""
                onClicked: root.pick(modelData, true)
            }
        }
    }
    Group {
        title: "Input"
        Repeater {
            model: root.sources
            ListRow {
                required property var modelData
                radio: true; checked: modelData === Pipewire.defaultAudioSource
                name: root.label(modelData); sub: root.detail(modelData)
                onClicked: root.pick(modelData, false)
            }
        }
    }
    Group {
        title: "Apps"
        bottomPadding: Theme.px(14)
        Text {
            visible: root.apps.length === 0
            x: Theme.px(22); bottomPadding: Theme.px(8)
            text: "Nothing is playing."
            color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
        }
        Repeater {
            model: root.apps
            Item {
                id: app
                required property var modelData
                readonly property var first: modelData.nodes[0]
                readonly property real vol: first.ready && first.audio ? first.audio.volume : 0
                width: root.width; height: Theme.px(38)
                Text {
                    x: Theme.px(22); anchors.verticalCenter: parent.verticalCenter
                    width: Theme.px(118); elide: Text.ElideRight
                    text: app.modelData.name; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
                }
                Slider {
                    x: Theme.px(22 + 118 + 14); anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - Theme.px(22 + 30 + 14)
                    value: app.vol
                    onMoved: v => { for (const n of app.modelData.nodes) Audio.setNodeVolume(n, v); }
                }
                Text {
                    anchors { right: parent.right; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
                    text: Math.round(app.vol * 100); color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(12.5)
                }
            }
        }
    }
}
