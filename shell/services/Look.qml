pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The look of other apps, from Settings → Fonts and Appearance: fonts, how text is drawn, the icon and
// cursor themes, whether GTK and Qt apps get the Yohaku sheets. Written as look.env beside the session's
// config home; session/sync-config-home --look turns it into the GTK, Qt, fontconfig and dconf files there.
// The cursor reaches every app at once: niri draws it for Wayland apps (NiriConf), running GTK 3 apps follow
// the session's dconf, X11 ones get it through XWayland (scripts/yohaku-xcursor). GTK 3 apps take fonts and
// icons at once too; Qt apps and the rest read them when they start.
//
// Only inside a Yohaku session (or a stand), where XDG_CONFIG_HOME is the session's own folder: anywhere
// else the files would belong to another desktop, and nothing is written. A dev shell (YOHAKU_DEV) never
// writes the running session's: a stand that inherited its XDG_CONFIG_HOME has prefs of its own (statePath
// is per shell folder) and may run from a copy of the repo, so it once pointed the session's fontconfig at
// a temporary worktree; when that went, the session's text turned to garbage (2026-12-01).
Singleton {
    id: root
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || ""
    readonly property bool session: configHome.replace(/\/+$/, "") === Quickshell.env("HOME") + "/.local/state/yohaku/config"
    readonly property bool own: /yohaku/.test(configHome) && !/\/\.config\/?$/.test(configHome)
                                && !(session && Quickshell.env("YOHAKU_DEV") === "1")
    readonly property string path: configHome.replace(/\/+$/, "").replace(/\/[^/]+$/, "") + "/look.env"
    readonly property string sync: Quickshell.shellDir + "/../session/sync-config-home"

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
    readonly property string text: {
        const D = Prefs.data;
        return ["# Written by Yohaku (Settings → Fonts, Appearance); read by session/sync-config-home",
                "APP_FONT=" + q(D.appFont || "Inter"), "APP_MONO=" + q(D.appMono || "JetBrains Mono"), "APP_DOC=" + q(D.appDoc || "Literata"),
                "APP_FONT_SIZE=" + (+D.appFontSize || 11), "TEXT_SCALE=" + (+D.appTextScale || 1),
                "FONT_AA=" + q(D.fontAa), "FONT_HINT=" + q(D.fontHint), "ICON_THEME=" + q(D.iconTheme || "Yohaku"),
                "CURSOR_THEME=" + q(D.cursorTheme), "CURSOR_SIZE=" + D.cursorSize, "THEME_APPS=" + (D.themeApps ? 1 : 0), ""].join("\n");
    }
    onTextChanged: settle.restart()
    Component.onCompleted: if (own) settle.restart()
    // in step with NiriConf's, so niri's pointer and the apps' switch together
    Timer { id: settle; interval: 400; onTriggered: root._write() }

    FileView { id: file; path: root.own ? root.path : ""; printErrors: false; blockLoading: true; atomicWrites: true }
    property bool _again: false
    function _write() {
        if (!own || file.text() === text) return;
        file.setText(text);
        if (run.running) _again = true;          // a change while the last one is still being applied
        else run.running = true;
    }
    Process {
        id: run
        command: [root.sync, root.configHome, "--look"]
        onExited: if (root._again) { root._again = false; Qt.callLater(() => run.running = true); }
    }
}
