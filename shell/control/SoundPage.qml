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
    PwObjectTracker { objects: root.sinks.concat(root.sources) }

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
        bottomPadding: Theme.px(16)
        AppLevels {}
    }
}
