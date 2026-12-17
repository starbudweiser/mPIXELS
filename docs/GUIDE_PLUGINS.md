# Philosophie et guide des plugins de rendu (`.mpixelsmod`)

Ce guide détaille le fonctionnement du système de modules de **mPIXELS** et explique comment créer, tester et distribuer un nouveau plugin de rendu d'assets.

---

## 1. Principe fondamental : un atelier unique, des métiers autonomes

Dans beaucoup d'outils graphiques, chaque nouveau style ajoute son propre écran, ses menus et ses raccourcis. L'interface finit par devenir opaque pour les utilisateurs non spécialistes.

mPIXELS adopte l'approche inverse :

1. **L'hôte (mPIXELS) gère tout ce qui est commun** : les 4 étapes guidées, la zone de description agrandissable, les images d'inspiration, la Bible de projet, la file `calcul-lourd`, les clés Cloud du Trousseau, la planche de variantes, l'historique des Masters HD et l'exposition MCP / CLI.
2. **Le plugin (`.mpixelsmod`) n'apporte que ce qui distingue son style de rendu** :
   - la traduction d'une demande en français courant vers un prompt calibré Master HD ;
   - les filtres de finition ou de dégradation temps réel non destructifs ;
   - les aides visuelles de prévisualisation (grille pixel, grille isométrique 2:1, pose sur décor) ;
   - les formats d'export natifs (PNG transparent, PNG indexé, fond vert chroma, SVG vectoriel).

Chaque nouveau plugin hérite aussitôt des quatre langues de l'application, du thème sombre et clair sable, du rayon d'arrondis choisi dans les Préférences, de l'historique et du pilotage par agent MCP.

---

## 2. Découplage entre Plugin de rendu et Moteur IA

Un plugin ne contient pas de modèle IA lourd et ne se limite pas à un fournisseur unique. Il déclare une liste de moteurs compatibles par ordre de préférence :

```text
Utilisateur (ou Agent MCP)
        │
        ▼
[ Plugin de rendu (.mpixelsmod) ]
  ├── PromptComposer (adapte la demande selon le moteur actif)
  ├── FilterPipeline (filtres temps réel non destructifs sur le Master HD)
  └── Exporters (PNG RGBA, PNG indexé, PNG chroma vert, SVG)
        │
        ▼
[ Sélecteur de Backend mPIXELS ]
  ├── Local autonome (flux-image / MLX / modèles téléchargés)
  ├── Services Cloud (Gemini · OpenAI · Fal.ai)
  └── Agent / CLI externe
```

Conséquence pratique : un utilisateur peut travailler gratuitement en local avec FLUX 3 Klein sur son Mac, puis basculer ponctuellement sur Gemini Cloud pour un lot particulier, sans changer de plugin ni de recette.

---

## 3. Anatomie d'un paquet `.mpixelsmod`

Un plugin est un dossier (ou une archive zip renommée `.mpixelsmod`) placé dans :

