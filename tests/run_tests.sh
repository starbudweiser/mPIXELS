#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")/.."

echo "=== 1. Vérification i18n (4 langues identiques + clés plugins) ==="
python3 - <<'PY'
import json, os

langs = ["fr", "en", "es", "it"]
tables = {l: json.load(open(f"Resources/Lang/{l}.json")) for l in langs}
ref = set(tables["fr"].keys())
for l in langs:
    assert set(tables[l].keys()) == ref, f"Clés manquantes ou en trop dans {l}.json"
    for k, v in tables[l].items():
        assert isinstance(v, str) and v.strip(), f"Valeur vide {l}.{k}"
for required in ["about.menu", "about.authors", "about.support", "upd.auto", "upd.check"]:
    assert required in ref, f"Clé obligatoire absente : {required}"

# Vérification des 8 plugins .mpixelsmod
expected = {"pixel-art-90s", "fiche-personnage", "ligne-claire", "vecteur-plat", "isometrique-25d", "peinture-matte-90s", "comics-moderne", "dessin-anime"}
found = set(os.listdir("Resources/Modules"))
assert expected.issubset(found), f"Plugins manquants: {expected - found}"
for mod in sorted(expected):
    d = os.path.join("Resources/Modules", mod)
    m = json.load(open(os.path.join(d, "module.json")))
    assert m["id"] == mod
    assert len(m["filters"]) >= 4, f"{mod}: au moins 4 filtres attendus"
    assert os.path.exists(os.path.join(d, "prompts/default.txt"))
    m_ref = set(json.load(open(os.path.join(d, "lang/fr.json"))).keys())
    for l in langs:
        assert set(json.load(open(os.path.join(d, f"lang/{l}.json"))).keys()) == m_ref
print(f"OK i18n ({len(ref)} clés × 4 langues) + 8 plugins complets")
PY

echo "=== 2. Vérification CLI & Serveur MCP (édition Dev) ==="
CLI="./mPIXELS Dev.app/Contents/MacOS/mpixels-cli"
[ -x "$CLI" ] || { echo "mPIXELS Dev.app introuvable — lancez DEV=1 ./build_app.sh d'abord"; exit 1; }

MPIXELS_DEV=1 "$CLI" modules list | python3 -c "import sys,json; d=json.load(sys.stdin); assert len(d['modules'])==8; print('OK CLI modules list:', [m['id'] for m in d['modules']])"
MPIXELS_DEV=1 "$CLI" audit | python3 -c "import sys,json; d=json.load(sys.stdin); assert d['ramGB']>0; print('OK CLI audit:', d['chipName'], d['ramGB'], 'Go')"

# Test MCP JSON-RPC initialize + tools/list + mpixels_list_modules
python3 - "$CLI" <<'PY'
import json, os, subprocess, sys
cli = sys.argv[1]
env = os.environ.copy()
env["MPIXELS_DEV"] = "1"
reqs = [
    {"jsonrpc":"2.0","id":1,"method":"initialize","params":{}},
    {"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}},
    {"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"mpixels_list_modules","arguments":{}}}
]
payload = "\n".join(json.dumps(r) for r in reqs) + "\n"
p = subprocess.run([cli, "mcp"], input=payload, text=True, capture_output=True, env=env, check=True)
lines = [json.loads(l) for l in p.stdout.strip().splitlines() if l.strip()]
assert len(lines) == 3, f"3 réponses MCP attendues, reçu {len(lines)}"
assert lines[0]["result"]["serverInfo"]["name"] == "mPIXELS"
tools = [t["name"] for t in lines[1]["result"]["tools"]]
assert "mpixels_generate_variants" in tools and "mpixels_export_asset" in tools
mods_payload = json.loads(lines[2]["result"]["content"][0]["text"])
assert len(mods_payload["modules"]) == 8
print("OK MCP stdio server:", len(tools), "outils,", len(mods_payload["modules"]), "plugins")
PY

echo "=== 3. Vérification worker Python (filtres + SVG + fond vert) ==="
python3 - <<'PY'
import json, os, subprocess, tempfile
w = "Resources/worker/pixel_worker.py"
src = "maquettes/samples/hd_b_green.png"
tmp = tempfile.mkdtemp(prefix="mpixels_ut_")
for out_name, bg, fmt, ops in [
    ("a.png", "transparent", "png-rgba", [{"type":"pixelate","targetLongEdge":80},{"type":"quantize","colors":32,"dither":"bayer2"}]),
    ("b.png", "transparent", "png-rgba", [{"type":"ink_enhance","edgeStrength":0.7,"blackCrush":0.25},{"type":"halftone_screen","dotSize":6,"opacity":0.3}]),
    ("c.png", "transparent", "png-rgba", [{"type":"bw_comic_ink","contrast":1.38}]),
    ("d.png", "chroma-green", "png-chroma-green", []),
    ("e.svg", "transparent", "svg", [{"type":"quantize","colors":12,"dither":"none"}]),
    ("f_annotated.png", "transparent", "png-rgba", [{"type":"sheet_annotate","title":"ELENA VANCE"}]),
    ("g_silhouette.png", "transparent", "png-rgba", [{"type":"silhouette_check","contrast":1.45}]),
    ("h_lineart.png", "transparent", "png-rgba", [{"type":"lineart_extract","edgeStrength":1.25}])
]:
    dst = os.path.join(tmp, out_name)
    subprocess.run(["python3", w, "process", "--in", src, "--out", dst, "--bg", bg, "--format", fmt, "--ops", json.dumps(ops)], check=True, stdout=subprocess.DEVNULL)
    assert os.path.getsize(dst) > 200

# Test assemblage multi-vues Mode Production + PDF multi-pages
views_json = json.dumps([
    {"label": "FACE", "path": "maquettes/samples/hd_a.png"},
    {"label": "3/4", "path": "maquettes/samples/hd_b.png"},
    {"label": "PROFIL", "path": "maquettes/samples/hd_c.png"},
    {"label": "DOS", "path": "maquettes/samples/hd_d.png"}
])
sheet_png = os.path.join(tmp, "sheet.png")
sheet_pdf = os.path.join(tmp, "sheet.pdf")
subprocess.run(["python3", w, "assemble-sheet", "--views", views_json, "--out", sheet_png, "--pdf", sheet_pdf, "--title", "NOBLE RIVEBOIS", "--width", "1600", "--height", "900"], check=True, stdout=subprocess.DEVNULL)
assert os.path.getsize(sheet_png) > 5000 and os.path.getsize(sheet_pdf) > 5000
print("OK worker Python (8 pipelines + assemblage fiche & PDF multi-pages validés)")
PY

echo "=== TOUS LES TESTS PASSENT ==="
