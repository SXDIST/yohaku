# The live eye's picture

`shell/assets/eye/` is a picture generated on this machine with
[Animagine XL 4.0](https://huggingface.co/cagliostrolab/animagine-xl-4.0) (CreativeML Open RAIL++-M, which
leaves the outputs to whoever made them), then cut into what `shell/shaders/gaze.frag` moves.

```sh
uv venv ~/.cache/yohaku-gen/.venv --python 3.12
uv pip install --python ~/.cache/yohaku-gen/.venv/bin/python torch --index-url https://download.pytorch.org/whl/cu128
uv pip install --python ~/.cache/yohaku-gen/.venv/bin/python diffusers transformers accelerate safetensors pillow numpy opencv-python-headless spandrel
dev/eye/run.sh out/r1.log out/r1 "1girl, solo, extreme close-up, eye focus, one eye, red eyes, slit pupils, glowing eyes, long eyelashes, thick eyelashes, black hair, hair between eyes, hair over eyes, bangs, pale skin, grey skin, half-closed eyes, looking at viewer, expressionless, dark, shadow, muted colors, limited palette, anime screencap, 2000s (style), cel shading" 14 --neg "multiple eyes, two eyes, mouth, nose, colorful, bright"
~/.cache/yohaku-gen/.venv/bin/python dev/eye/upscale.py out/r1/14.png a-2560.png      # 2x AnimeSharpV3, crop to 2560×1440
~/.cache/yohaku-gen/.venv/bin/python dev/eye/layers.py a-2560.png work                 # base, eyeball, geometry.json, dbg-*.png
```

- `gen.py` runs the model with sequential CPU offload, so it fits beside a desktop in ~3.5 GB of VRAM (~50 s an
  image on an RTX 4060 Ti). `run.sh` puts it in its own memory-capped systemd scope: loading the model once made
  systemd-oomd kill the whole app that started it.
- `layers.py` holds the hand-traced lids and the iris' ellipse for seed 14. Another picture needs them traced
  again (the `dbg-layers.png` overlay shows them), and its numbers copied into `gaze.frag`.
- Then `base.png` and `eyeball.png` go to WebP (quality 92) in `shell/assets/eye/`.
