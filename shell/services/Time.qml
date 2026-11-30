pragma Singleton
import QtQuick
import Quickshell

// Wakes once a minute, on the minute; every second only while the bar shows seconds (Settings → Appearance).
Singleton {
    readonly property date now: clock.date
    readonly property string hhmm: Qt.formatTime(now, Prefs.clock24 ? "HH:mm" : "h:mm")
    readonly property string ampm: Prefs.clock24 ? "" : Qt.formatTime(now, "AP")
    // the bar's: with seconds and AM/PM when chosen
    readonly property string bar: hhmm + (Prefs.clockSeconds ? Qt.formatTime(now, ":ss") : "") + (ampm ? " " + ampm : "")
    readonly property string day: {
        const f = { short: "ddd d MMM", long: "dddd d MMMM", numeric: "dd.MM" }[Prefs.dateFormat];
        return f ? Qt.locale("en_GB").toString(now, f) : "";
    }
    SystemClock { id: clock; precision: Prefs.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes }
}
