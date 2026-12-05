// node dev/gen-niri-default.js shell > niri/settings-default.kdl
// The niri part Settings writes (services/NiriConf.qml), made from the defaults in services/PrefsData.qml:
// what a first start of the session uses before the shell has written its own. Run after changing either.
const fs = require("fs");
const sh = process.argv[2];
const prefs = fs.readFileSync(sh + "/services/PrefsData.qml", "utf8");
const P = {};
const adapter = prefs;
for (const m of adapter.matchAll(/property\s+\w+\s+(\w+):\s*(.+)$/gm)) { try { P[m[1]] = eval("(" + m[2].replace(/\/\/.*$/, "") + ")"); } catch (e) { console.error("skip", m[1], m[2]); } }
const conf = fs.readFileSync(sh + "/services/NiriConf.qml", "utf8");
const start = conf.indexOf("readonly property string text: {") + "readonly property string text: ".length;
let depth = 0, end = start;
for (let i = start; i < conf.length; i++) { if (conf[i] === "{") depth++; if (conf[i] === "}") { depth--; if (!depth) { end = i + 1; break; } } }
let body = conf.slice(start, end).replace("const P = Prefs, D = Prefs.data, L = [];", "const D = P, L = [];");
let bsrc = fs.readFileSync(sh + "/services/binds.js", "utf8").replace(".pragma library", "");
const B = new Function(bsrc + "; return {kdl, ALL};")();
const q = s => JSON.stringify(String(s));
const num = v => { const s = (+v).toFixed(5).replace(/0+$/, "").replace(/\.$/, ""); return s === "-0" ? "0" : s; };
const home = "~", Quickshell = { shellDir: "$SHELL" };
const flt = v => { const s = num(v); return s.indexOf(".") < 0 ? s + ".0" : s; };
const Games = { toolIds: [] };   // the Steam tools Settings → Games found: none yet on a first start
const env0 = { home: home, terminal: P.terminal, browser: P.browser, files: P.files, step: P.volStep, max: P.volMax, pointer: P.shotPointer, disk: P.shotDisk };
const bindEnv = Object.assign({ defaults: Object.assign({}, env0) }, env0);   // as NiriConf's bindEnv
const out = new Function("P", "B", "q", "num", "flt", "home", "Quickshell", "Games", "bindEnv", body)(P, B, q, num, flt, home, Quickshell, Games, bindEnv);
process.stdout.write(out);
