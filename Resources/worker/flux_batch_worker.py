#!/usr/bin/env python3
"""flux_batch_worker.py : plusieurs variantes FLUX 3 Klein (MLX) en UN SEUL chargement du modèle.

Même contrat que fast_batch_worker.py : une ligne JSON par variante terminée sur stdout
({"ready": i, "letter": "A", "seed": 42, "path": "..."}), les messages vont sur stderr.
Lancé par l'interpréteur du venv FLUX ($FLUX_DIR/.venv/bin/python), sous calcul-lourd.
"""
import argparse
import json
import os
import subprocess
import sys


def verify(path: str) -> None:
    verif = os.path.expanduser("~/.local/bin/verif-poids")
    if os.path.isdir(path) and os.access(verif, os.X_OK):
        if subprocess.run([verif, path], stdout=sys.stderr, stderr=sys.stderr).returncode != 0:
            sys.exit(f"Échec de vérification des poids (verif-poids) : {path}")


def main() -> None:
    ap = argparse.ArgumentParser(description="mPIXELS : lot FLUX 3 Klein en un chargement")
    ap.add_argument("--model", required=True)
    ap.add_argument("--prompts-json", required=True, help="Liste JSON, un prompt par variante")
    ap.add_argument("--seeds", required=True)
    ap.add_argument("--letters", required=True)
    ap.add_argument("--width", type=int, required=True)
    ap.add_argument("--height", type=int, required=True)
    ap.add_argument("--steps", type=int, default=0)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--image", action="append", default=[])
    args = ap.parse_args()

    with open(args.prompts_json, encoding="utf-8") as f:
        prompts = json.load(f)
    seeds = [int(s) for s in args.seeds.split(",")]
    letters = args.letters.split(",")
    if not (len(prompts) == len(seeds) == len(letters)):
        sys.exit("prompts, seeds et letters doivent avoir la même longueur")

    verify(args.model)
    from PIL import Image
    from flux3_mlx.api import Flux3Klein

    refs = [Image.open(p) for p in args.image[:4]]
    pipe = Flux3Klein.from_pretrained(args.model)
    os.makedirs(args.out_dir, exist_ok=True)
    for i, (prompt, seed, letter) in enumerate(zip(prompts, seeds, letters)):
        image, _ = pipe(prompt, refs or None, None, args.width, args.height,
                        args.steps or None, None, seed)
        out = os.path.join(args.out_dir, f"v{letter}_master.png")
        image.save(out)
        print(json.dumps({"ready": i, "letter": letter, "seed": seed, "path": out}), flush=True)


if __name__ == "__main__":
    main()
