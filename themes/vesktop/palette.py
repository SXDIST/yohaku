#!/usr/bin/env python3
"""Discord's colours, recast in Yohaku's: writes colours.css beside this file.

Input: a dump of Discord's dark theme, one variable per line, "name<TAB>rgb(...)|oklab(...)|-<TAB>raw value"
(dump-colours.js, run in Vesktop's devtools, prints it). Every colour becomes one of the shell's few:
the black ground, the bone ink at a strength that follows the original's lightness, or the signal red for
what was red. Shadows go (the shell draws hairlines, not depth). The result is plain literal values:
no var() chains and no color-mix() for the style engine to resolve on every element.

    python3 palette.py dump.tsv > colours.css
"""
import colorsys
import math
import re
import sys

BASE = (11, 10, 9)        # mockup/tokens.css --base
INK = (205, 196, 186)     # --ink, bone
SIG = (200, 85, 61)       # --signal: the one colour


def oklab_to_rgb(L, a, b):
    l_ = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m_ = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s_ = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    lin = (4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
           -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
           -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_)
    def enc(x):
        x = max(0.0, min(1.0, x))
        return 12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
    return tuple(enc(c) * 255 for c in lin)


def parse(s):
    nums = [float(x) for x in re.findall(r"-?[\d.]+(?:e-?\d+)?", s)]
    if s.startswith("oklab"):
        r, g, b = oklab_to_rgb(*nums[:3])
        return r, g, b, (nums[3] if len(nums) > 3 else 1.0)
    if s.startswith("rgb"):
        return nums[0], nums[1], nums[2], (nums[3] if len(nums) > 3 else 1.0)
    return None


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def ok_l(r, g, b):
    """OKLab lightness: the perceived one, so equal steps in Discord's greys stay equal steps here."""
    def lin(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = lin(r), lin(g), lin(b)
    l_ = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m_ = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s_ = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_


def tone(L):
    """How much ink a grey of OKLab lightness L gets: Discord's dark grounds (L .30 to .38) fall to the
    shell's base and raised, near black; its text greys climb to full bone."""
    if L <= 0.31:
        return 0.0
    if L <= 0.40:
        return (L - 0.31) / 0.09 * 0.07
    return 0.07 + (min(L, 0.97) - 0.40) / 0.57 * 0.93


def recast(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    L = ok_l(r, g, b)
    chroma = (max(r, g, b) - min(r, g, b)) / 255
    if chroma > 0.25:
        if h < 0.045 or h > 0.93:                        # red: the signal
            if l < 0.3:
                return mix(BASE, SIG, min(1, l / 0.3) * 0.55)
            return mix(SIG, INK, 0.3) if l > 0.68 else SIG
        if l < 0.18:                                     # a dark colour: a dark tone
            return mix(BASE, INK, tone(L) + 0.04)
        return INK                                       # blurple, green, yellow, pink: the one ink
    return mix(BASE, INK, tone(L))


def fmt(rgb, a):
    r, g, b = (round(c) for c in rgb)
    if a >= 0.999:
        return f"#{r:02x}{g:02x}{b:02x}"
    return f"rgba({r},{g},{b},{round(a, 3)})"


def light(rgb, a):
    return a > 0.5 and sum(rgb) / 3 > 120


ROLE = re.compile(r"^(--.+?)-(background|text|icon|foreground|border)(-.*)?$")


def main(path):
    rows = []
    for line in open(path, encoding="utf-8"):
        name, col, raw = (line.rstrip("\n").split("\t") + ["", ""])[:3]
        rows.append((name, col, raw))
    out = {}
    for name, col, raw in rows:
        if "shadow" in name or "elevation" in name:
            if name.endswith("-filter"):
                out[name] = "none"
            elif "border" in name or "stroke" in name:
                out[name] = "0 0 0 1px rgba(205,196,186,0.16)"
            else:
                out[name] = "none"
            continue
        c = parse(col) if col != "-" else None
        if not c:
            continue
        r, g, b, a = c
        if a < 0.999 and max(r, g, b) - min(r, g, b) < 64:   # a veil of white or black: of bone or of the ground
            L = ok_l(r, g, b)
            out[name] = (INK if L > 0.6 else (0, 0, 0) if L < 0.3 else mix(BASE, INK, tone(L)), a)
            continue
        out[name] = (recast(r, g, b), a)
    # what is written on a fill that turned bone must turn black (a blurple button's white label, say)
    fills = {}
    for name, v in out.items():
        m = ROLE.match(name)
        if m and m.group(2) == "background" and isinstance(v, tuple) and light(*v):
            if not m.group(3) or m.group(3) in ("-default", "-hover", "-active"):
                fills[m.group(1)] = True
    for name, v in out.items():
        m = ROLE.match(name)
        if m and m.group(2) in ("text", "icon", "foreground") and m.group(1) in fills and isinstance(v, tuple):
            out[name] = (BASE, 1.0)
    # and on the signal red: black too, as the shell's badges
    for name, v in out.items():
        m = ROLE.match(name)
        if m and m.group(2) in ("text", "icon") and isinstance(v, tuple):
            bg = out.get(m.group(1) + "-background") or out.get(m.group(1) + "-background-default")
            if isinstance(bg, tuple) and bg[0] == SIG and bg[1] > 0.5:
                out[name] = (BASE, 1.0)
    print("/* generated by palette.py from Discord's dark theme: change the rules there, not these lines */")
    print(".theme-dark, .theme-light {")
    for name, v in out.items():
        print(f"    {name}: {v if isinstance(v, str) else fmt(*v)};")
    print("}")


if __name__ == "__main__":
    main(sys.argv[1])
