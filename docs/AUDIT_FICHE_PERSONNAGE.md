# Audit des écoles graphiques : module Fiche personnage

Périmètre : styles de planches de référence de personnage (animation 2D et 3D, jeu vidéo, cinéma, manga, BD). L'école fixe la technique ; la disposition (rotation, expressions, costumes) reste pilotée par le type d'asset.

## Synthèse par famille

### Animation 2D

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `modele-crayon-classique` | Feuille modèle au crayon, animation classique | 1930 à aujourd'hui | Crayon de construction (bleu puis graphite), sphères et axes, papier crème, peu de couleur |
| `settei-anime` | Settei d'animation japonaise | 1970 à aujourd'hui | Trait fin régulier, aplats, ombre dure à un ton, nuancier |
| `rubber-hose-1930` | Cartoon élastique années 30 | 1920-1935 ; reprise en 2017 | Membres tuyaux, yeux en secteurs, gants, encre épaisse, papier jauni |
| `modernisme-ligne-plate` | Design moderniste en aplats | 1945-1965 | Formes géométriques, anatomie abstraite, trait décalé de l'aplat |
| `cartoon-tv-geometrique` | Cartoon TV géométrique | 1995-2015 | Contour épais uniforme, formes primaires, aplats sans ombre |

### 3D et volume

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `cg-stylise-long-metrage` | Personnage 3D stylisé de long métrage | 2000 à aujourd'hui | Peau translucide, grands yeux brillants, cheveux et tissus détaillés, éclairage studio |
| `asset-jeu-pbr` | Asset de jeu réaliste, pose neutre | 2010 à aujourd'hui | A-pose, éclairage plat, matériaux PBR, vue sans déformation |
| `maquette-sculptee-argile` | Maquette sculptée en argile grise | 1937 à aujourd'hui | Matière monochrome, volumes, marques d'outil, socle |
| `marionnette-stop-motion` | Marionnette de stop motion | 1990 à aujourd'hui | Matières réelles miniatures, coutures, visages à pièces interchangeables, macro |

### Jeu vidéo

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `rpg-japonais-aquarelle` | Design de RPG japonais, encre et aquarelle | 1987 à aujourd'hui | Traits très fins sinueux, lavis pâles, figures allongées, ornements |
| `combat-arcade-encrage` | Illustration de jeu de combat arcade | 1990-2005 | Encrage à épaisseur variable, anatomie exagérée, ombres marquées, hachures |
| `cel-3d-combat` | Cel shading 3D de jeu de combat | 2014 à aujourd'hui | Volumes 3D au rendu dessiné, ombres tranchées, liserés, métaux à bandes |
| `sprite-pixel-16-bits` | Feuille de sprites 16 bits | 1988-2000 | Pixels nets, palette limitée, contour sombre, petite taille |

### Cinéma

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `planche-costume-gouache` | Planche de costume à la gouache | 1920 à aujourd'hui | Silhouette élancée, lavis de fond, gouache sur papier teinté, échantillons de tissu |
| `concept-creature-realiste` | Concept art réaliste de créature et maquillage | 1990 à aujourd'hui | Rendu photo, anatomie crédible, détails en médaillon, fond neutre |

### Manga et bande dessinée

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `manga-nb-trame` | Manga noir et blanc tramé | 1960 à aujourd'hui | Encre à la plume, trames, noirs pleins, hachures |
| `bd-ligne-claire` | BD ligne claire | 1930 à aujourd'hui | Trait d'épaisseur constante, pas de hachures, aplats |
| `bd-franco-belge-dynamique` | BD franco-belge dynamique, gros nez | 1945 à aujourd'hui | Rondeurs, gros nez, trait nerveux, mouvement, peu de réalisme |
| `comics-encrage-heroique` | Comics américain à encrage dense | 1960 à aujourd'hui | Anatomie musclée, aplats noirs, hachures croisées, couleur à dégradés |
| `mecha-trait-technique` | Dessin technique mecha et accessoires | 1975 à aujourd'hui | Trait fin à la règle, panneaux, vues orthogonales, gris et couleurs codées |

## Écoles trop proches pour un modèle d'image

Jugement d'après les descriptions, non testé sur FLUX : à vérifier en générant la même graine et le même sujet pour chaque paire.

