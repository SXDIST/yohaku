.pragma library
.import "fuzzysort.js" as F

// Launcher search: fuzzy matching by fuzzysort, ranked by match quality and by how often you open
// each thing. Pure functions over plain objects; the QML side owns state.

const CATEGORIES = [
    [["InstantMessaging", "Chat", "Email"], "chat"],
    [["WebBrowser"], "web"],
    [["TerminalEmulator"], "terminal"],
    [["Game"], "game"],
    [["AudioVideo", "Audio", "Video", "Music", "Player"], "media"],
    [["IDE", "Development", "TextEditor"], "code"],
    [["Graphics", "Photography", "2DGraphics", "3DGraphics"], "graphics"],
    [["Office", "WordProcessor", "Spreadsheet"], "office"],
    [["FileManager"], "files"],
    [["Settings", "DesktopSettings", "HardwareSettings"], "settings"],
    [["System", "Monitor"], "system"],
    [["Network", "FileTransfer", "P2P"], "network"],
    [["Utility"], "tool"],
];

function category(cats) {
    const list = (cats || "").toString().split(/[;,]/);
    for (const [keys, label] of CATEGORIES) if (keys.some(k => list.includes(k))) return label;
    return "app";
}

function toArray(list) {                 // QList<QString> from C++ → JS array
    const out = [];
    if (!list) return out;
    for (let i = 0; i < list.length; i++) out.push(String(list[i]));
    return out;
}

// One entry per visible desktop file, prepared once per open.
function prepareApps(entries) {
    const out = [];
    for (const e of entries) {
        if (e.noDisplay) continue;
        out.push({
            kind: "app", entry: e, key: e.id,
            name: e.name, generic: e.genericName || "", comment: e.comment || "", icon: e.icon || "",
            kw: toArray(e.keywords).join(" "),
            cat: category(e.categories),
            klass: (e.startupClass || e.id || "").toLowerCase(),
        });
    }
    return out;
}

function prepareWindows(wins) {
    return wins.map(w => ({ kind: "window", key: "win:" + w.id, win: w, name: w.title || w.appId, generic: w.appId, kw: "", cat: "window", icon: "" }));
}

// "2*(3+4)" → 14. Only digits, operators and brackets reach the evaluator.
function calc(q) {
    const s = q.trim().replace(/,/g, ".").replace(/×/g, "*").replace(/÷/g, "/");
    if (!/^[\d\s.+\-*/()^%]+$/.test(s) || !/\d/.test(s) || !/[+\-*/^%]/.test(s.replace(/^-/, ""))) return null;
    try {
        const v = Function('"use strict"; return (' + s.replace(/\^/g, "**") + ');')();
        if (typeof v !== "number" || !isFinite(v)) return null;
        return +v.toPrecision(12);
    } catch (e) { return null; }
}

// A query typed in the wrong layout or spelled in the other alphabet still finds the app: "ыеуфь" →
// steam, "еудупкфь" → telegram, "телеграм" → telegram, "блендер" → blender.
const EN = "qwertyuiop[]asdfghjkl;'zxcvbnm,.`";
const RU = "йцукенгшщзхъфывапролджэячсмитьбюё";
const RU2LAT = { "а": "a", "б": "b", "в": "v", "г": "g", "д": "d", "е": "e", "ё": "e", "ж": "zh", "з": "z", "и": "i", "й": "j",
    "к": "k", "л": "l", "м": "m", "н": "n", "о": "o", "п": "p", "р": "r", "с": "s", "т": "t", "у": "u", "ф": "f", "х": "h",
    "ц": "c", "ч": "ch", "ш": "sh", "щ": "sch", "ъ": "", "ы": "y", "ь": "", "э": "e", "ю": "yu", "я": "ya" };
const LAT2RU = [["sch", "щ"], ["sh", "ш"], ["ch", "ч"], ["zh", "ж"], ["kh", "х"], ["ts", "ц"], ["yu", "ю"], ["ya", "я"], ["yo", "е"],
    ["ck", "к"], ["ph", "ф"], ["a", "а"], ["b", "б"], ["c", "к"], ["d", "д"], ["e", "е"], ["f", "ф"], ["g", "г"], ["h", "х"],
    ["i", "и"], ["j", "й"], ["k", "к"], ["l", "л"], ["m", "м"], ["n", "н"], ["o", "о"], ["p", "п"], ["q", "к"], ["r", "р"],
    ["s", "с"], ["t", "т"], ["u", "у"], ["v", "в"], ["w", "в"], ["x", "кс"], ["y", "ы"], ["z", "з"]];

