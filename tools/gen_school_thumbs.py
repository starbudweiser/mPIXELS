#!/usr/bin/env python3
"""Génère l'image manquante de chaque école graphique (Z-Image-Turbo), avec sa grille d'époque en pixel art."""
import json, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
HOME = Path.home()
PY = HOME / "Library/Application Support/mPIXELS/Runtime/mflux-venv/bin/python"
MODEL = HOME / "Modèles IA/Z-Image-Turbo-mflux-4bit"
SUBJECT = ("Portrait of a young adventurer with a red scarf and a leather satchel, three-quarter view, "
           "an old village street behind. Art technique: {}. No text, no logo, original character.")

for mod in sorted((ROOT / "Resources/Modules").iterdir()):
    src = mod / "prompts/schools.json"
    if not src.exists():
        continue
    out = mod / "prompts/schools"
    out.mkdir(exist_ok=True)
    todo = [s for s in json.loads(src.read_text()) if not (out / f"{s['id']}.jpg").exists()]
    if not todo:
        continue
    with tempfile.TemporaryDirectory() as tmp:
        pj = Path(tmp) / "p.json"
        pj.write_text(json.dumps([SUBJECT.format(s["clause"] + " " + s.get("figure", "")) for s in todo]))
        cmd = [str(HOME / ".local/bin/calcul-lourd"), str(PY), str(ROOT / "Resources/worker/fast_batch_worker.py"),
               "--model-dir", str(MODEL), "--prompts-json", str(pj), "--width", "640", "--height", "640", "--steps", "4",
               "--letters", ",".join(s["id"] for s in todo), "--seeds", ",".join("2024" for _ in todo), "--out-dir", tmp]
        r = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        done = 0
        for s in todo:
            png = Path(tmp) / f"v{s['id']}_master.png"
            if not png.exists():
                continue
            im = Image.open(png).convert("RGB")
            if s.get("grid"):
                w = s["grid"][0]
                small = im.resize((w, w), Image.LANCZOS)
                n = s.get("colors")
                if n and 1 < n <= 256:
                    small = small.quantize(n, dither=Image.Dither.NONE).convert("RGB")
                im = small.resize((640, 640), Image.NEAREST)
            im.resize((384, 384), Image.LANCZOS).save(out / f"{s['id']}.jpg", quality=74)
            done += 1
        print(f"{mod.name}: {done}/{len(todo)}", flush=True)
        if r.returncode:
            sys.exit(r.stderr[-800:])
