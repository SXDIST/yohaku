#!/usr/bin/env python3
"""Run fastfetch with each concept's ASCII logo and turn the real output into HTML (pyte as the terminal).
Needs pyte (pip). Writes logo/ff.js: window.FF = {name: html}."""
import json, subprocess, sys
from pathlib import Path
import pyte

HERE = Path(__file__).resolve().parent
BONE, DIM, FAINT = "49;38;2;205;196;186", "49;38;2;119;114;108", "49;38;2;58;56;53"
SEAL = "49;38;2;200;85;61"
ALL = [BONE, DIM, FAINT, SEAL]                 # $1 $2 $3 $4
COLORS = {"1-field": ALL, "2-seal": ALL, "3-enso": ALL, "4-yo": ALL, "5-dots": [BONE, FAINT, FAINT, SEAL]}
CONFIG = {
    "display": {"separator": "  ", "key": {"width": 12},
                "color": {"keys": "38;2;119;114;108", "title": BONE, "output": BONE, "separator": "38;2;58;56;53"},
                "percent": {"color": {"green": BONE, "yellow": BONE, "red": "38;2;200;85;61"}}},
    "modules": ["title", "break",
                {"type": "os", "key": "system"}, {"type": "kernel", "key": "kernel"},
                # the preview runs outside a session: what the Yohaku session will report, written in
                {"type": "custom", "key": "compositor", "format": "niri 26.04"},
                {"type": "custom", "key": "shell", "format": "fish 4.9.3"},
                {"type": "custom", "key": "terminal", "format": "kitty"},
                {"type": "cpu", "key": "processor"},
                {"type": "gpu", "key": "graphics"}, {"type": "memory", "key": "memory"},
                {"type": "uptime", "key": "uptime"}]
}

BITS = [(0, 0, 0x01), (1, 0, 0x02), (2, 0, 0x04), (0, 1, 0x08), (1, 1, 0x10), (2, 1, 0x20), (3, 0, 0x40), (3, 1, 0x80)]

def braille_svg(code, style):
    rects = "".join(f'<rect x="{dx + .25}" y="{dy + .25}" width=".5" height=".5"/>' for dy, dx, b in BITS if code & b)
    return (f'<svg class="br" style="{style}" viewBox="0 0 2 4" preserveAspectRatio="none" fill="currentColor">'
            f'{rects}</svg>')

def run(name):
    cfg = dict(CONFIG)
    c = COLORS[name]
    cfg["logo"] = {"type": "file", "source": str(HERE / "ascii" / f"{name}.txt"),
                   "color": {str(i + 1): v for i, v in enumerate(c)}, "padding": {"top": 1, "left": 2, "right": 4}}
    path = HERE / "ff.tmp.jsonc"
    path.write_text(json.dumps(cfg))
    out = subprocess.run(["fastfetch", "--pipe", "false", "-c", str(path)], capture_output=True, text=True,
                         env={"PATH": "/usr/bin", "TERM": "xterm-256color", "COLUMNS": "150", "HOME": str(Path.home()),
                              "WAYLAND_DISPLAY": "wayland-1", "XDG_CURRENT_DESKTOP": "niri", "SHELL": "/usr/bin/fish",
                              "TERM_PROGRAM": "kitty"}).stdout
    path.unlink()
    screen = pyte.Screen(150, 20)
    pyte.Stream(screen).feed(out.replace("\n", "\r\n"))
    rows = []
    for y in range(screen.lines):
        line = screen.buffer[y]
        html, x = "", 0
        while x < screen.columns:
            ch = line[x]
            fg = ch.fg if ch.fg != "default" else "cdc4ba"
            bg = ch.bg if ch.bg != "default" else None
            style = f"color:#{fg}" if len(fg) == 6 else ""
            if bg and len(bg) == 6: style += f";background:#{bg}"
            t = ch.data or " "
            if 0x2800 < ord(t[0]) <= 0x28FF:          # braille: drawn the way kitty draws it, square dots
                html += braille_svg(ord(t[0]) - 0x2800, style); x += 1; continue
            t = t.replace("&", "&amp;").replace("<", "&lt;")
            # a wide character (余) takes two cells (pyte leaves the second empty): give it exactly 2ch
            wide = x + 1 < screen.columns and line[x + 1].data == ""
            if wide: style += ";display:inline-block;width:2ch;text-align:center"
            html += f'<span style="{style}">{t}</span>' if style else t
            x += 2 if wide else 1
        rows.append(html.rstrip())
    while rows and rows[-1].strip() in ("",): rows.pop()
    return "\n".join(rows)

data = {n: run(n) for n in COLORS}
(HERE / "ff.js").write_text("window.FF = " + json.dumps(data, ensure_ascii=False) + ";\n")
print("ok", len(data))
