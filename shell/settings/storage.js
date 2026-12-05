.pragma library
// Settings → Storage: how sizes, times and paths read.

// decimal units, as the disk's maker and most file managers count (1 GB = 10⁹ bytes)
function size(n) {
    if (n === undefined || n === null || n < 0) return "—";
    const u = ["B", "KB", "MB", "GB", "TB", "PB"];
    let i = 0;
    while (n >= 1000 && i < u.length - 1) { n /= 1000; i++; }
    return (i === 0 || n >= 100 ? Math.round(n) : n >= 10 ? n.toFixed(1) : n.toFixed(2)) + " " + u[i];
}
function count(n) {
    if (n === undefined || n < 0) return "";
    return n >= 1e6 ? (n / 1e6).toFixed(1) + " M" : n >= 1e4 ? Math.round(n / 1e3) + " k" : String(n);
}
function things(n) { return n < 0 ? "" : count(n) + (n === 1 ? " thing" : " things"); }
// "today", "3 days ago", "in March", "two years ago"
function ago(t) {
    if (!t) return "";
    const d = (Date.now() / 1000 - t) / 86400;
    if (d < 1) return "today";
    if (d < 2) return "yesterday";
    if (d < 30) return Math.floor(d) + " days ago";
    if (d < 60) return "a month ago";
    if (d < 365) return Math.floor(d / 30) + " months ago";
    if (d < 730) return "a year ago";
    return Math.floor(d / 365) + " years ago";
}
// when a count was made, for "Counted 4 minutes ago"
function since(t) {
    if (!t) return "";
    const s = Date.now() / 1000 - t;
    if (s < 60) return "just now";
    if (s < 3600) return Math.floor(s / 60) + (s < 120 ? " minute ago" : " minutes ago");
    if (s < 86400) return Math.floor(s / 3600) + (s < 7200 ? " hour ago" : " hours ago");
    return ago(t);
}
function tilde(p, home) { return home && (p === home || p.startsWith(home + "/")) ? "~" + p.slice(home.length) : p; }
function base(p) { const s = p.replace(/\/+$/, ""); return s.slice(s.lastIndexOf("/") + 1) || "/"; }
function dir(p) { const i = p.replace(/\/+$/, "").lastIndexOf("/"); return i <= 0 ? "/" : p.slice(0, i); }
function under(p, root) { return !!root && (p === root || p.startsWith(root.replace(/\/$/, "") + "/")); }
