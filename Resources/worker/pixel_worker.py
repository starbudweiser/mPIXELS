#!/usr/bin/env python3
"""mPIXELS worker — Traitement non destructif temps réel, détourage + despill,
filtres des 6 plugins (.mpixelsmod) et export PNG RGBA / indexé / fond vert / SVG."""

import argparse
import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageEnhance, ImageFilter, ImageOps

CHROMA_GREEN = (34, 181, 98)  # #22B562

BAYER2 = np.array([[0, 2], [3, 1]], dtype=np.float32) / 4.0 - 0.5
BAYER4 = np.array([
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5]
], dtype=np.float32) / 16.0 - 0.5


def hex_to_rgb(h: str):
    h = h.strip().lstrip("#")
    if len(h) == 6:
        return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    return CHROMA_GREEN


def chroma_key_despill(im: Image.Image, threshold: float = 34.0, despill: float = 1.0) -> Image.Image:
    """Détourage propre du fond vert chroma + suppression des franges vertes (cheveux/fourrure)."""
    rgba = im.convert("RGBA")
    arr = np.array(rgba).astype(np.float32)
    r, g, b, orig_a = arr[..., 0], arr[..., 1], arr[..., 2], arr[..., 3]

    # Si l'image a déjà de la transparence réelle, on la conserve et on ne fait qu'un léger despill.
    if (orig_a < 250).mean() > 0.05:
        return rgba

    greenness = g - np.maximum(r, b)
    mask = np.where(greenness > threshold, 0, 255).astype(np.uint8)

    # Nettoyage des pixels isolés de bord sans manger les détails fins
    eroded = np.array(Image.fromarray(mask).filter(ImageFilter.MinFilter(3)))
    final_a = np.where((greenness > threshold * 0.55) & (eroded == 0), 0, mask)

    # Despill vert sur les pixels de bord restants
    max_rb = np.maximum(r, b)
    g_despill = np.minimum(g, max_rb + 6.0)
    edge = (greenness > 8.0) & (final_a > 0)
    g_out = np.where(edge, g * (1.0 - despill) + g_despill * despill, g)

    out = np.dstack([r, g_out, b, final_a]).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def op_pixelate(im: Image.Image, op: dict) -> Image.Image:
    target = int(op.get("targetLongEdge", 128))
    w, h = im.size
    if max(w, h) <= target:
        return im
    scale = target / float(max(w, h))
    nw, nh = max(1, round(w * scale)), max(1, round(h * scale))
    small = im.resize((nw, nh), Image.LANCZOS)
    # Alpha binaire net sur pixel art
    arr = np.array(small)
    arr[..., 3] = np.where(arr[..., 3] < 140, 0, 255)
    small = Image.fromarray(arr, mode="RGBA")
    return small.resize((w, h), Image.NEAREST)


