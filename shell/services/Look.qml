pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The look of other apps, from Settings → Fonts and Appearance: fonts, how text is drawn, the icon and
// cursor themes, whether GTK and Qt apps get the Yohaku sheets. Written as look.env beside the session's
// config home; session/sync-config-home --look turns it into the GTK, Qt, fontconfig and dconf files there.
// Apps opened after a change see it (GTK and Qt read these once, at start).
//
// Only inside a Yohaku session (or a stand), where XDG_CONFIG_HOME is the session's own folder: anywhere
// else the files would belong to another desktop, and nothing is written.
Singleton {
    id: root
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || ""
    readonly property bool own: /yohaku/.test(configHome) && !/\/\.config\/?$/.test(configHome)
    readonly property string path: configHome.replace(/\/+$/, "").replace(/\/[^/]+$/, "") + "/look.env"
    readonly property string sync: Quickshell.shellDir + "/../session/sync-config-home"

    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }
    readonly property string text: {
        const D = Prefs.data;
        return ["# Written by Yohaku (Settings → Fonts, Appearance); read by session/sync-config-home",
                "APP_FONT=" + q(D.appFont || "Geologica"), "APP_MONO=" + q(D.appMono || "Geist Mono"), "APP_DOC=" + q(D.appDoc || "Literata"),
                "APP_FONT_SIZE=" + (+D.appFontSize || 11), "TEXT_SCALE=" + (+D.appTextScale || 1),
                "FONT_AA=" + q(D.fontAa), "FONT_HINT=" + q(D.fontHint), "ICON_THEME=" + q(D.iconTheme || "Yohaku"),
                "CURSOR_THEME=" + q(D.cursorTheme), "CURSOR_SIZE=" + D.cursorSize, "THEME_APPS=" + (D.themeApps ? 1 : 0), ""].join("\n");
    }
    onTextChanged: settle.restart()
    Component.onCompleted: if (own) settle.restart()
    Timer { id: settle; interval: 700; onTriggered: root._write() }

    FileView { id: file; path: root.own ? root.path : ""; printErrors: false; blockLoading: true; atomicWrites: true }
    function _write() {
        if (!own || file.text() === text) return;
        file.setText(text);
        run.running = true;
    }
    Process { id: run; command: [root.sync, root.configHome, "--look"] }
}
