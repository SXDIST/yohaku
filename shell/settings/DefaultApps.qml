pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

// Settings → Default apps → Open files with: the app every program asks for (xdg-open, links, a file's
// double click) per kind of file. Read from the desktop entries' MimeType= lines and `xdg-mime query
// default`; a choice runs `xdg-mime default` for every type of that kind (mimeapps.list in the session's
// config home).
Column {
    id: root
    width: parent ? parent.width : 0

    readonly property var kinds: [
        ["web", "Web browser", ["x-scheme-handler/http", "x-scheme-handler/https", "text/html", "application/xhtml+xml"]],
        ["mail", "Mail", ["x-scheme-handler/mailto"]],
        ["text", "Text", ["text/plain", "text/markdown", "application/x-shellscript"]],
        ["image", "Pictures", ["image/png", "image/jpeg", "image/webp", "image/gif", "image/svg+xml", "image/avif"]],
        ["video", "Video", ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime"]],
        ["audio", "Music", ["audio/mpeg", "audio/flac", "audio/ogg", "audio/x-wav", "audio/mp4"]],
        ["pdf", "Documents", ["application/pdf", "application/epub+zip"]],
        ["archive", "Archives", ["application/zip", "application/x-tar", "application/x-7z-compressed", "application/vnd.rar", "application/x-compressed-tar"]],
        ["dir", "Folders", ["inode/directory"]],
    ]
    property var apps: ({})                // kind → [[desktop id, name]]
    property var current: ({})             // kind → desktop id
    Component.onCompleted: { scan(); query(); }

    // every desktop entry that says it opens one of a kind's types
    function scan() {
        Run.read(["sh", "-c", "IFS=:; for d in ${XDG_DATA_HOME:-$HOME/.local/share} ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do "
                 + "for f in \"$d\"/applications/*.desktop; do [ -f \"$f\" ] || continue; "
                 + "grep -q '^NoDisplay=true' \"$f\" && continue; m=$(grep -m1 '^MimeType=' \"$f\" | cut -d= -f2); [ -n \"$m\" ] || continue; "
                 + "n=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2); printf '%s\\t%s\\t%s\\n' \"$(basename \"$f\")\" \"$n\" \"$m\"; done; done"], (code, out) => {
            const byKind = {}, seen = {};
            for (const l of out.split("\n")) {
                const [id, name, mimes] = l.split("\t");
                if (!id || seen[id]) continue;
                seen[id] = true;
                const list = (mimes || "").split(";");
                for (const k of root.kinds) if (k[2].some(m => list.indexOf(m) >= 0)) (byKind[k[0]] = byKind[k[0]] || []).push([id, name || id]);
            }
            for (const k in byKind) byKind[k].sort((a, b) => a[1].localeCompare(b[1]));
            root.apps = byKind;
        });
    }
    function query() {
        Run.read(["sh", "-c", root.kinds.map(k => "printf '%s\\t%s\\n' " + k[0] + " \"$(xdg-mime query default " + k[2][0] + " 2>/dev/null)\"").join("; ")], (code, out) => {
            const c = {};
            for (const l of out.split("\n")) { const [k, id] = l.split("\t"); if (k) c[k] = id || ""; }
            root.current = c;
        });
    }
    function choose(kind, id) {
        const k = kinds.find(x => x[0] === kind);
        const c = Object.assign({}, current); c[kind] = id; current = c;
        Run.sys(["xdg-mime", "default", id].concat(k[2]), "Default app", () => query());
    }

    SetGroup {
        width: root.width
        number: 2
        group: ({ title: "Open files with", rows: root.kinds.map(k => ({
            t: "choice", title: k[1], sub: k[0] === "web" ? "Links from every app" : "",
            opts: (P, S) => { const l = root.apps[k[0]] || [], cur = root.current[k[0]] || "";
                              return cur && !l.some(a => a[0] === cur) ? l.concat([[cur, cur.replace(/\.desktop$/, "")]]) : l.length ? l : [["", "No app for these"]]; },
            get: () => root.current[k[0]] || "", set: v => { if (v) root.choose(k[0], v); } })) })
    }
}
