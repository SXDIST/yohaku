// node docs/anim.mjs PAGE.html OUT_DIR W H SECONDS [FPS]: the page's CSS animations, frame by frame, as PNGs.
// Headless Chromium at 2×, a throwaway profile; every animation is paused and seeked to the frame's time, so
// the frames are exact whatever the machine's speed. docs/render.sh turns them into docs/media/<page>.webp.
import { spawn } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";

const [page, out, w, h, secs, fps = "25"] = process.argv.slice(2);
const profile = fs.mkdtempSync(path.join(os.tmpdir(), "yohaku-anim-"));
const chrome = spawn("chromium", ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--allow-file-access-from-files",
  "--remote-debugging-port=0", `--user-data-dir=${profile}`, `--window-size=${w},${h}`, "about:blank"], { stdio: "ignore" });
const done = code => { chrome.kill(); fs.rmSync(profile, { recursive: true, force: true }); process.exit(code); };

let port;
for (let i = 0; i < 100 && !port; i++) {
  await new Promise(r => setTimeout(r, 100));
  try { port = fs.readFileSync(path.join(profile, "DevToolsActivePort"), "utf8").split("\n")[0]; } catch {}
}
if (!port) { console.error("chromium did not start"); done(1); }
const target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === "page");
const ws = new WebSocket(target.webSocketDebuggerUrl);
let id = 0; const wait = {}; const events = {};
ws.onmessage = e => { const m = JSON.parse(e.data);
  if (m.id && wait[m.id]) { wait[m.id](m); delete wait[m.id]; } else if (m.method && events[m.method]) events[m.method](m.params); };
await new Promise(r => ws.onopen = r);
const send = (method, params = {}) => new Promise(r => { const i = ++id; wait[i] = r; ws.send(JSON.stringify({ id: i, method, params })); });
const ev = async js => (await send("Runtime.evaluate", { expression: js, awaitPromise: true, returnByValue: true })).result?.result?.value;

await send("Page.enable");
await send("Emulation.setDeviceMetricsOverride", { width: +w, height: +h, deviceScaleFactor: 2, mobile: false });
const loaded = new Promise(r => events["Page.loadEventFired"] = r);
await send("Page.navigate", { url: "file://" + path.resolve(page) });
await loaded;
await ev("document.fonts.ready.then(() => true)");
// every animation stopped at its start; from here on only the seek below moves them
await ev("document.getAnimations().forEach(a => a.pause()), true");
fs.mkdirSync(out, { recursive: true });
const n = Math.round(+secs * +fps);
for (let f = 0; f <= n; f++) {
  const t = f * 1000 / +fps;
  await ev(`document.getAnimations().forEach(a => a.currentTime = ${t}); new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r))).then(() => true)`);
  const shot = await send("Page.captureScreenshot", { format: "png" });
  fs.writeFileSync(path.join(out, `f${String(f).padStart(4, "0")}.png`), Buffer.from(shot.result.data, "base64"));
}
console.log(`${n + 1} frames`);
ws.close(); done(0);
