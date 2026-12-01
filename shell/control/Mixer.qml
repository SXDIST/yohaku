pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Mixer: drops from the bar's volume sign. The output's level, then each app's own (the reason to open it), then
// the microphone. The device under a level unfolds the others to pick from. Lives only while open; PipeWire's
// devices and streams are bound only then (see control/Control.qml for why it is a full-screen layer).
//
//   Esc close · scrolling over the bar's volume sign still moves the level
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    required property var bar
    property Item from: null            // the bar's volume sign: the panel drops under it
    want: Ui.open === "mixer" && Ui.screen === bar.screen

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-mixer"
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        readonly property var nodes: Pipewire.nodes.values
        readonly property var sinks: nodes.filter(n => n.audio && n.isSink && !n.isStream && !(n.name || "").startsWith("easyeffects"))
        readonly property var sources: nodes.filter(n => n.audio && !n.isSink && !n.isStream && !(n.name || "").startsWith("easyeffects") && !(n.name || "").endsWith(".monitor"))
        PwObjectTracker { objects: win.sinks.concat(win.sources) }
        function label(n) { return n.nickname || n.description || n.name; }
        function pick(n, sink) {
            Ui.act("default " + (sink ? "output" : "input") + " → " + n.name, () => {
                if (sink) Pipewire.preferredDefaultAudioSink = n; else Pipewire.preferredDefaultAudioSource = n;
            });
        }
        property bool outs: false           // the outputs unfolded under the level
        property bool ins: false

        Panel {
            id: panel
            leaving: !lazy.shown
            // under the volume sign, centred on it as far as the screen allows; at the right edge without it
            x: {
                const f = lazy.from, w = parent.width;
                if (!f || !f.visible) return w - width - Theme.s4;
                const c = f.mapToItem(null, f.width / 2, 0).x;
                return Math.round(Math.max(Theme.s4, Math.min(w - width - Theme.s4, c - width / 2)));
            }
            y: Theme.barBottom ? parent.height - height - Theme.s2 : Theme.s2
            width: Theme.px(420)
            height: body.implicitHeight
            Behavior on height { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
            clip: true
            focus: true
            Component.onCompleted: forceActiveFocus()
            Keys.onEscapePressed: Ui.close()
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            opacity: panel.gone ? 0 : 1
            transform: Translate { y: panel.gone ? (Theme.barBottom ? Theme.s2 : -Theme.s2) : 0; Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            Column {
                id: body
                width: parent.width

                // ── head
                Item {
                    width: parent.width; height: Theme.px(48)
                    TypeOn { label: true; x: Theme.px(22); anchors.verticalCenter: parent.verticalCenter; to: "Sound"; delay: 60; step: 30 }
                    IconButton {
                        anchors { right: parent.right; rightMargin: Theme.px(22); verticalCenter: parent.verticalCenter }
                        name: "settings"; color: Theme.ink3
                        onClicked: Ui.showSettings("sound")
                    }
                }

                // ── the output: its level, the others to pick from
                Column {
                    width: parent.width
                    bottomPadding: Theme.px(14)
                    Arrive { delay: 80 }
                    LevelRow {
                        icon: Audio.muted ? "volume-x" : "volume-2"
                        value: Audio.volume; dim: Audio.muted; enabled: Audio.ready
                        device: Audio.device || "No output"
                        chevron: win.sinks.length > 1 ? (win.outs ? "chevron-down" : "chevron-right") : ""
                        onIconClicked: Audio.setMuted(!Audio.muted)
                        onMoved: v => Audio.setVolume(v)
                        onDeviceClicked: win.outs = !win.outs
                    }
                    Column {
                        visible: win.outs
                        width: parent.width
                        topPadding: Theme.px(6)
                        Repeater {
                            model: win.outs ? win.sinks : []
                            ListRow {
                                required property var modelData
                                radio: true; checked: modelData === Pipewire.defaultAudioSink
                                name: win.label(modelData)
                                onClicked: { win.pick(modelData, true); win.outs = false; }
                            }
                        }
                    }
                }

                // ── each app
                Group {
                    title: "Apps"
                    bottomPadding: Theme.px(16)
                    AppLevels {}
                }

                // ── the microphone
                Column {
                    width: parent.width
                    bottomPadding: Theme.px(16)
                    Arrive { delay: 200 }
                    Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                    Item { width: 1; height: Theme.px(17) }
                    LevelRow {
                        icon: Audio.micMuted ? "mic-off" : "mic"
                        value: Audio.micReady ? Audio.source.audio.volume : 0; dim: Audio.micMuted; enabled: Audio.micReady
                        device: Audio.micDevice || "No microphone"
                        chevron: win.sources.length > 1 ? (win.ins ? "chevron-down" : "chevron-right") : ""
                        onIconClicked: Audio.setMicMuted(!Audio.micMuted)
                        onMoved: v => Audio.setMicVolume(v)
                        onDeviceClicked: win.ins = !win.ins
                    }
                    Column {
                        visible: win.ins
                        width: parent.width
                        topPadding: Theme.px(6)
                        Repeater {
                            model: win.ins ? win.sources : []
                            ListRow {
                                required property var modelData
                                radio: true; checked: modelData === Pipewire.defaultAudioSource
                                name: win.label(modelData)
                                onClicked: { win.pick(modelData, false); win.ins = false; }
                            }
                        }
                    }
                }
            }
        }
    }
}
