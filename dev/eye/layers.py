"""layers.py SRC OUTDIR: cut the chosen eye picture into what the live wallpaper animates.

- the opening: between the upper lid's edge U(x) and the lower one's L(x), traced by hand, fitted as cubics
- the iris: an ellipse (centre, semi-axes, tilt) by hand
- in front: lashes and hair inside the opening (dark, outside the iris, or in the iris' top band)
Writes: base.webp (the picture, transparent where the eyeball shows), white.webp (the eyeball without its
iris, over the opening's box), iris.webp (the iris unrolled into a square, holes filled), geometry.json,
and dbg-*.png overlays.
"""
import json, sys
import cv2
import numpy as np
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
rgb = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255
H, W, _ = rgb.shape
luma = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
hsv = cv2.cvtColor((rgb * 255).astype(np.uint8), cv2.COLOR_RGB2HSV).astype(np.float32)
sat = hsv[..., 1] / 255

# ── the lids, traced on the 2560×1440 picture (image y grows down) ──
UP = [(850, 818), (900, 785), (950, 750), (1000, 708), (1050, 664), (1100, 628), (1150, 603), (1200, 588),
      (1300, 578), (1400, 582), (1460, 600), (1500, 628), (1560, 632), (1610, 636), (1652, 645)]
LO = [(850, 818), (900, 835), (1000, 856), (1060, 862), (1210, 866), (1320, 846), (1460, 800), (1560, 740),
      (1620, 678), (1652, 645)]
X0, X1 = 850, 1652


def fit(pts, deg=5):
    x = np.array([p[0] for p in pts], float)
    y = np.array([p[1] for p in pts], float)
    xs = (x - X0) / (X1 - X0)
    return np.polyfit(xs, y, deg)


cu, cl = fit(UP, 6), fit(LO, 5)
xs = np.arange(W)
s = np.clip((xs - X0) / (X1 - X0), 0, 1)
U = np.polyval(cu, s)
L = np.polyval(cl, s)
inspan = (xs > X0) & (xs < X1)
yy = np.arange(H)[:, None]
# soft by a pixel
openv = np.clip(np.minimum(yy - U[None, :] + 0.5, L[None, :] - yy + 0.5), 0, 1) * inspan[None, :]

# ── the iris ──
IC = (1218.0, 702.0)        # centre
IA, IB = 250.0, 262.0       # semi-axes
IROT = np.deg2rad(-8.0)     # tilt (outer corner is higher)
cosr, sinr = np.cos(IROT), np.sin(IROT)
X, Y = np.meshgrid(np.arange(W, dtype=np.float32), np.arange(H, dtype=np.float32))
dx, dy = X - IC[0], Y - IC[1]
iu = (dx * cosr + dy * sinr) / IA
iv = (-dx * sinr + dy * cosr) / IB
ir = np.sqrt(iu * iu + iv * iv)
iris_m = ir < 1.0

