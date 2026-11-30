pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// Dictation (Voxtype, services/Dictation): a small card above the bottom edge (or under the bar) while it
// listens and writes, then a moment of how it went. The voice is drawn as the spectrum's dots: the last 2.5 s
// of the microphone's level, mirrored about a centre line, new sound entering at the right. The word types
// itself like the OSD's: Listening → Writing → "42 characters". With Words as you speak on, the word is the
// phrase being said (a draft, services/Dictation), typed on as it is heard, and the card ends on what Voxtype
// typed; a long phrase scrolls, its start fading under the left edge. A click on the card stops and writes
// now; × throws the recording away. The window exists only while shown and never takes the keyboard.
Scope {
    id: root
    readonly property bool on: Prefs.data.dictCard
    readonly property bool top: Prefs.data.dictPlace === "top"
    readonly property bool want: on && !Ui.locked && (Dictation.active || !!Dictation.result)
    // the card goes as it came, in reverse: the word backspaces away (near the pace it typed), then the card fades
    property bool erasing: false
    // the OSD steps up while this sits at the bottom (osd/Osd.qml)
    readonly property bool atBottom: lazy.active && !top
    readonly property real cardH: Theme.px(48)

    // what the card says, typed like the OSD's words: the old text backspaces to the shared start, the new types on
    readonly property bool liveOn: Dictation.liveLang !== ""
    // functions, not bindings: read in onTargetChanged, a binding changed in the same step can still be stale
    function wordsNow() { return Dictation.active ? Dictation.liveLine !== "" : !!Dictation.result && Dictation.result.kind === "ok" && Dictation.typedText !== ""; }
    function targetNow() {
        return Dictation.active && Dictation.liveLine ? Dictation.liveLine
            : Dictation.listening ? "Listening" : Dictation.busy ? "Writing"
            : wordsNow() ? Dictation.typedText : Dictation.resultText;
    }
    // while it erases, the card keeps the room of what it last said (it does not shrink under the backspacing)
    // (and its mark: the × and the signal colour of a bad end stay while it goes)
    property string kept: ""
    property bool keptWords: false
    property string keptBad: ""             // "", "x" or "mic-off"
    function badNow() { const r = Dictation.result; return !r || r.kind === "ok" ? "" : r.kind === "off" ? "mic-off" : "x"; }
    readonly property string bad: erasing ? keptBad : badNow()
    readonly property bool wordsShown: erasing ? keptWords : wordsNow()
    readonly property string target: erasing ? "" : targetNow()
    readonly property string room: erasing ? kept : target
    property string typed: ""
    onTargetChanged: {
        const t = targetNow();
        if (!erasing && t !== "") { kept = t; keptWords = wordsNow(); keptBad = badNow(); }
        kick();
    }
    onWantChanged: {
        if (want) { if (!erasing) typed = ""; erasing = false; kick(); }
        else if (typed !== "" && Theme._m > 0) { erasing = true; kick(); }
    }
    function kick() {
        if (!want && !erasing) return;
        if (Theme._m === 0) { typed = target; return; }
        if (!typer.running) typer.start();
    }
    Timer {
        id: typer
        repeat: true
        interval: Math.round(44 * Theme._m)
        // one character a step; a long way behind (a phrase heard faster than it types) takes several, so the
        // words never lag more than half a second
        onTriggered: {
            const t = root.target, d = root.typed;
            if (root.erasing) {
                root.typed = d.slice(0, d.length - Math.max(1, Math.ceil(d.length / 12)));
                interval = Math.round(35 * Theme._m);
                if (root.typed === "") { stop(); root.erasing = false; }
            } else if (!t.startsWith(d)) {
                let k = 0;
                while (k < d.length && d[k] === t[k]) k++;
                root.typed = d.slice(0, d.length - Math.max(1, Math.ceil((d.length - k) / 8)));
                interval = Math.round(22 * Theme._m);
            } else if (d.length < t.length) {
                root.typed = t.slice(0, d.length + Math.max(1, Math.ceil((t.length - d.length) / 10)));
                interval = Math.round(44 * Theme._m);
            } else stop();
        }
    }

    Lazy {
        id: lazy
        want: root.want || root.erasing
        PanelWindow {
            id: win
            screen: Ui.screen
            anchors.bottom: !root.top
            anchors.top: root.top
            margins.bottom: Theme.s8
            margins.top: Theme.s3
            exclusionMode: root.top ? ExclusionMode.Normal : ExclusionMode.Ignore
            implicitWidth: Theme.px(root.liveOn ? 680 : 440)
            implicitHeight: root.cardH + Theme.px(12)
            color: "transparent"
            mask: Region { item: box }                       // only the card takes the pointer
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "yohaku-dictation"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // the level runs only while a card shows it
            Component.onCompleted: Dictation.watchLevel()
            Component.onDestruction: Dictation.unwatchLevel()

            Panel {
                id: box
                readonly property bool live: Dictation.active
                // hugs what it holds: the word and, while it listens or writes, the voice, the time and ×
                width: Math.min(parent.width, row.implicitWidth + Theme.px(40))
                x: (parent.width - width) / 2
                height: root.cardH
                y: lazy.shown ? (root.top ? 0 : Theme.px(12)) : (root.top ? -Theme.px(8) : Theme.px(20))
                opacity: lazy.shown ? 1 : 0
                Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                Behavior on y { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: lazy.shown ? Theme.easeEmph : Theme.easeOut } }
                Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                clip: true

                // the pointer over it: the card lifts; a click stops and writes what was said
                // (off: it opens Settings → Dictation, where it is turned on or installed)
                readonly property bool off: !!Dictation.result && Dictation.result.kind === "off"
                readonly property bool clickable: Dictation.listening || off
                Rectangle { anchors.fill: parent; anchors.margins: 1; color: hit.pressed ? Theme.press : Theme.hover; opacity: hit.containsMouse && box.clickable ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: box.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (Dictation.listening) Dictation.stop();
                        else if (box.off) { Dictation.result = null; Ui.showSettings("dictation"); }
                    }
                }

                // writing: a hairline runs along the edge that faces the screen's middle (no spinners)
                Rectangle {
                    id: run
                    visible: Dictation.busy
                    y: root.top ? box.height - 2 : 1
                    height: 1; width: box.width * 0.28
                    color: Theme.ink2
                    NumberAnimation on x {
                        running: run.visible && Theme._m > 0
                        loops: Animation.Infinite
                        from: -run.width; to: box.width
                        duration: 1100; easing.type: Easing.InOutSine
                    }
                }

                Row {
                    id: row
                    x: Theme.px(20)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(14)

                    // a bone square breathing while it listens (REC's square, in ink: this one is yours);
                    // a tick after it typed; the signal colour when it went wrong
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.px(16); height: width
                        Rectangle {
                            id: dot
                            visible: box.live
                            anchors.centerIn: parent
                            width: Theme.px(7); height: width
                            color: Theme.ink
                            opacity: Dictation.busy ? 0.45 : 1
                            SequentialAnimation on opacity {
                                running: Dictation.listening && Theme._m > 0; loops: Animation.Infinite
                                NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                            }
                        }
                        Icon {
                            visible: !box.live
                            anchors.centerIn: parent
                            size: Theme.px(15)
                            name: root.bad || "check"
                            color: root.bad ? Theme.signal : Theme.ink
                        }
                    }

                    // the word, in the display face like the OSD's; with the words as you speak, a window onto
                    // the end of the phrase
                    Item {
                        id: words
                        anchors.verticalCenter: parent.verticalCenter
                        // the whole word's room, so the card does not shrink and grow under a backspacing typer;
                        // spoken words only widen it (up to `most`) until the card goes
                        readonly property real most: Theme.px(360)
                        readonly property real need: Math.max(word.advance, metrics.advanceWidth) + Theme.px(5)
                        property real grown: 0
                        onNeedChanged: if (root.wordsShown) grown = Math.min(most, Math.max(grown, need))
                        width: root.wordsShown ? Math.max(grown, Math.min(most, need)) : need
                        height: word.implicitHeight
                        clip: root.wordsShown
                        Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph } }
                        Typed {
                            id: word
                            // the end stays in view: what does not fit slides out at the left
                            x: Math.min(0, words.width - advance - Theme.px(5))
                            Behavior on x { NumberAnimation { duration: Theme.mFast; easing.type: Easing.OutCubic } }
                            text: root.typed
                            font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(15), weight: Font.Light, italic: true })
                            color: root.bad && !box.live ? Theme.signal : root.wordsShown && !box.live ? Theme.ink2 : Theme.ink
                            Behavior on color { ColorAnimation { duration: Theme.mBase } }
                            TextMetrics { id: metrics; font: word.font; text: root.wordsShown ? "" : root.room }
                            Rectangle {
                                x: parent.advance + Theme.px(3)
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1; height: Theme.px(13)
                                color: parent.color
                                opacity: typer.running ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Theme.mSlow; easing.type: Easing.OutCubic } }
                            }
                        }
                        // the start of a long phrase fades out at the edge instead of being cut: the words
                        // themselves go transparent (a fill over them would show against the grain); only
                        // while something is out of view
                        layer.enabled: word.x < -1
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: fade
                            maskThresholdMin: 0
                            maskSpreadAtMin: 1
                        }
                    }
                    Item {
                        id: fade
                        visible: false
                        layer.enabled: true
                        width: words.width; height: words.height
                        Rectangle {
                            width: Theme.px(32); height: parent.height
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 1; color: "white" }
                            }
                        }
                        Rectangle { x: Theme.px(32); width: parent.width - x; height: parent.height; color: "white" }
                    }

                    // the voice: two dot matrices about a centre line, the lower one mirrored
                    Item {
                        id: voice
                        visible: box.live
                        anchors.verticalCenter: parent.verticalCenter
                        width: up.width; height: up.height * 2 + Theme.px(1)
                        opacity: Dictation.busy ? 0.35 : 1
                        Behavior on opacity { NumberAnimation { duration: Theme.mBase } }
                        readonly property var values: Dictation.wave
                        Spectrum {
                            id: up
                            cols: 44; rows: 5
                            dotSize: 2; gap: 1; off: 0.08
                            values: voice.values
                        }
                        Spectrum {
                            y: up.height + Theme.px(1)
                            cols: 44; rows: 5
                            dotSize: 2; gap: 1; off: 0.08
                            values: voice.values
                            transform: Scale { yScale: -1; origin.y: up.height / 2 }
                        }
                    }

                    // the time; the last ten seconds before the limit count down in the signal colour
                    Text {
                        visible: box.live
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property bool ending: Dictation.listening && Dictation.left >= 0 && Dictation.left <= 10
                        text: ending ? "−" + Dictation.clock(Dictation.left) : Dictation.clock(Dictation.elapsed)
                        color: ending ? Theme.signal : Theme.ink2
                        font.family: Theme.fMono; font.pixelSize: Theme.px(12); font.weight: Font.Medium
                        renderType: Text.NativeRendering
                        width: Theme.px(36)
                    }

                    // throw it away
                    IconButton {
                        visible: box.live
                        anchors.verticalCenter: parent.verticalCenter
                        name: "x"; size: 14; color: Theme.ink3
                        onClicked: Dictation.cancel()
                    }
                }
            }
        }
    }
}
