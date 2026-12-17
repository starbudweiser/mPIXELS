#!/usr/bin/env python3
"""Applique toutes les écoles à un même portrait et un même objet, puis assemble une planche par module.

    essai_styles.py <portrait> <objet> <dossier de sortie>
"""
import json, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
HOME = Path.home()
PY = "/Library/Frameworks/Python.framework/Versions/3.12/bin/python3"
MODEL = HOME / "Modèles IA/FIBO2-Edit-Turbo-MLX-4bit"
PROMPTS = {
    "portrait": "Completely redraw and transform the subject from <image_1> into the target art style below (NOT a photograph, preserve exact facial likeness, eyeglasses, hair, beard and recognizable features). {}. Subject: a game character portrait.",
    "objet": "Completely redraw the object of <image_1> in the target art style below, keeping its parts but reshaping every form with the style design (not a photograph, not a color filter). {}. No text.",
}
portrait, objet, out = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve()
FONT = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 17)

for mod in sorted((ROOT / "Resources/Modules").iterdir()):
    src = mod / "prompts/schools.json"
    if not src.exists():
        continue
    schools = json.loads(src.read_text())
    for kind, ref in (("portrait", portrait), ("objet", objet)):
        folder = out / kind / mod.name
        folder.mkdir(parents=True, exist_ok=True)
        todo = [s for s in schools if not (folder / f"v{s['id']}_master.png").exists()]
        if todo:
            with tempfile.TemporaryDirectory() as tmp:
                pj = Path(tmp) / "p.json"
                pj.write_text(json.dumps([PROMPTS[kind].format(s["clause"] + (" " + s.get("figure", "") if kind == "portrait" else "")) for s in todo]))
                cmd = [str(HOME / ".local/bin/calcul-lourd"), PY, str(ROOT / "Resources/worker/fibo_batch_worker.py"),
                       "--model-dir", str(MODEL), "--prompts-json", str(pj), "--width", "512", "--height", "512", "--steps", "4",
                       "--letters", ",".join(s["id"] for s in todo), "--seeds", ",".join("2024" for _ in todo),
                       "--out-dir", str(folder), "--image", str(ref)]
                r = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
                if r.returncode:
                    sys.exit(r.stderr[-1500:])
        cols, w, h = 6, 320, 352
        sheet = Image.new("RGB", (cols * w, ((len(schools) + cols) // cols) * h), (19, 19, 22))
        d = ImageDraw.Draw(sheet)
        for i, s in enumerate([None] + schools):
            x, y = (i % cols) * w, (i // cols) * h
            p = ref if s is None else folder / f"v{s['id']}_master.png"
            im = Image.open(p).convert("RGB")
            im.thumbnail((w, w))
            sheet.paste(im, (x, y))
            d.text((x + 6, y + w + 6), "MODÈLE" if s is None else s["name"]["fr"][:38], font=FONT, fill=(232, 162, 87))
        sheet.save(out / f"planche-{kind}-{mod.name}.jpg", quality=86)
        print(f"{kind} {mod.name}: {len(schools)}", flush=True)