| Paire | Risque | Conseil |
|---|---|---|
| `settei-anime` / `cel-3d-combat` | Fort | Aplats sur papier blanc contre volumes 3D, liserés et métaux |
| `cg-stylise-long-metrage` / `marionnette-stop-motion` | Moyen | Insister sur la photo macro, les coutures et le tissu réel |
| `asset-jeu-pbr` / `concept-creature-realiste` | Moyen | Pose neutre et éclairage plat contre étude peinte avec médaillons |
| `modernisme-ligne-plate` / `cartoon-tv-geometrique` | Fort | Texture et trait décalé contre vecteur épais |
| `bd-ligne-claire` / `bd-franco-belge-dynamique` | Moyen | Trait constant et proportions réalistes contre trait modulé et gros nez |
| `combat-arcade-encrage` / `comics-encrage-heroique` | Fort | Feutre et raccourcis contre noirs et hachures croisées ; fusionnables |
| `modele-crayon-classique` / `rubber-hose-1930` | Faible à moyen | Crayon de construction contre encre noire finie |

## Recommandations d'intégration

- La clause décrit la technique seule : la composer après le sujet et le type d'asset (« sujet, cadrage, puis clause »).
- Les clauses sont formulées en positif : FLUX n'a pas de prompt négatif exploitable et « no X » tend à faire apparaître X.
- Avec image de référence, ajouter une consigne commune du type « keep identity, pose and proportions, repaint entirely in this technique », puis la clause.
- Les noms d'œuvres et d'artistes restent dans la documentation ; pour l'interface, n'afficher que les noms descriptifs.
- Ne pas demander de texte dans l'image (légendes, cotes) : FLUX l'invente souvent. Le filtre `annotated` existant est plus fiable. La clause `planche-costume-gouache` demande des marques manuscrites, à retirer si le charabia gêne.
- Recouvrements avec les modules Ligne claire, Comics moderne, Pixel art 90 et Vecteur plat : décider si la fiche propose ces écoles ou renvoie à ces modules.
- La cohérence d'identité entre les vues dépend surtout de la référence et du type d'asset, pas de l'école : tester chaque école sur la rotation avant de la publier.

## Fiches détaillées

### Animation 2D

#### `modele-crayon-classique` : Feuille modèle au crayon, animation classique

- Années : 1930 à aujourd'hui
- Références : Model sheets des grands studios hollywoodiens
- Signes visuels : Crayon de construction (bleu puis graphite), sphères et axes, papier crème, peu de couleur
- Sources : [F1] [F2]

Clause de prompt :

```text
classical hand-drawn animation model drawing, graphite clean-up lines over light blue construction circles and axis guides, rounded squash-and-stretch volumes, expressive gesture, warm cream animation paper, little or no colour, visible searching strokes
```

#### `settei-anime` : Settei d'animation japonaise

- Années : 1970 à aujourd'hui
- Références : Documents « settei » de production
- Signes visuels : Trait fin régulier, aplats, ombre dure à un ton, nuancier
- Sources : [F3] [F4]

Clause de prompt :

```text
japanese animation production design sheet, thin uniform clean linework, flat cel colours with one hard-edged shadow tone and small highlights, consistent proportions across drawings, small colour swatches, plain white background
```

#### `rubber-hose-1930` : Cartoon élastique années 30

- Années : 1920-1935 ; reprise en 2017
- Références : Cartoons noir et blanc, Cuphead
- Signes visuels : Membres tuyaux, yeux en secteurs, gants, encre épaisse, papier jauni
- Sources : [F5]

Clause de prompt :

```text
1930s rubber hose cartoon drawing, noodle-like limbs without joints, pie-cut eyes, rounded gloved hands, bouncy circular construction, thick black ink outlines, grayscale or faded vintage colour, yellowed paper grain, cheerful lively pose
```

#### `modernisme-ligne-plate` : Design moderniste en aplats

- Années : 1945-1965
- Références : Studio UPA
- Signes visuels : Formes géométriques, anatomie abstraite, trait décalé de l'aplat
- Sources : [F6] [F7]

Clause de prompt :

```text
1950s modernist limited animation character design, simple geometric shapes, asymmetrical flat forms, thin lines offset from solid colour blocks, minimal facial features, muted retro palette, textured paper, strongly graphic silhouette
```

#### `cartoon-tv-geometrique` : Cartoon TV géométrique

- Années : 1995-2015
- Références : Séries télé américaines à formes simples (non recoupé en ligne)
- Signes visuels : Contour épais uniforme, formes primaires, aplats sans ombre
- Sources : aucune source en ligne consultée

Clause de prompt :

```text
contemporary television cartoon design, very thick uniform vector outlines, bold primary shapes built from circles and rectangles, completely flat bright colours without shading, oversized head, dot eyes, extremely simple readable construction
```

### 3D et volume

#### `cg-stylise-long-metrage` : Personnage 3D stylisé de long métrage

- Années : 2000 à aujourd'hui
- Références : Films d'animation en images de synthèse
- Signes visuels : Peau translucide, grands yeux brillants, cheveux et tissus détaillés, éclairage studio
- Sources : [F8]

Clause de prompt :

