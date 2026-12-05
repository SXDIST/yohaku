pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services
import "pages.js" as P

// Settings → Games → Games: Steam's installed games, the last played first, then its tools. A line says
// which Proton the game runs with and what it does differently; a click opens its own rows: Proton (waits
// for Steam to close, services/Games), its window (NiriConf), how it starts (games.json, read by
// scripts/yohaku-game at every start; "As every game" leaves it to the rows below the list), and ways to
// play it, read about it on ProtonDB, open its folder or its Wine prefix, and run winetricks in it.
// With `own` (OwnGames.qml, Settings → Games → Other games) it lists the games added by hand instead
// (Prefs.gameOwn): a file chosen with the file dialog, named and given an icon by `yohaku-games probe`,
// started through `yohaku game --own ID` with umu-run's Proton, Wine, or as it is.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 0

    property bool own: false
    readonly property var ownList: {
        const o = Prefs.data.gameOwn || {}, l = [];
        for (const id in o) l.push(Object.assign({ id: id, kind: "game", launch: "", dir: String(o[id].exe || "").replace(/\/[^\/]*$/, "") }, o[id]));
        return l.sort((a, b) => String(a.name).localeCompare(String(b.name)));
    }
    readonly property var list: own ? ownList : Games.steam.games || []
    property string open: ""                 // the app id being edited
    readonly property string prefixes: Quickshell.env("HOME") + "/.local/share/yohaku/prefixes/"

    function cfg(id) { return (Prefs.data.games || {})[id] || {}; }
    // one game's own setting; "" or null goes back to what every game does
    function setOwn(id, name, patch, label) {
        const all = JSON.parse(JSON.stringify(Prefs.data.games || {}));
        const c = Object.assign(all[id] || {}, patch);
        for (const k in c) if (c[k] === "" || c[k] === null || c[k] === undefined) delete c[k];
        if (Object.keys(c).length) all[id] = c; else delete all[id];
        Edits.set("games", all, name + ": " + label);
    }
    // a game added by hand: one field changed ("" or null takes it away)
    function setGame(id, patch, label) {
        const all = JSON.parse(JSON.stringify(Prefs.data.gameOwn || {}));
        if (!all[id]) return;
        const c = Object.assign(all[id], patch);
        for (const k in c) if (c[k] === "" || c[k] === null || c[k] === undefined) delete c[k];
        Edits.set("gameOwn", all, (all[id].name || "Game") + ": " + label);
    }
    function remove(g) {
        const all = JSON.parse(JSON.stringify(Prefs.data.gameOwn || {}));
        delete all[g.id];
        Edits.set("gameOwn", all, "Removed " + g.name);
        const games = JSON.parse(JSON.stringify(Prefs.data.games || {}));
        if (games[g.id]) { delete games[g.id]; Edits.set("games", games, "Removed " + g.name); }
        open = "";
    }
    function runnerTitle(g) {
        if (g.runner === "native") return "Linux, as it is";
        if (g.runner === "wine") return "Wine";
        return g.proton ? Games.toolTitle(g.proton) : "Proton umu-run chooses";
    }
    // how a game added by hand may run: "proton:<tool>" · "wine" · "native"
    function runnerOpts(g) {
        if (!/\.(exe|bat|msi)$/i.test(g.exe || "")) return [["native", "Linux, as it is"]];
        const o = [];
        if (Probe.has["umu-run"]) {
            for (const t of Games.steam.tools || []) o.push(["proton:" + t.name, t.title]);
            o.push(["proton:", "Proton umu-run chooses (downloads UMU-Proton)"]);
        }
        if (Probe.has.wine) o.push(["wine", "Wine"]);
        const cur = runnerOf(g);
        if (!o.some(x => x[0] === cur)) o.push([cur, cur.startsWith("proton:") ? (cur.slice(7) || "Proton") + " · needs umu-launcher" : cur]);
        return o;
    }
    function runnerOf(g) { return g.runner === "wine" || g.runner === "native" ? g.runner : "proton:" + (g.proton || ""); }
    function summary(g) {
        const c = cfg(g.id), s = [];
        if (root.own) s.push(runnerTitle(g));
        const pr = root.own ? "" : Games.protonOf(g.id);
        if (!root.own) s.push(pr ? Games.toolTitle(pr) : g.kind === "game" ? "Proton as every game" : "");
        if (!root.own && Games.pending[g.id] !== undefined) s.push("after Steam closes");
        if (c.window) s.push({ full: "full screen", usual: "as usual", max: "maximized", float: "floating" }[c.window]);
        else if (g.kind !== "game") s.push("Steam's tool, opens as usual");
        for (const [k, on, off] of [["gamemode", "GameMode", "no GameMode"], ["mangohud", "overlay", "no overlay"], ["scope", "gamescope", "no gamescope"],
                                    ["wayland", "Wayland", "X11"], ["dlss", "new DLSS", "own DLSS"], ["smooth", "Smooth Motion", "no Smooth Motion"],
                                    ["fsr", "FSR 4", "own FSR"]])
            if (c[k] !== undefined) s.push(c[k] ? on : off);
        if (c.dlssPreset !== undefined) s.push(c.dlssPreset ? "DLSS " + (c.dlssPreset === "latest" ? "newest" : c.dlssPreset.toUpperCase()) : "the game's DLSS");
        if (c.dlssFg !== undefined) s.push(c.dlssFg ? c.dlssFg + "× frames" : "the game's frame generation");
        if (c.fps !== undefined) s.push(c.fps ? c.fps + " fps" : "no frame limit");
        if (c.env || c.args) s.push("own variables or arguments");
        return s.filter(x => x).join(" · ");
    }
    // "As every game", "On", "Off" for one switch
    function tri(g, key, title, sub, when) {
        return { t: "seg", title: title, sub: sub || "", when: when || null, opts: [["", "As every game"], ["on", "On"], ["off", "Off"]],
                 get: () => root.cfg(g.id)[key] === true ? "on" : root.cfg(g.id)[key] === false ? "off" : "",
                 set: v => root.setOwn(g.id, g.name, { [key]: v === "on" ? true : v === "off" ? false : null }, title) };
    }
    // one of the choices a list offers, for one game: "As every game" first
    function pick(g, key, title, sub, opts, when) {
        return { t: "choice", title: title, sub: sub || "", when: when || null, opts: [["", "As every game"]].concat(opts),
                 get: () => root.cfg(g.id)[key] === undefined ? "" : root.cfg(g.id)[key],
                 set: v => root.setOwn(g.id, g.name, { [key]: v === "" ? null : v }, title) };
    }
    function groupFor(g) {
        const id = g.id, wrapped = Prefs.data.gameWrap || root.own;
        const steamOwn = root.own ? "" : g.launch.replace(/(?:"[^"]*\/yohaku"|\S*\/yohaku|\byohaku)\s+game\s+(?=%command%)/, "").trim();
        const has = c => !!Probe.has[c];
        const nv = re => (Pr, S) => { S.need("host"); return re.test(S.host.gpu || ""); };
        const windows = root.own && root.runnerOf(g) !== "native";
        // DLSS through DXVK-NVAPI and FSR 4 are Proton's: a Linux game added by hand has neither
        const dx = re => root.own && !windows ? () => false : nv(re);
        const rows = root.own ? [
            { t: "text", title: "Name", sub: "In the app list too", placeholder: "Game", get: () => g.name || "",
              set: v => root.setGame(id, { name: v.trim() || g.name }, "name") },
            { t: "choice", title: "Runs with", sub: g.runner === "native" ? "" : "Proton outside Steam through umu-run, in a prefix of its own; or Wine",
              opts: () => root.runnerOpts(g), get: () => root.runnerOf(g),
              set: v => root.setGame(id, v.startsWith("proton:") ? { runner: "proton", proton: v.slice(7) || null } : { runner: v, proton: null }, "runs with") },
            { t: "choice", title: "Window", opts: [["", "As every game"], ["full", "Full screen"], ["usual", "As usual"], ["max", "Maximized"], ["float", "Floating"]],
              get: () => root.cfg(id).window || "", set: v => root.setOwn(id, g.name, { window: v }, "window") },
        ] : [
            { t: "choice", title: "Proton", sub: Games.pending[id] !== undefined ? "Steam takes it once it has closed" : "",
              opts: (Pr, S) => P.protonOpts(S, id), get: () => Games.protonOf(id),
              set: v => Edits.set("gamePending", Games.withProton(id, v), g.name + ": Proton") },
            { t: "choice", title: "Window", opts: [["", "As every game"], ["full", "Full screen"], ["usual", "As usual"], ["max", "Maximized"], ["float", "Floating"]],
              get: () => root.cfg(id).window || "", set: v => root.setOwn(id, g.name, { window: v }, "window") },
        ];
        if (wrapped) rows.push(
            tri(g, "gamemode", "GameMode", "", () => has("gamemoderun")),
            tri(g, "mangohud", "Performance overlay", "", () => has("mangohud")),
            { t: "choice", title: "Frame limit", opts: [["", "As every game"]].concat(P.FPS.map(o => [o[0], o[0] ? o[1] + " fps" : o[1]])),
              get: () => root.cfg(id).fps === undefined ? "" : root.cfg(id).fps, set: v => root.setOwn(id, g.name, { fps: v === "" ? null : +v }, "frame limit") },
            tri(g, "wayland", "Draws on Wayland", "Not through X11"),
            tri(g, "scope", "In gamescope", "", () => has("gamescope")),
            tri(g, "dlss", "The newest DLSS", "", dx(P.NV)),
            pick(g, "dlssPreset", "DLSS model", "", P.DLSS_MODELS.slice(1), dx(P.NV)),
            pick(g, "dlssFg", "Frame generation", "", (() => { Probe.need("host"); return P.dlssFg(Probe).slice(1).concat([[0, "The game's"]]); })(), dx(P.NV)),
            tri(g, "smooth", "Smooth Motion", "Not together with DLSS frame generation", nv(P.NV40)),
            tri(g, "fsr", "FSR 4", "", dx(/amd|radeon/i)),
            { t: "text", title: "Variables", sub: "After those of every game, as NAME=value", placeholder: "None",
              get: () => root.cfg(id).env || "", set: v => root.setOwn(id, g.name, { env: v.trim() }, "variables") },
            { t: "text", title: "Arguments", sub: "After the game's command: -dx11, -skipintro", placeholder: "None",
              get: () => root.cfg(id).args || "", set: v => root.setOwn(id, g.name, { args: v.trim() }, "arguments") });
        if (root.own) {
            if (windows && root.runnerOf(g).startsWith("proton:") && !has("umu-run"))
                rows.push({ t: "note", title: "Proton outside Steam needs umu-run (the umu-launcher package); Wine works without it." });
            rows.push({ t: "button", title: "File", sub: g.exe + (windows && g.runner !== "wine" ? "" : g.appId ? " · its window: " + g.appId
                                                                   : " · its window is learnt the first time it starts from here"),
                        btns: [["Remove", () => root.remove(g)], ["Change", () => root.choose(id)]] });
        } else if (!wrapped) rows.push({ t: "note", title: "How it starts is up to Steam: Yohaku does not start the games (Steam, above). Proton and the window still apply." });
        else if (!g.wrapped && g.kind === "game") rows.push({ t: "note", title: "How it starts applies once Steam has closed: then its launch options get yohaku game." });
        if (steamOwn && steamOwn !== "%command%") rows.push({ t: "note", title: "Its launch options in Steam: " + steamOwn });
        if (root.own) {
            const pfx = root.prefixes + id;
            const btns = [["Play", R => R.detached([Games.launcher, "game", "--own", id])],
                          ["Folder", R => R.detached(["xdg-open", g.dir])]];
            if (windows) btns.push(["Prefix", R => R.detached(["sh", "-c", 'mkdir -p "$1" && xdg-open "$1"', "sh", pfx])]);
            if (windows && has("winetricks")) btns.push(["Winetricks", R => R.detached(["env", "WINEPREFIX=" + pfx, "winetricks", "--gui"])]);
            rows.push({ t: "button", title: "", btns: btns.reverse() });
            return { title: "", rows: rows };
        }
        const btns = [["Play", R => R.detached(["xdg-open", "steam://rungameid/" + id])],
                      ["ProtonDB", R => R.detached(["xdg-open", "https://www.protondb.com/app/" + id])],
                      ["Folder", R => R.detached(["xdg-open", g.dir])]];
        if (g.prefix) btns.push(["Prefix", R => R.detached(["xdg-open", g.prefix + "/drive_c"])]);
        if (g.prefix && has("protontricks")) btns.push(["Winetricks", R => R.detached(["protontricks", "--no-term", id, "--gui"])]);
        rows.push({ t: "button", title: "", btns: btns.reverse() });
        return { title: "", rows: rows };
    }

    // ── adding one: the file dialog, then what the helper makes of the file ──
    property string _for: ""                 // "": a new game; an id: that game's file changes
    function choose(id) { _for = id || ""; chooser.running = true; }
    Process {
        id: chooser
        onRunningChanged: Ui.picking = running
        command: ["sh", "-c", "zenity --file-selection --title='A game: its .exe, AppImage or start script' "
                  + "--file-filter='Games | *.exe *.EXE *.bat *.msi *.sh *.AppImage *.appimage *.x86_64 *.x86 *.bin *.run' --file-filter='Every file | *' 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: { const f = text.trim(); if (f) root._probe(f); } }
    }
    function _probe(file) {
        const id = _for || Games.newId();
        prober.target = id;
        prober.command = ["python3", "-I", Games.script, "probe", file, id];
        prober.running = true;
    }
    Process {
        id: prober
        property string target: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let r;
                try { r = JSON.parse(text); } catch (e) { return; }
                const id = prober.target, all = JSON.parse(JSON.stringify(Prefs.data.gameOwn || {}));
                const windows = r.kind === "windows";
                const runner = !windows ? "native" : Probe.has["umu-run"] || !Probe.has.wine ? "proton" : "wine";
                if (all[id]) {                       // another file for the same game: its name and settings stay
                    Object.assign(all[id], { exe: r.exe, icon: r.icon || all[id].icon || "" });
                    if (!windows) { all[id].runner = "native"; delete all[id].proton; }
                    else if (all[id].runner === "native") all[id].runner = runner;
                    delete all[id].appId;
                    Edits.set("gameOwn", all, all[id].name + ": file");
                } else {
                    const tools = Games.steam.tools || [];
                    // GE-Proton or proton-cachyos when there (their fixes suit games from elsewhere), else Steam's choice
                    const best = tools.find(t => /^GE-Proton/i.test(t.name)) || tools.find(t => /cachyos/i.test(t.name)) || tools.find(t => t.name === Games.steam.default);
                    all[id] = { name: r.name, exe: r.exe, runner: runner, icon: r.icon || "" };
                    if (runner === "proton" && best) all[id].proton = best.name;
                    Edits.set("gameOwn", all, "Added " + r.name);
                    root.open = id;
                }
            }
        }
    }

    Text {
        visible: !root.list.length
        width: parent.width; wrapMode: Text.WordWrap
        bottomPadding: Theme.px(root.own ? 14 : 20)
        text: root.own ? "A game from anywhere: its .exe (an installer first, then the game it installed), an AppImage or a start script. It gets an entry in the app list, and everything below applies to it."
            : Games.steam.found ? "No games installed in Steam." : ""
        color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(13)
    }
    Repeater {
        model: root.list
        Column {
            id: game
            required property var modelData
            required property int index
            width: root.width
            readonly property bool opened: root.open === modelData.id
            readonly property bool firstTool: modelData.kind !== "game" && (index === 0 || root.list[index - 1].kind === "game")
            Text {
                visible: game.firstTool
                topPadding: Theme.px(18); bottomPadding: Theme.px(8)
                text: "Steam's tools and others"
                color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5)
            }
            Item {
                width: parent.width; height: Theme.px(58)
                HoverHandler { id: hov }
                Rectangle { anchors.fill: parent; anchors.leftMargin: -Theme.px(14); anchors.rightMargin: -Theme.px(14); color: game.opened ? Theme.press : Theme.hover
                            opacity: game.opened || hov.hovered ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Theme.mFast } } }
                Rectangle { width: parent.width; height: 1; color: Theme.ink5 }
                // a choice that waits for Steam: a small mark in the margin
                Rectangle { visible: !root.own && Games.pending[game.modelData.id] !== undefined; x: -Theme.px(9); y: Theme.px(19); width: Theme.px(3); height: width; color: Theme.ink2 }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - chev.width - Theme.px(20)
                    spacing: Theme.px(4)
                    Text { width: parent.width; elide: Text.ElideRight; text: game.modelData.name
                           color: game.modelData.kind === "game" ? Theme.ink : Theme.ink2; font.family: Theme.fUi; font.pixelSize: Theme.px(14) }
                    Text { width: parent.width; elide: Text.ElideRight; text: root.summary(game.modelData)
                           color: Theme.ink3; font.family: Theme.fUi; font.pixelSize: Theme.px(12.5) }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.open = game.opened ? "" : game.modelData.id }
                Icon { id: chev; anchors { right: parent.right; verticalCenter: parent.verticalCenter } name: "chevron-down"; size: 14; color: Theme.ink3
                       rotation: game.opened ? 180 : 0; Behavior on rotation { NumberAnimation { duration: Theme.mBase } } }
            }
            Loader {
                active: game.opened
                width: parent.width
                height: item ? item.implicitHeight : 0      // a Loader keeps its size after it unloads
                sourceComponent: Item {
                    implicitHeight: grp.implicitHeight
                    SetGroup { id: grp; x: Theme.px(18); width: parent.width - Theme.px(18); group: root.groupFor(game.modelData); bottomPadding: Theme.px(18) }
                }
            }
        }
    }
    Item {
        visible: root.own
        width: parent.width; height: visible ? Theme.px(54) : 0
        TextButton { anchors.verticalCenter: parent.verticalCenter; text: "Add a game"; onClicked: root.choose("") }
    }
    Item { width: 1; height: Theme.px(12) }
}