function swapLayout(q) {
    let out = "";
    for (const ch of q) {
        let i = EN.indexOf(ch);
        if (i >= 0) { out += RU[i]; continue; }
        i = RU.indexOf(ch);
        out += i >= 0 ? EN[i] : ch;
    }
    return out;
}

function translit(q) {
    if (/[а-яё]/.test(q)) return Array.from(q, ch => RU2LAT[ch] !== undefined ? RU2LAT[ch] : ch).join("");
    let out = "";
    for (let i = 0; i < q.length;) {
        const p = LAT2RU.find(x => q.startsWith(x[0], i));
        out += p ? p[1] : q[i];
        i += p ? p[0].length : 1;
    }
    return out;
}

// [text, penalty]: the query as typed, in the other layout (only when it is all one script), transliterated
function variants(query) {
    const q = query.toLowerCase(), out = [[query, 0]];
    const lat = /[a-z]/.test(q), cyr = /[а-яё]/.test(q);
    if (lat !== cyr) {
        out.push([swapLayout(q), 0.05]);
        out.push([translit(q), 0.08]);
    }
    return out.filter((v, i) => v[0].trim() && out.findIndex(w => w[0] === v[0]) === i);
}

// items: prepared objects; uses: {key: count}. Returns [{item, hl}] best first.
function run(query, items, uses, limit) {
    const boost = it => Math.log1p(uses[it.key] || 0) * 0.06;
    if (!query) {
        return items.slice()
            .sort((a, b) => (uses[b.key] || 0) - (uses[a.key] || 0) || a.name.localeCompare(b.name))
            .slice(0, limit).map(it => ({ item: it, hl: [] }));
    }
    // the name counts most; generic name and keywords only help a little, so "te" finds Telegram
    // before every app whose generic name is "Terminal"
    // each variant is searched on its own; an item keeps its best reading (the one as typed wins a tie)
    const best = {};
    for (const [text, penalty] of variants(query)) {
        const res = F.fuzzysort.go(text, items, { keys: ["name", "generic", "kw"], limit: limit * 3, threshold: 0.3 });
        const q = text.toLowerCase();
        for (let i = 0; i < res.length; i++) {
            const r = res[i], it = r.obj, name = it.name.toLowerCase();
            const sName = r[0] ? r[0].score : 0, sGen = r[1] ? r[1].score * 0.7 : 0, sKw = r[2] ? r[2].score * 0.6 : 0;
            let score = Math.max(sName, sGen, sKw) - penalty;
            if (name.startsWith(q)) score += 0.2;
            else if (name.includes(" " + q)) score += 0.1;
            const prev = best[it.key];
            if (prev && prev.score >= score + boost(it)) continue;
            const hl = r[0] && sName >= Math.max(sGen, sKw) ? Array.from(r[0].indexes || []) : [];
            best[it.key] = { item: it, score: score + boost(it), hl: hl };
        }
    }
    return Object.values(best).sort((a, b) => b.score - a.score).slice(0, limit);
}

// "2 h ago", for the preview
function ago(ms) {
    const s = Math.max(0, (Date.now() - ms) / 1000);
    if (s < 60) return "just now";
    if (s < 3600) return Math.floor(s / 60) + " min ago";
    if (s < 86400) return Math.floor(s / 3600) + " h ago";
    const d = Math.floor(s / 86400);
    return d === 1 ? "yesterday" : d + " days ago";
}

function escape(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }

// Rich text with the matched letters underlined.
function highlight(text, idx) {
    if (!idx || !idx.length) return escape(text);
    const set = {}; for (const i of idx) set[i] = true;
    let out = "", open = false;
    for (let i = 0; i < text.length; i++) {
        if (set[i] && !open) { out += "<u>"; open = true; }
        if (!set[i] && open) { out += "</u>"; open = false; }
        out += escape(text[i]);
    }
    return out + (open ? "</u>" : "");
}