def op_quantize(im: Image.Image, op: dict) -> Image.Image:
    colors = max(2, min(256, int(op.get("colors", 32))))
    dither_mode = str(op.get("dither", "none")).lower()
    arr = np.array(im.convert("RGBA")).astype(np.float32)
    h, w, _ = arr.shape
    alpha = arr[..., 3].copy()

    if dither_mode in ("bayer2", "bayer4"):
        mat = BAYER2 if dither_mode == "bayer2" else BAYER4
        strength = float(op.get("ditherStrength", 14.0 if dither_mode == "bayer2" else 24.0))
        mh, mw = mat.shape
        tiled = np.tile(mat, (h // mh + 1, w // mw + 1))[:h, :w]
        for c in range(3):
            arr[..., c] = np.clip(arr[..., c] + tiled * strength, 0, 255)

    rgb_im = Image.fromarray(np.clip(arr[..., :3], 0, 255).astype(np.uint8), mode="RGB")
    pil_dither = Image.Dither.FLOYDSTEINBERG if dither_mode == "floyd" else Image.Dither.NONE
    q = rgb_im.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=pil_dither).convert("RGBA")
    q_arr = np.array(q)
    q_arr[..., 3] = np.where(alpha < 140, 0, 255).astype(np.uint8)
    return Image.fromarray(q_arr, mode="RGBA")


def op_pixel_outline(im: Image.Image, op: dict) -> Image.Image:
    col = hex_to_rgb(op.get("colorHex", "#1c0f16"))
    arr = np.array(im.convert("RGBA"))
    a = arr[..., 3] > 0
    padded = np.pad(a, 1, mode="constant", constant_values=False)
    neigh = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    border = (~a) & neigh
    arr[border] = [col[0], col[1], col[2], 255]
    return Image.fromarray(arr, mode="RGBA")


def op_ink_enhance(im: Image.Image, op: dict) -> Image.Image:
    strength = float(op.get("edgeStrength", 0.55))
    black_crush = float(op.get("blackCrush", 0.16))
    rgba = im.convert("RGBA")
    alpha = rgba.split()[3]
    rgb = rgba.convert("RGB")
    # Renforcement des traits sombres (encrage BD / Comics)
    gray = rgb.convert("L")
    edges = gray.filter(ImageFilter.FIND_EDGES)
    rgb_arr = np.array(rgb).astype(np.float32)
    e_arr = np.array(edges).astype(np.float32) / 255.0
    lum = (0.299 * rgb_arr[..., 0] + 0.587 * rgb_arr[..., 1] + 0.114 * rgb_arr[..., 2]) / 255.0
    # Crushing des ombres profondes (spotting blacks)
    if black_crush > 0:
        dark_mask = lum < black_crush
        rgb_arr[dark_mask] *= 0.25
    ink = np.clip(1.0 - e_arr * strength * 1.4, 0.12, 1.0)[..., None]
    out_rgb = np.clip(rgb_arr * ink, 0, 255).astype(np.uint8)
    out = Image.fromarray(out_rgb, mode="RGB").convert("RGBA")
    out.putalpha(alpha)
    return out


def op_halftone_screen(im: Image.Image, op: dict) -> Image.Image:
    dot_size = max(3, int(op.get("dotSize", 5)))
    opacity = float(op.get("opacity", 0.28))
    rgba = im.convert("RGBA")
    arr = np.array(rgba).astype(np.float32)
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w]
    # Motif trame Ben-Day / BD régulier
    cy = (yy % dot_size) - dot_size / 2.0
    cx = ((xx + (yy // dot_size) * (dot_size // 2)) % dot_size) - dot_size / 2.0
    dist = np.sqrt(cx * cx + cy * cy) / (dot_size * 0.5)
    lum = (0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]) / 255.0
    # Points visibles surtout dans les demi-teintes
    dot_radius = np.clip((1.0 - lum) * 0.95, 0.0, 0.85)
    is_dot = (dist < dot_radius) & (lum > 0.12) & (lum < 0.88) & (arr[..., 3] > 0)
    factor = np.where(is_dot, 1.0 - opacity, 1.0)[..., None]
    arr[..., :3] = np.clip(arr[..., :3] * factor, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def op_bw_comic_ink(im: Image.Image, op: dict) -> Image.Image:
    contrast = float(op.get("contrast", 1.35))
    rgba = im.convert("RGBA")
    alpha = rgba.split()[3]
    gray = ImageEnhance.Contrast(rgba.convert("L")).enhance(contrast)
    edges = gray.filter(ImageFilter.FIND_EDGES)
    g_arr = np.array(gray).astype(np.float32)
    e_arr = np.array(edges).astype(np.float32)
    combined = np.clip(g_arr - e_arr * 0.9, 0, 255)
    # 3 niveaux nets façon encrage comics N&B
    bw = np.where(combined < 95, 16, np.where(combined < 180, 170, 248)).astype(np.uint8)
    out = Image.fromarray(np.dstack([bw, bw, bw, np.array(alpha)]), mode="RGBA")
    return out


def op_gouache_smooth(im: Image.Image, op: dict) -> Image.Image:
    radius = max(1, int(op.get("radius", 3)))
    rgba = im.convert("RGBA")
    alpha = rgba.split()[3]
    rgb = rgba.convert("RGB").filter(ImageFilter.ModeFilter(size=radius * 2 + 1))
    rgb = ImageEnhance.Color(rgb).enhance(1.12)
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def op_paper_grain(im: Image.Image, op: dict) -> Image.Image:
    amount = float(op.get("amount", 14.0))
    texture = str(op.get("texture", "canvas"))
    rgba = im.convert("RGBA")
    arr = np.array(rgba).astype(np.float32)
    h, w, _ = arr.shape
    rng = np.random.default_rng(42)
    noise = rng.normal(0.0, amount, size=(h, w, 1)).astype(np.float32)
    if texture == "canvas":
        yy, xx = np.mgrid[0:h, 0:w]
        weave = (np.sin(xx * 0.9) * np.sin(yy * 0.9))[..., None] * (amount * 0.65)
        noise = noise * 0.5 + weave
    elif texture == "newsprint":
        # Légère teinte papier chaud
        arr[..., 0] = np.clip(arr[..., 0] * 1.02 + 4, 0, 255)
        arr[..., 2] = np.clip(arr[..., 2] * 0.94, 0, 255)
    elif texture == "film90s":
        arr[..., 0] = np.clip(arr[..., 0] * 1.04, 0, 255)
        arr[..., 1] = np.clip(arr[..., 1] * 1.01, 0, 255)
        arr[..., 2] = np.clip(arr[..., 2] * 0.95, 0, 255)
    arr[..., :3] = np.clip(arr[..., :3] + noise, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def op_monochrome(im: Image.Image, op: dict) -> Image.Image:
    tint = hex_to_rgb(op.get("tintHex", "#e8a257"))
    rgba = im.convert("RGBA")
    alpha = rgba.split()[3]
    lum = np.array(rgba.convert("L")).astype(np.float32) / 255.0
    out = np.zeros((lum.shape[0], lum.shape[1], 4), dtype=np.uint8)
    for c in range(3):
        out[..., c] = np.clip(lum * tint[c] * 1.15, 0, 255).astype(np.uint8)
    out[..., 3] = np.array(alpha)
    return Image.fromarray(out, mode="RGBA")


def export_vector_svg(im: Image.Image, out_path: str, max_colors: int = 12, grid: int = 64):
    """Export SVG vectoriel propre (rectangles fusionnés par plages horizontales, shape-rendering net)."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    scale = grid / float(max(w, h))
    gw, gh = max(1, round(w * scale)), max(1, round(h * scale))
    small = rgba.resize((gw, gh), Image.LANCZOS)
    a_arr = np.array(small)[..., 3]
    q = small.convert("RGB").quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    q_arr = np.array(q)

    paths_by_color = {}
    for y in range(gh):
        x = 0
        while x < gw:
            if a_arr[y, x] < 140:
                x += 1
                continue
            r, g, b = int(q_arr[y, x, 0]), int(q_arr[y, x, 1]), int(q_arr[y, x, 2])
            hex_c = f"#{r:02x}{g:02x}{b:02x}"
            x0 = x
            while x < gw and a_arr[y, x] >= 140 and tuple(q_arr[y, x]) == (r, g, b):
                x += 1
            paths_by_color.setdefault(hex_c, []).append(f"M{x0} {y}h{x - x0}v1h-{x - x0}z")

    lines = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {gw} {gh}" width="{w}" height="{h}" shape-rendering="crispEdges">'
    ]
    for hex_c, segs in paths_by_color.items():
        lines.append(f'  <path fill="{hex_c}" d="{"".join(segs)}"/>')
    lines.append("</svg>")
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


OPS = {
    "chroma_key_despill": lambda im, op: chroma_key_despill(im, float(op.get("threshold", 34)), float(op.get("despillStrength", 1.0))),
    "pixelate": op_pixelate,
    "quantize": op_quantize,
    "pixel_outline": op_pixel_outline,
    "ink_enhance": op_ink_enhance,
    "halftone_screen": op_halftone_screen,
    "bw_comic_ink": op_bw_comic_ink,
    "gouache_smooth": op_gouache_smooth,
    "paper_grain": op_paper_grain,
    "monochrome": op_monochrome,
}


def apply_pipeline(src_path: str, out_path: str, ops: list, width: int = 0, height: int = 0, bg: str = "transparent", fmt: str = "png-rgba"):
    im = Image.open(src_path).convert("RGBA")

    if bg == "transparent":
        im = chroma_key_despill(im)

    for op in ops:
        fn = OPS.get(op.get("type", ""))
        if fn:
            im = fn(im, op)

    if width > 0 and height > 0 and im.size != (width, height):
        resample = Image.NEAREST if any(o.get("type") == "pixelate" for o in ops) else Image.LANCZOS
        im = im.resize((width, height), resample)

    if fmt == "svg" or out_path.lower().endswith(".svg"):
        export_vector_svg(im, out_path, max_colors=12, grid=64)
        return

    if bg == "chroma-green" or fmt == "png-chroma-green":
        bg_im = Image.new("RGBA", im.size, (*CHROMA_GREEN, 255))
        im = Image.alpha_composite(bg_im, im).convert("RGB")
        im.save(out_path, optimize=True)
    elif fmt == "png-indexed":
        q = im.convert("RGB").quantize(colors=64, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        q.save(out_path, optimize=True)
    else:
        im.save(out_path, optimize=True)


def extract_palette(src_path: str, n: int = 8):
    im = Image.open(src_path).convert("RGBA")
    small = im.resize((64, 64), Image.LANCZOS)
    arr = np.array(small)
    vis = arr[arr[..., 3] > 180][..., :3]
    if len(vis) == 0:
        return ["#1c1c1f"] * n
    flat = Image.fromarray(vis.reshape(1, len(vis), 3), mode="RGB")
    q = flat.quantize(colors=min(n, len(vis)), method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette()[:n * 3]
    return [f"#{pal[i]:02x}{pal[i+1]:02x}{pal[i+2]:02x}" for i in range(0, len(pal), 3)]


def main():
    p = argparse.ArgumentParser(description="mPIXELS image post-process worker")
    sub = p.add_subparsers(dest="cmd", required=True)

    pf = sub.add_parser("process")
    pf.add_argument("--in", dest="src", required=True)
    pf.add_argument("--out", dest="dst", required=True)
    pf.add_argument("--ops", default="[]")
    pf.add_argument("--width", type=int, default=0)
    pf.add_argument("--height", type=int, default=0)
    pf.add_argument("--bg", default="transparent")
    pf.add_argument("--format", default="png-rgba")

    pp = sub.add_parser("palette")
    pp.add_argument("--in", dest="src", required=True)
    pp.add_argument("--count", type=int, default=8)

    args = p.parse_args()
    if args.cmd == "process":
        ops = json.loads(args.ops)
        apply_pipeline(args.src, args.dst, ops, args.width, args.height, args.bg, args.format)
        print(json.dumps({"ok": True, "out": args.dst}))
    elif args.cmd == "palette":
        print(json.dumps({"palette": extract_palette(args.src, args.count)}))


if __name__ == "__main__":
    main()