```text
stylized 3D feature animation character render, appealing exaggerated proportions, large glossy eyes, subsurface scattering on skin, detailed groomed hair and woven fabric, soft three-point studio lighting, seamless neutral backdrop, polished cinematic finish
```

#### `asset-jeu-pbr` : Asset de jeu réaliste, pose neutre

- Années : 2010 à aujourd'hui
- Références : Production 3D de jeux AAA
- Signes visuels : A-pose, éclairage plat, matériaux PBR, vue sans déformation
- Sources : [F8]

Clause de prompt :

```text
realistic real-time game asset render, physically based materials with clear roughness and metal contrast, neutral relaxed A-pose, orthographic camera without perspective distortion, flat even lighting, plain grey background, technical presentation
```

#### `maquette-sculptee-argile` : Maquette sculptée en argile grise

- Années : 1937 à aujourd'hui
- Références : Character Model Department ; sculpts numériques
- Signes visuels : Matière monochrome, volumes, marques d'outil, socle
- Sources : [F2] [F9]

Clause de prompt :

```text
monochrome sculpted character maquette, uniform matte grey clay, visible sculpting tool marks, clearly defined planes and volumes, soft gallery studio lighting with gentle contact shadows, photographed on a simple round base
```

#### `marionnette-stop-motion` : Marionnette de stop motion

- Années : 1990 à aujourd'hui
- Références : Laika ; films de marionnettes
- Signes visuels : Matières réelles miniatures, coutures, visages à pièces interchangeables, macro
- Sources : [F9] [F10]

Clause de prompt :

```text
photograph of a handmade stop motion puppet, silicone and resin skin, miniature stitched fabric costume, individually glued hair fibres, fine facial seam lines, macro lens shallow focus, warm practical studio light, tactile craft
```

### Jeu vidéo

#### `rpg-japonais-aquarelle` : Design de RPG japonais, encre et aquarelle

- Années : 1987 à aujourd'hui
- Références : Yoshitaka Amano
- Signes visuels : Traits très fins sinueux, lavis pâles, figures allongées, ornements
- Sources : [F11]

Clause de prompt :

```text
ethereal japanese fantasy character illustration, hair-thin flowing ink lines, translucent watercolour washes and splatters, elongated graceful figure, intricate jewellery and drapery patterns, pale palette with metallic gold accents, white paper
```

#### `combat-arcade-encrage` : Illustration de jeu de combat arcade

- Années : 1990-2005
- Références : Art officiel des jeux de combat d'arcade (non recoupé en ligne)
- Signes visuels : Encrage à épaisseur variable, anatomie exagérée, ombres marquées, hachures
- Sources : aucune source en ligne consultée

Clause de prompt :

```text
1990s arcade fighting game official art, energetic brush inking with strongly varying line weight, exaggerated muscular anatomy, large hands and feet, bold two-tone marker shading, dynamic foreshortening, vivid colours, rough speed hatching
```

#### `cel-3d-combat` : Cel shading 3D de jeu de combat

- Années : 2014 à aujourd'hui
- Références : Guilty Gear Xrd et Strive
- Signes visuels : Volumes 3D au rendu dessiné, ombres tranchées, liserés, métaux à bandes
- Sources : [F12]

Clause de prompt :

```text
cel-shaded 3D character render imitating hand-drawn animation, crisp dark outlines, sharp two-value shadow shapes, coloured rim lighting, striped metallic highlights, saturated palette, dramatic angular design, glossy high-definition finish, clean flat lighting
```

#### `sprite-pixel-16-bits` : Feuille de sprites 16 bits

- Années : 1988-2000
- Références : Consoles et arcade 16 bits
- Signes visuels : Pixels nets, palette limitée, contour sombre, petite taille
- Sources : aucune source en ligne consultée

Clause de prompt :

```text
16-bit era pixel art sprite reference, crisp square pixels with hard aliased edges, small limited colour palette, selective dark outline, clustered shading ramps, compact readable proportions, flat plain background, hard pixel edges
```

### Cinéma

#### `planche-costume-gouache` : Planche de costume à la gouache

- Années : 1920 à aujourd'hui
- Références : Th. Aldredge, C. Beaton ; collections LACMA, V&A
- Signes visuels : Silhouette élancée, lavis de fond, gouache sur papier teinté, échantillons de tissu
- Sources : [F13] [F14]

Clause de prompt :

```text
theatrical costume design plate, elongated elegant figure, quick pencil drawing with watercolour and opaque gouache, rich rendering of fabric folds, loose tinted wash behind, pinned textile swatches, handwritten margin marks, toned paper
```

#### `concept-creature-realiste` : Concept art réaliste de créature et maquillage

- Années : 1990 à aujourd'hui
- Références : Art departments de films (ILM, Framestore)
- Signes visuels : Rendu photo, anatomie crédible, détails en médaillon, fond neutre
- Sources : [F15]

