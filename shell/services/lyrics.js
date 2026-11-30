.pragma library

// Lyrics search helpers: what to search for, and whether a found song is the one playing. Pure functions,
// tested with node (dev/test-lyrics.js). The approach follows AngelOS's lyrics service: clean the name the
// player gives, ask several sources, and accept an answer only when the title, the artist and the length
// agree; the original's lyrics serve a sped up / slowed version with their times stretched.

// ── what to search for ─────────────────────────────────────────────────────
// what a video adds to a song's name: (Official Video), [Lyrics], 【MV】, (Премьера клипа), (prod. by …), a year
const NOISE = /\s*[([【〔]\s*(?:official\s*)?(?:hd\s*|hq\s*|4k\s*)?(?:music\s*|lyrics?\s*|audio\s*)?(?:video|audio|lyrics?(?:\s*video)?|visuali[sz]er|mv|m\/v|hd|hq|4k|live|clip|videoclip|премьера[^)\]】]*|клип[^)\]】]*|official|текст(?:\s*песни)?|караоке|karaoke|with\s+lyrics|letra|перевод|eng\s*sub|explicit|clean|(?:19|20)\d\d|prod(?:\.|uced)?(?:\s*by)?\s[^)\]】]*)\s*[)\]】〕]/gi;
const VERSION = /\b(?:remix|rmx|live|acoustic|sped\s*up|speed\s*up|slowed|nightcore|reverb|instrumental|karaoke|cover|edit|mashup|8d)\b|ремикс|кавер|минус/i;
const TEMPO = /sped\s*up|speed\s*up|slowed|nightcore|daycore|ускор|замедл/i;

function clean(title, artist, fromBrowser) {
    let t = String(title || ""), a = String(artist || "");
    t = t.replace(NOISE, "").replace(NOISE, "");
    t = t.replace(/\s*#\S+/g, "").replace(/[\uD83C-\uDBFF][\uDC00-\uDFFF]|[☀-➿️]/g, "");
    t = t.replace(/\s*[|｜•].*$/, "").replace(/\s{2,}/g, " ").trim();
    a = a.replace(/\s*-\s*Topic$/i, "").replace(/VEVO$/i, "").replace(/\s+(?:official|официальный|music|records|tv)$/i, "").trim();
    // Artist «Song» / Artist "Song"
    const q = t.match(/^(.+?)\s*[「『«“"]\s*(.+?)\s*[」』»”"]\s*$/);
    if (q && (!a || fromBrowser)) { a = q[1].replace(/\s*[-–—:]\s*$/, "").trim(); t = q[2].trim(); }
    const m = t.match(/^(.+?)\s+[-–—]\s+(.+)$/);
    if (m) {
        const left = m[1].trim(), right = m[2].trim();
        if (a && !fromBrowser && /\b(?:remaster(?:ed)?|remix|version|edit|mix|live|mono|stereo|acoustic|instrumental|sped up|slowed|nightcore|reverb)\b/i.test(right))
            t = left;                                                   // "Song - Remastered 2011"
        else if (!a || fromBrowser || similar(left, a)) { a = left; t = right; }   // "Artist - Song"
    } else if (fromBrowser) {
        const by = t.match(/^(.+?)\s+by\s+(.+)$/i);                     // "Song by Artist"
        if (by) { t = by[1].trim(); a = by[2].trim(); }
    }
    t = t.replace(/\s*[([](?:feat|ft|featuring)\.?\s[^)\]]*[)\]]/gi, "").replace(/\s+(?:feat|ft|featuring)\.?\s.*$/i, "")
         .replace(/^["'«“]+|["'»”]+$/g, "").trim();
    return { title: t || String(title || ""), artist: a };
}

// the plainer name to try when the first round found nothing: no brackets or version, the first artist only
function fallback(c) {
    const t = c.title.replace(/\s*[([][^)\]]*[)\]]/g, "").replace(/\s+[-–—]\s+.*$/, "").trim() || c.title;
    const parts = c.artist.split(/\s*(?:,|;|&|\/|\sx\s|×|\sfeat\.?\s|\sft\.?\s)\s*/i).filter(x => x);
    const a = parts.length ? parts[0].trim() : c.artist;
    return t === c.title && a === c.artist ? null : { title: t, artist: a };
}

