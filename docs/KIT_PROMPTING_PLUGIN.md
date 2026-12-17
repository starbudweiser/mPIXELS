# Kit de prompting — Créer un plugin `.mpixelsmod` avec un agent IA

Ce kit permet à tout utilisateur de **mPIXELS** de demander à son agent IA (Claude Code, Antigravity, Gemini, Cursor ou Codex) de concevoir, traduire, valider et installer un plugin de rendu au format `.mpixelsmod`.

---

## Mode d'emploi en 3 étapes

1. Copiez le **Prompt Maître** ci-dessous et collez-le dans votre agent IA.
2. Remplissez uniquement les **4 lignes du bloc `[VOTRE STYLE]`** tout en haut du prompt.
3. Laissez l'agent créer le dossier dans `~/Library/Application Support/mPIXELS/Modules/<id>/`, exécuter `mpixels-cli modules validate` et vérifier le paquet. Ouvrez ensuite **mPIXELS → + Style** : votre plugin apparaît aussitôt.

---

## Prompt Maître (prêt à copier-coller)

```markdown
[VOTRE STYLE]
- Nom du style voulu : <ex. Aquarelle livre jeunesse>
- Identifiant technique (minuscules et tirets) : <ex. aquarelle-jeunesse>
- Rendu Master HD attendu : <ex. aquarelle chaude à la main, traits crayon fins, papier texturé léger, couleurs douces>
- 3 filtres temps réel en plus du Master HD : <ex. Crayon fin, Grain papier fort, Sépia doux>

---

[CONSIGNE POUR L'AGENT]
Crée un plugin complet au format `.mpixelsmod` pour l'application macOS **mPIXELS**.

1. Emplacement de sortie :
   `~/Library/Application Support/mPIXELS/Modules/<id>/`

2. Arborescence obligatoire :
   - `module.json`
   - `icon.svg` (pictogramme vectoriel 16×16 au trait `stroke="currentColor"`, `stroke-width="1.6"`, `fill="none"`)
   - `prompts/default.txt` (gabarit de prompt Master HD en anglais pour le générateur d'images)
   - `lang/fr.json`, `lang/en.json`, `lang/es.json`, `lang/it.json` (tous les 4 avec exactement les mêmes clés)
   - `prompts/library.json` (12 idées par type d'asset, 6 avec `"ref": "photo"` et 6 avec `"ref": "none"`, champs `id`, `title`, `desc`, `prompt` en 4 langues)

3. Règles strictes pour `module.json` (`schemaVersion: 1`) :
   - Champs obligatoires : `schemaVersion` (1), `id`, `version` ("1.0.0"), `symbol` (nom SF Symbol valide), `colorHex` (pastille pastel lisible), `inkHex` (encre foncée contrastée), `nameKey` ("module.name"), `shortNameKey` ("module.short"), `summaryKey` ("module.summary"), `assetTypes` (["decor", "sprite", "object", "portrait"]), `resolutions` ([512, 1024, 2048]), `decorRatios` (["4:3", "16:9"]), `backgrounds` (["transparent", "chroma-green"]), `chromaHex` ("#22B562"), `previewOverlay` ("none", "pixel-grid" ou "iso-grid"), `compatibleBackends` (["local-flux-cli", "local-mlx", "cloud-gemini", "cloud-openai", "cloud-fal", "external-agent"]), `filters` (4 objets : le premier a `"id": "hd"` et `"operations": []`), `exports` (parmi "png-rgba", "png-indexed", "png-chroma-green", "svg").
   - Aucun code exécutable dans le plugin : les filtres utilisent exclusivement les primitives natives ci-dessous.

4. Primitives de filtres natives autorisées dans `operations` :
   - `{"type": "pixelate", "targetLongEdge": 48..256}`
   - `{"type": "quantize", "colors": 2..256, "dither": "none"|"bayer2"|"bayer4"|"floyd"}`
   - `{"type": "pixel_outline", "colorHex": "#1c0f16"}`
   - `{"type": "ink_enhance", "edgeStrength": 0.1..1.0, "blackCrush": 0.0..0.4}`
   - `{"type": "halftone_screen", "dotSize": 3..10, "opacity": 0.1..0.5, "style": "bd"|"benday"}`
   - `{"type": "bw_comic_ink", "contrast": 1.0..1.8}`
   - `{"type": "gouache_smooth", "radius": 1..4}`
   - `{"type": "paper_grain", "texture": "canvas"|"newsprint"|"film90s", "amount": 6..24}`
   - `{"type": "monochrome", "tintHex": "#e8a257"}`

5. Règles pour `prompts/default.txt` :
   - Toujours viser un rendu Master HD très propre et détaillé comme qualité minimale.
   - Inclure exactement les trois balises de substitution en fin de gabarit :
     `{asset_context} {background_clause} Subject: {prompt}`

6. Règles pour `lang/{fr,en,es,it}.json` :
   - Rédiger d'abord `fr.json`, puis traduire fidèlement en `en.json`, `es.json` et `it.json`.
   - Clés requises : `module.name`, `module.short` (court, <= 16 caractères), `module.summary` (1 phrase claire), et toutes les clés `labelKey` déclarées dans `filters`.

7. Validation obligatoire avant de terminer :
   - Si `mpixels-cli` est installé, exécute :
     `mpixels-cli modules validate "$HOME/Library/Application Support/mPIXELS/Modules/<id>"`
   - Vérifie que `valid` vaut `true` et `errors` est vide, puis résume les fichiers créés.
```