- `mPIXELS.app/Contents/Resources/Modules/<id>/` (plugins livrés avec l'application) ;
- `~/Library/Application Support/mPIXELS/Modules/<id>/` (plugins installés par l'utilisateur).

```text
mon-style.mpixelsmod/
  module.json              # Déclaration complète du plugin (contrat)
  icon.svg                 # Pictogramme vectoriel monochrome (16×16)
  prompts/
    default.txt            # Gabarit de prompt Master HD
    library.json           # Bibliothèque de prompts (facultatif)
    thumbs/<id>.jpg        # Vignettes de la galerie (facultatif)
    flux-local.txt         # Surcharge optionnelle pour FLUX local
    cloud-gemini.txt       # Surcharge optionnelle pour Gemini
  palettes/                # Palettes maîtresses optionnelles (.json / .gpl)
  filters/
    pipeline.json          # Chaîne déclarative de filtres non destructifs
  lang/
    fr.json                # Libellés localisés (fr, en, es, it)
    en.json
    es.json
    it.json
```

---

## 4. Exemple complet de manifeste (`module.json`)

```json
{
  "schemaVersion": 1,
  "id": "pixel-art-90s",
  "version": "1.0.0",
  "accentToken": "amber",
  "nameKey": "module.name",
  "summaryKey": "module.summary",
  "assetTypes": ["decor", "sprite", "object", "portrait"],
  "resolutions": [512, 1024, 2048],
  "decorRatios": ["4:3", "16:9"],
  "backgrounds": ["transparent", "chroma-green"],
  "chromaHex": "#22B562",
  "previewOverlay": "pixel-grid",
  "compatibleBackends": [
    "local-flux-cli",
    "local-mlx",
    "cloud-gemini",
    "cloud-openai",
    "cloud-fal"
  ],
  "filters": [
    {
      "id": "hd",
      "labelKey": "filter.hd",
      "operations": []
    },
    {
      "id": "svga",
      "labelKey": "filter.svga",
      "operations": [
        { "type": "pixelate", "targetLongEdge": 128 },
        { "type": "quantize", "colors": 64, "dither": "none" }
      ]
    },
    {
      "id": "vga",
      "labelKey": "filter.vga",
      "operations": [
        { "type": "pixelate", "targetLongEdge": 80 },
        { "type": "quantize", "colors": 32, "dither": "bayer2" }
      ]
    },
    {
      "id": "oldie",
      "labelKey": "filter.oldie",
      "operations": [
        { "type": "pixelate", "targetLongEdge": 48 },
        { "type": "quantize", "colors": 16, "dither": "bayer4" }
      ]
    }
  ],
  "exports": ["png-rgba", "png-indexed", "png-chroma-green"]
}
```

---

## 5. Opérations de filtres standard fournies par le moteur hôte

Pour garantir la sécurité (aucun code arbitraire exécuté lors de l'import d'un plugin) et la fluidité temps réel, les plugins composent leurs filtres à partir des primitives natives fournies par mPIXELS :

| Primitive | Paramètres principaux | Plugins qui l'utilisent |
|---|---|---|
| `chroma_key_despill` | `chromaHex`, `threshold`, `despillStrength` | Tous les plugins (détourage alpha natif) |
| `pixelate` | `targetLongEdge`, `snapGrid` | Pixel Art 90–2000, Isométrique 2.5D |
| `quantize` | `colors`, `paletteFile`, `dither` (`none`, `bayer2`, `bayer4`, `floyd`) | Pixel Art 90–2000, Vecteur plat, Isométrique 2.5D |
| `pixel_outline` | `thickness`, `colorHex`, `selective` | Pixel Art 90–2000, Ligne claire |
| `ink_enhance` | `edgeStrength`, `flatness`, `blackCrush` | Ligne claire & BD, Comics US moderne |
| `halftone_screen` | `dotSize`, `angle`, `opacity`, `style` (`bd`, `benday`) | Ligne claire & BD, Comics US moderne |
| `bw_comic_ink` | `threshold`, `contrast` | Comics US moderne |
| `paper_grain` | `texture` (`canvas`, `newsprint`, `film90s`), `amount` | Ligne claire & BD, Peinture matte 90s |
| `gouache_smooth` | `radius`, `levels` | Peinture matte 90s |
| `vectorize_svg` | `maxColors`, `simplify`, `minArea` | Vecteur plat & Icônes |

---

## 6. Cycle de vie d'une génération dans un plugin

1. **Préparation** : le plugin assemble les références épinglées de la Bible du projet, les références du lot, l'asset `like_asset` éventuel et le gabarit de prompt correspondant au backend choisi.
2. **Génération Master HD** : le moteur IA exécute `N` variantes (graines distinctes) via `calcul-lourd` en local ou via le backend Cloud.
3. **Normalisation & détourage** : si le mode `Transparent (PNG)` est actif, mPIXELS exécute `chroma_key_despill` (ou BiRefNet s'il est installé) et sauvegarde à la fois `vX_master.png` et `vX_alpha.png`.
4. **Rendu temps réel** : le changement de filtre dans la barre supérieure recalcule l'affichage en mémoire sur `vX_alpha.png` (ou `vX_master.png` pour les décors et fonds verts) sans toucher aux fichiers d'origine.
5. **Export & passerelle** : l'export produit le fichier final à la résolution demandée (`512`, `1024`, `2048` ou sur mesure) dans le format choisi, et la proposition peut être transférée directement vers un autre plugin.

---

## 7. Bibliothèque de prompts (`prompts/library.json`)

Un tableau par type d'asset (`decor`, `sprite`, `object`, `portrait`). `ref` vaut `photo` quand l'idée s'appuie sur une image de l'utilisateur, `none` sinon.

```json
{"portrait": [{"id": "portrait-heros", "ref": "photo",
  "title": {"fr": "", "en": "", "es": "", "it": ""},
  "desc": {"fr": "", "en": "", "es": "", "it": ""},
  "prompt": {"fr": "", "en": "", "es": "", "it": ""}}]}
```

Un style créé dans le Laboratoire reçoit une copie de la bibliothèque du module Peinture matte.
