#!/usr/bin/env python3
"""fast_batch_worker.py : génération multi-variantes ultra-rapide en un seul chargement mémoire
avec Z-Image-Turbo (MLX 4-bit) via mflux sur Apple Silicon.
Émet une ligne JSON par variante terminée sur stdout afin que mPIXELS affiche chaque aperçu en direct.
"""
import argparse
import inspect
import json
import os
import subprocess
import sys
import time


def round16(v: int) -> int:
    return max(256, int(round(v / 16.0)) * 16)


def verify_model_if_managed(model_dir: str) -> None:
    home_models = os.path.expanduser("~/Modèles IA")
    verif = os.path.expanduser("~/.local/bin/verif-poids")
    if model_dir.startswith(home_models) and os.path.isfile(verif) and os.access(verif, os.X_OK):
        rc = subprocess.run([verif, model_dir]).returncode
        if rc != 0:
            sys.exit("Échec de vérification des poids (verif-poids)")


def load_z_image_turbo(model_dir: str):
    from mflux.models.z_image import ZImageTurbo
    try:
        from mflux.models.common.config import ModelConfig
        cfg = ModelConfig.z_image_turbo()
    except Exception:
        cfg = None

    sig = inspect.signature(ZImageTurbo.__init__)
    kwargs = {}
    if "model_config" in sig.parameters and cfg is not None:
        kwargs["model_config"] = cfg
    if "model_path" in sig.parameters:
        kwargs["model_path"] = model_dir
    elif "local_path" in sig.parameters:
        kwargs["local_path"] = model_dir
    if "quantize" in sig.parameters and "model_path" not in kwargs:
        kwargs["quantize"] = 4

    try:
        model = ZImageTurbo(**kwargs)
    except Exception:
        # Fallback : quantize explicite si requis par certaines versions de mflux
        if "quantize" in sig.parameters:
            kwargs["quantize"] = 4
            model = ZImageTurbo(**kwargs)
        else:
            raise

    # Filet de sécurité : garantit un chat_template Qwen3 si chat_template.jinja était absent
    fallback_tpl = (
        "{%- for message in messages %}"
        "<|im_start|>{{ message['role'] }}\n{{ message['content'] }}<|im_end|>\n"
        "{%- endfor %}"
        "{%- if add_generation_prompt %}<|im_start|>assistant\n{%- endif %}"
    )
    toks = getattr(model, "tokenizers", None)
    if isinstance(toks, dict):
        for tw in toks.values():
            inner = getattr(tw, "tokenizer", None)
            if inner is not None and not getattr(inner, "chat_template", None):
                inner.chat_template = fallback_tpl
    return model


def main() -> None:
    ap = argparse.ArgumentParser(description="mPIXELS fast multi-variant batch generator (Z-Image-Turbo MLX 4-bit)")
    ap.add_argument("--model-dir", required=True)
    ap.add_argument("--prompt", default="")
    ap.add_argument("--prompts-json", default="", help="Liste JSON de prompts distincts par variante")
    ap.add_argument("--width", type=int, default=640)
    ap.add_argument("--height", type=int, default=640)
    ap.add_argument("--steps", type=int, default=4)
    ap.add_argument("--seeds", required=True, help="Graines séparées par des virgules")
    ap.add_argument("--letters", required=True, help="Lettres séparées par des virgules (A,B,C,D)")
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--image", default="", help="Image de référence optionnelle (img2img)")
    ap.add_argument("--image-strength", type=float, default=0.55)
    args = ap.parse_args()

    model_dir = os.path.abspath(args.model_dir)
    if not os.path.isdir(model_dir):
        sys.exit(f"Dossier modèle introuvable : {model_dir}")
    verify_model_if_managed(model_dir)

    seeds = [int(s.strip()) for s in args.seeds.split(",") if s.strip()]
    letters = [l.strip() for l in args.letters.split(",") if l.strip()]
    if len(seeds) != len(letters) or not seeds:
        sys.exit("Liste de graines / lettres invalide")

    prompts = []
    if args.prompts_json and os.path.isfile(args.prompts_json):
        with open(args.prompts_json, "r", encoding="utf-8") as f:
            loaded = json.load(f)
            if isinstance(loaded, list):
                prompts = [str(x).strip() for x in loaded]
    if len(prompts) != len(letters):
        if not args.prompt.strip():
            sys.exit("Prompt manquant")
        prompts = [args.prompt.strip()] * len(letters)

    width = round16(args.width)
    height = round16(args.height)
    os.makedirs(args.out_dir, exist_ok=True)

    t_load = time.perf_counter()
    model = load_z_image_turbo(model_dir)
    print(json.dumps({"loaded": True, "elapsed": round(time.perf_counter() - t_load, 2)}), flush=True)

    gen_sig = inspect.signature(model.generate_image)
    ref_path = os.path.abspath(args.image) if args.image and os.path.isfile(args.image) else None

    for idx, (letter, seed, var_prompt) in enumerate(zip(letters, seeds, prompts)):
        t0 = time.perf_counter()
        out_path = os.path.join(args.out_dir, f"v{letter}_master.png")
        call_kwargs = {
            "seed": seed,
            "prompt": var_prompt,
            "num_inference_steps": args.steps,
            "width": width,
            "height": height,
        }
        if ref_path and "image_path" in gen_sig.parameters:
            call_kwargs["image_path"] = ref_path
            if "image_strength" in gen_sig.parameters:
                call_kwargs["image_strength"] = args.image_strength

        img = model.generate_image(**call_kwargs)
        if hasattr(img, "save"):
            img.save(out_path)
        elif hasattr(img, "image") and hasattr(img.image, "save"):
            img.image.save(out_path)
        else:
            raise RuntimeError("Objet image retourné par mflux non sauvegardable")

        dt = round(time.perf_counter() - t0, 2)
        print(json.dumps({
            "ready": idx,
            "letter": letter,
            "seed": seed,
            "path": out_path,
            "elapsed": dt,
        }), flush=True)


if __name__ == "__main__":
    main()