// ── is this the song? ──────────────────────────────────────────────────────
const RU = { "а": "a", "б": "b", "в": "v", "г": "g", "д": "d", "е": "e", "ё": "e", "ж": "zh", "з": "z", "и": "i", "й": "y",
    "к": "k", "л": "l", "м": "m", "н": "n", "о": "o", "п": "p", "р": "r", "с": "s", "т": "t", "у": "u", "ф": "f", "х": "h",
    "ц": "ts", "ч": "ch", "ш": "sh", "щ": "sch", "ъ": "", "ы": "y", "ь": "", "э": "e", "ю": "yu", "я": "ya", "і": "i", "ї": "yi",
    "є": "ye", "ґ": "g" };
// letters and digits, lower case, Cyrillic spelled in Latin, common spelling differences folded together
function key(x) {
    let s = String(x || "").toLowerCase().normalize("NFKD").replace(/[̀-ͯ]/g, "");
    s = s.replace(/[а-яёіїєґ]/g, ch => RU[ch] ?? ch).replace(/&/g, "and");
    s = s.replace(/[^a-z0-9À-ɏͰ-Ͽ぀-ヿ㐀-鿿가-힯]+/g, "");
    return s.replace(/ph/g, "f").replace(/ks/g, "x").replace(/[jy]/g, "i").replace(/w/g, "v").replace(/kh/g, "h").replace(/(.)\1+/g, "$1");
}
function titleKey(x) {    // without what differs between releases: (feat. …), - Remastered, (From "…")
    return key(String(x || "").replace(/\s*[([][^)\]]*[)\]]/g, " ").replace(/\s+[-–—]\s+.*$/, "").replace(/\s+(?:feat|ft)\.?\s.*$/i, "")) || key(x);
}
function similar(x, y) {
    const a = key(x), b = key(y);
    return !!a && !!b && (a === b || a.includes(b) || b.includes(a));
}
function ratio(a, b) {    // 1 − edit distance / length
    if (!a || !b) return 0;
    if (a === b) return 1;
    const m = a.length, n = b.length;
    if (Math.abs(m - n) > Math.max(m, n) * 0.5) return 0;
    let prev = [];
    for (let j = 0; j <= n; j++) prev[j] = j;
    for (let i = 1; i <= m; i++) {
        const cur = [i];
        for (let j = 1; j <= n; j++) cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
        prev = cur;
    }
    return 1 - prev[n] / Math.max(m, n);
}
function sameName(x, y) {
    const a = titleKey(x), b = titleKey(y);
    if (!a || !b) return false;
    if (ratio(a, b) >= 0.8) return true;
    const s = a.length < b.length ? a : b, l = a.length < b.length ? b : a;    // "Love" is not "Lovely"
    return s.length >= 6 && l.includes(s) && s.length / l.length >= 0.8;
}
function artists(x) {
    return String(x || "").split(/\s*(?:,|;|&|\/|\bx\b|×|\+|\bfeat\.?|\bft\.?|\bfeaturing\b|\band\b|\bи\b)\s*/i).map(key).filter(k => k);
}
function sameArtist(x, y) {
    const w1 = key(x), w2 = key(y);
    if (w1 && w2 && (ratio(w1, w2) >= 0.75 || w1.includes(w2) || w2.includes(w1))) return true;
    const a = artists(x), b = artists(y);
    return a.some(p => b.some(q => ratio(p, q) >= 0.75 || (Math.min(p.length, q.length) >= 4 && (p.includes(q) || q.includes(p)))));
}
// cand {title, artist, duration s}; c: what plays (cleaned); d: its length s; raw: the title as the player gave it.
// Returns false, or {scale} — 1, or the stretch for the original's lyrics on a sped up / slowed version.
function matches(cand, c, d, raw) {
    if (!cand || !sameName(cand.title, c.title)) return false;
    const dur = Number(cand.duration) || 0, timed = d > 0 && dur > 0;
    const want = VERSION.test(c.title + " " + raw), has = VERSION.test(String(cand.title) + " " + (cand.album || ""));
    const stretch = TEMPO.test(raw) && !has && timed && d / dur > 0.6 && d / dur < 1.5;
    if (timed && Math.abs(dur - d) > 8 && !stretch) return false;
    const close = timed && Math.abs(dur - d) <= 3;
    if (c.artist && cand.artist && !sameArtist(cand.artist, c.artist) && !(close && key(cand.title) === key(c.title))) return false;
    if (want !== has && !close && !stretch) return false;               // the remix is not the original
    return { scale: stretch && !close ? d / dur : 1 };
}

