#!/usr/bin/env python3
"""Spotify's own CSS, recast in Yohaku's terms, in place: square corners, no depth, the shell's few colours.

    python3 palette.py <Apps/xpui folder of Yohaku's Spotify copy>

setup.sh runs it right after Spicetify has unpacked and patched the app, so every one of Spotify's rules
already says what the theme wants and user.css only has to add the shell's manners. Nothing is overridden
at run time: no `* { border-radius: 0 }` for the style engine to match against every element.

- corners: every border-radius, and every custom property whose name has "radius" in it, becomes 0.
- depth: a shadow with a blur goes (box-shadow, drop-shadow, text-shadow); one without, which is how Spotify
  draws a hairline round a button or a focus ring, stays, recoloured.
- colour: each literal colour becomes one of the shell's (themes/vesktop/palette.py's rules, with a tone
  curve for Spotify's darker greys): the black ground, bone ink as strong as the original was light, the
  signal red for what was red. In Encore's colour sets (.encore-dark-theme .encore-*-set) what is written on
  a fill that turned bone turns black, as on the shell's inverted rows.

A file it has done starts with a /* yohaku: recast */ line, so a second run changes nothing; Spicetify's
next apply unpacks the originals again.
"""
import importlib.util
import pathlib
import re
import sys

here = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("vesktop_palette", here.parent / "vesktop" / "palette.py")
vp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(vp)
BASE, INK, SIG, mix, ok_l, fmt = vp.BASE, vp.INK, vp.SIG, vp.mix, vp.ok_l, vp.fmt


def tone(L):
    """Ink for a grey of OKLab lightness L, for Spotify's greys: its grounds (#000 to #181818) fall to the
    shell's base; its raised surfaces (#1f1f1f to #333) to the faint lift of a row under the pointer; its
    hairline greys (#535353) to the shell's hairline; its text greys climb to full bone."""
    if L <= 0.19:
        return 0.0
    if L <= 0.33:
        return (L - 0.19) / 0.14 * 0.10
    if L <= 0.45:
        return 0.10 + (L - 0.33) / 0.12 * 0.10
    return 0.20 + (min(L, 0.97) - 0.45) / 0.52 * 0.80


vp.tone = tone          # recast() in vesktop's palette looks it up at call time


def colour(r, g, b, a):
    if a < 0.999 and max(r, g, b) - min(r, g, b) < 64:   # a veil of white or black: of bone or of the ground
        L = ok_l(r, g, b)
        return (INK if L > 0.6 else (0, 0, 0) if L < 0.3 else mix(BASE, INK, tone(L)), a)
    return (vp.recast(r, g, b), a)


HEX = r"#[0-9a-fA-F]{8}\b|#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3,4}\b"
FUNC = r"rgba?\([^()]*\)"
COLOUR = re.compile(rf"{HEX}|{FUNC}|\b(?:white|black)\b")


def parse(t):
    t = t.lower()
    if t == "white":
        return 255, 255, 255, 1.0
    if t == "black":
        return 0, 0, 0, 1.0
    if t.startswith("#"):
        h = t[1:]
        if len(h) in (3, 4):
            h = "".join(c * 2 for c in h)
        n = [int(h[i:i + 2], 16) for i in range(0, len(h), 2)]
        return n[0], n[1], n[2], (n[3] / 255 if len(n) == 4 else 1.0)
    nums = re.findall(r"-?[\d.]+%?", t)
    if len(nums) < 3 or "var(" in t:
        return None
    def ch(x):
        return float(x[:-1]) * 2.55 if x.endswith("%") else float(x)
    a = 1.0
    if len(nums) > 3:
        a = float(nums[3][:-1]) / 100 if nums[3].endswith("%") else float(nums[3])
    return ch(nums[0]), ch(nums[1]), ch(nums[2]), a


def recolour(value):
    def one(m):
        c = parse(m.group(0))
        return fmt(*colour(*c)) if c else m.group(0)
    return COLOUR.sub(one, value)


def split_top(value, sep=","):
    """Split at sep outside parentheses."""
    out, depth, cur = [], 0, ""
    for ch in value:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        if ch == sep and depth == 0:
            out.append(cur)
            cur = ""
        else:
            cur += ch
    out.append(cur)
    return out


def blurred(shadow):
    """True when a single box-shadow has a blur (the third length), so it draws depth, not a hairline."""
    s = COLOUR.sub("", shadow)
    s = re.sub(r"var\([^()]*\)", "", s)
    lengths = re.findall(r"-?[\d.]+(?:px|rem|em)?\b", s.replace("inset", ""))
    return len(lengths) >= 3 and float(re.match(r"-?[\d.]+", lengths[2]).group(0)) != 0


