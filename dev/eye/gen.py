"""Generate anime eye close-ups with Animagine XL 4.0 (local, offloaded to fit ~4 GB of free VRAM).

gen.py OUTDIR "prompt" [seeds...] [--neg "..."] [--w 1344 --h 768 --steps 28 --cfg 5]
"""
import argparse, os, sys, time
import torch
from diffusers import StableDiffusionXLPipeline, EulerAncestralDiscreteScheduler
from huggingface_hub import hf_hub_download

QUALITY = "masterpiece, high score, great score, absurdres"
NEG = ("lowres, bad anatomy, bad hands, text, error, missing finger, extra digits, fewer digits, cropped, "
       "worst quality, low quality, low score, bad score, average score, signature, watermark, username, blurry, "
       "3d, realistic, photo")

ap = argparse.ArgumentParser()
ap.add_argument("out")
ap.add_argument("prompt")
ap.add_argument("seeds", nargs="*", type=int)
ap.add_argument("--neg", default="")
ap.add_argument("--w", type=int, default=1344)
ap.add_argument("--h", type=int, default=768)
ap.add_argument("--steps", type=int, default=28)
ap.add_argument("--cfg", type=float, default=5.0)
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)

ckpt = hf_hub_download("cagliostrolab/animagine-xl-4.0", "animagine-xl-4.0-opt.safetensors")
pipe = StableDiffusionXLPipeline.from_single_file(ckpt, torch_dtype=torch.float16,
                                                  config="cagliostrolab/animagine-xl-4.0")
pipe.scheduler = EulerAncestralDiscreteScheduler.from_config(pipe.scheduler.config)
# ~3.5 GB of VRAM is free beside the desktop: the UNet goes to the GPU a layer at a time (no pinned copies:
# those doubled the RAM and systemd-oomd killed the whole parent app)
pipe.enable_sequential_cpu_offload()
pipe.vae.enable_tiling()

prompt = a.prompt + ", " + QUALITY
neg = NEG + (", " + a.neg if a.neg else "")
for s in a.seeds or [1]:
    t0 = time.time()
    g = torch.Generator("cpu").manual_seed(s)
    img = pipe(prompt, negative_prompt=neg, width=a.w, height=a.h, num_inference_steps=a.steps,
               guidance_scale=a.cfg, generator=g).images[0]
    p = os.path.join(a.out, f"{s}.png")
    img.save(p)
    print(p, f"{time.time() - t0:.0f}s", flush=True)
