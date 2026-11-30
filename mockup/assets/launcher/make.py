#!/usr/bin/env python3
"""App icons as the shell draws them in the launcher mockup: the Papirus icon turned into a halftone of square
bone dots, dot size by brightness (what a ShaderEffect on the icon would do). Unlit positions stay as a faint grid.
  python3 make.py  → <name>-sm.png (row, 32 px, plain bone: too small for dots) and <name>-lg.png (preview, 240 px)"""
import io, subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
SRC = Path("/usr/share/icons/Papirus-Dark/64x64/apps")
INK = np.array([205, 196, 186])
APPS = ["kitty", "firefox", "telegram", "steam", "spotify", "ark", "bitwarden", "obs", "nvim",
        "org.kde.dolphin", "blender", "gimp", "discord", "code"]

def load(name, px=256):
    png = subprocess.run(["rsvg-convert", "-w", str(px), "-h", str(px), str(SRC / f"{name}.svg")],
                         capture_output=True, check=True).stdout
    a = np.asarray(Image.open(io.BytesIO(png)).convert("RGBA")).astype(float) / 255
    luma = 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]
    t = np.clip((luma - 0.30) / 0.55, 0, 1); t = t * t * (3 - 2 * t)
    return a[..., 3] * (0.12 + 0.88 * t)                     # the shape as small dots, light marks as large ones

def halftone(v, dots, size, grid=0.10, scale=2):
    n = v.shape[0] // dots
    cells = v[: dots * n, : dots * n].reshape(dots, n, dots, n).mean(axis=(1, 3))
    S = size * scale
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    p = S / dots
    for y in range(dots):
        for x in range(dots):
            c = cells[y, x]
            cx, cy = (x + .5) * p, (y + .5) * p
            if c > 0.04:
                r = p * (0.09 + 0.33 * min(1, c))
                d.rectangle([cx - r, cy - r, cx + r, cy + r], fill=tuple(INK) + (int(255 * min(1, .45 + .7 * c)),))
            elif grid:
                r = p * 0.07
                d.rectangle([cx - r, cy - r, cx + r, cy + r], fill=tuple(INK) + (int(255 * grid),))
    return img.resize((size, size), Image.LANCZOS)

def duotone(v, size):
    """Small sizes cannot hold a halftone: the icon in bone, brightness as opacity."""
    img = Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8)).resize((size * 2, size * 2), Image.LANCZOS)
    out = Image.new("RGBA", img.size, tuple(INK) + (0,)); out.putalpha(img)
    return out.resize((size, size), Image.LANCZOS)

for a in APPS:
    v = load(a)
    duotone(v, 32).save(HERE / f"{a}-sm.png")
    halftone(v, 40, 240).save(HERE / f"{a}-lg.png")
print("ok", len(APPS))
