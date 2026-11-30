pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services

// Settings → Lock & power: what happens after the last touch of a key or the mouse, on one line of time.
// Locks at "Lock after", the screen goes dark "Screen off" later, the computer sleeps at "Sleep after".
// Markers close to each other take turns above and below the line.
Item {
    id: root
    width: parent ? parent.width : 0
    implicitHeight: Theme.px(110)

    readonly property int lock: Prefs.lockAfter
    readonly property int off: lock > 0 && Prefs.screenOffAfter >= 0 ? lock + Prefs.screenOffAfter : -1
    readonly property int sleep: Prefs.suspendAfter
    // the line spans a little past the last event (at least 20 minutes)
    readonly property real span: Math.max(20, lock, off, sleep) * 1.18
    function mins(m) { return m < 60 ? m + " min" : (m % 60 ? Math.floor(m / 60) + " h " + m % 60 + " min" : m / 60 + " h"); }

    readonly property var events: {
        const e = [{ at: 0, text: "Last input", time: "0" }];
        if (lock > 0 && off === lock) e.push({ at: lock, text: Prefs.dimFirst ? "Dims, locks, screen off" : "Locks, screen off", time: mins(lock) });
        else {
            if (lock > 0) e.push({ at: lock, text: Prefs.dimFirst ? "Dims, locks" : "Locks", time: mins(lock) });
            if (off > 0) e.push({ at: off, text: "Screen off", time: mins(off) });
        }
        if (sleep > 0) e.push({ at: sleep, text: "Sleeps", time: mins(sleep) });
        e.sort((a, b) => a.at - b.at);
        // lanes: a marker within 110 px of the previous one in its lane goes to the other lane
        let lastUp = -1e9, lastDown = -1e9;
        for (const x of e) {
            const px = x.at / span * line.width;
            if (px - lastUp >= Theme.px(110) || px - lastUp > px - lastDown) { x.up = true; lastUp = px; }
            else { x.up = false; lastDown = px; }
        }
        return e;
    }

    // the line, solid while awake, fainter after the screen goes dark, dotted once asleep
    Item {
        id: line
        x: 0; width: parent.width - Theme.px(4); y: Theme.px(46); height: 1
        Rectangle { width: parent.width; height: 1; color: Theme.ink4 }
        Rectangle {          // awake: until it locks (or sleeps, or the end)
            height: 1; color: Theme.ink3
            width: (root.lock > 0 ? root.lock : root.sleep > 0 ? root.sleep : root.span) / root.span * line.width
            Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
        }
        // an arrow head at the end: time goes on
        Text { x: parent.width - Theme.px(2); anchors.verticalCenter: parent.verticalCenter; text: "›"; color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13) }
    }

    Repeater {
        model: root.events
        Item {
            id: ev
            required property var modelData
            readonly property real px: modelData.at / root.span * line.width
            x: px; y: line.y
            Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
            Rectangle { x: -Theme.px(3); y: -Theme.px(3); width: Theme.px(7); height: width; color: ev.modelData.at === 0 ? Theme.ink3 : Theme.ink }
            Rectangle { x: 0; y: ev.modelData.up ? -Theme.px(14) : Theme.px(5); width: 1; height: Theme.px(9); color: Theme.ink4 }
            Column {
                readonly property bool flip: ev.px + width > line.width
                x: flip ? -width : (ev.modelData.at === 0 ? 0 : -Theme.px(1))
                y: ev.modelData.up ? -Theme.px(14) - height - Theme.px(2) : Theme.px(16)
                spacing: Theme.px(1)
                Text { text: ev.modelData.text; color: Theme.ink; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5) }
                Text { text: ev.modelData.time; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11) }
            }
        }
    }
}
