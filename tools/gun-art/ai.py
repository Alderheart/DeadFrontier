"""The two AI steps. Both models are free, open, and run on this machine.

- `cut_out` finds the gun and removes the background, with BiRefNet lite (MIT).
- `redraw` paints a simplified version of the gun, with FLUX.2 klein 4B (Apache
  2.0). It needs about 5 GB of downloads and 8 GB of memory, but no graphics card.

Nothing is sent anywhere. Models are downloaded on first use and kept in CACHE.
"""

import os
import shutil
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageFilter

CACHE = Path(os.environ.get("GUN_ART_MODELS", Path.home() / ".cache/dead-frontier-gun-art"))
HUB = "https://huggingface.co"
# Pinned to one version each, so the same photo gives the same art later.
MODELS = {
    "birefnet_lite.onnx": "onnx-community/BiRefNet_lite-ONNX/resolve/de15b22ba131738a16dff04aab8bdf8dc32e3ac1/onnx/model.onnx",
    "klein.gguf": "unsloth/FLUX.2-klein-4B-GGUF/resolve/a09d5bb51ac4000ccd9643d10e9db3ed14200508/flux-2-klein-4b-Q4_0.gguf",
    "qwen3.gguf": "unsloth/Qwen3-4B-GGUF/resolve/22c9fc8a8c7700b76a1789366280a6a5a1ad1120/Qwen3-4B-Q4_0.gguf",
    "vae.safetensors": "black-forest-labs/FLUX.2-klein-4B/resolve/e7b7dc27f91deacad38e78976d1f2b499d76a294/vae/diffusion_pytorch_model.safetensors",
}
CUTOUT_SIZE = 1024
PROMPT = (
    "Repaint this exact {what} as stylized video game weapon art. Keep the same outline, proportions, "
    "angle and every part in the same place. Flat angular planes of color, bold simple shading, "
    "crisp bright edge highlights along the top, deep dark shadows in the gaps, clear separation "
    "between parts. Remove small text, scratches and glare. Plain white background, no shadow."
)


def _model(name: str) -> str:
    path = CACHE / name
    if not path.exists():
        CACHE.mkdir(parents=True, exist_ok=True)
        print(f"Downloading {name}, once...", flush=True)
        # Under another name until it is whole, so a broken download is not used.
        partial = path.with_suffix(".part")
        with urllib.request.urlopen(f"{HUB}/{MODELS[name]}") as source, open(partial, "wb") as target:
            shutil.copyfileobj(source, target)
        partial.rename(path)
    return str(path)


def cut_out(picture: Image.Image) -> Image.Image:
    """The picture with everything but the gun made transparent."""
    import onnxruntime

    picture = picture.convert("RGB")
    small = np.asarray(picture.resize((CUTOUT_SIZE, CUTOUT_SIZE), Image.Resampling.BILINEAR), np.float32) / 255.0
    small = (small - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]
    session = onnxruntime.InferenceSession(_model("birefnet_lite.onnx"), providers=["CPUExecutionProvider"])
    feed = {session.get_inputs()[0].name: small.transpose(2, 0, 1)[None].astype(np.float32)}
    logits = np.squeeze(session.run(None, feed)[-1])
    mask = Image.fromarray((255.0 / (1.0 + np.exp(-logits))).astype(np.uint8))
    picture.putalpha(mask.resize(picture.size, Image.Resampling.BILINEAR))
    return picture


def _on_page(cutout: Image.Image, width: int) -> Image.Image:
    """The gun with a little space around it, and sides the image model can work with."""
    scale = width * 0.9 / cutout.width
    gun = cutout.resize((round(cutout.width * scale), round(cutout.height * scale)), Image.Resampling.LANCZOS)
    height = -(-int(gun.height + width * 0.1) // 64) * 64
    page = Image.new("RGBA", (width, height))
    page.paste(gun, ((width - gun.width) // 2, (height - gun.height) // 2))
    return page


def fill_holes(painted: Image.Image, page: Image.Image) -> Image.Image:
    """Makes solid again what the photo shows is solid.

    Shiny parts are painted white on a white background, and get cut out of the
    painting as if they were background.
    """
    # Stay clear of the edges, where the painting may differ a little.
    solid = page.getchannel("A").filter(ImageFilter.MinFilter(7))
    painted = painted.copy()
    painted.putalpha(ImageChops.lighter(painted.getchannel("A"), solid))
    return painted


def redraw(cutout: Image.Image, what: str, seed: int, width: int = 512) -> Image.Image:
    """A painted version of the gun, or whatever `what` says it is, cut out.

    Takes about ten minutes without a graphics card.
    """
    from stable_diffusion_cpp import StableDiffusion

    page = _on_page(cutout, width)
    white = Image.new("RGB", page.size, "white")
    white.paste(page, (0, 0), page)
    model = StableDiffusion(
        diffusion_model_path=_model("klein.gguf"), llm_path=_model("qwen3.gguf"),
        vae_path=_model("vae.safetensors"), diffusion_flash_attn=True,
        n_threads=os.cpu_count(), verbose=False)
    painted = model.generate_image(
        prompt=PROMPT.format(what=what), ref_images=[white], width=page.width, height=page.height,
        sample_steps=4, cfg_scale=1.0, seed=seed)[0]
    # Free its memory, which the cutout needs.
    del model
    return fill_holes(cut_out(painted), page)
