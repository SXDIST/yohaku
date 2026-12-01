pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Player: drops from the bar's now-playing indicator, centred under the bar. Cover and track on the
// left; synced lyrics or the equalizer on the right; the spectrum along the bottom on the same log
// frequency axis as the equalizer, so the EQ curve sits on the music itself. Lives only while open.
//
//   Esc close · Tab lyrics ⇄ equalizer · Space play/pause · ←→ seek (5 s; Settings → Music) · Mod+M toggles
Lazy {
    id: lazy
    exitMs: Math.round(700 * Theme._m) + Theme.mSlow     // the close plays the open backwards (components/Reverse)
    required property var bar
    want: Ui.open === "player" && Ui.screen === bar.screen

    PanelWindow {
        id: win
        screen: lazy.bar.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Normal
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "yohaku-player"
        // closing takes about as long as opening: the keyboard and the pointer go back at once
        WlrLayershell.keyboardFocus: panel.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: panel.leaving ? passThrough : null
        property Region passThrough: Region {}

        // off the panel = outside: close (see control/Control.qml for why this is a full-screen layer)
        MouseArea { anchors.fill: parent; onClicked: Ui.close() }

        property string tab: Prefs.playerTab   // "lyrics" · "eq"; opens on Settings → Music's choice
        readonly property bool eq: tab === "eq"
        // the switch between the two as one number, 0 lyrics … 1 equalizer: every size and place in the panel
        // is drawn from it, so the whole panel moves as one and no animation restarts under another
        property real mix: eq ? 1 : 0
        Behavior on mix { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
        function fade(from, to) { return Math.max(0, Math.min(1, (mix - from) / (to - from))); }

        Component.onCompleted: { Media.watch(); Lyrics.watch(); Cava.watch(true); Eq.watch(); }
        Component.onDestruction: { Media.unwatch(); Lyrics.unwatch(); Cava.unwatch(true); Eq.unwatch(); }

        Panel {
            id: panel
            leaving: !lazy.shown
            anchors.horizontalCenter: parent.horizontalCenter; y: Theme.barBottom ? parent.height - height - Theme.s2 : Theme.s2
            width: Theme.px(1240)
            height: head.height + body.height + spectrum.height
            clip: true
            focus: true
            Component.onCompleted: forceActiveFocus()
            MouseArea { anchors.fill: parent }       // clicks on the panel stay on the panel

            opacity: panel.gone ? 0 : 1
            transform: Translate { y: panel.gone ? (Theme.barBottom ? Theme.s2 : -Theme.s2) : 0; Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } } }
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            Keys.onPressed: ev => {
                if (ev.key === Qt.Key_Escape) Ui.close();
                else if (ev.key === Qt.Key_Tab || ev.key === Qt.Key_Backtab) win.tab = win.eq ? "lyrics" : "eq";
                else if (ev.key === Qt.Key_Space) Media.toggle();
                else if (ev.key === Qt.Key_Left) Media.seek(Math.max(0, Media.position - Prefs.seekStep));
                else if (ev.key === Qt.Key_Right) Media.seek(Math.min(Media.length, Media.position + Prefs.seekStep));
                else return;
                ev.accepted = true;
            }

            // ── header: source · tabs · output and preset
            Item {
                id: head
                width: parent.width; height: Theme.px(52)
                Row {
                    x: Theme.px(24); anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(10)
                    // the words type themselves as the panel drops (components/TypeOn, the OSD's way)
                    TypeOn { label: true; to: Media.has ? "Now playing" : "Nothing playing"; delay: 60; step: 30 }
                    TypeOn { label: true; to: Media.source; color: Theme.ink2; delay: 260; step: 30 }
                }
                Row {
                    id: tabs
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: parent.height
                    spacing: Theme.px(30)
                    Repeater {
                        model: [{ k: "lyrics", t: "Lyrics" }, { k: "eq", t: "Equalizer" }]
                        Item {
                            id: tb
                            required property var modelData
                            required property int index
                            width: tl.implicitWidth; height: parent.height
                            TypeOn { id: tl; label: true; anchors.centerIn: parent; to: tb.modelData.t; delay: 140 + tb.index * 120; step: 30
                                     color: win.tab === tb.modelData.k ? Theme.ink : th.containsMouse ? Theme.ink2 : Theme.ink3 }
                            MouseArea { id: th; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.tab = tb.modelData.k }
                        }
                    }
                }
                Rectangle {   // sliding underline
                    readonly property Item on: tabs.children[win.eq ? 1 : 0] || null
                    x: tabs.x + (on ? on.x : 0); y: parent.height - 1
                    width: on ? on.width - Theme.tLabel * Theme.trackLabel : 0; height: 1; color: Theme.ink
                    Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                    Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                }
                Row {
                    anchors { right: parent.right; rightMargin: Theme.px(24); verticalCenter: parent.verticalCenter }
                    spacing: Theme.px(10)
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: Audio.headphones ? "headphones" : "speaker"; size: 12; color: Theme.ink3 }
                    TypeOn { to: Audio.device; color: Theme.ink2; font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tSmall }); delay: 200; step: 24 }
                    Text { visible: Eq.running && Eq.base !== ""; text: "·"; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
                    Text { visible: Eq.running && Eq.base !== ""; text: Eq.base + (Eq.edited ? " · edited" : "") + (Eq.bypassed ? " · bypassed" : ""); color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink4 }
            }

            // ── body: track on the left, lyrics or equalizer on the right
            Item {
                id: body
                y: head.height
                width: parent.width
                readonly property real lyricsHeight: Math.max(Theme.px(470), np.fullHeight)
                readonly property real eqHeight: Theme.px(300)
                height: lyricsHeight + (eqHeight - lyricsHeight) * win.mix
                NowPlaying { id: np; width: Theme.px(400); height: parent.height; mix: win.mix }
                Rectangle { x: np.width; width: 1; height: parent.height; color: Theme.ink4 }
                // each side keeps its own height while the body changes round it (the lyrics never re-centre
                // mid-switch); the body clips them. The lyrics go out first, the equalizer comes in after.
                Item {
                    x: np.width + 1; width: parent.width - x; height: parent.height
                    clip: true
                    LyricsView {
                        width: parent.width; height: body.lyricsHeight
                        opacity: 1 - win.fade(0, 0.5); visible: opacity > 0
                    }
                    Loader {
                        width: parent.width; height: body.eqHeight
                        property bool seen: false        // made the first time it is asked for, then kept until the player closes
                        active: win.eq || seen
                        onLoaded: seen = true
                        opacity: win.fade(0.4, 1); visible: opacity > 0
                        sourceComponent: EqView {}
                    }
                }
            }

            // ── spectrum, with the EQ curve over it in equalizer mode
            Item {
                id: spectrum
                y: head.height + body.height
                width: parent.width
                readonly property real rows: 20 + 20 * win.mix      // the matrix grows a row at a time
                readonly property int dot: Theme.px(4)
                readonly property int gap: Theme.px(3)
                readonly property real mw: parent.width - Theme.px(48)
                height: Theme.px(22) + rows * (dot + gap) - gap + Theme.px(10 + 14 + 14)
                Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
                Spectrum {
                    id: sp
                    x: Theme.px(24); y: Theme.px(22)
                    cols: Math.floor((spectrum.mw + spectrum.gap) / (spectrum.dot + spectrum.gap))
                    rows: spectrum.rows
                    dotSize: spectrum.dot; gap: spectrum.gap
                    values: Cava.values; peakValues: Cava.peaks; showPeaks: true
                }
                EqOverlay {
                    visible: opacity > 0 && Eq.running && Eq.doc !== null
                    opacity: win.fade(0.4, 1)
                    x: sp.x; y: sp.y; width: sp.width; height: sp.height
                }
                // log axis 20 Hz – 20 kHz, the same mapping as cava's bands and the EQ
                Item {
                    x: sp.x; y: sp.y + sp.height + Theme.px(10)
                    width: sp.width; height: Theme.px(14)
                    Repeater {
                        model: [[32, "32"], [64, "64"], [125, "125"], [250, "250"], [500, "500"], [1000, "1k"], [2000, "2k"], [4000, "4k"], [8000, "8k"], [16000, "16k"]]
                        Text {
                            required property var modelData
                            x: Eq.posOf(modelData[0]) * parent.width - width / 2
                            text: modelData[1]; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(10.5)
                        }
                    }
                }
            }
        }
    }
}
