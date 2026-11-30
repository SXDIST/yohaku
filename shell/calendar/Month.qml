pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Calendar: the month. Weeks from Monday, today filled; the wheel or the arrows move by months.
Item {
    id: m
    required property var host          // the calendar window: shift, month, loc
    implicitHeight: col.implicitHeight + Theme.px(34)
    // ISO week of today, and the zone the clock keeps
    readonly property int week: {
        const d = new Date(Time.now.getFullYear(), Time.now.getMonth(), Time.now.getDate());
        d.setDate(d.getDate() + 3 - (d.getDay() + 6) % 7);
        const jan4 = new Date(d.getFullYear(), 0, 4);
        return 1 + Math.round(((d - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
    }
    readonly property string zone: {
        const o = -Time.now.getTimezoneOffset(), h = Math.floor(Math.abs(o) / 60), mm = Math.abs(o) % 60;
        return "UTC" + (o < 0 ? "−" : "+") + h + (mm ? ":" + String(mm).padStart(2, "0") : "");
    }
    WheelHandler { onWheel: ev => m.host.shift += ev.angleDelta.y > 0 ? -1 : 1 }
    // the 42 days on show, from the Monday on or before the 1st
    readonly property var cells: {
        const first = m.host.month, start = new Date(first);
        start.setDate(1 - (first.getDay() + 6) % 7);
        const out = [], now = Time.now;
        for (let i = 0; i < 42; i++) {
            const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
            out.push({ n: d.getDate(), inMonth: d.getMonth() === first.getMonth(), weekend: i % 7 >= 5,
                       today: d.getDate() === now.getDate() && d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear() });
        }
        // a sixth row only when the month needs it
        return out[35].inMonth ? out : out.slice(0, 35);
    }
    Column {
        id: col
        x: Theme.px(24); width: parent.width - Theme.px(48)
        topPadding: Theme.px(18); bottomPadding: Theme.px(22)
        spacing: Theme.px(14)
        Item {
            width: parent.width; height: Theme.px(30)
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(8)
                // the month types itself; another month backspaces it to what the two share and types the rest
                TypeOn {
                    anchors.baseline: parent.verticalCenter; anchors.baselineOffset: Theme.px(8)
                    to: m.host.loc.standaloneMonthName(m.host.month.getMonth(), Locale.LongFormat)
                    font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(24), weight: Font.Light })
                    caret: true; step: 46
                }
                TypeOn {
                    anchors.baseline: parent.verticalCenter; anchors.baselineOffset: Theme.px(8)
                    to: String(m.host.month.getFullYear())
                    color: Theme.ink3; font: Qt.font({ family: Theme.fMono, pixelSize: Theme.px(13) })
                    delay: 300; step: 36
                }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.px(16)
                Text {
                    visible: m.host.shift !== 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Today"; color: todayHit.containsMouse ? Theme.ink : Theme.ink3
                    font.family: Theme.fUi; font.pixelSize: Theme.tSmall
                    MouseArea { id: todayHit; anchors.fill: parent; anchors.margins: -Theme.s1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: m.host.shift = 0 }
                }
                IconButton { anchors.verticalCenter: parent.verticalCenter; name: "chevron-left"; size: 16; color: Theme.ink3; onClicked: m.host.shift-- }
                IconButton { anchors.verticalCenter: parent.verticalCenter; name: "chevron-right"; size: 16; color: Theme.ink3; onClicked: m.host.shift++ }
            }
        }
        Grid {
            id: grid
            columns: 7
            readonly property real cw: width / 7
            width: parent.width
            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                Label { required property string modelData; required property int index; width: grid.cw; height: Theme.px(26); horizontalAlignment: Text.AlignHCenter; text: modelData; color: index >= 5 ? Theme.ink3 : Theme.ink2 }
            }
            Repeater {
                model: m.cells
                Item {
                    id: cell
                    required property var modelData
                    required property int index
                    width: grid.cw; height: Theme.px(36)
                    // week by week, as the panel opens and as the month turns
                    Arrive { delay: 120 + Math.floor(cell.index / 7) * 40 + cell.index % 7 * 8 }
                    Rectangle {
                        anchors.centerIn: parent
                        width: Theme.px(32); height: Theme.px(28)
                        color: Theme.ink
                        visible: cell.modelData.today && cell.modelData.inMonth
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: cell.modelData.inMonth
                        text: cell.modelData.n
                        color: cell.modelData.today ? Theme.base : cell.modelData.weekend ? Theme.ink3 : Theme.ink2
                        font.family: Theme.fMono; font.pixelSize: Theme.px(13)
                        font.weight: cell.modelData.today ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }
    }
    Item {
        x: Theme.px(24); width: parent.width - Theme.px(48); height: Theme.px(20)
        anchors.bottom: parent.bottom; anchors.bottomMargin: Theme.px(22)
        TypeOn { label: true; to: "Week " + m.week; delay: 420; step: 30 }
        TypeOn { label: true; anchors.right: parent.right; to: m.zone; delay: 480; step: 30 }
    }
}