Clause de prompt :

```text
photorealistic film concept design study, anatomically plausible structure, detailed skin, scale and material textures, neutral grey backdrop, soft directional key light, inset close-up details, subtle painted-over 3D sculpt finish, high definition
```

### Manga et bande dessinée

#### `manga-nb-trame` : Manga noir et blanc tramé

- Années : 1960 à aujourd'hui
- Références : Planches de présentation de mangaka
- Signes visuels : Encre à la plume, trames, noirs pleins, hachures
- Sources : aucune source en ligne consultée

Clause de prompt :

```text
black and white manga character drawing, sharp tapered dip pen inking, mechanical screentone dot patterns, solid black fills, fine hatching and speed strokes, expressive large eyes, pure white paper, monochrome only
```

#### `bd-ligne-claire` : BD ligne claire

- Années : 1930 à aujourd'hui
- Références : Hergé ; terme de Joost Swarte (1977)
- Signes visuels : Trait d'épaisseur constante, pas de hachures, aplats
- Sources : [F16]

Clause de prompt :

```text
clear line european comic drawing, clean black outline of perfectly constant width, flat matte colours, almost no shading or hatching, precise costume detail, simplified friendly faces, realistic proportions, plain white page
```

#### `bd-franco-belge-dynamique` : BD franco-belge dynamique, gros nez

- Années : 1945 à aujourd'hui
- Références : École de Marcinelle (Jijé, Franquin)
- Signes visuels : Rondeurs, gros nez, trait nerveux, mouvement, peu de réalisme
- Sources : [F17]

Clause de prompt :

```text
lively franco-belgian humorous comic drawing, supple brush line swelling and thinning, round bulbous noses, big shoes and hands, elastic exaggerated gestures, springy sense of movement, warm flat colours with light shadows
```

#### `comics-encrage-heroique` : Comics américain à encrage dense

- Années : 1960 à aujourd'hui
- Références : Model sheets de super-héros
- Signes visuels : Anatomie musclée, aplats noirs, hachures croisées, couleur à dégradés
- Sources : aucune source en ligne consultée

Clause de prompt :

```text
american superhero comic character art, anatomically muscular heroic proportions, heavy black spot shadows, feathering and cross-hatching, confident variable ink line, saturated digital colour with hard rim light, dramatic contrast, crisp detail
```

#### `mecha-trait-technique` : Dessin technique mecha et accessoires

- Années : 1975 à aujourd'hui
- Références : Kunio Okawara, design mécanique
- Signes visuels : Trait fin à la règle, panneaux, vues orthogonales, gris et couleurs codées
- Sources : [F18]

Clause de prompt :

```text
mechanical design line sheet, precise ruled thin black linework, orthographic construction, visible panel seams, joints and hardware, inset detail callouts, flat colour coding with minimal hard shadow, white drafting paper
```

## Sources

Consultées via recherche web le 16/12/2026 (extraits de résultats, pages non relues en entier). Les années et attributions sans renvoi précis relèvent des connaissances générales et sont à vérifier avant tout affichage public.

- [F1] <https://en.wikipedia.org/wiki/Model_sheet>
- [F2] <https://d23.com/walt-disney-and-the-creation-of-the-character-model-department/>
- [F3] <https://jojowiki.com/Settei>
- [F4] <https://docs.krita.org/Japanese_Animation_Template_for_Krita>
- [F5] <https://gamerant.com/games-art-styles-similar-cuphead/>
- [F6] <https://animationobsessive.substack.com/p/what-the-upa-style-actually-is>
- [F7] <https://animationresources.org/design-early-50s-upa-model-sheets/>
- [F8] <https://www.tripo3d.ai/blog/what-is-a-character-turnaround-a-practical-guide>
- [F9] <https://www.awn.com/animationworld/advanced-art-stop-motion-animation-building-puppets-part-1>
- [F10] <https://cgw.com/Publications/CGW/2012/Volume-35-Issue-5-Aug-Sept-2012-/Face-Forward.aspx>
- [F11] <https://ocula.com/artists/yoshitaka-amano/>
- [F12] <https://www.unrealengine.com/en-US/developer-interviews/how-guilty-gear--strive--hits-an-ultra-combo-with-groundbreaking-visuals-and-gameplay>
- [F13] <https://www.cooperhewitt.org/?p=47939>
- [F14] <https://collections.lacma.org/object/43238>
- [F15] <https://www.framestore.com/work/ghostbusters-frozen-empire-art-department>
- [F16] <https://en.wikipedia.org/wiki/Ligne_claire>
- [F17] <https://en.wikipedia.org/wiki/Marcinelle_school>
- [F18] <https://en.wikipedia.org/wiki/Kunio_Okawara>
