#!/usr/bin/env python3
"""Génère les vignettes manquantes de la bibliothèque de prompts (Z-Image-Turbo, un module à la fois)."""
import json, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HOME = Path.home()
PY = next(p for p in (HOME / ".local/share/uv/tools/mflux/bin/python",
                      HOME / "Library/Application Support/mPIXELS/Runtime/mflux-venv/bin/python") if p.exists())
MODEL = HOME / "Modèles IA/Z-Image-Turbo-mflux-4bit"
STAND_IN = {"person": "a young adult adventurer", "man": "a young adult adventurer", "place": "a small village square",
            "scene": "a small village square", "object": "an old leather satchel", "subject": "a young adult adventurer"}

for mod in sorted((ROOT / "Resources/Modules").iterdir()):
    lib = mod / "prompts/library.json"
    if not lib.exists():
        continue
    thumbs = mod / "prompts/thumbs"
    thumbs.mkdir(exist_ok=True)
    ideas = [(t, i) for t, items in json.loads(lib.read_text()).items() for i in items
             if not (thumbs / f"{i['id']}.jpg").exists()]
    if not ideas:
        continue
    template = (mod / "prompts/default.txt").read_text().strip()
    prompts = []
    for _, idea in ideas:
        text = re.sub(r"\b[Tt]his (person|man|place|scene|object|subject)\b", lambda m: STAND_IN[m[1].lower()], idea["prompt"]["en"])
        if "{prompt}" in template:
            prompts.append(template.replace("{prompt}", text).replace("{asset_context}", "").replace("{background_clause}", ""))
        else:
            prompts.append(f"{template} {text}")
    with tempfile.TemporaryDirectory() as tmp:
        pj = Path(tmp) / "p.json"
        pj.write_text(json.dumps(prompts))
        cmd = [str(HOME / ".local/bin/calcul-lourd"), str(PY), str(ROOT / "Resources/worker/fast_batch_worker.py"),
               "--model-dir", str(MODEL), "--prompts-json", str(pj), "--width", "512", "--height", "512", "--steps", "4",
               "--letters", ",".join(i["id"] for _, i in ideas), "--seeds", ",".join(str(1000 + n) for n in range(len(ideas))),
               "--out-dir", tmp]
        r = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        done = 0
        for _, idea in ideas:
            png = Path(tmp) / f"v{idea['id']}_master.png"
            if png.exists():
                subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "70", "-Z", "384", str(png),
                                "--out", str(thumbs / f"{idea['id']}.jpg")], stdout=subprocess.DEVNULL, check=True)
                done += 1
        print(f"{mod.name}: {done}/{len(ideas)}", flush=True)
        if r.returncode:
            sys.exit(r.stderr[-800:])
