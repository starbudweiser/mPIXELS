#!/usr/bin/env python3
"""mPIXELS worker — Traitement non destructif temps réel, détourage + despill,
filtres des 6 plugins (.mpixelsmod) et export PNG RGBA / indexé / fond vert / SVG."""

import argparse
import json
import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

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
    """Détourage propre du fond vert chroma connecté aux bords (flood-fill : ne perce jamais
    les reflets verts dans des lunettes, yeux ou vêtements) + suppression des franges vertes."""
    rgba = im.convert("RGBA")
    arr = np.array(rgba).astype(np.float32)
    r, g, b, orig_a = arr[..., 0], arr[..., 1], arr[..., 2], arr[..., 3]

    # Si l'image a déjà de la transparence réelle, on la conserve.
    if (orig_a < 250).mean() > 0.05:
        return rgba

    h, w = r.shape
    greenness = g - np.maximum(r, b)
    is_green = greenness > threshold

    # Flood-fill depuis les 4 bords pour ne détourer que le fond vert extérieur
    bg = np.zeros((h, w), dtype=bool)
    seed_mask = np.zeros((h, w), dtype=bool)
    seed_mask[0, :] = is_green[0, :]
    seed_mask[-1, :] = is_green[-1, :]
    seed_mask[:, 0] = is_green[:, 0]
    seed_mask[:, -1] = is_green[:, -1]

    try:
        # Composantes connexes vertes qui touchent un bord : vectorisé (scipy), sans boucle Python.
        from scipy import ndimage
        labels, _ = ndimage.label(is_green)
        edge = np.unique(labels[seed_mask])
        edge = edge[edge != 0]
        bg = np.isin(labels, edge)
    except Exception:
        from collections import deque
        ys, xs = np.nonzero(seed_mask)
        q = deque(zip(ys.tolist(), xs.tolist()))
        for y, x in zip(ys.tolist(), xs.tolist()):
            bg[y, x] = True
        while q:
            cy, cx = q.popleft()
            if cy > 0 and not bg[cy - 1, cx] and is_green[cy - 1, cx]:
                bg[cy - 1, cx] = True; q.append((cy - 1, cx))
            if cy + 1 < h and not bg[cy + 1, cx] and is_green[cy + 1, cx]:
                bg[cy + 1, cx] = True; q.append((cy + 1, cx))
            if cx > 0 and not bg[cy, cx - 1] and is_green[cy, cx - 1]:
                bg[cy, cx - 1] = True; q.append((cy, cx - 1))
            if cx + 1 < w and not bg[cy, cx + 1] and is_green[cy, cx + 1]:
                bg[cy, cx + 1] = True; q.append((cy, cx + 1))

    # Fond vert enfermé par le sujet (creux d'un bras sur la hanche, entre les jambes) : une poche verte
    # assez grande et de la même couleur que le fond est du fond. Les reflets de lunettes ou d'yeux,
    # petits et d'une autre teinte, restent.
    try:
        from scipy import ndimage
        if bg.any():
            ref = np.median(arr[..., :3][bg], axis=0)
            lab2, n2 = ndimage.label(is_green & ~bg)
            if n2:
                idx = np.arange(1, n2 + 1)
                area = ndimage.sum(np.ones_like(lab2), lab2, index=idx)
                mean = np.stack([ndimage.mean(arr[..., c], lab2, index=idx) for c in range(3)], axis=1)
                close = np.linalg.norm(mean - ref, axis=1) < 45.0
                big = area >= max(64, h * w * 0.0004)
                pocket = np.zeros(n2 + 1, dtype=bool)
                pocket[1:] = close & big
                bg = bg | pocket[lab2]
    except Exception:
        pass

    # Adoucit 1 px de halo vert contigu au fond détouré sans toucher l'intérieur du sujet
    mask = np.where(bg, 0, 255).astype(np.uint8)
    eroded = np.array(Image.fromarray(mask).filter(ImageFilter.MinFilter(3)))
    final_a = np.where((greenness > threshold * 0.52) & (eroded == 0), 0, mask)

    # Despill vert sur les franges extérieures ET reflets verts de lunettes résiduels
    max_rb = np.maximum(r, b)
    g_despill = np.minimum(g, max_rb + 6.0)
    near_edge = (eroded == 0) & (final_a > 0) & (greenness > 8.0)
    lens_spill = (final_a > 0) & (greenness > 26.0)
    edge = near_edge | lens_spill
    g_out = np.where(edge, g * (1.0 - despill) + g_despill * despill, g)

    # Îlots opaques détachés du sujet (paillettes, poussière, bout de halo) : on ne garde que les
    # morceaux d'au moins 0,5 % du plus grand, pour ne jamais retirer un objet tenu à part.
    try:
        from scipy import ndimage
        lab, n = ndimage.label(final_a > 0)
        if n > 1:
            sizes = ndimage.sum(np.ones_like(lab), lab, index=np.arange(1, n + 1))
            keep = np.zeros(n + 1, dtype=bool)
            keep[1:] = sizes >= max(sizes.max() * 0.005, 24)
            final_a = np.where(keep[lab], final_a, 0)
    except Exception:
        pass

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


