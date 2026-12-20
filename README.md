# mPIXELS

Modular macOS studio for creating graphic assets locally, in the cloud, or via MCP agents. Part of the **DESKTOP MAC TOOLKIT**.

## About

- **Authors:** Starbudweiser & Gemini (Google), with Claude Code (Anthropic)
- **License:** MIT. © 2026 Starbudweiser.
- **Disclaimer:** Provided as is, without warranty.
- **In-app info:** Available from the menu bar under *About mPIXELS*.

## Included Render Plugins (`.mpixelsmod`)

1. **Pixel Art 90–2000** (`pixel-art-90s`): Master HD generation with real-time SVGA 98, VGA 92, and 8-bit retro filters, native PNG transparency (chroma despill) or `#22B562` green screen, 4:3 and 16:9 scene ratios.
2. **Fiche Personnage / Character Sheet** (`fiche-personnage`): Production character reference sheets for film, video, and games (Master Sheet, 360° Turnaround, Expressions ×6, Outfits & Props), Fast or Production 5-view locked mode, Photoreal Cinema / 3D / Concept / Comic styles, direct cross-plugin style variations, annotated HEX/proportion sheet, B&W silhouette check, lineart, Bible pinning, and PDF export.
3. **Ligne claire & BD** (`ligne-claire`): Uniform black ink linework, flat matte shading, real-time comic halftone and newsprint filters.
4. **Vecteur plat & Icônes** (`vecteur-plat`): Flat geometric fills, live color simplification, and native `.SVG` vector export.
5. **Isométrique 2.5D** (`isometrique-25d`): 2:1 orthographic projection with overlay isometric grid and retro/tactical filters.
6. **Peinture matte 90s** (`peinture-matte-90s`): Classic PC adventure hand-painted look with gouache, canvas grain, and 90s film filters.
7. **Comics US moderne** (`comics-moderne`): Dynamic ink linework with bold shadows, Ben-Day halftone, and high-contrast B&W ink filters.

8. **Dessin animé** (`dessin-anime`): animation styles from 1930s rubber hose to modern TV series.

## Key Capabilities

- **Two interfaces:** *Leisure* (default) puts one image, a wheel of art styles and a hold-to-forge button on screen; *Expert* keeps every studio setting. Switch from the title bar or the preferences.
- **More than 90 art schools across the plugins**, with a redraw mode that reads your image and draws the subject again in the chosen style.
- **Pose sheets:** validate a character, get it in several poses cut out on a transparent background, and export a sprite sheet with its JSON layout.
- **Prompt library:** 384 ready-made prompts in four languages (12 per style and asset type, with or without your own image), as a gallery of thumbnails or a short list under the prompt field.
- **Style lab:** drop 1 to 12 examples, have the style read on your Mac (or by Claude Code), try it on your own image and save it as a new render module.
- **4-step guided workflow** shared by every plugin (`512`, `1024`, `2048` resolutions, expandable prompt, project style Bible, named presets, visual Master HD history, 2×2 comparison grid and full-frame single view).
- **Host Audit** on first launch: detects Apple Silicon hardware, local tools (`flux-image`, `calcul-lourd`, Python/Pillow), cached AI models, and compatible MCP agents (Claude Code, Antigravity).
- **Separated Local / Cloud / Agent engine settings**: run locally for free with Apple Silicon models, connect Cloud providers (Gemini, OpenAI, Fal.ai) with macOS Keychain storage and upfront cost estimates, or wire a custom CLI / MCP agent.
- **MCP Server & CLI (`mpixels-cli`)** for direct agent and script automation, synchronized live with the app history. MCP tools only write image files, inside your home folder or on an external drive.
- **Reliable local runs:** one FLUX model load per batch, verified model downloads (SHA-256) that keep going when Settings is closed, a Cancel button that really stops the job, and signed, Gatekeeper-checked automatic updates.
- **Flat Round Soft UI**: adjustable corner radius (`0–24 px`), amber accent (`#e8a257`), Dark and Sand Light themes, color menu bar icon / Dock / Both, four languages (French, English, Spanish, Italian).

## Documentation

- [Documentation complète (Markdown)](docs/DOCUMENTATION.md)
- [Guide des plugins `.mpixelsmod`](docs/GUIDE_PLUGINS.md)
- [Kit de prompting pour créer un plugin avec un agent IA](docs/KIT_PROMPTING_PLUGIN.md)
- [Architecture](ARCHITECTURE.md)
- [Guide de l'utilisateur / User guide (PDF, FR-EN)](docs/pdf/mPIXELS-guide-FR-EN.pdf)
- [Créer un style / Making a style (PDF, FR-EN)](docs/pdf/mPIXELS-plugins-FR-EN.pdf)

## Build

```zsh
# Development build (isolated bundle ID fr.stephan.mpixels.dev and clean data folder)
DEV=1 ./build_app.sh

# Local build and installation into ~/Applications/Applications Personnelles
./build_app.sh
```

## Support / Soutenir

If this project is useful to you, you can support ongoing development on [GitHub Sponsors](https://github.com/sponsors/starbudweiser).
