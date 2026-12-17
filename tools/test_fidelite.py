#!/usr/bin/env python3
"""Fidélité d'un module : chaque style sur le même personnage, le même objet et le même décor.
Usage : test_fidelite.py <module> <traits.txt> <objet.txt> <plan.txt> <dossier>"""
import json, subprocess, sys, os
from PIL import Image, ImageDraw, ImageFont

mod, *descs, out = sys.argv[1:]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
schools = json.load(open(f"{root}/Resources/Modules/{mod}/prompts/schools.json"))
traits, objet, plan = [open(f).read().strip() for f in descs]
os.makedirs(out, exist_ok=True)
font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 20)
W, H, ROW, PER = 384, 384, 418, 8

def prompt(s, kind):
    style = [s["clause"], s.get("figure", "") if kind == "perso" else s.get("scene", "") if kind == "decor" else ""]
    if kind == "objet":
        style[1] = s.get("object", "")
    if kind != "perso":
        style.reverse()
    subject = {
        "perso": f"an original game character designed from this description: {traits} Full redesign in this art style, not a photograph.",
        "objet": f"an original game object designed from this description: {objet} Full redesign in this art style, not a photograph. The shape, proportions and surface detail come only from this art style, not from reality. The object alone on a plain background.",
        "decor": f"an original game location with this layout: {plan} Colors, materials and shapes come only from this art style, not from reality. No people.",
    }[kind]
    return f"{', '.join(x for x in style if x)}. Subject: {subject} No text."

for n, s in enumerate(schools):
    for kind in os.environ.get("KINDS", "perso,objet,decor").split(","):
        path = f"{out}/{s['id']}--{kind}.png"
        if not os.path.exists(path):
            subprocess.run(["flux-image", prompt(s, kind), "-o", path, "-s", "768x768", "--seed", "5"], stdout=subprocess.DEVNULL)
        print(n + 1, len(schools), s["id"], kind, os.path.exists(path), flush=True)
    page = n // PER
    batch = schools[page * PER:n + 1]
    sheet = Image.new("RGB", (3 * W, len(batch) * ROW), (19, 19, 22))
    d = ImageDraw.Draw(sheet)
    for r, b in enumerate(batch):
        d.text((10, r * ROW + 6), b["name"]["fr"], font=font, fill=(235, 235, 235))
        for c, kind in enumerate(("perso", "objet", "decor")):
            p = f"{out}/{b['id']}--{kind}.png"
            if os.path.exists(p):
                sheet.paste(Image.open(p).convert("RGB").resize((W, H)), (c * W, r * ROW + 34))
    sheet.save(f"{out}/planche-{page + 1}.jpg", quality=88)