def _load_font(size: int, bold: bool = False):
    candidates = [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
        "/System/Library/Fonts/SFNS.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


def _extract_palette_from_image(im: Image.Image, n: int = 8):
    small = im.convert("RGBA").resize((64, 64), Image.LANCZOS)
    arr = np.array(small)
    vis = arr[arr[..., 3] > 180][..., :3]
    if len(vis) == 0:
        return ["#1c1c1f"] * n
    flat = Image.fromarray(vis.reshape(1, len(vis), 3), mode="RGB")
    q = flat.quantize(colors=min(n, len(vis)), method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette()[:n * 3]
    return [f"#{pal[i]:02x}{pal[i+1]:02x}{pal[i+2]:02x}" for i in range(0, len(pal), 3)]


def op_sheet_annotate(im: Image.Image, op: dict) -> Image.Image:
    """Habillage fiche de production : en-tête titre/style, repères horizontaux discrets et nuancier 8 couleurs HEX."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    header_h = max(46, int(h * 0.068))
    footer_h = max(58, int(h * 0.088))
    total_h = h + header_h + footer_h

    # Fond neutre studio sur la zone d'image si transparence
    canvas = Image.new("RGBA", (w, total_h), (28, 28, 31, 255))
    stage_bg = Image.new("RGBA", (w, h), (236, 234, 229, 255))
    stage = Image.alpha_composite(stage_bg, rgba)

    # Repères de proportions horizontaux discrets (sommet, épaules, taille, sol)
    draw_stage = ImageDraw.Draw(stage, "RGBA")
    guide_labels = [
        (0.08, "TÊTE"),
        (0.24, "ÉPAULES"),
        (0.50, "HANCHES"),
        (0.92, "SOL"),
    ]
    gfont = _load_font(max(11, int(w * 0.0085)), bold=True)
    for frac, lbl in guide_labels:
        gy = int(h * frac)
        draw_stage.line([(0, gy), (w, gy)], fill=(58, 75, 102, 75), width=max(1, h // 900))
        draw_stage.text((12, max(2, gy - max(14, int(w * 0.011)))), lbl, fill=(58, 75, 102, 165), font=gfont)

    canvas.paste(stage, (0, header_h))

    # Bandeau en-tête
    draw = ImageDraw.Draw(canvas, "RGBA")
    title = str(op.get("title") or "CHARACTER REFERENCE SHEET").upper()
    subtitle = str(op.get("subtitle") or f"mPIXELS · {w} × {h} px · MASTER HD")
    tfont = _load_font(max(14, int(header_h * 0.42)), bold=True)
    sfont = _load_font(max(11, int(header_h * 0.28)), bold=False)
    draw.rectangle([0, 0, w, header_h], fill=(24, 24, 28, 255))
    draw.rectangle([0, header_h - 2, w, header_h], fill=(232, 162, 87, 255))
    draw.text((18, int(header_h * 0.26)), title, fill=(245, 245, 247, 255), font=tfont)
    bbox = draw.textbbox((0, 0), subtitle, font=sfont)
    draw.text((w - (bbox[2] - bbox[0]) - 18, int(header_h * 0.34)), subtitle, fill=(152, 152, 159, 255), font=sfont)

    # Pied de planche : nuancier 8 couleurs dominantes + codes HEX
    y0 = header_h + h
    draw.rectangle([0, y0, w, total_h], fill=(24, 24, 28, 255))
    palette = _extract_palette_from_image(rgba, 8)
    pad_x = 18
    gap = 10
    n = max(1, len(palette))
    cell_w = max(56, (w - pad_x * 2 - gap * (n - 1)) // n)
    swatch_h = max(18, int(footer_h * 0.38))
    hfont = _load_font(max(10, int(footer_h * 0.23)), bold=True)
    for idx, hx in enumerate(palette):
        sx = pad_x + idx * (cell_w + gap)
        sy = y0 + int(footer_h * 0.16)
        rgb = hex_to_rgb(hx)
        draw.rounded_rectangle([sx, sy, sx + cell_w, sy + swatch_h], radius=5, fill=(*rgb, 255))
        draw.text((sx + 2, sy + swatch_h + 4), hx.upper(), fill=(210, 210, 216, 255), font=hfont)

    return canvas


def op_silhouette_check(im: Image.Image, op: dict) -> Image.Image:
    """Test de lisibilité de silhouette & valeurs N&B (classique en character design)."""
    rgba = im.convert("RGBA")
    arr = np.array(rgba).astype(np.float32)
    alpha = arr[..., 3]
    has_alpha = (alpha < 245).mean() > 0.08
    if has_alpha:
        # Silhouette pure anthracite sur fond studio clair
        fg = alpha > 120
        out = np.full_like(arr, [238, 236, 232, 255], dtype=np.uint8)
        out[fg] = [26, 28, 34, 255]
        return Image.fromarray(out, mode="RGBA")
    # Sinon : valeurs contrastées 3 niveaux (noir silhouette / gris moyen / fond clair)
    contrast = float(op.get("contrast", 1.45))
    gray = ImageEnhance.Contrast(rgba.convert("L")).enhance(contrast)
    g = np.array(gray)
    # Estime la luminosité de fond depuis les coins
    corners = np.concatenate([g[:8, :8].ravel(), g[:8, -8:].ravel(), g[-8:, :8].ravel(), g[-8:, -8:].ravel()])
    bg_lum = float(np.median(corners))
    diff = np.abs(g.astype(np.float32) - bg_lum)
    val = np.where(diff < 22, 238, np.where(g < 115, 24, 96)).astype(np.uint8)
    out = np.dstack([val, val, val, np.full_like(val, 255)])
    return Image.fromarray(out, mode="RGBA")


def op_lineart_extract(im: Image.Image, op: dict) -> Image.Image:
    """Extrait un trait/crayonné propre sur papier studio clair."""
    strength = float(op.get("edgeStrength", 1.25))
    rgba = im.convert("RGBA")
    gray = rgba.convert("L")
    blurred = gray.filter(ImageFilter.GaussianBlur(radius=1.6))
    g_arr = np.array(gray).astype(np.float32)
    b_arr = np.array(blurred).astype(np.float32)
    # Division type dodge pour isoler les traits fins
    ratio = np.clip((g_arr + 1.0) / (b_arr + 1.0), 0.0, 1.0)
    line = np.clip(255.0 - (1.0 - ratio) * 255.0 * strength * 4.2, 24, 252).astype(np.uint8)
    # Teinte papier studio légèrement chaude
    r = np.clip(line.astype(np.float32) * 0.99, 24, 248).astype(np.uint8)
    g = np.clip(line.astype(np.float32) * 0.98, 24, 245).astype(np.uint8)
    b = np.clip(line.astype(np.float32) * 0.95, 24, 238).astype(np.uint8)
    a = np.array(rgba.split()[3])
    return Image.fromarray(np.dstack([r, g, b, a]), mode="RGBA")


def assemble_character_sheet(views: list, out_png: str, out_pdf: str = "", title: str = "CHARACTER SHEET", subtitle: str = "", width: int = 2048, height: int = 1152):
    """Assemble des vues séparées (Face, 3/4, Profil, Dos, Expressions) en une planche Master HD + PDF multi-pages."""
    valid = [v for v in views if os.path.exists(v.get("path", ""))]
    if not valid:
        raise RuntimeError("Aucune vue valide à assembler")

    canvas = Image.new("RGBA", (width, height), (236, 234, 229, 255))
    draw = ImageDraw.Draw(canvas, "RGBA")

    pad = 28
    gap = 18
    label_h = 30
    n = len(valid)
    cell_w = (width - pad * 2 - gap * (n - 1)) // n
    cell_h = height - pad * 2 - label_h

    lfont = _load_font(15, bold=True)
    loaded_pages = []

    for idx, item in enumerate(valid):
        v_im = Image.open(item["path"]).convert("RGBA")
        loaded_pages.append((item.get("label", f"Vue {idx + 1}"), v_im))
        x = pad + idx * (cell_w + gap)
        y = pad
        # Carte de vue propre
        draw.rounded_rectangle([x, y, x + cell_w, y + cell_h + label_h], radius=12, fill=(246, 244, 239, 255), outline=(205, 200, 192, 255), width=1)
        # Fit proportionnel dans la case
        vw, vh = v_im.size
        scale = min((cell_w - 16) / float(vw), (cell_h - 16) / float(vh))
        nw, nh = max(1, int(vw * scale)), max(1, int(vh * scale))
        resized = v_im.resize((nw, nh), Image.LANCZOS)
        px = x + (cell_w - nw) // 2
        py = y + (cell_h - nh) // 2
        canvas.alpha_composite(resized, (px, py))
        lbl = str(item.get("label", "")).upper()
        bbox = draw.textbbox((0, 0), lbl, font=lfont)
        draw.text((x + (cell_w - (bbox[2] - bbox[0])) // 2, y + cell_h + 6), lbl, fill=(58, 75, 102, 255), font=lfont)

    annotated = op_sheet_annotate(canvas, {"title": title, "subtitle": subtitle or f"mPIXELS · MODE PRODUCTION · {n} VUES"})
    annotated.save(out_png, optimize=True)

    if out_pdf:
        export_sheet_pdf(out_png, out_pdf, extra_paths=[v["path"] for v in valid], title=title)


def export_sheet_pdf(main_png: str, out_pdf: str, extra_paths: list = None, title: str = "CHARACTER SHEET"):
    """Exporte une fiche personnage en PDF haute définition (1 page ou multi-pages si vues séparées)."""
    pages = []
    main_im = Image.open(main_png).convert("RGBA")
    bg = Image.new("RGBA", main_im.size, (240, 238, 233, 255))
    pages.append(Image.alpha_composite(bg, main_im).convert("RGB"))

    for ep in (extra_paths or []):
        if os.path.exists(ep) and os.path.abspath(ep) != os.path.abspath(main_png):
            im = Image.open(ep).convert("RGBA")
            ebg = Image.new("RGBA", im.size, (240, 238, 233, 255))
            pages.append(Image.alpha_composite(ebg, im).convert("RGB"))

    if len(pages) == 1:
        pages[0].save(out_pdf, "PDF", resolution=150.0)
    else:
        pages[0].save(out_pdf, "PDF", resolution=150.0, save_all=True, append_images=pages[1:])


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
    "sheet_annotate": op_sheet_annotate,
    "silhouette_check": op_silhouette_check,
    "lineart_extract": op_lineart_extract,
}


def birefnet_alpha(im: Image.Image, model_path: str) -> Image.Image:
    """Détourage alpha avancé via BiRefNet ONNX (réutilise ~/Modèles IA/BiRefNet/model_fp16.onnx si onnxruntime est présent)."""
    if not model_path or not os.path.exists(model_path):
        return im
    try:
        import onnxruntime as ort
    except Exception:
        return im
    rgba = im.convert("RGBA")
    orig_w, orig_h = rgba.size
    rgb = rgba.convert("RGB").resize((1024, 1024), Image.LANCZOS)
    arr = np.array(rgb, dtype=np.float32) / 255.0
    mean = np.array([0.485, 0.456, 0.406], dtype=np.float32)
    std = np.array([0.229, 0.224, 0.225], dtype=np.float32)
    arr = ((arr - mean) / std).transpose(2, 0, 1)[None, ...]
    sess = ort.InferenceSession(model_path, providers=["CoreMLExecutionProvider", "CPUExecutionProvider"])
    inp = sess.get_inputs()[0]
    if "float16" in inp.type:
        arr = arr.astype(np.float16)
    pred = sess.run(None, {inp.name: arr})[-1]
    mask = pred.astype(np.float32).squeeze()
    mask = 1.0 / (1.0 + np.exp(-np.clip(mask, -20.0, 20.0)))
    mask_u8 = np.clip(mask * 255.0, 0, 255).astype(np.uint8)
    alpha = Image.fromarray(mask_u8, mode="L").resize((orig_w, orig_h), Image.LANCZOS)
    out = rgba.copy()
    out.putalpha(alpha)
    return out


def apply_pipeline(src_path: str, out_path: str, ops: list, width: int = 0, height: int = 0, bg: str = "transparent", fmt: str = "png-rgba", birefnet_path: str = ""):
    im = Image.open(src_path).convert("RGBA")

    # Image déjà détourée (alpha réel) : on ne relance ni chroma ni BiRefNet.
    already_cut = (np.array(im.getchannel("A")) < 250).mean() > 0.05
    if bg == "transparent" and not already_cut:
        # Si l'image a un fond vert chroma, utiliser chroma_key_despill (flood-fill bord) ; sinon BiRefNet ONNX.
        arr = np.array(im).astype(np.float32)
        greenness = arr[..., 1] - np.maximum(arr[..., 0], arr[..., 2])
        has_chroma_green = (greenness > 30.0).mean() > 0.10
        if has_chroma_green:
            im = chroma_key_despill(im)
        elif birefnet_path and os.path.exists(birefnet_path):
            im = birefnet_alpha(im, birefnet_path)
        else:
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

    if bg == "none":
        im.convert("RGB").save(out_path, optimize=True)
    elif bg == "chroma-green" or fmt == "png-chroma-green":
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
    pf.add_argument("--birefnet", default="")

    pp = sub.add_parser("palette")
    pp.add_argument("--in", dest="src", required=True)
    pp.add_argument("--count", type=int, default=8)

    pa = sub.add_parser("assemble-sheet")
    pa.add_argument("--views", required=True, help="JSON list of {label, path}")
    pa.add_argument("--out", required=True)
    pa.add_argument("--pdf", default="")
    pa.add_argument("--title", default="CHARACTER SHEET")
    pa.add_argument("--subtitle", default="")
    pa.add_argument("--width", type=int, default=2048)
    pa.add_argument("--height", type=int, default=1152)

    ppdf = sub.add_parser("export-pdf")
    ppdf.add_argument("--in", dest="src", required=True)
    ppdf.add_argument("--out", dest="dst", required=True)
    ppdf.add_argument("--extras", default="[]")
    ppdf.add_argument("--title", default="CHARACTER SHEET")

    args = p.parse_args()
    if args.cmd == "process":
        ops = json.loads(args.ops)
        apply_pipeline(args.src, args.dst, ops, args.width, args.height, args.bg, args.format, args.birefnet)
        print(json.dumps({"ok": True, "out": args.dst}))
    elif args.cmd == "palette":
        print(json.dumps({"palette": extract_palette(args.src, args.count)}))
    elif args.cmd == "assemble-sheet":
        views = json.loads(args.views)
        assemble_character_sheet(views, args.out, args.pdf, args.title, args.subtitle, args.width, args.height)
        print(json.dumps({"ok": True, "out": args.out, "pdf": args.pdf}))
    elif args.cmd == "export-pdf":
        extras = json.loads(args.extras)
        export_sheet_pdf(args.src, args.dst, extras, args.title)
        print(json.dumps({"ok": True, "out": args.dst}))


if __name__ == "__main__":
    main()
