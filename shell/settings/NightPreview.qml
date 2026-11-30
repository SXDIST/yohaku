pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services

// Settings → Displays → Night light: the day as a line from midnight to midnight, the warm hours on it (in
// the colour bone takes at that warmth), and where now is.
Item {
    id: root
    width: parent ? parent.width : 0
    implicitHeight: Theme.px(100)

    function _min(s) { const p = String(s).split(":"); return (parseInt(p[0]) || 0) * 60 + (parseInt(p[1]) || 0); }
    readonly property int from: _min(Prefs.nightFrom)
    readonly property int to: _min(Prefs.nightTo)
    readonly property int now: Time.now.getHours() * 60 + Time.now.getMinutes()

    // bone under a light of `k` kelvin (black-body approximation, white at 6500 K)
    function warm(k) {
        const t = k / 100, c = x => Math.max(0, Math.min(255, x)) / 255;
        const r = t <= 66 ? 1 : c(329.698727446 * Math.pow(t - 60, -0.1332047592));
        const g = t <= 66 ? c(99.4708025861 * Math.log(t) - 161.1195681661) : c(288.1221695283 * Math.pow(t - 60, -0.0755148492));
        const b = t >= 66 ? 1 : t <= 19 ? 0 : c(138.5177312231 * Math.log(t - 10) - 305.0447927307);
        return Qt.rgba(Theme.ink.r * r, Theme.ink.g * g, Theme.ink.b * b, 1);
    }
    readonly property color tint: warm(Prefs.nightTemp)

    // the warm hours, one piece or two when they cross midnight
    readonly property var spans: from === to ? [] : from < to ? [[from, to]] : [[from, 1440], [0, to]]

    Item {
        id: day
        y: Theme.px(24); width: parent.width; height: Theme.px(12)
        Rectangle { y: parent.height / 2; width: parent.width; height: 1; color: Theme.ink4 }
        Repeater {
            model: root.spans
            Rectangle {
                required property var modelData
                x: modelData[0] / 1440 * day.width; width: (modelData[1] - modelData[0]) / 1440 * day.width
                height: day.height; color: root.tint; opacity: 0.55
                Behavior on x { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: Theme.mBase; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Theme.mBase } }
            }
        }
        // hours: a tick every three, numbers every six
        Repeater {
            model: 9
            Item {
                required property int index
                x: index * 3 / 24 * day.width
                Rectangle { y: day.height + Theme.px(3); width: 1; height: Theme.px(index % 2 ? 3 : 5); color: Theme.ink4 }
                Text {
                    visible: index % 2 === 0
                    y: day.height + Theme.px(10)
                    x: index === 0 ? 0 : index === 8 ? -width : -width / 2
                    text: String(index * 3).padStart(2, "0")
                    color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(10.5)
                }
            }
        }
        // now
        Item {
            x: root.now / 1440 * day.width
            Rectangle { x: 0; y: -Theme.px(5); width: 1; height: day.height + Theme.px(10); color: Theme.ink }
            Text {
                readonly property bool flip: parent.x + width + Theme.px(6) > day.width
                x: flip ? -width - Theme.px(5) : Theme.px(5); y: -Theme.px(22)
                text: "now " + Qt.formatTime(Time.now, Prefs.clock24 ? "HH:mm" : "h:mm AP")
                color: Theme.ink2; font.family: Theme.fMono; font.pixelSize: Theme.px(10.5)
            }
        }
    }
    // what bone becomes
    Row {
        y: Theme.px(78); spacing: Theme.px(8)
        Rectangle { width: Theme.px(10); height: width; color: root.tint; anchors.verticalCenter: parent.verticalCenter
            Behavior on color { ColorAnimation { duration: Theme.mBase } } }
        Text { text: Prefs.nightFrom + " – " + Prefs.nightTo + " · " + Prefs.nightTemp + " K"; color: Theme.ink3; font.family: Theme.fMono; font.pixelSize: Theme.px(11) }
    }
}
