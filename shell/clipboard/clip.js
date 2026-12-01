.pragma library
// What an entry of the clipboard's history is, and how it reads in a line (shell/clipboard).

// text · link · colour · path · email · number · code · image
function kindOf(it) {
    if (it.kind === "image") return "image";
    const t = (it.text || "").trim();
    if (colour(t)) return "colour";
    if (/^(https?|ftp):\/\/\S+$/i.test(t) || /^www\.[^\s/]+\.[a-z]{2,}\S*$/i.test(t)) return "link";
    if (/^[\w.+-]+@[\w-]+(\.[\w-]+)+$/.test(t)) return "email";
    const lines = t.split("\n").map(l => l.trim()).filter(l => l);
    // file:///…, ~/… or /…/… on every line (a file manager's copy is its paths, one a line)
    if (lines.length && lines.length <= 100 && lines.every(l => l.length < 1024 && (/^file:\/\/\//.test(l) || /^(~|)\/\S/.test(l) && (l.indexOf(" ") < 0 || l.lastIndexOf("/") > 1))))
        return "path";
    if (/^[-+]?[\d\s.,]*\d[\d\s.,]*$/.test(t) && t.length < 40) return "number";
    if (lines.length > 1 && (/[{};]\s*$/m.test(t) || /^( {2,}|\t)\S/m.test(it.text) || /^\s*(def|function|const|let|var|import|from|#include|class|fn|pub|if|for|return|export|package|<\/?\w+)[\s(<>{]/m.test(t)))
        return "code";
    return "text";
}

// the icon of a kind (components/icons.js names) and its word
const ICON = { text: "type", link: "link", colour: "palette", path: "folder", email: "send", number: "hash", code: "file-text", image: "image" };
const WORD = { text: "Text", link: "Link", colour: "Colour", path: "Path", email: "Address", number: "Number", code: "Code", image: "Picture" };

// #rgb, #rgba, #rrggbb, #rrggbbaa (CSS order), rgb(…) and rgba(…): [r, g, b, a] in 0…1, else null
function colour(t) {
    t = String(t || "").trim();
    let m = /^#?([0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.exec(t);
    if (m && (t[0] === "#" || /[a-f]/i.test(m[1]) && m[1].length >= 6)) {
        let h = m[1];
        if (h.length <= 4) h = h.split("").map(c => c + c).join("");
        const n = i => parseInt(h.slice(i, i + 2), 16) / 255;
        return [n(0), n(2), n(4), h.length === 8 ? n(6) : 1];
    }
    m = /^rgba?\(\s*(\d{1,3})\s*[, ]\s*(\d{1,3})\s*[, ]\s*(\d{1,3})\s*(?:[,/]\s*([\d.]+%?)\s*)?\)$/i.exec(t);
    if (m) {
        const a = m[4] === undefined ? 1 : m[4].endsWith("%") ? parseFloat(m[4]) / 100 : parseFloat(m[4]);
        if ([m[1], m[2], m[3]].some(v => +v > 255)) return null;
        return [m[1] / 255, m[2] / 255, m[3] / 255, Math.max(0, Math.min(1, a))];
    }
    return null;
}

// one line for the list: the first line with words in it, its runs of space as one
function line(it) {
    if (it.kind === "image") return "Picture" + (it.w ? " · " + it.w + " × " + it.h : "");
    const t = it.text || "";
    const first = t.split("\n").find(l => l.trim()) || "";
    return first.replace(/\s+/g, " ").trim().slice(0, 300);
}

function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }

// the query's words underlined where they are in the line (StyledText)
function highlight(s, words) {
    if (!words.length) return esc(s);
    const low = s.toLowerCase(), marks = new Array(s.length).fill(false);
    for (const w of words) {
        let i = low.indexOf(w);
        while (i >= 0 && w) { for (let k = i; k < i + w.length; k++) marks[k] = true; i = low.indexOf(w, i + w.length); }
    }
    let out = "", on = false;
    for (let i = 0; i < s.length; i++) {
        if (marks[i] !== on) { out += marks[i] ? "<u>" : "</u>"; on = marks[i]; }
        out += esc(s[i]);
    }
    return on ? out + "</u>" : out;
}

// every word of the query is in the text, the app's name or the kind's word
function matches(it, words, app) {
    if (!words.length) return true;
    const hay = ((it.text || "") + "\n" + (app || "") + "\n" + WORD[kindOf(it)] + (it.kind === "image" ? " image screenshot" : "")).toLowerCase();
    return words.every(w => hay.indexOf(w) >= 0);
}

function dayStart(now) { const d = new Date(now); d.setHours(0, 0, 0, 0); return d.getTime(); }

// the chapter a time falls in
function chapter(t, now) {
    const day = dayStart(now);
    if (t >= day) return "today";
    if (t >= day - 86400000) return "yesterday";
    if (t >= day - 6 * 86400000) return "week";
    return "before";
}
const CHAPTER = { pinned: "Pinned", today: "Today", yesterday: "Yesterday", week: "This week", before: "Before" };

// 14:32 · Tue · 12 Nov
function when(t, now, h24) {
    if (!t) return "";
    const d = new Date(t), day = dayStart(now), loc = Qt.locale("en_GB");
    if (t >= day) return Qt.formatTime(d, h24 ? "HH:mm" : "h:mm AP");
    if (t >= day - 6 * 86400000) return loc.toString(d, "ddd");
    return loc.toString(d, "d MMM");
}
// "at 14:32 today", "yesterday at 9:05", "on Tuesday", "on 12 November"
function whenLong(t, now, h24) {
    const d = new Date(t), day = dayStart(now), loc = Qt.locale("en_GB"), hm = Qt.formatTime(d, h24 ? "HH:mm" : "h:mm AP");
    if (t >= day) return "at " + hm + " today";
    if (t >= day - 86400000) return "yesterday at " + hm;
    if (t >= day - 6 * 86400000) return "on " + loc.toString(d, "dddd") + " at " + hm;
    return "on " + loc.toString(d, "d MMMM") + (d.getFullYear() !== new Date(now).getFullYear() ? " " + d.getFullYear() : "");
}

function bytes(n) {
    if (n < 1024) return n + " B";
    if (n < 1024 * 1024) return (n / 1024).toFixed(n < 10240 ? 1 : 0) + " KB";
    return (n / 1048576).toFixed(1) + " MB";
}
function count(n, one, many) { return Number(n).toLocaleString(Qt.locale("en_GB"), "f", 0) + " " + (n === 1 ? one : many); }
