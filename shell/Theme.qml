pragma Singleton
import QtQuick
import Quickshell

// Yohaku design tokens: mockup/tokens.css one to one. Every colour, size and timing in the shell comes from here.
Singleton {
    id: t

    // colour: warm monochrome, one ink at fixed strengths
    readonly property color bg: "#000000"
    readonly property color base: "#0b0a09"       // panel surface
    readonly property color raised: "#131211"     // hover, selected row
    readonly property color ink: "#cdc4ba"        // bone
    // Settings → Accessibility → More contrast lifts the secondary strengths (set from shell.qml)
    property bool contrast: false
    readonly property color ink2: Qt.rgba(205 / 255, 196 / 255, 186 / 255, contrast ? 0.86 : 0.72)   // secondary text, 6.2:1
    readonly property color ink3: Qt.rgba(205 / 255, 196 / 255, 186 / 255, contrast ? 0.76 : 0.58)   // labels, hints, 4.4:1
    readonly property color ink4: Qt.rgba(205 / 255, 196 / 255, 186 / 255, contrast ? 0.30 : 0.16)   // hairlines only, never text
    readonly property color ink5: Qt.rgba(205 / 255, 196 / 255, 186 / 255, contrast ? 0.12 : 0.07)   // faint fills
    readonly property color hover: Qt.rgba(205 / 255, 196 / 255, 186 / 255, contrast ? 0.08 : 0.05)  // the pointer is over it (shows on grain too)
    readonly property color press: Qt.rgba(205 / 255, 196 / 255, 186 / 255, contrast ? 0.14 : 0.09)  // held down, or the selected item
    readonly property color signal: "#c8553d"     // the one colour: urgent, recording, critical
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.62)                            // behind modal panels

    // scale: one knob for the whole UI (these four follow Settings → Appearance, set from shell.qml)
    property real scale: 1
    property string motion: "full"          // "full" · "reduced" (half length) · "off"
    property bool grain: true
    property string barSize: "default"      // "compact" · "default" · "roomy"
    property bool barBottom: false          // the bar along the bottom edge; popups then rise from it
    function px(v) { return Math.round(v * scale); }

    // type (fonts live in the repo; nothing is installed system-wide)
    // Settings → Fonts may name other families ("" = these bundled ones); set from shell.qml
    property string chosenUi: ""
    property string chosenDisplay: ""
    property string chosenMono: ""
    readonly property string fDisplay: chosenDisplay || (literata.status === FontLoader.Ready ? literata.name : "serif")
    readonly property string fUi: chosenUi || (inter.status === FontLoader.Ready ? inter.name : "sans-serif")
    readonly property string fMono: chosenMono || (jetbrains.status === FontLoader.Ready ? jetbrains.name : "monospace")
    readonly property string fCjk: "Noto Serif CJK JP"

    readonly property real tLabel: 11 * scale
    readonly property real tSmall: 12 * scale
    readonly property real tBody: 13.5 * scale
    readonly property real tTitle: 15 * scale
    readonly property real tH2: 34 * scale
    readonly property real tH1: 64 * scale
    readonly property real trackLabel: 0.22     // em, for uppercase labels

    // space (4 px grid) and shape
    readonly property int s1: px(4)
    readonly property int s2: px(8)
    readonly property int s3: px(12)
    readonly property int s4: px(16)
    readonly property int s5: px(24)
    readonly property int s6: px(32)
    readonly property int s7: px(48)
    readonly property int s8: px(72)
    readonly property int barH: px(barSize === "compact" ? 28 : barSize === "roomy" ? 40 : 34)
    readonly property int hair: 1
    readonly property int tick: px(9)

    // motion: arrive with emphasis, leave faster with ease-out
    readonly property real _m: motion === "off" ? 0 : motion === "reduced" ? 0.5 : 1
    readonly property int mFast: Math.round(140 * _m)
    readonly property int mBase: Math.round(240 * _m)
    readonly property int mSlow: Math.round(420 * _m)
    readonly property var easeOut: [0.2, 0.8, 0.2, 1, 1, 1]
    readonly property var easeEmph: [0.05, 0.7, 0.1, 1, 1, 1]

    // fonts stay in the repo (themes/fonts); Qt.resolvedUrl on a folder does not survive qs path remapping
    readonly property string fontDir: "file://" + Quickshell.shellDir + "/../themes/fonts/"
    FontLoader { id: inter; source: t.fontDir + "Inter%5Bopsz,wght%5D.ttf" }
    FontLoader { source: t.fontDir + "Inter-Italic%5Bopsz,wght%5D.ttf" }
    FontLoader { id: jetbrains; source: t.fontDir + "JetBrainsMono%5Bwght%5D.ttf" }
    FontLoader { source: t.fontDir + "JetBrainsMono-Italic%5Bwght%5D.ttf" }
    FontLoader { id: literata; source: t.fontDir + "Literata%5Bopsz,wght%5D.ttf" }
    FontLoader { source: t.fontDir + "Literata-Italic%5Bopsz,wght%5D.ttf" }   // same family, italic style
}
