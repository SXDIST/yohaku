"""upscale.py IN OUT [W H]: 2x AnimeSharpV3 (spandrel, tiled), then Lanczos-fit and centre-crop to W×H."""
import sys
import numpy as np
import torch
from PIL import Image
from spandrel import ModelLoader
from huggingface_hub import hf_hub_download

src, dst = sys.argv[1], sys.argv[2]
W, H = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (2560, 1440)
m = ModelLoader().load_from_file(hf_hub_download(
    "nuriyoo/openmodeldb-mirror", "models/2x-AnimeSharpV3-RCAN/2x-AnimeSharpV3_RCAN.safetensors"))
m = m.cuda().eval()
img = np.asarray(Image.open(src).convert("RGB"), dtype=np.float32) / 255
h, w, _ = img.shape
out = np.zeros((h * 2, w * 2, 3), np.float32)
T, P = 192, 16
with torch.no_grad():
    for y in range(0, h, T):
        for x in range(0, w, T):
            y0, x0 = max(0, y - P), max(0, x - P)
            y1, x1 = min(h, y + T + P), min(w, x + T + P)
            t = torch.from_numpy(img[y0:y1, x0:x1]).permute(2, 0, 1)[None].cuda()
            r = m(t)[0].permute(1, 2, 0).float().clamp(0, 1).cpu().numpy()
            oy, ox = (y - y0) * 2, (x - x0) * 2
            th, tw = min(T, h - y) * 2, min(T, w - x) * 2
            out[y * 2:y * 2 + th, x * 2:x * 2 + tw] = r[oy:oy + th, ox:ox + tw]
im = Image.fromarray((out * 255 + 0.5).astype(np.uint8))
k = max(W / im.width, H / im.height)
im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
l, t = (im.width - W) // 2, (im.height - H) // 2
im.crop((l, t, l + W, t + H)).save(dst)
print(dst)
