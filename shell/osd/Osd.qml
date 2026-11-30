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
    property real lift: 0           // room kept below for the dictation card while it shows (osd/DictationCard)

    property bool armed: false      // nothing at startup: values settle first
    Timer { running: true; interval: 2000; onTriggered: osd.armed = true }
    // time's up: the words backspace away first, then the panel goes (`closing`), as it came in reverse
    Timer { id: hide; interval: Prefs.osdMs; onTriggered: { osd.closing = true; osd.kick(); } }
    property bool closing: false

    function show(k) { closing = false; if (!(want && kind === k)) typed = ""; kind = k; want = true; hide.restart(); kick(); }
    function brightness(percent) { level = Math.max(0, Math.min(1, percent / 100)); pop("brightness"); }
    function pop(k) {
        if (!armed || Ui.locked || !Prefs.osd) return;
        // a device change also changes the volume: the output view already shows it, keep it
        if (k === "volume" && kind === "output" && want && !closing) { hide.restart(); return; }
        closing = false;
        // a fresh panel types from empty; a panel already showing this value types on from what it shows
        const same = kind === k || (kind === "output" && k === "volume") || (kind === "volume" && k === "output");
        if (!(want && same)) typed = "";
        kind = k; want = true; hide.restart();
        kick();
    }

    // the layout name and the level number type themselves: the old text backspaces to the shared start,
    // the new one types on. A run of changes (a scrolled volume) is chased by one running typer.
    readonly property string layoutName: Niri.layouts[Niri.layoutIdx] || ""
    readonly property string target: closing ? "" : kind === "layout" ? layoutName
        : kind === "brightness" ? String(Math.round(level * 100))
        : kind === "volume" || kind === "output" ? String(Math.round(Audio.volume * 100)) : ""
    property string typed: ""
    onTargetChanged: kick()
    function kick() {
        if (Theme._m === 0) { typed = target; if (closing) want = false; return; }
        if (!typer.running) typer.start();
    }
    Timer {
        id: typer
        repeat: true
        interval: Math.round(48 * Theme._m)
        onTriggered: {
            const t = osd.target;
            // closing, it backspaces a little quicker than it typed
            if (!t.startsWith(osd.typed)) { osd.typed = osd.typed.slice(0, -1); interval = Math.round((osd.closing ? 26 : 28) * Theme._m); }
            else if (osd.typed.length < t.length) { osd.typed = t.slice(0, osd.typed.length + 1); interval = Math.round(48 * Theme._m); }
            else { stop(); if (osd.closing) osd.want = false; }
        }
    }

    // what types: the display face, light italic (Settings → Fonts → Titles and clock)
    readonly property font typeFont: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(15), weight: Font.Light, italic: true })
    // a hairline caret after the typed text while it types, fading once the text is whole
    component Caret: Rectangle {
        x: parent.advance + Theme.px(3)
        anchors.verticalCenter: parent.verticalCenter
        width: 1; height: Theme.px(13)
        color: parent.color
        opacity: typer.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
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
            margins.bottom: Theme.s8 + osd.lift
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: Theme.px(380)
            implicitHeight: box.height + Theme.px(12)
            color: "transparent"
            mask: Region {}                         // clicks pass through
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "yohaku-osd"

            Panel {
                id: box
                // an output change needs room for the device name; everything else hugs its content: a level
                // is a short rail, a headline (layout, mic, dnd) its text. The window keeps its width and the
                // panel narrows inside it, so a change animates without resizing a surface.
                readonly property bool rail: osd.kind === "output"
                readonly property real hug: (osd.kind === "layout"
                    ? Theme.px(18) + Theme.s4 + nameMetrics.advanceWidth + Theme.px(6)
                    : osd.kind === "volume" || osd.kind === "brightness"
                    ? Theme.px(18) + Theme.s4 + Theme.px(120) + Theme.s4 + value.width
                    : headRow.implicitWidth) + Theme.px(48)
                width: rail ? parent.width : Math.min(parent.width, hug)
                x: (parent.width - width) / 2
                Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                height: Math.max(Theme.px(48), body.implicitHeight + Theme.s4 * 2)
                y: lazy.shown ? 0 : Theme.px(8)
                opacity: lazy.shown ? 1 : 0
                Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: lazy.shown ? Theme.easeEmph : Theme.easeOut } }
                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeOut } }

                Column {
                    id: body
                    x: Theme.px(24); width: parent.width - Theme.px(48)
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
                            // the layout name in the display face (Settings → Fonts → Titles and clock)
                            Typed {
                                id: name
                                visible: osd.kind === "layout"
                                anchors.verticalCenter: parent.verticalCenter
                                text: visible ? osd.typed : ""
                                font: osd.typeFont
                                // a hairline caret while it types, fading once the name is whole
                                Caret {}
                            }
                            TextMetrics {
                                id: nameMetrics
                                text: osd.layoutName
                                font: osd.typeFont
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
                        // the number types like the layout name: same face, same caret
                        Typed {
                            id: value
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(34)
                            text: parent.visible ? osd.typed : ""
                            font: osd.typeFont
                            color: !parent.lit && Audio.muted ? Theme.ink3 : Theme.ink
                            Behavior on color { ColorAnimation { duration: Theme.mBase } }
                            Caret {}
                        }
                    }
                }
            }
        }
    }
}
