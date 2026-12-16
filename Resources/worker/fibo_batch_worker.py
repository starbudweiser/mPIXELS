#!/Library/Frameworks/Python.framework/Versions/3.12/bin/python3
"""fibo_batch_worker.py : génération multi-variantes rapide en UN SEUL chargement mémoire
avec FIBO 2.0 Edit Turbo (MLX 4-bit, 4 étapes) pour les lots avec image(s) de référence.
Encode le prompt et les références une seule fois (~5 s), puis génère chaque variante en ~5 s
en émettant une ligne JSON par variante terminée sur stdout.
"""
import argparse
import gc
import json
import os
import subprocess
import sys
import time
from PIL import Image


def round16(v: int) -> int:
    return max(256, int(round(v / 16.0)) * 16)


def main() -> None:
    ap = argparse.ArgumentParser(description="mPIXELS fast multi-variant reference generator (FIBO 2.0 Edit Turbo MLX 4-bit)")
    ap.add_argument("--model-dir", required=True)
    ap.add_argument("--prompt", default="")
    ap.add_argument("--prompts-json", default="", help="Fichier JSON contenant une liste de prompts distincts (un par variante)")
    ap.add_argument("--width", type=int, default=512)
    ap.add_argument("--height", type=int, default=512)
    ap.add_argument("--steps", type=int, default=4)
    ap.add_argument("--seeds", required=True)
    ap.add_argument("--letters", required=True)
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("-i", "--image", action="append", default=[])
    args = ap.parse_args()

    model_dir = os.path.abspath(os.path.expanduser(args.model_dir))
    if not os.path.isdir(model_dir):
        sys.exit(f"Modèle FIBO introuvable : {model_dir}")

    verif = os.path.expanduser("~/.local/bin/verif-poids")
    if os.path.isfile(verif) and os.access(verif, os.X_OK):
        if subprocess.run([verif, model_dir]).returncode != 0:
            sys.exit("Échec de vérification des poids FIBO (verif-poids)")

    seeds = [int(s.strip()) for s in args.seeds.split(",") if s.strip()]
    letters = [l.strip() for l in args.letters.split(",") if l.strip()]
    if len(seeds) != len(letters) or not seeds:
        sys.exit("Liste de graines / lettres invalide")

    width = round16(args.width)
    height = round16(args.height)
    os.makedirs(args.out_dir, exist_ok=True)

    ref_paths = [os.path.abspath(p) for p in args.image if p and os.path.isfile(p)][:4]
    ref_images = [Image.open(p).convert("RGB") for p in ref_paths]

    raw_prompts = []
    if args.prompts_json and os.path.isfile(args.prompts_json):
        with open(args.prompts_json, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, list):
                raw_prompts = [str(x).strip() for x in loaded]
    if len(raw_prompts) != len(letters):
        base_p = args.prompt.strip()
        if not base_p:
            sys.exit("Prompt manquant")
        raw_prompts = [base_p] * len(letters)

    prompts = []
    for p_txt in raw_prompts:
        if ref_images and "<image_1>" not in p_txt:
            tags = " and ".join(f"<image_{k}>" for k in range(1, len(ref_images) + 1))
            p_txt = f"Completely redraw and transform {tags}: {p_txt}"
        prompts.append(p_txt)

    sys.path.insert(0, model_dir)
    import mlx.core as mx
    from fibo2_generate import Q4TextEncoder, load_q4_transformer
    from fibo2_mlx import VaeDecoder, load_encoder, sigmas_for, seed_noise, generation_prompt

    dtype = mx.bfloat16
    t_stage1 = time.perf_counter()

    # Stage 1 : encodage multimodal de chaque prompt de variante en UN SEUL chargement de Q4TextEncoder
    te = Q4TextEncoder(os.path.join(model_dir, "text_encoder"), dtype=dtype)
    conds = []
    context_latents = None
    if ref_images:
        unique_cache = {}
        for p_txt in prompts:
            if p_txt in unique_cache:
                conds.append(unique_cache[p_txt])
            else:
                c = te.encode(p_txt, images=ref_images)
                mx.eval(c)
                unique_cache[p_txt] = c
                conds.append(c)
        del te
        gc.collect()
        mx.clear_cache()

        vae_enc = load_encoder(model_dir, dtype=dtype)
        context_latents = [vae_enc.encode(im, width, height) for im in ref_images]
        for cl in context_latents:
            mx.eval(cl)
        del vae_enc
        gc.collect()
        mx.clear_cache()
    else:
        unique_cache = {}
        for p_txt in prompts:
            if p_txt in unique_cache:
                conds.append(unique_cache[p_txt])
            else:
                c = te.encode(generation_prompt(p_txt))
                mx.eval(c)
                unique_cache[p_txt] = c
                conds.append(c)
        del te
        gc.collect()
        mx.clear_cache()

    # Stage 2 : chargement unique du Transformer 4-bit + décodeur VAE léger (189 Mo)
    tr = load_q4_transformer(os.path.join(model_dir, "transformer"), dtype=dtype)
    vae = VaeDecoder(os.path.join(model_dir, "vae"), dtype=mx.float16)
    sigmas = sigmas_for(args.steps, width, height)
    print(json.dumps({"loaded": True, "elapsed": round(time.perf_counter() - t_stage1, 2)}), flush=True)

    for idx, (letter, seed, cond) in enumerate(zip(letters, seeds, conds)):
        t0 = time.perf_counter()
        latents = seed_noise((1, tr.in_channels, height // 8, width // 8), seed).astype(mx.float32)
        for s, s_next in zip(sigmas[:-1], sigmas[1:]):
            t_arr = mx.array([s], dtype=mx.float32)
            v = tr(latents, t_arr, cond, context=context_latents)
            latents = latents + (s_next - s) * v
            mx.eval(latents)

        img = vae.decode(latents)
        out_path = os.path.join(args.out_dir, f"v{letter}_master.png")
        img.save(out_path)
        del latents
        mx.clear_cache()

        dt = round(time.perf_counter() - t0, 2)
        print(json.dumps({
            "ready": idx,
            "letter": letter,
            "seed": seed,
            "path": out_path,
            "elapsed": dt,
        }), flush=True)

    del tr, vae, conds, context_latents
    gc.collect()
    mx.clear_cache()


if __name__ == "__main__":
    main()
