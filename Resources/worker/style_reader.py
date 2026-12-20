#!/usr/bin/env python3
"""Lit 1 à 4 images d'exemple avec un modèle de vision local (MLX) et décrit leur style seul."""
import argparse

from mlx_vlm import generate, load
from mlx_vlm.prompt_utils import apply_chat_template

ASK = ("Describe only the art style shared by these images, as one paragraph of 40 to 70 words usable in an "
       "image generation prompt: medium, linework, brush or pixel technique, colour palette, shading, texture, "
       "era. Never mention the subject, people, objects, clothing, composition, text or artist names. Never mention "
       "lighting set-ups, time of day, night, weather, sky, clouds, stars, atmosphere, haze, glow or backgrounds, "
       "and never write instructions about what to include or exclude.")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", required=True)
    ap.add_argument("--image", action="append", required=True)
    ap.add_argument("--ask", default=ASK)
    args = ap.parse_args()
    model, processor = load(args.model)
    images = args.image[:4]
    prompt = apply_chat_template(processor, model.config, args.ask, num_images=len(images), enable_thinking=False)
    out = generate(model, processor, prompt, image=images, max_tokens=220, temperature=0.2, verbose=False)
    print("STYLE:", getattr(out, "text", out).strip().replace("\n", " "))


if __name__ == "__main__":
    main()
