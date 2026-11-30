#!/usr/bin/env node
// Runs the shell's lyrics search (shell/services/lyrics.js) from node against the real services, for a list
// of tracks as players report them. Usage: node dev/test-lyrics.js ["Artist" "Title" seconds [identity [album]]]
const fs = require("fs"), path = require("path"), vm = require("vm");
const src = fs.readFileSync(path.join(__dirname, "../shell/services/lyrics.js"), "utf8").replace(".pragma library", "");
const L = {};
vm.runInNewContext(src + "\nthis.find = find; this.clean = clean; this.parse = parse;", L);

const tracks = process.argv.length > 4
    ? [[process.argv[2], process.argv[3], +process.argv[4], process.argv[5] || "Spotify", process.argv[6] || ""]]
    : [
        ["Avril Lavigne", "I'm with You", 223], ["Coolio", "Gangsta's Paradise", 242], ["Skillet", "Hero", 187],
        ["Massive Attack", "I Against I", 344], ["Syn Cole", "Feel Good", 182], ["LXTINKXN", "Bayerische Motoren Werke", 101],
        ["HXVRMXN", "TAKING OVER", 144], ["Avenxir", "MONTAGEM GUERREIRO - Super Slowed", 84],
        ["VELIAL SQUAD", "Jeepers (prod. by Meep)", 169], ["Kordhell", "DAT PHONK", 110], ["Navjaxx", "abandoned", 123],
        ["DAYVØNE1, Human Resource 404", "On The Dance - Slowed", 76], ["Darci", "Code Red", 118], ["Кино", "Группа крови", 285],
        ["Kordhell", "Kordhell - MURDER IN MY MIND (Official Video)", 146, "Mozilla Firefox"],
        ["Nissan Playa", "WW3", 211],
        // same title, other songs and versions under it on LRCLIB: the slowed one must get its own words and times
        ["TWXNY, Sxilwix, INNXCENCE", "HEAVENLY JUMPSTYLE - Slowed", 128.5, "Spotify", "HEAVENLY JUMPSTYLE (Slowed)"],
        ["TWXNY", "HEAVENLY JUMPSTYLE - Slowed", 128.5, "Spotify", "HEAVENLY JUMPSTYLE (Slowed)"],
        ["TWXNY, Sxilwix, INNXCENCE", "HEAVENLY JUMPSTYLE", 114.5, "Spotify", "HEAVENLY JUMPSTYLE"],
        // the slowed releases carry no lyrics in the stores (NetEase, Kugou) while the original does: stretched
        ["bxkq", "SIN RETROCEDER - Slowed", 105, "Spotify", "SIN RETROCEDER"],
        ["Lowx, Høld", "Forever - Super Slowed", 196, "Spotify", "Forever"],
    ];

function http(url, cb) {
    const ctl = new AbortController(), t = setTimeout(() => ctl.abort(), 8000);
    fetch(url, { headers: { "User-Agent": "Yohaku shell", "Lrclib-Client": "Yohaku shell" }, signal: ctl.signal })
        .then(r => r.text().then(text => cb(r.status, text)))
        .catch(() => cb(0, ""))
        .finally(() => clearTimeout(t));
}

(async () => {
    let found = 0;
    for (const [artist, title, length, identity, album] of tracks) {
        const t0 = Date.now();
        let asks = 0;
        const r = await new Promise(res => L.find({ title, artist, album: album || "", length, identity: identity || "Spotify" },
            { http: (u, cb) => { asks++; http(u, cb); }, alive: () => true }, res));
        if (r) found++;
        const what = !r ? "—" : r.instrumental ? "instrumental" : r.synced ? `${/<\d+:\d+/.test(r.synced) ? "words" : "lines"} ${L.parse(r.synced, r.scale).length}` : "plain";
        console.log(`${(artist + " — " + title).padEnd(60)} ${(r ? r.source : "").padEnd(10)} ${what.padEnd(18)} ${r && r.scale && r.scale !== 1 ? "×" + r.scale.toFixed(2) : "  "}  ${asks} asks ${Date.now() - t0} ms  ${r && r.title ? "«" + r.title + "»" : ""}`);
    }
    console.log(`${found}/${tracks.length} found`);
})();
