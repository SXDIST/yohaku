#!/usr/bin/env python3
"""Logo concepts for Yohaku: raster marks (PNG) and fastfetch ASCII logos.

Terminal logos are dot halftones (● • · on a square grid, unlit dots as a faint grid), like the spectrum
and the wallpaper. fastfetch colour slots: $1 bone, $2 dim, $3 faint grid, $4 signal.
  python3 make.py      → logo/*.png, logo/ascii/*.txt
"""
import math, re, subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
OUT = HERE / "ascii"
CJK = "/usr/share/fonts/noto-cjk/NotoSerifCJK-Light.ttc"
CJK_BOLD = "/usr/share/fonts/noto-cjk/NotoSerifCJK-Bold.ttc"
INK = (205, 196, 186)

def bayer(n):
    m = np.array([[0]])
    while m.shape[0] < n:
        m = np.block([[4 * m, 4 * m + 2], [4 * m + 3, 4 * m + 1]])
    return (m + 0.5) / m.size

def dots(gray, cell=8, grid=None):
    """Gray 0..1 image → dot halftone in bone on black (each cell one square dot, ordered dither)."""
    h, w = gray.shape
    gh, gw = h // cell, w // cell
    small = gray[: gh * cell, : gw * cell].reshape(gh, cell, gw, cell).mean(axis=(1, 3))
    b = np.tile(bayer(4), (gh // 4 + 1, gw // 4 + 1))[:gh, :gw]
    on = small > b
    img = Image.new("RGB", (gw * cell, gh * cell), (0, 0, 0))
    d = ImageDraw.Draw(img)
    s = cell * 0.62
    for y in range(gh):
        for x in range(gw):
            if on[y, x]:
                cx, cy = x * cell + cell / 2, y * cell + cell / 2
                d.rectangle([cx - s / 2, cy - s / 2, cx + s / 2 - 1, cy + s / 2 - 1], fill=INK)
            elif grid:
                cx, cy = x * cell + cell / 2, y * cell + cell / 2
                d.rectangle([cx - 1, cy - 1, cx, cy], fill=tuple(int(c * grid) for c in INK))
    return img

def chafa(png, size):
    out = subprocess.run(["chafa", "--format", "symbols", "--symbols", "ascii", "-c", "none", "--font-ratio", "1/2",
                          "--size", size, "--stretch", str(png)], capture_output=True, text=True, check=True).stdout
    return [l.rstrip() for l in out.splitlines()]

def term_cells(gray, gw, gh):
    """Gray 0..1 image → a gw×gh grid of (glyph, slot): dot size by brightness (● • ·), unlit positions as
    a faint grid. Slots: $1 bone, $2 dim, $3 faint grid, $4 seal."""
    small = np.asarray(Image.fromarray((np.clip(gray, 0, 1) * 255).astype(np.uint8)).resize((gw, gh), Image.BOX)) / 255
    return [[("●", "1") if v > 0.62 else ("•", "1") if v > 0.36 else ("·", "2") if v > 0.14 else ("·", "3")
             for v in row] for row in small]

def term_lines(cells):
    """One dot every second column, so the grid is square in a 1:2 terminal cell."""
    out = []
    for row in cells:
        s, cur = "", None
        for x, (g, slot) in enumerate(row):
            if slot != cur: s += "$" + slot; cur = slot
            s += g + (" " if x < len(row) - 1 else "")
        out.append(s)
    return out

def ticks(cells, slot="2", n=3):
    """Corner ticks of the panel, drawn in dots."""
    gh, gw = len(cells), len(cells[0])
    for cy, dy in ((0, 1), (gh - 1, -1)):
        for cx, dx in ((0, 1), (gw - 1, -1)):
            for i in range(n):
                cells[cy][cx + dx * i] = ("●", slot)
                cells[cy + dy * i][cx] = ("●", slot)

def glyph(ch, size, at, canvas, font=CJK_BOLD):
    img = Image.new("L", canvas, 0)
    ImageDraw.Draw(img).text((canvas[0] * at[0], canvas[1] * at[1]), ch, font=ImageFont.truetype(font, size), fill=255, anchor="mm")
    return np.asarray(img) / 255

def dither(gray, w, h):
    """Gray 0..1 → w×h booleans, ordered (Bayer) dither: the wallpaper's halftone."""
    small = np.asarray(Image.fromarray((np.clip(gray, 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.BOX)) / 255
    b = np.tile(bayer(4), (h // 4 + 1, w // 4 + 1))[:h, :w]
    return small > b

BITS = [(0, 0, 0x01), (1, 0, 0x02), (2, 0, 0x04), (0, 1, 0x08), (1, 1, 0x10), (2, 1, 0x20), (3, 0, 0x40), (3, 1, 0x80)]

def braille(on, slot=None, grid=False):
    """Booleans (4 rows × 2 columns per character) → braille lines. kitty draws braille itself as an even
    grid of square dots, so this is the wallpaper's square-dot halftone at 2×4 dots per cell.
    slot(cy, cx) → colour slot of a lit cell ("1" by default). No background grid: a cell has one colour,
    so a faint grid leaves square holes around every shape."""
    h, w = on.shape
    out = []
    for cy in range(h // 4):
        s, cur = "", None
        for cx in range(w // 2):
            code = 0
            for dy, dx, bit in BITS:
                if on[cy * 4 + dy, cx * 2 + dx]: code |= bit
            sl = (slot(cy, cx) if slot else "1") if code else ("3" if grid else None)
            ch = chr(0x2800 + (code or (0xFF if grid else 0)))
            if sl and sl != cur: s += "$" + sl; cur = sl
            s += ch if (code or grid) else " "
        out.append(s.rstrip())
    return out

def trim(lines):
    """Drop empty rows at the top and bottom and the common empty columns on the left."""
    bare = lambda l: re.sub(r"\$\d", "", l)
    while lines and not bare(lines[0]).strip(): lines = lines[1:]
    while lines and not bare(lines[-1]).strip(): lines = lines[:-1]
    cut = min(len(bare(l)) - len(bare(l).lstrip(" ")) for l in lines if bare(l).strip())
    return [re.sub(r"^((?:\$\d)*) {%d}" % cut, r"\1", l) for l in lines]

def write(name, lines):
    (OUT / f"{name}.txt").write_text("\n".join(lines) + "\n")

# 1 · Поле с печатью: in a painting, 余白 is the empty field, and the artist's red seal (rakkan) sits in it.
# Corner ticks around nothing; the seal, 余 over 白, in the lower right. $3 is the seal: signal ground,
# black ink.
CW, CH = 36, 15                                 # the logo in characters: 72 × 60 braille dots
DW, DH = CW * 2, CH * 4

def field_ticks(on, n=9):
    """The panel's corner ticks, one dot thick."""
    for y0, x0, dy, dx in ((0, 0, 1, 1), (0, DW - 1, 1, -1), (DH - 1, 0, -1, 1), (DH - 1, DW - 1, -1, -1)):
        for i in range(n):
            on[y0, x0 + dx * i] = on[y0 + dy * i, x0] = True

def text_dots(ch, x, y, size, canvas):
    """A character rasterised straight at dot resolution (×8 supersampled, then thresholded)."""
    k = 8
    img = Image.new("L", (canvas[1] * k, canvas[0] * k), 0)
    ImageDraw.Draw(img).text((x * k, y * k), ch, font=ImageFont.truetype(CJK_BOLD, size * k), fill=255, anchor="mm")
    return np.asarray(img.resize((canvas[1], canvas[0]), Image.BOX)) > 100

on = np.zeros((DH, DW), bool)
field_ticks(on)
SX, SY, SW, SH = 48, 32, 18, 20                 # the seal, in dots: 余 knocked out of a signal block
on[SY:SY + SH, SX:SX + SW] = True
on &= ~text_dots("余", SX + SW / 2, SY + SH / 2 + 0.5, 15, on.shape)
tone = lambda cy, cx: "4" if SX // 2 <= cx < (SX + SW) // 2 and SY // 4 <= cy < (SY + SH) // 4 else "2"
write("1-field", braille(on, tone))

# 2 · 余 в поле: the bar's mark set in a wide margin, upper left third.
on = np.zeros((DH, DW), bool)
field_ticks(on)
on |= text_dots("余", 24, 24, 22, on.shape)
tone = lambda cy, cx: "2" if (cy in (0, CH - 1) or cx in (0, CW - 1)) else "1"
write("2-seal", braille(on, tone))

# 3 · Энсо: a brush circle left open at the upper right (the gap is the margin), as a dot halftone.
N = 512
yy, xx = np.mgrid[0:N, 0:N] / N - 0.5
r = np.hypot(xx, yy)
a = (np.degrees(np.arctan2(-yy, xx)) + 360) % 360          # 0° = right, counter-clockwise
start, sweep = 62.0, 318.0                                  # stroke runs from 62° round to 20°: gap at the upper right
t = ((a - start) % 360) / sweep                             # 0 at the start of the stroke … 1 at its end
inside = t <= 1
width = 0.075 * (1 - 0.75 * t ** 1.6) * inside              # thick start, tapering tail
wobble = 0.006 * np.sin(a / 360 * 2 * math.pi * 3)
ring = np.clip(1 - np.abs(r - 0.36 - wobble) / np.maximum(width, 1e-6), 0, 1) * inside
ring = ring * (0.75 + 0.25 * (1 - t))                      # ink runs dry along the stroke
Image.fromarray((ring * 255).astype(np.uint8)).save(HERE / "enso-gray.png")
dots(ring, cell=8, grid=0.07).save(HERE / "enso.png")
write("3-enso", braille(dither(ring * 1.25, 60, 60)))

# 4 · 余, rastered: the character as a dot halftone, like the wallpaper.
img = Image.new("L", (N, N), 0)
ImageDraw.Draw(img).text((N / 2, N / 2 + 10), "余", font=ImageFont.truetype(CJK, 430), fill=255, anchor="mm")
g = np.asarray(img) / 255
g = np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((N // 8, N // 8), Image.BILINEAR).resize((N, N), Image.BILINEAR)) / 255
dots(g * 0.95, cell=8, grid=0.07).save(HERE / "yo-dots.png")
# ASCII needs a heavier cut: thin strokes fall between character cells
bold = Image.new("L", (N, N), 0)
ImageDraw.Draw(bold).text((N / 2, N / 2 + 10), "余", font=ImageFont.truetype(CJK_BOLD, 440), fill=255, anchor="mm")
bold.save(HERE / "yo-gray.png")
write("4-yo", trim(braille(dither(np.asarray(bold) / 255, 60, 60))))
# the chosen one: Yohaku's fastfetch logo (themes/fastfetch/config.jsonc reads it)
(HERE.parents[1] / "themes" / "fastfetch" / "yohaku.txt").write_text((OUT / "4-yo.txt").read_text())

# 5 · Точечная надпись: YOHAKU in the spectrum's dot matrix, lit dots brightest at the top.
FONT = {  # 5×7
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
}
word = "YOHAKU"
cells = [[] for _ in range(7)]
for i, ch in enumerate(word):                   # one dot every second column (term_lines), one empty dot between letters
    for y in range(7):
        cells[y] += [("●", "1") if c == "#" else ("·", "3") for c in FONT[ch][y]] + ([(" ", "3")] if i < len(word) - 1 else [])
write("5-dots", term_lines(cells))
print("ok")
