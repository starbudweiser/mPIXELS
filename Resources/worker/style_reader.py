#!/usr/bin/env python3
"""Lit 1 à 12 images d'exemple avec un modèle de vision local (MLX) et décrit leur style seul."""
import argparse
import os
import tempfile

from mlx_vlm import generate, load
from mlx_vlm.prompt_utils import apply_chat_template

ASK = ("Describe only the art style shared by these images, as one paragraph of 40 to 70 words usable in an "
       "image generation prompt: medium, linework, brush or pixel technique, colour palette, shading, texture, "
       "era. Never mention the subject, people, objects, clothing, composition, text or artist names. Never mention "
       "lighting set-ups, time of day, night, weather, sky, clouds, stars, atmosphere, haze, glow or backgrounds, "
       "and never write instructions about what to include or exclude.")


MAX_VIEWS = 4  # le modèle de vision voit 4 images à la fois au plus


def sheets(paths, tmp):
    """Au-delà de 4 images, les regroupe en 4 planches pour que toutes soient lues."""
    if len(paths) <= MAX_VIEWS:
        return paths
    from PIL import Image, ImageOps
    groups = [paths[i::MAX_VIEWS] for i in range(MAX_VIEWS)]
    out = []
    for g, group in enumerate(groups):
        cols, rows = len(group), 1  # 3 images par planche au plus (12 / 4) : une rangée, aucune case vide
        cell = 1152 // cols
        sheet = Image.new("RGB", (cols * cell, rows * cell), (128, 128, 128))
        for k, p in enumerate(group):
            # Case remplie (recadrage centré) : une marge blanche serait lue comme un trait du style.
            im = ImageOps.fit(Image.open(p).convert("RGB"), (cell, cell), Image.LANCZOS)
            sheet.paste(im, ((k % cols) * cell, (k // cols) * cell))
        name = os.path.join(tmp, f"planche{g + 1}.png")
        sheet.save(name)
        out.append(name)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--image", action="append", required=True)
    ap.add_argument("--ask", default=ASK)
    args = ap.parse_args()
    model, processor = load(args.model)
    tmp = tempfile.mkdtemp(prefix="mpixels-style-")
    images = sheets(args.image, tmp)
    prompt = apply_chat_template(processor, model.config, args.ask, num_images=len(images), enable_thinking=False)
    out = generate(model, processor, prompt, image=images, max_tokens=220, temperature=0.2, verbose=False)
    print("STYLE:", getattr(out, "text", out).strip().replace("\n", " "))


if __name__ == "__main__":
    main()
