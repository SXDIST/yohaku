pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// On-screen display: one small panel above the bottom edge, for changes made without looking.
// The window exists only while shown (1.5 s by default; Settings → Notifications); it never takes input or keyboard focus.
Scope {
    id: osd
    property string kind: ""        // volume · output · mic · layout · dnd · brightness
    property real level: 0          // brightness, 0…1: the backlight keys (yohaku brightness) report it
    property bool want: false

    property bool armed: false      // nothing at startup: values settle first
    Timer { running: true; interval: 2000; onTriggered: osd.armed = true }
    Timer { id: hide; interval: Prefs.osdMs; onTriggered: osd.want = false }

    function show(k) { kind = k; want = true; hide.restart(); }
    function brightness(percent) { level = Math.max(0, Math.min(1, percent / 100)); pop("brightness"); }
    function pop(k) {
        if (!armed || Ui.locked || !Prefs.osd) return;
        // a device change also changes the volume: the output view already shows it, keep it
        if (k === "volume" && kind === "output" && want) { hide.restart(); return; }
        kind = k; want = true; hide.restart();
    }

    Connections {
        target: Audio
        function onVolumeChanged() { osd.pop("volume"); }
        function onMutedChanged() { osd.pop("volume"); }
        function onDeviceChanged() { osd.pop("output"); }
        function onMicMutedChanged() { osd.pop("mic"); }
    }
    Connections { target: Niri; function onLayoutIdxChanged() { osd.pop("layout"); } }
    Connections { target: Notifs; function onDndChanged() { osd.pop("dnd"); } }

    Lazy {
        id: lazy
        want: osd.want
        PanelWindow {
            screen: Ui.screen
            anchors.bottom: true
            margins.bottom: Theme.s8
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: Theme.px(380)
            implicitHeight: box.height + Theme.px(12)
            color: "transparent"
            mask: Region {}                         // clicks pass through
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "yohaku-osd"

            Panel {
                id: box
                width: parent.width
                height: Math.max(Theme.px(54), body.implicitHeight + Theme.s4 * 2)
                y: lazy.shown ? 0 : Theme.px(8)
                opacity: lazy.shown ? 1 : 0
                Behavior on y { NumberAnimation { duration: lazy.shown ? Theme.mBase : Theme.mFast; easing.type: Easing.BezierSpline; easing.bezierCurve: lazy.shown ? Theme.easeEmph : Theme.easeOut } }
                Behavior on opacity { NumberAnimation { duration: lazy.shown ? Theme.mBase : Theme.mFast; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut } }

                Column {
                    id: body
                    x: Theme.px(20); width: parent.width - Theme.px(40)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(14)

                    // headline: icon, title, subtitle, end text
                    Item {
                        width: parent.width
                        height: headRow.implicitHeight
                        visible: osd.kind !== "volume" && osd.kind !== "brightness"
                        Row {
                            id: headRow
                            spacing: Theme.s4
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                size: Theme.px(18); color: Theme.ink
                                name: ({ output: Audio.headphones ? "headphones" : "speaker",
                                    mic: Audio.micMuted ? "mic-off" : "mic",
                                    layout: "keyboard",
                                    dnd: Notifs.dnd ? "bell-off" : "bell" })[osd.kind] || "info"
                            }
                            // keyboard layouts: all codes, the current one underlined
                            Row {
                                visible: osd.kind === "layout"
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.px(14)
                                Repeater {
                                    model: osd.kind === "layout" ? Niri.layouts : []
                                    Text {
                                        required property string modelData
                                        required property int index
                                        readonly property bool on: index === Niri.layoutIdx
                                        text: Niri.shortName(modelData)
                                        color: on ? Theme.ink : Theme.ink3
                                        font.family: Theme.fMono; font.pixelSize: Theme.px(15); font.weight: Font.Medium
                                        renderType: Text.NativeRendering
                                        Rectangle { visible: parent.on; anchors.top: parent.bottom; anchors.topMargin: Theme.px(4); width: parent.width; height: 1; color: Theme.ink }
                                    }
                                }
                            }
                            Column {
                                visible: osd.kind !== "layout"
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.px(3)
                                Text {
                                    text: ({ output: Audio.device,
                                        mic: Audio.micMuted ? "Microphone muted" : "Microphone on",
                                        dnd: Notifs.dnd ? "Do not disturb" : "Notifications on" })[osd.kind] || ""
                                    color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(14)
                                }
                                Text {
                                    text: ({ output: (Audio.bluetooth ? "Bluetooth · " : "") + "now playing here",
                                        mic: Audio.micDevice,
                                        dnd: Notifs.dnd ? "Notifications wait in the centre" : "" })[osd.kind] || ""
                                    visible: text !== ""
                                    color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                                }
                            }
                        }
                        // the full layout name only here; the bar keeps the short code
                        Text {
                            visible: osd.kind === "layout"
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            text: Niri.layouts[Niri.layoutIdx] || ""
                            color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.tSmall
                        }
                    }
                    // a rail: volume changes, a new output (its own level, so a jump shows), brightness
                    Row {
                        width: parent.width
                        spacing: Theme.s4
                        visible: osd.kind === "volume" || osd.kind === "output" || osd.kind === "brightness"
                        readonly property bool lit: osd.kind === "brightness"
                        Icon {
                            visible: osd.kind !== "output"
                            anchors.verticalCenter: parent.verticalCenter
                            size: Theme.px(18)
                            name: parent.lit ? "sun" : Audio.muted ? "volume-x" : "volume-2"
                            color: !parent.lit && Audio.muted ? Theme.ink3 : Theme.ink
                        }
                        Rail {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - value.width - Theme.s4 - (osd.kind !== "output" ? Theme.px(18) + Theme.s4 : 0)
                            value: parent.lit ? osd.level : Audio.volume
                            dim: !parent.lit && Audio.muted
                        }
                        Text {
                            id: value
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(26)
                            horizontalAlignment: Text.AlignRight
                            text: Math.round((parent.lit ? osd.level : Audio.volume) * 100)
                            color: !parent.lit && Audio.muted ? Theme.ink3 : Theme.ink
                            font.family: Theme.fMono; font.pixelSize: Theme.px(13)
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
}
