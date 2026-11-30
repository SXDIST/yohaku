pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Calendar: the weather. Now, the next 24 hours as dots (the spectrum's look), the week.
Item {
    id: w
    required property var host
    implicitHeight: Weather.has ? col.implicitHeight : Theme.px(300)
    readonly property var now: Weather.now
    readonly property var today: Weather.days.length ? Weather.days[0] : null

    // nothing yet: one quiet line; a failure says what happened and offers one way out
    Column {
        visible: !Weather.has
        anchors.centerIn: parent
        spacing: Theme.px(12)
        TypeOn {
            anchors.horizontalCenter: parent.horizontalCenter
            to: Weather.status === "error" ? Weather.error : Weather.status === "loading" ? "Asking Open-Meteo" : "No weather yet"
            color: Theme.ink2; delay: 120; step: 30
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: Weather.status === "error"
            text: Weather.error.indexOf("place") >= 0 || Weather.error.indexOf("city") >= 0 ? "Set the city" : "Try again"
            color: retryHit.containsMouse ? Theme.ink : Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.tSmall
            MouseArea {
                id: retryHit; anchors.fill: parent; anchors.margins: -Theme.s1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: parent.text === "Try again" ? Weather.refresh() : Ui.showSettings("/city")
            }
        }
    }
    // a running hairline while it fetches (after 300 ms, never a spinner)
    Rectangle {
        id: run
        y: 0; height: 1; width: parent.width * 0.18; color: Theme.ink
        visible: Weather.status === "loading" && late.done
        Timer { id: late; property bool done: false; interval: 300; running: Weather.status === "loading"; onRunningChanged: if (running) done = false; onTriggered: done = true }
        NumberAnimation on x { running: run.visible; loops: Animation.Infinite; from: -run.width; to: w.width; duration: 1100 }
    }

    Column {
        id: col
        visible: Weather.has
        x: Theme.px(28); width: parent.width - Theme.px(56)
        topPadding: Theme.px(20); bottomPadding: Theme.px(22)
        spacing: Theme.px(18)

        // now: the sky, the temperature, what it is like
        Item {
            width: parent.width; height: Theme.px(64)
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.px(18)
                Icon { anchors.verticalCenter: parent.verticalCenter; name: w.now ? Weather.icon(w.now.code, w.now.day) : ""; size: Theme.px(38); stroke: 1.2; color: Theme.ink }
                // the temperature types itself (and types again when it changes), then what it is like
                TypeOn {
                    anchors.verticalCenter: parent.verticalCenter
                    to: w.now ? Weather.deg(w.now.temp) : ""
                    font: Qt.font({ family: Theme.fDisplay, pixelSize: Theme.px(52), weight: Font.Light })
                    caret: true; delay: 80; step: 70
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.px(4)
                    TypeOn { to: w.now ? Weather.text(w.now.code) : ""; font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tTitle }); delay: 260; step: 30 }
                    TypeOn {
                        to: w.now ? "Feels " + Weather.deg(w.now.feels) + (w.today ? "  ·  " + Weather.deg(w.today.lo) + " to " + Weather.deg(w.today.hi) : "") : ""
                        color: Theme.ink3; font: Qt.font({ family: Theme.fUi, pixelSize: Theme.tSmall })
                        delay: 420; step: 18
                    }
                }
            }
            // wind, humidity, the sun
            Grid {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                columns: 2; columnSpacing: Theme.px(14); rowSpacing: Theme.px(6)
                Repeater {
                    model: w.now ? [
                        ["wind", Math.round(w.now.wind) + " " + Weather.windUnit + " " + Weather.compass(w.now.windDir)],
                        ["droplets", Math.round(w.now.humidity) + "%"],
                        ["sunrise", w.today ? Qt.formatTime(new Date(w.today.rise), Prefs.clock24 ? "HH:mm" : "h:mm AP") : "–"],
                        ["sunset", w.today ? Qt.formatTime(new Date(w.today.set), Prefs.clock24 ? "HH:mm" : "h:mm AP") : "–"]
                    ] : []
                    Row {
                        id: fact
                        required property var modelData
                        required property int index
                        spacing: Theme.px(7)
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: fact.modelData[0]; size: 13; color: Theme.ink3 }
                        TypeOn { anchors.verticalCenter: parent.verticalCenter; to: fact.modelData[1]; color: Theme.ink2; font: Qt.font({ family: Theme.fMono, pixelSize: Theme.px(12) }); delay: 300 + fact.index * 70; step: 30 }
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }

        // the next 24 hours: temperature as columns of dots, the hour and the degrees every third hour
        Item {
            id: hrs
            width: parent.width
            readonly property var list: Weather.hours
            readonly property int dot: Theme.px(6)
            readonly property int gap: Theme.px(3)
            readonly property int cols: Math.floor((width + gap) / (dot + gap))
            readonly property real lo: list.length ? Math.min(...list.map(h => h.temp)) : 0
            readonly property real hi: list.length ? Math.max(...list.map(h => h.temp)) : 1
            // the temperature across the hours, between their coldest and warmest (Spectrum spreads 64 values
            // over however many columns fit)
            readonly property var values: {
                const n = list.length, out = [];
                if (n < 2) return out;
                const span = Math.max(hi - lo, 4);
                for (let c = 0; c < 64; c++) {
                    const f = c / 63 * (n - 1), i = Math.min(n - 2, Math.floor(f)), k = f - i;
                    const t = list[i].temp * (1 - k) + list[i + 1].temp * k;
                    out.push(0.2 + 0.8 * (t - lo) / span);
                }
                return out;
            }
            height: Theme.px(16) + sp.height + Theme.px(8) + Theme.px(32)
            TypeOn { label: true; to: "Next 24 hours"; delay: 300; step: 26 }
            Spectrum {
                id: sp
                y: Theme.px(22)
                cols: hrs.cols; rows: 7
                dotSize: hrs.dot; gap: hrs.gap
                off: 0.07
                values: hrs.values
            }
            Repeater {
                model: hrs.list.length > 1 ? hrs.list.filter((h, i) => i % 3 === 0) : []
                Column {
                    id: tick
                    required property var modelData
                    required property int index
                    readonly property real cx: (tick.index * 3) / (hrs.list.length - 1) * sp.width
                    x: Math.max(0, Math.min(hrs.width - width, cx - width / 2))
                    y: sp.y + sp.height + Theme.px(8)
                    spacing: Theme.px(3)
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Weather.deg(tick.modelData.temp); color: Theme.ink2
                        font.family: Theme.fMono; font.pixelSize: Theme.px(11.5)
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tick.index === 0 ? "now" : Qt.formatTime(new Date(tick.modelData.t), Prefs.clock24 ? "HH" : "h AP")
                        color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(10.5)
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }

        // the week: day, sky, chance of rain, low to high on one scale for the whole week
        Column {
            id: week
            width: parent.width
            readonly property real lo: Weather.days.length ? Math.min(...Weather.days.map(d => d.lo)) : 0
            readonly property real hi: Weather.days.length ? Math.max(...Weather.days.map(d => d.hi)) : 1
            Repeater {
                model: Weather.days
                Item {
                    id: day
                    required property var modelData
                    required property int index
                    width: week.width; height: Theme.px(30)
                    Arrive { delay: 380 + day.index * 40 }
                    Text {
                        width: Theme.px(92); anchors.verticalCenter: parent.verticalCenter
                        text: day.index === 0 ? "Today" : w.host.loc.toString(new Date(day.modelData.t), "ddd d")
                        color: day.index === 0 ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.tBody
                    }
                    Icon { x: Theme.px(100); anchors.verticalCenter: parent.verticalCenter; name: Weather.icon(day.modelData.code, true); size: 15; color: Theme.ink2 }
                    Text {
                        x: Theme.px(126); anchors.verticalCenter: parent.verticalCenter
                        visible: day.modelData.pop >= 20
                        text: day.modelData.pop + "%"; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11.5)
                    }
                    // low · range · high
                    Item {
                        id: rng
                        x: Theme.px(180); width: parent.width - x; height: parent.height
                        Text {
                            id: loT
                            width: Theme.px(44); anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight
                            text: Weather.deg(day.modelData.lo); color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(12)
                        }
                        Item {
                            id: track
                            x: loT.width + Theme.px(14); width: rng.width - x - hiT.width - Theme.px(14); height: parent.height
                            readonly property real span: Math.max(week.hi - week.lo, 1)
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 1; color: Theme.ink4 }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: (day.modelData.lo - week.lo) / track.span * track.width
                                width: Math.max(Theme.px(4), (day.modelData.hi - day.modelData.lo) / track.span * track.width)
                                height: Theme.px(3); color: day.index === 0 ? Theme.ink : Theme.ink2
                            }
                        }
                        Text {
                            id: hiT
                            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                            width: Theme.px(40)
                            text: Weather.deg(day.modelData.hi); color: Theme.ink; font.family: Theme.fMono; font.pixelSize: Theme.px(12)
                        }
                    }
                }
            }
        }
    }
}
