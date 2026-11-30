import QtQuick
import Quickshell.Services.UPower
import qs
import qs.services

// Settings → Lock & power: the power profile (power-profiles-daemon, through UPower). Not a setting of
// ours: it is the system's, read and set as it is now. On the dev stand a change is only logged.
SetRow {
    id: root
    readonly property int cur: PowerProfiles.profile
    readonly property bool perf: PowerProfiles.hasPerformanceProfile
    function name(p) { return p === PowerProfile.PowerSaver ? "saver" : p === PowerProfile.Performance ? "performance" : "balanced"; }
    row: ({
        t: "seg", title: "Power profile", now: root.cur,
        sub: root.cur === PowerProfile.Performance && PowerProfiles.degradationReason !== 0 ? "Held back: the computer is hot" : "Saver is quieter and cooler; performance, faster",
        opts: [["saver", "Saver"], ["balanced", "Balanced"]].concat(root.perf ? [["performance", "Performance"]] : []),
        get: () => root.name(root.cur),
        set: v => Ui.act("power profile " + v, () => PowerProfiles.profile = v === "saver" ? PowerProfile.PowerSaver : v === "performance" ? PowerProfile.Performance : PowerProfile.Balanced),
        kw: "power profile performance balanced saver battery fan"
    })
}
