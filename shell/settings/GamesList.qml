pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services
import "pages.js" as P

// Settings → Games → Games: Steam's installed games, the last played first, then its tools. A line says
// which Proton the game runs with and what it does differently; a click opens its own rows: Proton (waits
// for Steam to close, services/Games), its window (NiriConf), how it starts (games.json, read by
// scripts/yohaku-game at every start; "As every game" leaves it to the rows below the list), and ways to
// play it, read about it on ProtonDB, open its folder or its Wine prefix, and run winetricks in it.
Column {
    id: root
    width: parent ? parent.width : 0
    spacing: 0

    readonly property var list: Games.steam.games || []
    property string open: ""                 // the app id being edited

    function own(id) { return (Prefs.data.games || {})[id] || {}; }
    // one game's own setting; "" or null goes back to what every game does
    function setOwn(id, name, patch, label) {
        const all = JSON.parse(JSON.stringify(Prefs.data.games || {}));
        const c = Object.assign(all[id] || {}, patch);
        for (const k in c) if (c[k] === "" || c[k] === null || c[k] === undefined) delete c[k];
        if (Object.keys(c).length) all[id] = c; else delete all[id];
        Edits.set("games", all, name + ": " + label);
    }
    function summary(g) {
        const c = own(g.id), s = [];
        const pr = Games.protonOf(g.id);
        s.push(pr ? Games.toolTitle(pr) : g.kind === "game" ? "Proton as every game" : "");
        if (Games.pending[g.id] !== undefined) s.push("after Steam closes");
        if (c.window) s.push({ full: "full screen", usual: "as usual", max: "maximized", float: "floating" }[c.window]);
        else if (g.kind !== "game") s.push("Steam's tool, opens as usual");
        for (const [k, on, off] of [["gamemode", "GameMode", "no GameMode"], ["mangohud", "overlay", "no overlay"], ["scope", "gamescope", "no gamescope"],
                                    ["wayland", "Wayland", "X11"], ["dlss", "new DLSS", "own DLSS"], ["fsr", "FSR 4", "own FSR"]])
            if (c[k] !== undefined) s.push(c[k] ? on : off);
        if (c.fps !== undefined) s.push(c.fps ? c.fps + " fps" : "no frame limit");
        if (c.env || c.args) s.push("own variables or arguments");
        return s.filter(x => x).join(" · ");
    }
    // "As every game", "On", "Off" for one switch
    function tri(g, key, title, sub, when) {
        return { t: "seg", title: title, sub: sub || "", when: when || null, opts: [["", "As every game"], ["on", "On"], ["off", "Off"]],
                 get: () => root.own(g.id)[key] === true ? "on" : root.own(g.id)[key] === false ? "off" : "",
                 set: v => root.setOwn(g.id, g.name, { [key]: v === "on" ? true : v === "off" ? false : null }, title) };
    }
    function groupFor(g) {
        const id = g.id, wrapped = Prefs.data.gameWrap;
        const steamOwn = g.launch.replace(/(?:"[^"]*\/yohaku"|\S*\/yohaku|\byohaku)\s+game\s+(?=%command%)/, "").trim();
        const has = c => !!Probe.has[c];
        const rows = [
            { t: "choice", title: "Proton", sub: Games.pending[id] !== undefined ? "Steam takes it once it has closed" : "",
              opts: (Pr, S) => P.protonOpts(S, id), get: () => Games.protonOf(id),
              set: v => Edits.set("gamePending", Games.withProton(id, v), g.name + ": Proton") },
            { t: "choice", title: "Window", opts: [["", "As every game"], ["full", "Full screen"], ["usual", "As usual"], ["max", "Maximized"], ["float", "Floating"]],
              get: () => root.own(id).window || "", set: v => root.setOwn(id, g.name, { window: v }, "window") },
        ];
        if (wrapped) rows.push(
            tri(g, "gamemode", "GameMode", "", () => has("gamemoderun")),
            tri(g, "mangohud", "Performance overlay", "", () => has("mangohud")),
            { t: "choice", title: "Frame limit", opts: [["", "As every game"]].concat(P.FPS.map(o => [o[0], o[0] ? o[1] + " fps" : o[1]])),
              get: () => root.own(id).fps === undefined ? "" : root.own(id).fps, set: v => root.setOwn(id, g.name, { fps: v === "" ? null : +v }, "frame limit") },
            tri(g, "wayland", "Wayland straight", "GE-Proton and proton-cachyos"),
            tri(g, "scope", "In gamescope", "", () => has("gamescope")),
            tri(g, "dlss", "The newest DLSS", "", (Pr, S) => { S.need("host"); return /nvidia/i.test(S.host.gpu || ""); }),
            tri(g, "fsr", "FSR 4", "", (Pr, S) => { S.need("host"); return /amd|radeon/i.test(S.host.gpu || ""); }),
            { t: "text", title: "Variables", sub: "After those of every game, as NAME=value", placeholder: "None",
              get: () => root.own(id).env || "", set: v => root.setOwn(id, g.name, { env: v.trim() }, "variables") },
            { t: "text", title: "Arguments", sub: "After the game's command: -dx11, -skipintro", placeholder: "None",
              get: () => root.own(id).args || "", set: v => root.setOwn(id, g.name, { args: v.trim() }, "arguments") });
        if (!wrapped) rows.push({ t: "note", title: "How it starts is up to Steam: Yohaku does not start the games (Steam, above). Proton and the window still apply." });
        else if (!g.wrapped && g.kind === "game") rows.push({ t: "note", title: "How it starts applies once Steam has closed: then its launch options get yohaku game." });
        if (steamOwn && steamOwn !== "%command%") rows.push({ t: "note", title: "Its launch options in Steam: " + steamOwn });
        const btns = [["Play", R => R.detached(["xdg-open", "steam://rungameid/" + id])],
                      ["ProtonDB", R => R.detached(["xdg-open", "https://www.protondb.com/app/" + id])],
                      ["Folder", R => R.detached(["xdg-open", g.dir])]];
        if (g.prefix) btns.push(["Prefix", R => R.detached(["xdg-open", g.prefix + "/drive_c"])]);
        if (g.prefix && has("protontricks")) btns.push(["Winetricks", R => R.detached(["protontricks", "--no-term", id, "--gui"])]);
        rows.push({ t: "button", title: "", btns: btns.reverse() });
        return { title: "", rows: rows };
    }

    Text {
        visible: !root.list.length
        width: parent.width; wrapMode: Text.WordWrap
        bottomPadding: Theme.px(20)
        text: Games.steam.found ? "No games installed in Steam." : ""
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
                Rectangle { visible: Games.pending[game.modelData.id] !== undefined; x: -Theme.px(9); y: Theme.px(19); width: Theme.px(3); height: width; color: Theme.ink2 }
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
    Item { width: 1; height: Theme.px(12) }
}
