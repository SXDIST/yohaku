pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// Equalizer side of the player: Easy Effects presets (the working copy has SAVE), the pre-amp, and the
// effect chain with a switch per effect plus Bypass all. The curve itself is edited on the spectrum.
Item {
    id: root

    // Easy Effects not running: one line and a way to start it
    Column {
        visible: !Eq.running
        anchors { left: parent.left; leftMargin: Theme.px(40); verticalCenter: parent.verticalCenter }
        spacing: Theme.px(18)
        Text { text: "Easy Effects isn’t running."; color: Theme.ink2; font.family: Theme.fDisplay; font.weight: Font.Light; font.italic: true; font.pixelSize: Theme.px(30) }
        Text { text: "The equalizer is its output chain. Start it, and the presets show up here."; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
        Rectangle {
            width: sl.implicitWidth + Theme.px(20); height: Theme.px(28)
            color: sh.containsMouse ? Theme.ink : "transparent"; border.width: 1; border.color: Theme.ink3
            Label { id: sl; anchors.centerIn: parent; text: "Start Easy Effects"; color: sh.containsMouse ? Theme.base : Theme.ink }
            MouseArea { id: sh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: { Niri.spawn(["easyeffects", "--service-mode", "--hide-window"]); recheck.start(); } }
        }
        Timer { id: recheck; interval: 2500; onTriggered: Eq.refresh() }
    }

    Row {
        visible: Eq.running
        x: Theme.px(40); y: Theme.px(28)
        width: parent.width - Theme.px(80)
        spacing: Theme.px(48)

        // presets
        Column {
            width: (parent.width - parent.spacing) / 2
            Label { text: "Presets · Easy Effects"; bottomPadding: Theme.px(14) }
            Repeater {
                model: Eq.presets
                Item {
                    id: chip
                    required property var modelData
                    required property int index
                    readonly property bool on: Eq.base === modelData
                    width: parent.width; height: Theme.px(36)
                    Rectangle { visible: chip.index > 0; width: parent.width; height: 1; color: Theme.ink5 }
                    Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(10); anchors.rightMargin: -Theme.px(10); color: Theme.hover; opacity: ch.containsMouse && !chip.on ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                    MouseArea { id: ch; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (!chip.on || Eq.edited) Eq.select(chip.modelData) }
                    Radio { anchors.verticalCenter: parent.verticalCenter; x: 1; checked: chip.on }
                    Text {
                        x: Theme.px(26); anchors.verticalCenter: parent.verticalCenter
                        text: chip.modelData + (chip.on && Eq.edited ? " · edited" : "")
                        color: chip.on ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.tBody
                    }
                    Row {
                        visible: chip.on && Eq.edited
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: Theme.px(8)
                        Repeater {
                            model: [{ t: "Revert", f: () => Eq.select(Eq.base) }, { t: "Save", f: () => Eq.save() }]
                            Rectangle {
                                id: b
                                required property var modelData
                                width: bl.implicitWidth + Theme.px(18); height: Theme.px(24)
                                color: bh.containsMouse ? Theme.ink : "transparent"; border.width: 1; border.color: Theme.ink3
                                Label { id: bl; anchors.centerIn: parent; text: b.modelData.t; color: bh.containsMouse ? Theme.base : Theme.ink }
                                MouseArea { id: bh; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.modelData.f() }
                            }
                        }
                    }
                }
            }
            Text {
                visible: Eq.presets.length === 0
                text: "No output presets yet."; color: Theme.ink3; font.family: Theme.fDisplay; font.italic: true; font.pixelSize: Theme.px(15)
            }
            // pre-amp: −12…+12 dB, applied on release
            Item {
                visible: Eq.doc !== null
                width: parent.width; height: Theme.px(22 + 14)
                Text { y: Theme.px(22); text: "Pre-amp"; color: Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
                Slider {
                    x: Theme.px(84); y: Theme.px(22) + Theme.px(7) - height / 2
                    width: parent.width - x - Theme.px(70)
                    value: (Eq.preamp + 12) / 24
                    step: 0.5 / 24
                    onMoved: v => Eq.setPreamp(Math.round((v * 24 - 12) * 2) / 2)
                    onReleased: Eq.commit()
                }
                Text { anchors.right: parent.right; y: Theme.px(22); text: Eq._db(Eq.preamp); color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.tSmall }
            }
        }

        // chain
        Column {
            width: (parent.width - parent.spacing) / 2
            Label { text: "Chain"; bottomPadding: Theme.px(14) }
            Repeater {
                model: Eq.chain.concat([{ key: "", name: "Bypass all", on: Eq.bypassed, sub: "Hear the track untouched" }])
                Item {
                    id: fx
                    required property var modelData
                    required property int index
                    width: parent.width; height: Theme.px(44)
                    Rectangle { visible: fx.index > 0; width: parent.width; height: 1; color: Theme.ink5 }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.px(3)
                        Text { text: fx.modelData.name; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.tBody }
                        Text { text: fx.modelData.sub; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall }
                    }
                    Switch {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        checked: fx.modelData.on
                        onToggled: on => { if (fx.modelData.key === "") Eq.setBypass(on); else Eq.setPlugin(fx.modelData.key, on); }
                    }
                }
            }
        }
    }
}
