#!/usr/bin/env python3
"""Vignettes d'écoles par redessin d'après les traits d'un portrait (FLUX), et une planche par module.

    gen_redessin.py <traits.txt> <dossier de sortie>
"""
import json, subprocess, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FLUX = str(Path.home() / ".local/bin/flux-image")
traits = Path(sys.argv[1]).read_text().split("TRAITS:")[-1].strip()
out = Path(sys.argv[2])
FONT = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 17)

for mod in sorted((ROOT / "Resources/Modules").iterdir()):
    src = mod / "prompts/schools.json"
    if not src.exists():
        continue
    schools = json.loads(src.read_text())
    folder = out / mod.name
    folder.mkdir(parents=True, exist_ok=True)
    (mod / "prompts/schools").mkdir(exist_ok=True)
    for s in schools:
        png = folder / f"{s['id']}.png"
        if not png.exists():
            prompt = (f"{s['clause']}, {s.get('figure', '')}. Subject: an original game character designed from this description: {traits} "
                      "Head-and-shoulders character portrait. Full character redesign in this art style, not a photograph. No text.")
            subprocess.run([FLUX, prompt, "-o", str(png), "-s", "640x640", "--seed", "5"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if not png.exists():
            print(f"échec {s['id']}", flush=True)
            continue
        im = Image.open(png).convert("RGB")
        if s.get("grid"):
            w = s["grid"][0]
            small = im.resize((w, w), Image.LANCZOS)
            n = s.get("colors")
            if n and 1 < n <= 256:
                small = small.quantize(n, dither=Image.Dither.NONE).convert("RGB")
            im = small.resize((640, 640), Image.NEAREST)
        im.resize((384, 384), Image.LANCZOS).save(mod / f"prompts/schools/{s['id']}.jpg", quality=76)
    cols, w, h = 6, 320, 352
    sheet = Image.new("RGB", (cols * w, ((len(schools) + cols - 1) // cols) * h), (19, 19, 22))
    d = ImageDraw.Draw(sheet)
    for i, s in enumerate(schools):
        x, y = (i % cols) * w, (i // cols) * h
        thumb = mod / f"prompts/schools/{s['id']}.jpg"
        if thumb.exists():
            sheet.paste(Image.open(thumb).resize((w, w)), (x, y))
        d.text((x + 6, y + w + 6), s["name"]["fr"][:38], font=FONT, fill=(232, 162, 87))
    sheet.save(out / f"planche-redessin-{mod.name}.jpg", quality=86)
    print(f"{mod.name}: {len(schools)}", flush=True)
