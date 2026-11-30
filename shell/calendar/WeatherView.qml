pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.components
import qs.services

// Calendar: the weather. Now, the next 24 hours as dots (the spectrum's look), the week.
// It comes in as the panel drops: the hairlines draw, the hours rise left to right, the week's ranges open
// from their middles. Then it keeps moving quietly: the sky now (Sky), a ring on today's range where the
// temperature is now, and the hours flow into a new answer.
Item {
    id: w
    required property var host
    implicitHeight: Weather.has ? col.implicitHeight : Theme.px(300)
    readonly property var now: Weather.now
    readonly property var today: Weather.days.length ? Weather.days[0] : null

    // the clock of what keeps moving, in seconds: ~30 steps a second is smooth for motion this slow and
    // half the redraws of 60 (each step redraws the whole panel window). Still with motion off.
    property real t: 0
    readonly property real t0: Date.now()
    Timer {
        interval: 33; repeat: true
        running: Theme._m > 0 && Weather.has && w.visible
        onTriggered: w.t = (Date.now() - w.t0) / 1000
    }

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
                Sky {
                    anchors.verticalCenter: parent.verticalCenter
                    code: w.now ? w.now.code : 0; day: w.now ? w.now.day : true
                    size: Theme.px(38); stroke: 1.2; color: Theme.ink; t: w.t
                    Arrive { delay: 40 }
                }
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

        // the hairlines draw from the left
        Rectangle {
            width: parent.width; height: 1; color: Theme.ink4
            transform: Scale { id: rule1; xScale: 0 }
            SequentialAnimation {
                running: true
                PauseAnimation { duration: Math.round(160 * Theme._m) }
                NumberAnimation { target: rule1; property: "xScale"; to: 1; duration: Theme.mSlow * 2; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
            }
        }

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
            readonly property var goal: {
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
            // what is drawn: from what was shown (nothing, on open) to the goal, column by column left to right.
            // `hours` is a new list every minute with the same numbers: only a real change moves anything.
            property var from: []
            property var to: []
            property real p: 1
            readonly property var shown: {
                const out = [], n = to.length;
                for (let c = 0; c < n; c++) {
                    const k = Math.max(0, Math.min(1, (p - c / 63 * 0.45) / 0.55)), e = 1 - Math.pow(1 - k, 3);
                    const f = from.length === n ? from[c] : 0;
                    out.push(f + (to[c] - f) * e);
                }
                return out;
            }
            function morph() {
                const g = goal;
                if (g.length === to.length && g.every((v, i) => Math.abs(v - to[i]) < 1e-4)) return;
                from = to.length ? shown : [];
                to = g; p = 0;
                grow.restart();
            }
            onGoalChanged: Qt.callLater(morph)
            Component.onCompleted: morph()
            SequentialAnimation {
                id: grow
                PauseAnimation { duration: hrs.to.length && !hrs.from.length ? Math.round(240 * Theme._m) : 0 }
                NumberAnimation { target: hrs; property: "p"; to: 1; duration: Math.round(1100 * Theme._m) }
            }
            height: Theme.px(16) + sp.height + Theme.px(8) + Theme.px(32)
            TypeOn { label: true; to: "Next 24 hours"; delay: 300; step: 26 }
            Spectrum {
                id: sp
                y: Theme.px(22)
                cols: hrs.cols; rows: 7
                dotSize: hrs.dot; gap: hrs.gap
                off: 0.07
                values: hrs.shown
            }
            Repeater {
                // by count, so the minute's new list does not rebuild (and bring in again) every tick
                model: hrs.list.length > 1 ? Math.ceil(hrs.list.length / 3) : 0
                Column {
                    id: tick
                    required property int index
                    readonly property var modelData: hrs.list[tick.index * 3] || ({ t: 0, temp: NaN })
                    Arrive { delay: 300 + tick.index * 65 }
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

        Rectangle {
            width: parent.width; height: 1; color: Theme.ink4
            transform: Scale { id: rule2; xScale: 0 }
            SequentialAnimation {
                running: true
                PauseAnimation { duration: Math.round(300 * Theme._m) }
                NumberAnimation { target: rule2; property: "xScale"; to: 1; duration: Theme.mSlow * 2; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
            }
        }

        // the week: day, sky, chance of rain, low to high on one scale for the whole week
        Column {
            id: week
            width: parent.width
            readonly property real lo: Weather.days.length ? Math.min(...Weather.days.map(d => d.lo)) : 0
            readonly property real hi: Weather.days.length ? Math.max(...Weather.days.map(d => d.hi)) : 1
            Repeater {
                model: Weather.days.length         // by count: `days` is a new list every minute
                Item {
                    id: day
                    required property int index
                    readonly property var modelData: Weather.days[day.index] || ({ t: 0, code: 0, lo: 0, hi: 0, pop: 0 })
                    width: week.width; height: Theme.px(30)
                    Arrive { delay: 380 + day.index * 40 }
                    // the range opens from its middle once the row is in
                    property real g: 0
                    SequentialAnimation {
                        running: true
                        PauseAnimation { duration: Math.round((480 + day.index * 40) * Theme._m) }
                        NumberAnimation { target: day; property: "g"; to: 1; duration: Math.round(640 * Theme._m); easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easeEmph }
                    }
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
                                readonly property real a: (day.modelData.lo - week.lo) / track.span * track.width
                                readonly property real b: (day.modelData.hi - week.lo) / track.span * track.width
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(Theme.px(4), b - a) * day.g
                                x: (a + b) / 2 - width / 2
                                height: Theme.px(3); color: day.index === 0 ? Theme.ink : Theme.ink2
                            }
                            // today: a ring where the temperature is now, and a slow ping out of it
                            Item {
                                visible: day.index === 0 && !!w.now
                                x: w.now ? Math.max(0, Math.min(1, (w.now.temp - week.lo) / track.span)) * track.width : 0
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property real d: Theme.px(9)
                                readonly property real k: (w.t % 3.4) / 1.7          // 0..1 the ping, 1..2 rest
                                Rectangle {
                                    x: -width / 2; y: -height / 2; width: parent.d; height: width; radius: width / 2
                                    color: "transparent"; border.width: 1; border.color: Theme.ink
                                    visible: parent.k < 1
                                    scale: 1 + 1.4 * (1 - Math.pow(1 - Math.min(1, parent.k), 2))
                                    opacity: 0.55 * (1 - Math.min(1, parent.k))
                                }
                                Rectangle {
                                    x: -width / 2; y: -height / 2; width: parent.d; height: width; radius: width / 2
                                    color: Theme.base; border.width: 1.5; border.color: Theme.ink
                                    scale: Math.max(0, (day.g - 0.55) / 0.45)
                                }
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