def shadow(value):
    kept = [p for p in split_top(value) if p.strip() and (p.strip() in ("none", "inherit", "initial", "unset") or
                                                          p.strip().startswith("var(") or not blurred(p))]
    return recolour(",".join(kept)) if kept else "none"


COLOURED = re.compile(r"^(color|background(-color|-image)?|border(-\w+)*-color|border(-(top|right|bottom|left|block|inline)(-start|-end)?)?|"
                      r"outline(-color)?|fill|stroke|caret-color|column-rule(-color)?|text-decoration(-color)?|accent-color|--.*)$")


def declaration(prop, value):
    p = prop.strip()
    pl = p.lower()
    if "radius" in pl:
        return "0"
    if pl in ("box-shadow", "-webkit-box-shadow"):
        return shadow(value)
    if pl == "text-shadow":
        return "none"
    if pl in ("filter", "-webkit-filter", "backdrop-filter", "-webkit-backdrop-filter") and "drop-shadow" in value:
        v = re.sub(r"drop-shadow\((?:[^()]|\([^()]*\))*\)", "", value).strip()
        return v or "none"
    if pl.startswith("--") and ("shadow" in pl or "elevation" in pl) and "inset" not in value and COLOUR.search(value):
        return shadow(value)
    if COLOURED.match(pl):
        return recolour(value)
    return value


DECL = re.compile(r"([;{]\s*)([-\w]+)(\s*:\s*)([^;{}]*)(?=[;}])")
ROLE = re.compile(r"--(background|text|essential|decorative)-([\w-]+)")


def encore_set(body):
    """One Encore colour set: recast, then what sits on a fill that turned bone turns black."""
    decls = {m.group(2): m for m in DECL.finditer("{" + body + "}")}
    vals = {k: recolour(m.group(4)) for k, m in decls.items()}
    bg = vals.get("--background-base")
    light = False
    if bg:
        c = parse(COLOUR.search(bg).group(0)) if COLOUR.search(bg) else None
        light = bool(c) and c[3] > 0.5 and sum(c[:3]) / 3 > 120
    def sub(m):
        p, v = m.group(2), m.group(4)
        if p in vals:
            v = vals[p]
            if light and re.match(r"--(text|essential)-|--decorative-base$", p):
                v = fmt(BASE, 1.0)
        return m.group(1) + p + m.group(3) + v
    return DECL.sub(sub, "{" + body + "}")[1:-1]


MARK = "/* yohaku: recast */\n"
RULE = re.compile(r"([^{}]*)\{([^{}]*)\}")


def css(text):
    def rule(m):
        sel, body = m.group(1), m.group(2)
        if "encore-" in sel and re.search(r"encore-[\w-]*(theme|set)\b", sel) and "--background-base" in body:
            return sel + "{" + encore_set(body) + "}"
        return sel + "{" + DECL.sub(lambda d: d.group(1) + d.group(2) + d.group(3) + declaration(d.group(2), d.group(4)), "{" + body + "}")[1:-1] + "}"
    return RULE.sub(rule, text)


def main(folder):
    folder = pathlib.Path(folder)
    n = 0
    for f in sorted(folder.glob("*.css")):
        if f.name in ("user.css", "colors.css"):
            continue
        text = f.read_text(encoding="utf-8")
        if text.startswith(MARK):
            continue
        f.write_text(MARK + css(text), encoding="utf-8")
        n += 1
    print(f"recast {n} stylesheets in {folder}")


# Spicetify's own colour names with the values it gives them for stock Spotify (its default scheme); the
# few parts Spicetify draws itself (its popups, extension menus) read these
SPICE = {"text": "ffffff", "subtext": "b3b3b3", "main": "121212", "main-elevated": "242424", "highlight": "1a1a1a",
         "highlight-elevated": "2a2a2a", "sidebar": "000000", "player": "181818", "card": "282828", "shadow": "000000",
         "selected-row": "ffffff", "button": "1db954", "button-active": "1ed760", "button-disabled": "535353",
         "tab-active": "333333", "notification": "4687d6", "notification-error": "e22134", "misc": "7f7f7f"}


def ini():
    print("; generated by palette.py --ini: Spicetify's colour names in Yohaku's colours")
    print("[Yohaku]")
    for k, v in SPICE.items():
        print(f"{k:<19}= {fmt(*colour(*parse('#' + v)))[1:]}")


if __name__ == "__main__":
    ini() if sys.argv[1] == "--ini" else main(sys.argv[1])
