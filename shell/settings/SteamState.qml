import QtQuick
import Quickshell
import qs
import qs.services

// Settings → Games → Steam: whether it is here and open, what waits for it to close (Steam writes its own
// files back as it quits, so Proton choices and launch options are written while it is closed), and a way
// to have that now.
ActionRow {
    id: root
    readonly property var st: Games.steam
    readonly property int count: (st.games || []).length
    readonly property string waits: {
        const p = Games.pending, ids = Object.keys(p), what = [];
        if (ids.indexOf("0") >= 0) what.push("Proton for every game");
        const n = ids.filter(i => i !== "0").length;
        if (n) what.push("Proton for " + (n === 1 ? "a game" : n + " games"));
        if (Games._wrapOff) what.push("the launch options");
        return what.join(", ");
    }
    Component.onCompleted: Games.watch()
    Component.onDestruction: Games.unwatch()

    title: !st.found ? "Steam is not here" : st.running ? "Steam is open" : "Steam is closed"
    sub: !st.found ? "Games added below, and other launchers' with yohaku game, still start as set here."
        : Games.applying ? "Closing Steam, writing its files, starting it again in the tray…"
        : Games.lastError ? "Not written: " + Games.lastError
        : root.waits && st.running ? root.waits.charAt(0).toUpperCase() + root.waits.slice(1) + (Games.running ? ": after the game, once Steam closes." : ": once Steam closes, or restart it now.")
        : root.waits ? "Writing " + root.waits + "…"
        : (root.count === 1 ? "One game" : root.count + " games") + " installed" + (Games.pendingCount || Games._wrapOff ? "" : "; Steam has every choice made here.")

    TextButton {
        visible: !!root.st.found && root.st.running && !!root.waits && !Games.applying
        enabled: !Games.running
        text: "Restart Steam"
        onClicked: Games.restart()
    }
    TextButton {
        visible: !!root.st.found && !root.st.running && !Games.applying
        quiet: true
        text: "Open Steam"
        onClicked: Run.detached([root.st.flatpak ? "flatpak" : "steam"].concat(root.st.flatpak ? ["run", "com.valvesoftware.Steam"] : []))
    }
}
