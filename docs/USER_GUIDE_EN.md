# mPIXELS: user guide

Version 1.3.6 · macOS 15 or later (Apple Silicon) · DESKTOP MAC TOOLKIT

## 1. Overview

mPIXELS makes game, comic and interface art from an idea or a photo. Eight render modules share one workflow, and the computing can run on your Mac, in a cloud service or through an agent.

## 2. Install and first launch

1. Download the latest release archive from `github.com/starbudweiser/mPIXELS`, then put `mPIXELS.app` in your Applications folder.
2. On first launch, the Mac audit detects the hardware, local tools, cached models and compatible agents. It changes no file.
3. If models are missing, download them from Settings. The transfer keeps going if you close the window, and every file is checked before use.

You can open the audit again with "Mac Audit..." in the menu bar menu.

## 3. The two interfaces

The switch at the top right moves between Leisure and Expert.

### Leisure (default)

**Prism**

1. Choose Character, Object or Place.
2. Drop an image or describe your idea.
3. Spin the wheel of styles.
4. Hold "Forge": the longer you hold, the more variants you get (1 to 4).

**Troupe**

An approved character can be drawn in eight poses, cut out on a transparent background. Click a pose to put it on the sheet, then export the sheet with its JSON layout.

### Expert

1. **What to create?** Pick the module, then Scene, Character, Object or Portrait. A saved preset can fill everything in.
2. **Describe your idea.** "Expand" gives you more room.
3. **Reference images.** Add files, drag them onto the left column, or copy one of your own creations.
4. **Output format.** 512, 1024 or 2048 px, transparent or green screen. Scenes come in 4:3 or 16:9.

Then run 2 to 8 proposals. Above them, the module's filters apply live. A double-click opens a proposal in single view.

Actions on the chosen proposal: finish in HD, ask for variants, send it "To another style...", draw a pose sheet, export.

During a local render, the waiting area shows particles, the Casse-Pixels mini game or the progress, as you prefer.

### Adventure view

Another view of the studio: a style wall to explore, then a sentence to complete ("I want... in the style... from...") to compose.

## 4. Modules

| Module | Use | Output |
|---|---|---|
| Pixel Art 90–2000 | adventure games, sprites, portraits, scenes | transparent, indexed or green-screen PNG |
| Character Sheet | reference sheet (views, expressions, outfits) | PNG, PDF |
| Ligne claire and comics | dialogue portraits, illustrations | transparent or green-screen PNG |
| Flat vector and icons | icons, badges, pictograms | SVG, PNG |
| Isometric 2.5D | buildings, tiles, props in 2:1 projection | transparent or green-screen PNG |
| 90s matte painting | painted scenes | PNG |
| Modern US comics | characters, covers | transparent or green-screen PNG |
| Cartoon | from the 1930s to TV series | transparent or green-screen PNG |

Each module has art schools with thumbnails, more than 90 in all. With a style and an image, the app reads the subject and draws it again.

### Character sheet

Fast mode makes the sheet in one go. Production mode draws five views and locks Profile, Back and Expressions to the front view. You can pin the sheet to the Bible and export it as a PDF.

## 5. Ready ideas

384 prompts, 12 per module and kind of image, in four languages. Six start from an image you provide and six stand on their own. Three ideas and a random pick sit under the prompt field; the gallery shows them all. Click to read a prompt, double-click to use it.

## 6. Lab: learn a style

1. Drop 1 to 12 examples, plus your own image if you like.
2. "Read the examples" writes a style description that you can edit. Reading happens on your Mac or with Claude Code; in that case the examples are sent to Anthropic.
3. "Try it" applies the style to your image.
4. "Save as a style" adds a module.

To write a module by hand, see [GUIDE_PLUGINS.md](GUIDE_PLUGINS.md) (in French).

## 7. History and project Bible

- History keeps every batch with its HD masters. One click reloads it with no new render.
- The Bible holds pinned references, added to every generation in the project, and the export folder.
- A preset saves module, size, background, filter and options.

## 8. Engines

- **Local**: Z-Image Turbo and FIBO Edit for quick previews, FLUX 3 Klein for HD finishing. One heavy job at a time; "Cancel" stops it.
- **Cloud** (optional): Gemini, OpenAI, Fal.ai. Keys stay in the macOS Keychain, and you confirm an estimated cost before each batch.
- **Agent or CLI**: your own command, run without a shell.

## 9. Settings

- Dark, Sand Light or Auto theme, and corner radius.
- Presence in the menu bar, the Dock or both.
- Language: French, English, Spanish, Italian or the system language.
- Updates: checked every hour, installed only once the signature and Gatekeeper approve them, never during a generation.

## 10. Agents: MCP and `mpixels-cli`

`mpixels-cli mcp` starts the MCP server. `mpixels-cli help` lists every option.

```bash
mpixels-cli generate --module pixel-art-90s --type portrait --ref face.png --variants 4
mpixels-cli export --batch lot_012 --variant B --filter era --out assets/portrait.png
```

`generate` returns quick drafts; `finalize` redraws them in HD. MCP tools only write images, in your home folder or on an external drive. The full list is in [DOCUMENTATION.md](DOCUMENTATION.md) (in French).

## 11. Limits and licenses

- Pose consistency is not guaranteed: a detail can switch sides, and a pose can stay close to the starting image. "Redraw" starts the series again.
- Models keep their own licenses. FIBO (CC BY-NC) is non-commercial only and can be turned off in Settings.
- mPIXELS is released under the MIT license, without warranty.
