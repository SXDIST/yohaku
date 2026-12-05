pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Super pressed and let go on its own opens the start panel, like the Windows key (Settings → Shortcuts →
// Super alone). niri cannot bind a bare modifier, so scripts/yohaku-supertap reads the keyboards itself
// (read-only, the `input` group) and says "tap". It runs while the setting is on; on the dev stand only with
// YOHAKU_SUPERTAP=1, since there it would hear the Super of the desktop around the stand.
Singleton {
    id: root
    readonly property bool wanted: Prefs.data.superTap && (!Ui.dev || Quickshell.env("YOHAKU_SUPERTAP") === "1")
    property string problem: ""         // "noperm" · "noevdev": why it is not listening (Settings says so)

    Process {
        running: root.wanted && !root.problem
        command: ["setpriv", "--pdeathsig", "TERM", "--", "python3", "-I", Quickshell.shellDir + "/../scripts/yohaku-supertap"]
        stdout: SplitParser {
            onRead: line => {
                if (line === "tap") { if (!Ui.locked && !Games.keepSuper) Ui.toggle("start"); }   // not over a game (Settings → Games)
                else if (line === "noperm" || line === "noevdev") { root.problem = line; console.warn("supertap: " + line); }
            }
        }
    }
}