---

## 5 exemples de briefs prêts à coller dans `[VOTRE STYLE]`

### 1. Manga Shōnen (noir et blanc + trames)
```text
- Nom du style voulu : Manga Shōnen
- Identifiant technique : manga-shonen
- Rendu Master HD attendu : dessin manga japonais contemporain, traits de plume G-Pen nets, lignes de vitesse discrètes, trames fines et haut contraste
- 3 filtres temps réel en plus du Master HD : Encre forte, Trame Manga, Noir & Blanc pur
```

### 2. Aquarelle livre jeunesse
```text
- Nom du style voulu : Aquarelle jeunesse
- Identifiant technique : aquarelle-jeunesse
- Rendu Master HD attendu : illustration à l'aquarelle traditionnelle, contours crayon graphite doux, lavis chauds et lumineux, grain papier coton
- 3 filtres temps réel en plus du Master HD : Lavis gouache, Papier coton, Sépia doux
```

### 3. Blueprint / Schéma technique industriel
```text
- Nom du style voulu : Blueprint technique
- Identifiant technique : blueprint-tech
- Rendu Master HD attendu : dessin technique d'ingénierie, vue éclatée ou orthographique nette, lignes précises, cotes visuelles sans texte lisible, esthétique bleu cyan et blanc
- 3 filtres temps réel en plus du Master HD : Trait renforcé, Bleu cyan monochrome, Papier plan
```

### 4. Art Déco / Affiche rétro 1930
```text
- Nom du style voulu : Affiche Art Déco
- Identifiant technique : art-deco-1930
- Rendu Master HD attendu : illustration géométrique Art Déco années 1930, formes stylisées symétriques, éclairages dorés dramatiques, aplats riches et contrastés
- 3 filtres temps réel en plus du Master HD : Aplats 12 couleurs, Grain affiche, Or monochrome
```

### 5. Gravure ancienne / Bestiaire médiéval
```text
- Nom du style voulu : Gravure médiévale
- Identifiant technique : gravure-medievale
- Rendu Master HD attendu : gravure sur bois et taille-douce médiévale, hachures fines régulières, encre sépia foncée sur teintes parcheminées
- 3 filtres temps réel en plus du Master HD : Taille-douce forte, Parchemin ancien, Encre noire pure
```

---

## Prompt de retouche ou d'amélioration d'un plugin existant

```markdown
Ouvre le plugin mPIXELS situé dans :
`~/Library/Application Support/mPIXELS/Modules/<id>/`

Modifications souhaitées :
- <ex. Rendre le filtre "Trame Manga" plus léger (opacity 0.20) et ajouter l'export SVG>
- <ex. Renforcer le contraste du prompt Master HD dans prompts/default.txt>

Respecte le schéma `module.json` v1, garde les 4 fichiers de langue (`fr`, `en`, `es`, `it`) parfaitement synchronisés, puis vérifie le paquet avec `mpixels-cli modules validate`.
```
