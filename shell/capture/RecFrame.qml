pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.components
import qs.services

// While a region is recorded: a hairline just outside it (so it is not in the video), corner ticks in the
// signal colour, and below it (above, when there is no room) a small panel with the time, the levels of the
// sounds it takes, pause and stop.
// Only that panel takes the pointer. A whole-screen recording has none of this: the bar's REC says it.
Lazy {
    id: lazy
    want: Shot.recording && !!Shot.recRect && !!Shot.recScreen && !Ui.locked
    exitMs: Theme.mFast

    PanelWindow {
        id: win
        screen: Shot.recScreen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: pill }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "yohaku-rec-frame"

        readonly property var r: Shot.recRect || { x: 0, y: 0, w: 0, h: 0 }
        property real now: Date.now()
        Timer { interval: 500; repeat: true; running: true; triggeredOnStart: true; onTriggered: win.now = Date.now() }

        Item {
            anchors.fill: parent
            opacity: lazy.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }

            // the frame, 2 px outside the region
            Rectangle {
                x: win.r.x - 3; y: win.r.y - 3; width: win.r.w + 6; height: win.r.h + 6
                color: "transparent"; border.width: 1; border.color: Shot.recPaused ? Theme.ink3 : Theme.ink2
            }
            Repeater {
                model: 4
                Item {
                    id: tick
                    required property int index
                    readonly property bool east: index === 1 || index === 2
                    readonly property bool south: index >= 2
                    readonly property real len: Theme.px(12)
                    x: (east ? win.r.x + win.r.w + 3 - len : win.r.x - 3); y: (south ? win.r.y + win.r.h + 3 - len : win.r.y - 3)
                    width: len; height: len
                    Rectangle { x: tick.east ? tick.len - 2 : 0; width: 2; height: tick.len; color: Shot.recPaused ? Theme.ink3 : Theme.signal }
                    Rectangle { y: tick.south ? tick.len - 2 : 0; width: tick.len; height: 2; color: Shot.recPaused ? Theme.ink3 : Theme.signal }
                }
            }

            Panel {
                id: pill
                readonly property bool below: win.r.y + win.r.h + height + Theme.s3 < win.height
                readonly property bool above: win.r.y - height - Theme.s3 > 0
                width: line.implicitWidth + Theme.s2 * 2; height: Theme.px(38)
                x: Math.max(Theme.s2, Math.min(win.width - width - Theme.s2, win.r.x + win.r.w - width + 3))
                y: below ? win.r.y + win.r.h + Theme.s2 + 3 : above ? win.r.y - height - Theme.s2 - 3 : win.r.y + Theme.s2
                Row {
                    id: line
                    anchors.centerIn: parent
                    spacing: Theme.s1
                    Item {
                        width: time.x + time.implicitWidth + Theme.s2; height: Theme.px(30)
                        Rectangle {
                            id: dot
                            x: Theme.s2; anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(7); height: width; radius: width / 2
                            color: Shot.recPaused ? Theme.ink3 : Theme.signal
                            SequentialAnimation on opacity {
                                running: !Shot.recPaused; loops: Animation.Infinite
                                NumberAnimation { to: 0.35; duration: 900; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                            }
                        }
                        Text {
                            id: time
                            anchors.left: dot.right; anchors.leftMargin: Theme.s2; anchors.verticalCenter: parent.verticalCenter
                            text: Shot.clock(Shot.recElapsed(win.now))
                            color: Shot.recPaused ? Theme.ink3 : Theme.ink
                            font.family: Theme.fMono; font.pixelSize: Theme.tSmall; font.weight: Font.Medium
                        }
                    }
                    // the sounds it takes, live
                    Row {
                        visible: Shot.recAudio !== "none"
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(10)
                        rightPadding: Theme.s2
                        Repeater {
                            model: Shot.recAudio === "both" ? ["sys", "mic"] : [Shot.recAudio === "mic" ? "mic" : "sys"]
                            Row {
                                id: src
                                required property string modelData
                                spacing: Theme.px(5)
                                anchors.verticalCenter: parent.verticalCenter
                                Icon { anchors.verticalCenter: parent.verticalCenter; name: src.modelData === "mic" ? "mic" : "volume-2"; size: Theme.px(14); color: Shot.recPaused ? Theme.ink3 : Theme.ink2 }
                                Level { anchors.verticalCenter: parent.verticalCenter; level: src.modelData === "mic" ? Shot.micLevel : Shot.sysLevel; lit: !Shot.recPaused }
                            }
                        }
                    }
                    ToolButton { icon: Shot.recPaused ? "play" : "pause"; size: Theme.px(30); onClicked: Shot.recPause() }
                    ToolButton { icon: "square"; size: Theme.px(30); onClicked: Shot.recStop() }
                }
            }
        }
    }
}
