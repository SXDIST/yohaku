#!/usr/bin/env python3
"""grain.py: bake the shell's film grain (shell/assets/grain.png at 4.5 %, as components/Grain.qml draws it) onto
the panel surface #0b0a09 into one opaque tile, grain-base.png. Zen's menus and the floating address draw it as
a background layer, where a separate layer with its own opacity is not possible. Run again only if the grain
or the surface colour changes."""
from pathlib import Path
from PIL import Image
here = Path(__file__).resolve().parent
g = Image.open(here / "../../shell/assets/grain.png").convert("L")
base = (0x0b, 0x0a, 0x09)
a = 0.045
lut = [[round(c * (1 - a) + v * a) for v in range(256)] for c in base]
tile = Image.merge("RGB", [g.point(lut[i]) for i in range(3)])
# a dozen or so distinct colours: an indexed PNG holds them exactly and is a fraction of the size
n = len(tile.getcolors(1 << 16))
tile = tile.quantize(colors=n, method=Image.Quantize.MAXCOVERAGE, dither=Image.Dither.NONE)
tile.save(here / "grain-base.png", optimize=True)
print(here / "grain-base.png", n, "colours")
