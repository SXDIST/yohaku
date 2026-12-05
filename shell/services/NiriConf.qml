pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "binds.js" as B

// What of niri the Settings window owns, written as ~/.local/state/yohaku/niri.kdl: niri/config.kdl
// includes it last and reloads it on every change. niri flags cannot be switched off by a later file, so
// keyboard, pointer, outputs, cursor, the layout's knobs and animations live only here (niri/config.kdl
// keeps the rest); shortcuts override config.kdl's. Written only when the text changes, so a start of the
// shell does not reload niri.
//
// Outputs are read from niri (`niri msg -j outputs`) while the Displays page asks for them.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    // (a demo stand writes its own copy, which no niri reads: the stand keeps the settings it has)
    readonly property string path: (Ui.demo ? Quickshell.env("XDG_STATE_HOME") : home + "/.local/state") + "/yohaku/niri.kdl"
    property string error: ""              // niri's complaint about the last file, if any

    function q(s) { return JSON.stringify(String(s)); }
    function num(v) { const s = (+v).toFixed(5).replace(/0+$/, "").replace(/\.$/, ""); return s === "-0" ? "0" : s; }
    // a KDL float: niri wants `proportion 1.0`, and "1" is an integer to it
    function flt(v) { const s = num(v); return s.indexOf(".") < 0 ? s + ".0" : s; }

    readonly property string text: {
        const P = Prefs, D = Prefs.data, L = [];
        const on = (cond, line) => { if (cond) L.push(line); };
        L.push("// Written by Yohaku (Settings). Changes made here are replaced; niri/config.kdl includes this file.");
        // ── keyboard ──
        const compose = { ralt: "compose:ralt", rwin: "compose:rwin", menu: "compose:menu", rctrl: "compose:rctrl", caps: "compose:caps", prsc: "compose:prsc" }[D.kbCompose];
        const opts = [P.kbSwitch, P.kbCaps === "ctrl" ? "caps:ctrl_modifier" : P.kbCaps === "esc" ? "caps:escape" : P.kbCaps === "off" ? "caps:none" : "",
                      compose || "", D.kbSwapAltWin ? "altwin:swap_alt_win" : ""].filter(o => o);
        L.push("input {", "    keyboard {", "        xkb {", "            layout " + q(P.kbLayouts));
        on(/[^,\s]/.test(D.kbVariants), "            variant " + q(D.kbVariants));
        L.push("            options " + q(opts.join(",")), "        }", "        repeat-delay " + P.kbRepeatDelay, "        repeat-rate " + P.kbRepeatRate);
        on(P.kbNumlock, "        numlock");
        on(D.kbTrack === "window", '        track-layout "window"');
        // ── touchpad ──
        L.push("    }", "    touchpad {");
        on(D.tpOff, "        off");
        on(P.tpTap, "        tap");
        on(P.tpNatural, "        natural-scroll");
        on(P.tpDwt, "        dwt");
        on(P.tpMouseOff, "        disabled-on-external-mouse");
        on(D.tpLeft, "        left-handed");
        on(D.tpMiddle, "        middle-emulation");
        on(D.tpDragLock && P.tpDrag, "        drag-lock");
        L.push("        drag " + (P.tpDrag ? "true" : "false"), "        click-method " + q(P.tpClick === "fingers" ? "clickfinger" : "button-areas"),
               "        tap-button-map " + q(D.tpTapMap === "lmr" ? "left-middle-right" : "left-right-middle"),
               "        scroll-method " + q(D.tpScrollMethod === "edge" ? "edge" : "two-finger"),
               "        scroll-factor " + num(P.tpScroll), "        accel-speed " + num(P.tpSpeed), "        accel-profile " + q(D.tpAccel === "flat" ? "flat" : "adaptive"), "    }");
        // ── mouse, trackpoint, tablet, touch ──
        L.push("    mouse {", "        accel-speed " + num(P.mouseSpeed), "        accel-profile " + q(P.mouseAccel), "        scroll-factor " + num(P.mouseScroll));
        on(P.mouseNatural, "        natural-scroll");
        on(D.mouseLeft, "        left-handed");
        on(D.mouseMiddle, "        middle-emulation");
        L.push("    }", "    trackpoint {", "        accel-speed " + num(D.tkSpeed));
        on(D.tkNatural, "        natural-scroll");
        L.push("    }");
        if (D.tabletOutput || D.tabletLeft) {
            L.push("    tablet {");
            on(!!D.tabletOutput, "        map-to-output " + q(D.tabletOutput));
            on(D.tabletLeft, "        left-handed");
            L.push("    }");
        }
        if (D.touchOutput) L.push("    touch {", "        map-to-output " + q(D.touchOutput), "    }");
        on(P.focusFollows, '    focus-follows-mouse max-scroll-amount="0%"');
        on(P.warpMouse, "    warp-mouse-to-focus");
        on(D.backForth, "    workspace-auto-back-and-forth");
        on(D.powerKey === "system", "    disable-power-key-handling");
        L.push("}");
        // ── outputs ──
        const outs = P.outputs || {};
        for (const name in outs) {
            const o = outs[name];
            L.push("output " + q(name) + " {");
            on(o.off, "    off");
            on(!!o.mode, "    mode " + q(o.mode));
            on(!!o.scale, "    scale " + num(o.scale));
            on(!!o.transform && o.transform !== "normal", "    transform " + q(o.transform));
            on(o.x !== undefined && o.y !== undefined, "    position x=" + Math.round(o.x) + " y=" + Math.round(o.y));
            on(o.vrr === true || o.vrr === "on", "    variable-refresh-rate");
            on(o.vrr === "auto", "    variable-refresh-rate on-demand=true");
            on(!!o.primary, "    focus-at-startup");
            L.push("}");
        }
        // ── named workspaces, in order ──
        for (const w of D.workspaces || []) {
            if (!w || !w.name) continue;
            if (w.output) L.push("workspace " + q(w.name) + " {", "    open-on-output " + q(w.output), "}");
            else L.push("workspace " + q(w.name));
        }
        // ── layout ──
        L.push("layout {", "    gaps " + P.gaps, "    center-focused-column " + q(P.centerColumn),
               "    default-column-width { proportion " + flt(P.columnWidth) + "; }");
        on(D.centerSingle, "    always-center-single-column");
        on(D.emptyAbove, "    empty-workspace-above-first");
        on(D.columnDisplay === "tabbed", '    default-column-display "tabbed"');
        const presets = { thirds: [0.33333, 0.5, 0.66667], halves: [0.5, 1], quarters: [0.25, 0.5, 0.75] }[P.presetWidths] || [0.33333, 0.5, 0.66667];
        L.push("    preset-column-widths {");
        for (const w of presets) L.push("        proportion " + flt(w));
        L.push("    }", "    struts {", "        left " + D.strutsH, "        right " + D.strutsH, "        top " + D.strutsV, "        bottom " + D.strutsV, "    }");
        // the frame: a hairline in bone, over the window (ring) or taking its room (border)
        const frame = [P.focusRing > 0 ? "        width " + P.focusRing : "        off"];
        if (P.focusRing > 0) frame.push('        active-color "#cdc4bab8"', '        inactive-color ' + q(D.frameInactive ? "#cdc4ba29" : "#00000000"),
                                       '        urgent-color "#c8553d"');
        const ring = D.frameKind === "border" ? ["        off"] : frame, border = D.frameKind === "border" ? frame : ["        off"];
        L.push("    focus-ring {", ...ring, "    }", "    border {", ...border, "    }");
        if (D.shadows) L.push("    shadow {", "        on", "        softness 30", "        spread 2", "        offset x=0 y=6", '        color "#00000099"', "    }");
        else L.push("    shadow {", "        off", "    }");
        L.push("}");
        L.push("overview {", "    zoom " + flt(D.overviewZoom), "}");
        // the hot corner: niri's own (it opens the overview)
        L.push("gestures {", "    hot-corners {", D.hotCorner === "off" ? "        off" : "        " + D.hotCorner, "    }", "}");
        on(!D.primaryPaste, "clipboard {\n    disable-primary\n}");
        on(!D.xwayland, "xwayland-satellite {\n    off\n}");
        on(P.noCsd, "prefer-no-csd");
        L.push("cursor {", "    xcursor-theme " + q(P.cursorTheme), "    xcursor-size " + P.cursorSize);
        on(P.cursorHide, "    hide-when-typing");
        on(D.cursorIdleHide > 0, "    hide-after-inactive-ms " + D.cursorIdleHide);
        L.push("}");
        // windows: corners, inactive ones fainter, and the rules made in Settings (later ones win)
        if (D.corners > 0) L.push("window-rule {", "    geometry-corner-radius " + D.corners, "    clip-to-geometry true", "}");
        if (D.inactiveOpacity < 1) L.push("window-rule {", "    match is-focused=false", "    opacity " + flt(D.inactiveOpacity), "}");
        const rx = s => "^" + String(s).replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "$";
        for (const r of D.rules || []) {
            if (!r || (!r.app && !r.title)) continue;
            const m = [r.app ? "app-id=" + q(r.re ? r.app : rx(r.app)) : "", r.title ? "title=" + q(r.re ? r.title : rx(r.title)) : ""].filter(x => x).join(" ");
            const body = [];
            if (r.float !== undefined && r.float !== null) body.push("    open-floating " + (r.float ? "true" : "false"));
            if (r.max) body.push("    open-maximized true");
            if (r.full) body.push("    open-fullscreen true");
            if (r.width) body.push("    default-column-width { proportion " + flt(r.width) + "; }");
            if (r.ws) body.push("    open-on-workspace " + q(r.ws));
            if (r.output) body.push("    open-on-output " + q(r.output));
            if (r.opacity && r.opacity < 1) body.push("    opacity " + flt(r.opacity));
            if (r.noShare) body.push('    block-out-from "screencast"');
            if (body.length) L.push("window-rule {", "    match " + m, ...body, "}");
        }
        // games (Settings → Games): Steam's (not its tools), gamescope's and the user's own; then each game's
        // own window, as later rules win
        const gameBody = [];
        if (D.gameFullscreen) gameBody.push("    open-fullscreen true");
        if (D.gameOutput) gameBody.push("    open-on-output " + q(D.gameOutput));
        if (D.gameWorkspace) gameBody.push("    open-on-workspace " + q(D.gameWorkspace));
        if (D.gameVrr) gameBody.push("    variable-refresh-rate true");
        if (gameBody.length) {
            const tools = Games.toolIds || [];
            L.push("window-rule {", '    match app-id="^steam_app_[1-9][0-9]*$"', '    match app-id="^gamescope$"');
            // games added by hand: Proton ones are steam_app_<id>, Wine and Linux ones what was learnt
            const own = Object.keys(D.gameOwn || {}).filter(id => /^\w+$/.test(id));
            on(own.length > 0, "    match app-id=" + q("^steam_app_(" + own.join("|") + ")$"));
            const learnt = own.map(id => D.gameOwn[id].appId).filter(a => a).map(a => String(a).replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
            on(learnt.length > 0, "    match app-id=" + q("(?i)^(" + learnt.join("|") + ")$"));
            on(!!D.gameMatch, "    match app-id=" + q(D.gameMatch));
            on(tools.length > 0, "    exclude app-id=" + q("^steam_app_(" + tools.join("|") + ")$"));
            L.push(...gameBody, "}");
        }
        const gameWin = { full: ["    open-fullscreen true"], usual: ["    open-fullscreen false", "    open-maximized false"],
                          max: ["    open-fullscreen false", "    open-maximized true"], float: ["    open-fullscreen false", "    open-floating true"] };
        for (const id in D.games || {}) {
            const w = gameWin[(D.games[id] || {}).window];
            if (!w) continue;
            if (/^\d+$/.test(id) || (D.gameOwn || {})[id]) L.push("window-rule {", "    match app-id=" + q("^steam_app_" + id + "$"), ...w, "}");
            const learnt = ((D.gameOwn || {})[id] || {}).appId;
            if (learnt) L.push("window-rule {", "    match app-id=" + q("(?i)^" + String(learnt).replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "$"), ...w, "}");
        }
        // motion: quick, no bounce, the shell's 240 / 420 ms; reduced runs at half length; then the speed
        if (P.motion === "off") L.push("animations {", "    off", "}");
        else {
            L.push("animations {");
            const slow = (P.motion === "reduced" ? 0.5 : 1) * (D.motionSpeed || 1);
            on(slow !== 1, "    slowdown " + flt(slow));
            L.push("    workspace-switch { spring damping-ratio=1.0 stiffness=900 epsilon=0.0001; }",
                   '    window-open { duration-ms 240; curve "ease-out-expo"; }',
                   '    window-close { duration-ms 160; curve "ease-out-quad"; }',
                   "    horizontal-view-movement { spring damping-ratio=1.0 stiffness=800 epsilon=0.0001; }", "}");
        }
        L.push("screenshot-path " + q(P.screenshotDir.replace(/\/+$/, "") + "/%Y-%m-%d_%H-%M-%S.png"));
        // the laptop lid: lock as it closes (logind still decides whether it sleeps)
        if (D.lidLock) L.push("switch-events {", "    lid-close { spawn \"yohaku\" \"lock\"; }", "}");
        // started with the session: the programs listed in Settings, and the freedesktop autostart entries
        for (const a of D.autostart || []) if (a && a.cmd) L.push("spawn-sh-at-startup " + q(a.cmd));
        on(D.xdgAutostart, 'spawn-at-startup "systemctl" "--user" "start" "xdg-desktop-autostart.target"');
        // shortcuts that differ from niri/config.kdl
        return L.join("\n") + "\n" + B.kdl(P.binds, bindEnv);
    }
    // what the shortcuts' actions are filled in with (binds.js action)
    readonly property var bindEnv: ({ home: home, terminal: Prefs.terminal, browser: Prefs.browser, files: Prefs.files,
        step: Prefs.volStep, max: Prefs.volMax, pointer: Prefs.data.shotPointer, disk: Prefs.data.shotDisk,
        defaults: { home: home, terminal: "kitty", browser: "", files: "", step: 5, max: 100, pointer: true, disk: true } })

    // A key niri held back. Settings, the wallpaper chooser and the shortcuts hold niri's shortcuts back while they are open
    // (ShortcutInhibitor), so that Super+Q closes the sheet, not the window under it; the keys reach the sheet,
    // which hands them here first. The close key calls `close`; a key that starts something (the shell's own,
    // screenshots, the keyboard's media keys, apps) still does, through niri; the window and workspace keys do
    // nothing, as nothing under the sheet is to move. True when the key was one of these (or any other Super
    // combination), so the sheet does not take it as its own (a letter into a field, Super+L as →).
    function held(ev, close) {
        const k = B.combo(ev.key, ev.modifiers, Ui.dev, ev.nativeScanCode);
        if (!k) return false;
        const it = B.boundTo(k, Prefs.binds);
        if (!it) return k.startsWith("Mod+");
        if (it.id === "close") { close(); return true; }
        const m = /^spawn (.*);$/.exec(B.action(it, bindEnv));
        if (m) Niri.action("Spawn", { "command": B.argv(m[1]) });
        else if (it.id === "quit") Niri.action("Quit", { "skip_confirmation": false });
        return true;
    }

    // write after the knobs settle (a slider drags through many values)
    onTextChanged: settle.restart()
    Timer { id: settle; interval: 400; onTriggered: root._write() }
    Component.onCompleted: _write()

    FileView {
        id: file
        path: root.path
        printErrors: false
        blockLoading: true
        atomicWrites: true
    }
    function _write() {
        if (file.text() === text) return;
        mkdir.running = true;
    }
    // the folder may not exist yet on a first start
    Process {
        id: mkdir
        command: ["mkdir", "-p", root.home + "/.local/state/yohaku"]
        onExited: { file.setText(root.text); check.running = true; }
    }
    // niri keeps the last good config when a file is wrong: say so instead of silently doing nothing
    Process {
        id: check
        command: ["niri", "validate", "-c", root.path]
        stderr: StdioCollector { id: err }
        onExited: code => root.error = code === 0 ? "" : err.text.split("\n").filter(l => /×|error/i.test(l)).slice(0, 2).join(" ").replace(/\x1b\[[0-9;]*m/g, "")
    }

    // ── read from niri, for the Displays page ───────────────────────────
    property var outputsNow: []            // [{name, make, model, modes: [{w, h, hz, mode, preferred}], current, scale, vrr, vrrOk, transform, on, x, y, lw, lh}]
    property string _outsJson: ""
    // The screens' brightness dials: {output: {kind: "backlight" | "ddc", dev}}, found for the screens named in
    // dialsFor (connector and model). On NVIDIA every DDC/CI exchange can hold the compositor for 65–165 ms
    // (measured 2026-11-30: a frame probe on the desktop, `ddcutil getvcp` 6 times), so DDC is asked only when
    // these screens are new and when the slider moves: the dials and the last DDC levels stay in the state dir.
    property var dials: ({})
    property string dialsFor: ""
    property var levels: ({})              // {output: 0..100}, a DDC monitor's as last read or set
    function keepDials() { dialsFile.setText(JSON.stringify({ for: dialsFor, dials: dials, levels: levels })); }
    FileView {
        id: dialsFile
        path: Quickshell.statePath("displays.json")
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.dials = d.dials || {}; root.dialsFor = d.for || ""; root.levels = d.levels || {};
            } catch (e) {}
        }
    }
    // on the window stand niri has one pretend screen; YOHAKU_HOST_NIRI (dev/nested.sh) is the desktop's own
    // niri, asked (read only) so the Displays page shows the real screens
    readonly property string hostSocket: Ui.dev ? Quickshell.env("YOHAKU_HOST_NIRI") || "" : ""
    readonly property bool fromHost: hostSocket !== ""
    function readOutputs() { outs.running = true; }
    Process {
        id: outs
        command: root.fromHost ? ["env", "NIRI_SOCKET=" + root.hostSocket, "niri", "msg", "-j", "outputs"] : ["niri", "msg", "-j", "outputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d = {};
                try { d = JSON.parse(text); } catch (e) { return; }
                const list = [];
                for (const name in d) {
                    const o = d[name];
                    const modes = (o.modes || []).map((m, i) => ({ w: m.width, h: m.height, hz: m.refresh_rate / 1000, preferred: m.is_preferred,
                                                                  mode: m.width + "x" + m.height + "@" + (m.refresh_rate / 1000).toFixed(3) }));
                    const cur = o.current_mode !== null && o.current_mode !== undefined ? modes[o.current_mode] : null;
                    list.push({ name: name, make: o.make || "", model: o.model || "", modes: modes, current: cur ? cur.mode : "",
                                scale: o.logical ? o.logical.scale : 1, transform: o.logical ? String(o.logical.transform).toLowerCase().replace(/^_/, "").replace(/flipped(\d)/, "flipped-$1") : "normal",
                                vrr: !!o.vrr_enabled, vrrOk: !!o.vrr_supported, on: !!o.logical,
                                x: o.logical ? o.logical.x : 0, y: o.logical ? o.logical.y : 0,
                                lw: o.logical ? o.logical.width : (cur ? cur.w : 1920), lh: o.logical ? o.logical.height : (cur ? cur.h : 1080),
                                size: o.physical_size || null });
                }
                // the same answer again (each Displays page asks): no change, or every row of the page is built anew
                const json = JSON.stringify(list.sort((a, b) => a.name.localeCompare(b.name)));
                if (json !== root._outsJson) { root._outsJson = json; root.outputsNow = list; }
            }
        }
    }
}
