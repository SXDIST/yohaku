.pragma library
// The editor's marks (capture/Editor.qml, drawn by capture/Mark.qml), in the picture's own pixels:
//   {k: "pen" | "marker" | "line" | "arrow" | "box" | "oval" | "number" | "text" | "hide",
//    c: colour, s: stroke width, a: [x, y], b: [x, y], p: [x, y, x, y, …] (pen, marker), t: text, n: number}

// the rectangle a mark covers {x, y, w, h}
function bounds(m) {
    if (m.k === "pen" || m.k === "marker") {
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
        for (let i = 0; i < m.p.length; i += 2) {
            x0 = Math.min(x0, m.p[i]); x1 = Math.max(x1, m.p[i]); y0 = Math.min(y0, m.p[i + 1]); y1 = Math.max(y1, m.p[i + 1]);
        }
        const h = m.s / 2;
        return { x: x0 - h, y: y0 - h, w: x1 - x0 + m.s, h: y1 - y0 + m.s };
    }
    if (m.k === "number") { const r = numberR(m); return { x: m.a[0] - r, y: m.a[1] - r, w: 2 * r, h: 2 * r }; }
    if (m.k === "text") { const sz = textSize(m); return { x: m.a[0], y: m.a[1], w: Math.max(sz, (m.w || 0)), h: (m.h || sz * 1.3) }; }
    const x = Math.min(m.a[0], m.b[0]), y = Math.min(m.a[1], m.b[1]);
    const pad = m.k === "hide" ? 0 : m.s / 2;
    return { x: x - pad, y: y - pad, w: Math.abs(m.b[0] - m.a[0]) + 2 * pad, h: Math.abs(m.b[1] - m.a[1]) + 2 * pad };
}
function numberR(m) { return m.s * 3.2 + 6; }
function textSize(m) { return m.s * 4 + 10; }

// the topmost mark under a point (index), or -1
function hit(list, x, y, pad) {
    for (let i = list.length - 1; i >= 0; i--) {
        const b = bounds(list[i]);
        if (x >= b.x - pad && x <= b.x + b.w + pad && y >= b.y - pad && y <= b.y + b.h + pad) return i;
    }
    return -1;
}

// a copy of a mark moved by dx, dy
function moved(m, dx, dy) {
    const n = JSON.parse(JSON.stringify(m));
    if (n.a) n.a = [n.a[0] + dx, n.a[1] + dy];
    if (n.b) n.b = [n.b[0] + dx, n.b[1] + dy];
    if (n.p) n.p = n.p.map((v, i) => v + (i % 2 ? dy : dx));
    return n;
}

// a line held to 45° steps (Shift)
function snap45(a, b) {
    const dx = b[0] - a[0], dy = b[1] - a[1], len = Math.hypot(dx, dy);
    const ang = Math.round(Math.atan2(dy, dx) / (Math.PI / 4)) * (Math.PI / 4);
    return [a[0] + Math.cos(ang) * len, a[1] + Math.sin(ang) * len];
}
// a box held square (Shift)
function square(a, b) {
    const d = Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1]));
    return [a[0] + Math.sign(b[0] - a[0] || 1) * d, a[1] + Math.sign(b[1] - a[1] || 1) * d];
}

// an arrow: the shaft's end (where the head begins) and the head's three points
function arrow(m) {
    const a = m.a, b = m.b, dx = b[0] - a[0], dy = b[1] - a[1], len = Math.hypot(dx, dy) || 1;
    const ux = dx / len, uy = dy / len;
    const hl = Math.min(len * 0.6, m.s * 4 + 8), hw = hl * 0.6;
    const bx = b[0] - ux * hl, by = b[1] - uy * hl;
    return { end: [bx + ux * hl * 0.3, by + uy * hl * 0.3],
             head: [[b[0], b[1]], [bx - uy * hw, by + ux * hw], [bx + uy * hw, by - ux * hw]] };
}

// dark ink on light colours, light on dark ones
function onColour(c) {
    const r = parseInt(c.slice(1, 3), 16), g = parseInt(c.slice(3, 5), 16), b = parseInt(c.slice(5, 7), 16);
    return 0.299 * r + 0.587 * g + 0.114 * b > 150 ? "#0b0a09" : "#f4efe9";
}
