pragma ComponentBehavior: Bound
import QtQuick
import qs
import qs.services

// Settings → Power → Charge up to: the battery's own limit (charge_control_end_threshold in sysfs),
// which keeps it healthier on a laptop that lives on its charger. Writing it needs root: pkexec asks.
// Shown only when the battery has the knob.
SetRow {
    id: root
    property var spec: ({})
    property string path: ""
    property int limit: 100
    Component.onCompleted: Run.read(["sh", "-c", "for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do [ -f \"$f\" ] && echo \"$f $(cat $f)\" && break; done"], (code, out) => {
        const m = out.trim().match(/^(\S+) (\d+)/);
        if (m) { root.path = m[1]; root.limit = +m[2]; }
    })
    visible: path !== "" || Probe.fake
    height: visible ? implicitHeight : 0
    row: ({ t: "seg", title: "Charge up to", sub: "Stopping at 80% keeps a battery healthier when the laptop is mostly plugged in",
            opts: [[60, "60%"], [80, "80%"], [90, "90%"], [100, "100%"]],
            get: () => root.limit,
            set: (v, R) => { root.limit = +v; R.sys(["pkexec", "sh", "-c", "echo " + (+v) + " > " + root.path], "Charge limit"); } })
}