# ── what lies in front inside the opening: lashes and hair ──
dark = (luma < 0.2) & (sat < 0.6)
top_band = (Y - U[None, :]) < 75
# the slit stays with the iris: only lashes away from its middle count as in front over the iris
front = dark & (~iris_m | (top_band & (np.abs(iu) > 0.2)))
front = cv2.dilate(front.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
front &= openv > 0
front_soft = cv2.GaussianBlur(front.astype(np.float32), (5, 5), 1.0)
eyeball_alpha = openv * (1 - front_soft)          # where the moving eyeball shows

# ── the white: the picture where white shows, else a model of it (shade by depth under the upper lid) ──
white_seen = (openv > 0.99) & ~front & ~(ir < 1.04) & (sat < 0.3)
d = ((Y - U[None, :]) / np.maximum(L - U, 1)[None, :])
mean_col = rgb[white_seen].mean(0)
lum_seen = luma[white_seen]
# lightness by depth: bins
bins = np.linspace(0, 1, 11)
dd = d[white_seen]
prof = np.array([lum_seen[(dd >= bins[i]) & (dd < bins[i + 1])].mean() if ((dd >= bins[i]) & (dd < bins[i + 1])).sum() > 50 else np.nan
                 for i in range(10)])
ok = ~np.isnan(prof)
prof = np.interp(np.arange(10), np.arange(10)[ok], prof[ok])
model_l = np.interp(np.clip(d, 0, 1), (bins[:-1] + bins[1:]) / 2, prof)
model = (mean_col / max(mean_col @ np.array([0.299, 0.587, 0.114]), 1e-3))[None, None, :] * model_l[..., None]
white = np.where(white_seen[..., None], rgb, model)
# soften the seam between seen and modelled
seam = cv2.GaussianBlur(white_seen.astype(np.float32), (31, 31), 8)[..., None]
white = seam * white + (1 - seam) * model
white = np.where(white_seen[..., None], rgb, white)

# ── the iris unrolled: a square of S², (u, v) in -1..1 ──
S = 640
g = (np.arange(S) + 0.5) / S * 2 - 1
GU, GV = np.meshgrid(g, g)
px = IC[0] + (GU * IA) * cosr - (GV * IB) * sinr
py = IC[1] + (GU * IA) * sinr + (GV * IB) * cosr
samp = cv2.remap((rgb * 255).astype(np.uint8), px.astype(np.float32), py.astype(np.float32), cv2.INTER_CUBIC)
# a texel is the iris' own only if it is red, dark (the slit, the rim) or a highlight well inside it; the lids'
# rims and the white around are not, and are left to the fill
hue = hsv[..., 0] * 2
irislike = ((((hue < 25) | (hue > 320)) & (sat > 0.35)) | (luma < 0.22) | ((luma > 0.75) & (ir < 0.8))) & (ir < 1.0)
ownm = (openv > 0.99) & ~front & irislike
ownm = cv2.erode(ownm.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
valid = cv2.remap(ownm.astype(np.uint8) * 255, px.astype(np.float32), py.astype(np.float32), cv2.INTER_NEAREST) > 128
disk = (GU ** 2 + GV ** 2) < 1.0
# holes (under the lids): each column fades from its nearest seen texel into the iris' deep red, darker on top
vis = samp[valid & disk].astype(np.float32)
deep = np.median(vis[(vis[:, 0] > vis[:, 1] * 1.6)], axis=0) if len(vis) else np.array([150, 20, 20], np.float32)
fill = samp.astype(np.float32).copy()
for c in range(S):
    rows = np.where(valid[:, c] & disk[:, c])[0]
    if len(rows) == 0:
        fill[:, c] = deep * 0.5
        continue
    r0, r1 = rows[0], rows[-1]
    for r in range(0, r0):
        f = min(1.0, (r0 - r) / 40.0)
        fill[r, c] = fill[r0, c] * (1 - f) + deep * 0.35 * f
    for r in range(r1 + 1, S):
        f = min(1.0, (r - r1) / 40.0)
        fill[r, c] = fill[r1, c] * (1 - f) + deep * 0.75 * f
    inner = np.where(~valid[r0:r1 + 1, c])[0] + r0
    for r in inner:
        fill[r, c] = fill[r - 1, c]
filled = ~valid & disk
soft = cv2.GaussianBlur(fill, (0, 0), 2.5)
fill = np.where(filled[..., None], soft, fill)
fill = np.clip(fill, 0, 255).astype(np.uint8)
iris_rgba = np.dstack([fill, (np.clip((1.0 - np.sqrt(GU ** 2 + GV ** 2)) * S * 0.5, 0, 1) * 255).astype(np.uint8)])

# ── the eyeball as the picture has it, lashes and hair in front taken out (they stay in base) ──
img8 = (rgb * 255).astype(np.uint8)
holes = (cv2.dilate(front.astype(np.uint8), np.ones((5, 5), np.uint8)) > 0) & (openv > 0)
clean = cv2.inpaint(img8, holes.astype(np.uint8) * 255, 6, cv2.INPAINT_TELEA)

# ── the box the eyeball needs (with room for the iris to move) ──
BX0, BY0, BX1, BY1 = 830, 540, 1680, 900
base = np.dstack([(rgb * 255).astype(np.uint8), ((1 - eyeball_alpha) * 255).astype(np.uint8)])
Image.fromarray(base).save(out + "/base.png")
Image.fromarray(clean[BY0:BY1, BX0:BX1]).save(out + "/eyeball.png")
Image.fromarray(iris_rgba).save(out + "/iris.png")
geo = {"size": [W, H], "box": [BX0, BY0, BX1, BY1], "span": [X0, X1], "up": list(cu), "lo": list(cl),
       "iris": {"centre": IC, "axes": [IA, IB], "rot": float(IROT)}}
json.dump(geo, open(out + "/geometry.json", "w"), indent=1)

# debug
ov = (rgb * 255).astype(np.uint8).copy()
ov[front] = (ov[front] * 0.3 + np.array([255, 0, 255]) * 0.7).astype(np.uint8)
m = (eyeball_alpha > 0.5)
ov[m] = (ov[m] * 0.6 + np.array([0, 255, 0]) * 0.4).astype(np.uint8)
for i in range(X0, X1):
    for yv, c in ((U[i], (255, 255, 0)), (L[i], (0, 255, 255))):
        if 0 <= int(yv) < H: ov[int(yv), i] = c
cv2.ellipse(ov, (int(IC[0]), int(IC[1])), (int(IA), int(IB)), np.rad2deg(IROT), 0, 360, (255, 128, 0), 2)
Image.fromarray(ov).crop((760, 420, 1800, 940)).save(out + "/dbg-layers.png")
Image.fromarray((np.clip(white, 0, 1) * 255).astype(np.uint8)).crop((760, 420, 1800, 940)).save(out + "/dbg-white.png")
print("ok")