// ── LRC ────────────────────────────────────────────────────────────────────
// [mm:ss.xx] lines, several stamps on one line, [mm:ss:xx]. Word stamps (enhanced LRC) give the words' times:
// "<00:12.00>Hello <00:12.50>world<00:13.10>" — a stamp with no text after a word is that word's end (the
// singer holds it, then a pause). Every line gets `words` [{t, e, text}]: from its stamps, else estimated
// (the time to the next line shared by the words' syllables, at most at the pace the song is sung there).
function stamp(m, k) { return (parseInt(m[1]) * 60 + parseFloat(m[2].replace(":", "."))) * k; }
const VOWELS = /[aeiouyаеёиоуыэюяіїєàáâãäåæèéêëìíîïòóôõöøùúûüýÿ]+/gi;
function syllables(w) { return Math.max(1, (w.match(VOWELS) || []).length); }
// `heard`: the word times were aligned to the song's sound (scripts/yohaku-lyrics-align), so their ends are
// where the voice stops, not where a source cut them: they are kept as they are.
function parse(lrc, scale, heard) {
    const out = [], k = scale || 1;
    for (const raw of String(lrc || "").split(/\r?\n/)) {
        const stamps = [];
        let rest = raw, m;
        while ((m = rest.match(/^\s*\[(\d+):(\d+(?:[.:]\d+)?)\]/))) { stamps.push(stamp(m, k)); rest = rest.slice(m[0].length); }
        if (!stamps.length) continue;
        let timed = null;
        if (/<\d+:\d+(?:[.:]\d+)?>/.test(rest)) {
            timed = [];
            const re = /<(\d+):(\d+(?:[.:]\d+)?)>([^<]*)/g;
            let w;
            while ((w = re.exec(rest))) {
                const t = stamp(w, k), parts = w[3].split(/\s+/).filter(x => x);
                if (!parts.length) { const last = timed[timed.length - 1]; if (last && last.e === undefined) last.e = t; continue; }
                for (const part of parts) timed.push({ t, text: part });
            }
        }
        const text = rest.replace(/<\d+:\d+(?:[.:]\d+)?>/g, "").replace(/\s+/g, " ").trim();
        for (const t of stamps) out.push({ t, text, timed: stamps.length === 1 && timed && timed.length ? timed : null });
    }
    out.sort((a, b) => a.t - b.t);
    // the song's own pace, for lines without their words' times: syllables a second of the lines nearby that
    // run into the next one (a line before a break is sung at that pace, not stretched over the break)
    const syl = out.map(l => l.text.split(" ").filter(x => x).reduce((n, w) => n + syllables(w), 0));
    const rate = out.map((l, i) => {
        const gap = i + 1 < out.length ? out[i + 1].t - l.t : 0;
        return gap >= 0.8 && gap <= 8 && syl[i] >= 3 ? syl[i] / gap : 0;
    });
    const median = a => { a = a.filter(x => x > 0).sort((x, y) => x - y); return a.length ? a[a.length >> 1] : 0; };
    const songPace = median(rate) || 4;
    const paceAt = i => {
        const near = rate.slice(Math.max(0, i - 8), i + 9).filter(x => x > 0);
        return Math.max(2, Math.min(10, near.length >= 3 ? median(near) : songPace));
    };
    for (let i = 0; i < out.length; i++) {
        const l = out[i], next = i + 1 < out.length ? out[i + 1].t : l.t + 8;
        if (l.timed) {
            // sources end a word when its sound is cut, the singer holds it on: a word lasts until the next one
            // starts (a gap under 0.8 s is a breath, not a pause), the line's last one up to 0.6 s longer
            l.words = l.timed.map((w, j) => {
                const last = j + 1 === l.timed.length, after = last ? next : l.timed[j + 1].t;
                let e = w.e !== undefined ? w.e : last ? Math.min(next, w.t + 1.2) : after;
                if (!last && after - e < (heard ? 0.3 : 0.8)) e = after;
                else if (last) e = Math.min(next - 0.05, heard ? e : e + 0.6);
                return { t: w.t, e: Math.max(w.t + 0.05, e), text: w.text };
            });
        } else {
            const parts = l.text.split(" ").filter(x => x), ws = parts.map(syllables);
            const total = ws.reduce((n, x) => n + x, 0);
            const sung = Math.max(Math.min(0.5, next - l.t), Math.min(next - l.t - 0.1, total / paceAt(i) * 1.25 + 0.2));
            let at = l.t;
            l.words = parts.map((w, j) => {
                const d = sung * ws[j] / total, o = { t: at, e: at + d, text: w };
                at += d; return o;
            });
        }
        l.exact = !!l.timed;
        delete l.timed;
    }
    return out;
}
function hasWords(lrc) { return /<\d+:\d+(?:[.:]\d+)?>/.test(lrc || ""); }
function ms(t) {
    t = Math.max(0, Math.round(t));
    const m = Math.floor(t / 60000), sec = (t % 60000) / 1000;
    return (m < 10 ? "0" : "") + m + ":" + (sec < 10 ? "0" : "") + sec.toFixed(3);
}
// LRCLIB's lyricsfile (YAML): lines with start/end, words with start (and sometimes end) → enhanced LRC
function fromLyricsfile(y) {
    const unq = v => {
        v = v.trim();
        if (v[0] === "'") return v.slice(1, -1).replace(/''/g, "'");
        if (v[0] === '"') { try { return JSON.parse(v); } catch (e) { return v.slice(1, -1); } }
        return v;
    };
    const lines = [];
    let line = null, word = null, m;
    for (const raw of String(y || "").split(/\r?\n/)) {
        if ((m = raw.match(/^- text: ?(.*)$/))) { line = { text: unq(m[1]), words: [] }; lines.push(line); word = null; }
        else if (!line) continue;
        else if ((m = raw.match(/^ {2}start_ms: (\d+)/))) line.start = +m[1];
        else if ((m = raw.match(/^ {2}end_ms: (\d+)/))) line.end = +m[1];
        else if ((m = raw.match(/^ {2}- text: ?(.*)$/))) { word = { text: unq(m[1]) }; line.words.push(word); }
        else if (word && (m = raw.match(/^ {4}start_ms: (\d+)/))) word.start = +m[1];
        else if (word && (m = raw.match(/^ {4}end_ms: (\d+)/))) word.end = +m[1];
    }
    return lines.filter(l => l.start !== undefined).map(l => {
        const ws = l.words.filter(w => w.start !== undefined && w.text.trim());
        if (!ws.length) return "[" + ms(l.start) + "]" + l.text;
        return "[" + ms(l.start) + "]" + ws.map((w, j) => {
            const end = w.end !== undefined ? w.end : j + 1 === ws.length && l.end !== undefined ? l.end : undefined;
            return "<" + ms(w.start) + ">" + w.text.trim() + " " + (end !== undefined ? "<" + ms(end) + ">" : "");
        }).join("");
    }).join("\n");
}
// NetEase's YRC: [start,dur](t,d,0)word(t,d,0)word… (credit lines are JSON) → enhanced LRC with words' ends
function fromYrc(yrc) {
    const out = [];
    for (const raw of String(yrc || "").split(/\r?\n/)) {
        const m = raw.match(/^\[(\d+),(\d+)\](.*)$/);
        if (!m) continue;
        let words = "", w;
        const re = /\((\d+),(\d+),\d+\)([^(]*)/g;
        while ((w = re.exec(m[3]))) if (w[3].trim()) words += "<" + ms(+w[1]) + ">" + w[3].trim() + " <" + ms(+w[1] + +w[2]) + ">";
        if (words) out.push("[" + ms(+m[1]) + "]" + words);
    }
    return out.join("\n");
}
// NetEase and others start with credits ("作词 : …", "Written by: …"): not lyrics
function stripCredits(lrc) {
    return String(lrc || "").split(/\r?\n/).filter(l =>
        !/^\s*\{.*\}\s*$/.test(l)          // NetEase's credits as JSON rows
        && !(/^\s*\[\d+:\d+(?:[.:]\d+)?\]\s*[^[\]]{1,24}\s?[:：]\s?/.test(l) && /作|曲|词|编|制作|混音|录音|Producer|Produced|Prod\.|Lyricist|Composer|Written|Composed|Arranged|Mixed|Mastered|Lyrics by|Music by|Beat by/i.test(l))
    ).join("\n");
}
// a "Title - Artist" header row in the first seconds: not sung
function stripHeader(lrc, title, artist) {
    const t = titleKey(title), as = artists(artist);
    if (!t) return lrc;
    return String(lrc || "").split(/\r?\n/).filter(l => {
        const m = l.match(/^\s*\[(\d+):(\d+(?:[.:]\d+)?)\]\s*([^<]*)$/);
        if (!m || stamp(m, 1) > 10) return true;
        const k = key(m[3]);
        return !(k.indexOf(t) >= 0 && as.some(a => k.indexOf(a) >= 0) && k.length <= t.length + as.join("").length + 4);
    }).join("\n");
}
// credits set as the first lines ("Title - Artist", "John Kell" at 0.00, 0.26…): lines nobody sings, each
// followed by the next within 0.6 s at the very start, are dropped
function tidy(lrc) {
    const rows = String(lrc || "").split(/\r?\n/);
    const at = r => { const m = r.match(/^\s*\[(\d+):(\d+(?:[.:]\d+)?)\]/); return m ? stamp(m, 1) : NaN; };
    const timed = rows.map((r, j) => ({ j, t: at(r) })).filter(x => !isNaN(x.t)).sort((a, b) => a.t - b.t);
    const drop = new Set();
    for (let n = 0; n + 1 < timed.length && timed[n].t < 3 && timed[n + 1].t - timed[n].t < 0.6; n++) drop.add(timed[n].j);
    return drop.size ? rows.filter((_, j) => !drop.has(j)).join("\n") : String(lrc || "");
}
function goodLrc(lrc) { return /\[\d+:\d+/.test(lrc || "") && parse(lrc).filter(l => l.text).length >= 3; }

function query(params) {
    return Object.keys(params).filter(k => params[k] !== "" && params[k] !== undefined && params[k] !== null)
        .map(k => k + "=" + encodeURIComponent(params[k])).join("&");
}

// Kugou sends its LRC as base64 of UTF-8: the bytes as a string, then UTF-8 decoded
function b64(s) {
    const A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    s = String(s || "").replace(/[^A-Za-z0-9+/]/g, "");
    let out = "", buf = 0, bits = 0;
    for (let i = 0; i < s.length; i++) {
        buf = (buf << 6) | A.indexOf(s[i]); bits += 6;
        if (bits >= 8) { bits -= 8; out += String.fromCharCode((buf >> bits) & 0xff); }
    }
    return out;
}
function utf8(bin) {
    const s = String(bin || "");
    let out = "", i = 0;
    while (i < s.length) {
        const c = s.charCodeAt(i++);
        if (c < 0x80) out += String.fromCharCode(c);
        else if (c >= 0xc0 && c < 0xe0) out += String.fromCharCode(((c & 0x1f) << 6) | (s.charCodeAt(i++) & 0x3f));
        else if (c >= 0xe0 && c < 0xf0) out += String.fromCharCode(((c & 0x0f) << 12) | ((s.charCodeAt(i++) & 0x3f) << 6) | (s.charCodeAt(i++) & 0x3f));
        else if (c >= 0xf0) {
            const cp = ((c & 0x07) << 18) | ((s.charCodeAt(i++) & 0x3f) << 12) | ((s.charCodeAt(i++) & 0x3f) << 6) | (s.charCodeAt(i++) & 0x3f);
            out += String.fromCharCode(0xd800 + ((cp - 0x10000) >> 10), 0xdc00 + ((cp - 0x10000) & 0x3ff));
        }
    }
    return out.replace(/^﻿/, "");
}

const BROWSER = /firefox|chrom|brave|vivaldi|opera|edge|zen|librewolf|floorp|yandex|epiphany|qutebrowser|falkon/i;

// which version a name names: "slowed", "super slowed", "sped up", "remix", "tiktok"… (a set, as a sorted string)
const VERSIONS = /\b(?:(?:super|ultra|over|mega|hyper)\s+)?(?:slowed|sped\s*up|speed\s*up)\b|\b(?:remix|rmx|live|acoustic|nightcore|daycore|reverb|instrumental|karaoke|cover|mashup|8d|tiktok|extended|vip|bass\s*boosted|ремикс|кавер|минус)\b/gi;
function versions(x) {
    const found = (String(x || "").match(VERSIONS) || []).map(v => v.toLowerCase().replace(/\s+/g, " ").replace("speed up", "sped up").replace("rmx", "remix"));
    return Array.from(new Set(found)).sort().join("|");
}
// how many of the playing artists the found song names (0..1)
function artistShare(cand, want) {
    const a = artists(want);
    if (!a.length || !cand) return 1;
    const b = artists(cand), whole = key(cand);
    return a.filter(p => b.some(q => ratio(p, q) >= 0.75) || (p.length >= 4 && whole.includes(p))).length / a.length;
}
// the words of a few lines, to see which found songs agree with each other
function gist(text) {
    return parse(text).filter(l => l.text.length > 3).slice(0, 4).map(l => key(l.text)).join("/");
}
function lineKeys(lrc) { return new Set(parse(lrc).map(l => key(l.text)).filter(k => k.length > 3)); }
function sameText(a, b) {     // two lyrics of the same song: most of their lines agree
    const x = lineKeys(a), y = lineKeys(b);
    if (!x.size || !y.size) return false;
    let n = 0;
    for (const k of x) if (y.has(k)) n++;
    return n / Math.min(x.size, y.size) >= 0.5;
}

// The best of the found songs that is the one playing. Each that matches() is scored: the same version
// (slowed, sped up, remix, tiktok… — from title and album), all the artists, the length, word times, and
// how many of the other found ones carry the same words (LRCLIB holds uploads from many players, now and
// then another song's words under the same name: the words most of them agree on win).
// get(x) → {title, artist, album, duration, synced, words, text}; want: the playing name and album.
// the fitting ones best first (stores whose songs carry no lyrics of their own are asked down this list)
function rank(list, get, c, d, raw, needSynced) {
    const want = versions(raw), mute = /\binstrumental\b/.test(want);
    const cands = [];
    for (const x of list || []) {
        const cand = get(x);
        if (!cand || (needSynced && !cand.synced)) continue;
        // an instrumental release has no words to give a sung one
        if (!mute && /\binstrumental\b|\bkaraoke\b|минус/i.test(cand.title + " " + (cand.album || ""))) continue;
        const m = matches(cand, c, d, raw);
        if (m) cands.push({ x, cand, scale: m.scale, gist: cand.text ? gist(cand.text) : "" });
    }
    const out = [];
    for (const k of cands) {
        const cand = k.cand, dur = Number(cand.duration) || 0;
        const agree = k.gist ? cands.filter(o => o.gist === k.gist).length : 1;
        const s = (cand.synced ? 0 : 1000) + (cand.words ? 0 : 4) + (k.scale !== 1 ? 25 : 0)
            + (versions(cand.title + " " + (cand.album || "")) === want ? 0 : 15)
            + (1 - artistShare(cand.artist, c.artist)) * 12
            + (d > 0 && dur > 0 ? Math.min(15, Math.abs(dur - d)) : 8)
            - Math.min(8, 2 * (agree - 1));
        out.push({ s, x: k.x, scale: k.scale, exact: versions(cand.title + " " + (cand.album || "")) === want });
    }
    return out.sort((a, b) => a.s - b.s);
}
function pick(list, get, c, d, raw, needSynced) { return rank(list, get, c, d, raw, needSynced)[0] || null; }

// Look for the lyrics of what plays. track {title, artist, album, length s, identity}; env {http(url, cb(code, text)),
// alive()}; done({source, synced, plain, instrumental, scale, title}) or done(null) when nothing was found.
// The sources are asked one at a time and the search stops at the first synced lyrics that fit, so a found
// song costs one or two requests; text met on the way (plain lyrics) is the answer only when nothing synced is.
function find(track, env, done) {
    const d = Number(track.length) || 0;
    const raw = String(track.title || "") + (track.album ? " " + track.album : "");   // what names the version: title, album
    const browser = BROWSER.test(track.identity || "");
    const c = clean(track.title, track.artist, browser), alt = fallback(c);
    let plain = null;
    const json = (url, cb) => env.http(url, (code, text) => {
        let body = null;
        if (code === 200) try { body = JSON.parse(text); } catch (e) {}
        cb(code, body);
    });
    const keepPlain = (src, text) => { if (!plain && text && text.trim()) plain = { source: src, plain: text.trim() }; };
    // `best` from pick(): a found song of another version (the original for a slowed one…) is only kept in reserve
    const synced = (src, lrc, best, title) => ({ source: src, synced: tidy(stripHeader(lrc, c.title, c.artist)), scale: best.scale || 1, title: title || "", loose: !best.exact });
    const LR = "https://lrclib.net/api/";
    const lrcGet = r => ({ title: r.trackName, artist: r.artistName, album: r.albumName, duration: r.duration, synced: !!r.syncedLyrics,
                           words: !!r.hasWordSync, text: r.syncedLyrics || "" });
    const lrcDone = (best, next, fin) => {
        if (!best) return next();
        const r = best.x;
        if (r.instrumental) return fin({ source: "LRCLIB", instrumental: true, loose: !best.exact });
        const words = r.hasWordSync && r.lyricsfile ? fromLyricsfile(r.lyricsfile) : "";
        if (goodLrc(words)) return fin(synced("LRCLIB", words, best, r.trackName));
        if (r.syncedLyrics) return fin(synced("LRCLIB", r.syncedLyrics, best, r.trackName));
        keepPlain("LRCLIB", r.plainLyrics);
        next();
    };

    // NetEase: search, then the song's lyrics with the words' times where it has them (YRC), else its LRC.
    // cb(result, instrumental); `wordsOnly`: only lyrics with the words' times are wanted
    function netease(c, cb, wordsOnly) {
        json("https://music.163.com/api/cloudsearch/pc?" + query({ s: (c.title + " " + c.artist).trim(), type: 1, limit: 10 }), (code, body) => {
            const songs = body && body.result && body.result.songs || [];
            const list = rank(songs, x => ({ title: x.name, artist: (x.ar || []).map(a => a.name).join(", "), album: x.al ? x.al.name : "", duration: (x.dt || 0) / 1000 }), c, d, raw, false).slice(0, 4);
            // slowed / sped up releases there often carry no lyrics while the original does: down the list
            const ask = i => {
                const best = list[i];
                if (!best) return cb(null);
                json("https://music.163.com/api/song/lyric/v1?id=" + best.x.id + "&lv=1&yv=1", (code2, lyr) => {
                    const yrc = lyr && lyr.yrc ? fromYrc(lyr.yrc.lyric) : "";
                    if (goodLrc(yrc)) return cb(synced("NetEase", yrc, best, best.x.name));
                    const lrc = wordsOnly ? "" : lyr && lyr.lrc ? stripCredits(lyr.lrc.lyric) : "";
                    if (goodLrc(lrc)) return cb(synced("NetEase", lrc, best, best.x.name));
                    // the song itself marked as music without words (only the top fit can say so of this track)
                    if (i === 0 && best.exact && lyr && lyr.pureMusic) return cb(null, true);
                    ask(i + 1);
                });
            };
            ask(0);
        });
    }

    function steps(c, again) {
        const s = [];
        if (!again && c.artist) s.push((next, fin) => json(LR + "get?" + query({
            artist_name: c.artist, track_name: c.title, album_name: browser ? "" : track.album, duration: d > 0 ? Math.round(d) : ""
        }), (code, r) => lrcDone(r ? pick([r], lrcGet, c, d, raw, false) : null, next, fin)));
        if (c.artist) s.push((next, fin) => json(LR + "search?" + query({ track_name: c.title, artist_name: c.artist }),
            (code, list) => lrcDone(pick(Array.isArray(list) ? list : [], lrcGet, c, d, raw, false), next, fin)));
        s.push((next, fin) => json(LR + "search?" + query({ q: (c.artist + " " + c.title).trim() }),
            (code, list) => lrcDone(pick(Array.isArray(list) ? list : [], lrcGet, c, d, raw, false), next, fin)));
        // NetEase: the largest catalogue of songs LRCLIB lacks (new phonk, slowed / sped up releases, Asian music)
        s.push((next, fin) => netease(c, (r, instrumental) => r ? fin(r) : instrumental ? fin({ source: "NetEase", instrumental: true }) : next()));
        // Kugou: song search → lyric candidates for its hash → base64 LRC
        s.push((next, fin) => json("http://mobilecdn.kugou.com/api/v3/search/song?" + query({ format: "json", keyword: (c.artist + " " + c.title).trim(), page: 1, pagesize: 10 }),
            (code, body) => {
                const list = body && body.data && body.data.info || [];
                const fits = rank(list, x => ({ title: x.songname, artist: x.singername.replace(/、/g, ", "), album: x.album_name || "", duration: x.duration }), c, d, raw, false).slice(0, 4);
                const ask = i => {
                    const best = fits[i];
                    if (!best) return next();
                    json("https://krcs.kugou.com/search?" + query({ ver: 1, man: "yes", client: "mobi", keyword: "", duration: Math.round((best.x.duration || d) * 1000), hash: best.x.hash }),
                        (code2, b2) => {
                            const k = b2 && b2.candidates && b2.candidates[0];
                            if (!k) return ask(i + 1);
                            json("https://lyrics.kugou.com/download?" + query({ ver: 1, client: "pc", id: k.id, accesskey: k.accesskey, fmt: "lrc", charset: "utf8" }),
                                (code3, dl) => {
                                    const lrc = dl && dl.content ? stripCredits(utf8(b64(dl.content))) : "";
                                    goodLrc(lrc) ? fin(synced("Kugou", lrc, best, best.x.songname)) : ask(i + 1);
                                });
                        });
                };
                ask(0);
            }));
        // lrc.cx: a mirror of the Chinese stores plus Apple Music
        s.push((next, fin) => json("https://api.lrc.cx/jsonapi?" + query({ title: c.title, artist: c.artist, album: browser || again ? "" : track.album }),
            (code, list) => {
                const ok = (Array.isArray(list) ? list : []).filter(r => goodLrc(r.lrc));
                const best = pick(ok, r => ({ title: r.title, artist: r.artist || "", album: r.album || "", duration: r.duration || 0, synced: true, text: r.lrc }), c, d, raw, false);
                best ? fin(synced("lrc.cx", best.x.lrc, best, best.x.title)) : next();
            }));
        // lyrics.ovh: plain text only, asked once, and only when no text was met yet (nor synced lyrics of
        // another version, which win over plain text)
        if (!again && c.artist) s.push((next, fin) => {
            if (plain || reserve) return next();
            json("https://api.lyrics.ovh/v1/" + encodeURIComponent(c.artist) + "/" + encodeURIComponent(c.title), (code, body) => {
                keepPlain("lyrics.ovh", body && body.lyrics); next();
            });
        });
        return s;
    }

    const first = steps(c, false), all = first.concat(alt ? steps(alt, true).filter((_, i) => i < 5) : []);
    let i = 0, reserve = null;
    // lyrics found with line times only: NetEase may have the words' times for the same song (its YRC) —
    // of the same version, with the same words
    const finish = r => {
        const other = r && r.loose;      // another version's: NetEase was asked for this one already
        if (r) delete r.loose;
        if (!r || !r.synced || other || hasWords(r.synced) || r.source === "NetEase") return done(r);
        netease(c, w => {
            if (!env.alive()) return;
            if (w && !w.loose && hasWords(w.synced) && sameText(w.synced, r.synced)) { delete w.loose; done(w); }
            else done(r);
        }, true);
    };
    const fin = r => {
        if (!env.alive()) return;
        if (r && r.loose) { if (!reserve) reserve = r; return next(); }   // another version: look on for this one
        finish(r);
    };
    const next = () => {
        if (!env.alive()) return;
        // the plainer names are tried only when the full ones found nothing at all, not even another version
        if (i >= all.length || (reserve && i >= first.length)) return reserve ? finish(reserve) : done(plain);
        all[i++](next, fin);
    };
    next();
}
