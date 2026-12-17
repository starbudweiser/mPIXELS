# Audit des écoles graphiques : module Peinture

Périmètre : décors peints de jeux et de cinéma, illustration peinte et concept art, du début du XXe siècle à aujourd'hui, avec un accent sur les jeux d'aventure des années 90.

## Synthèse par famille

### Matte painting et décors de cinéma

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `matte-verre-classique` | Matte sur verre, cinéma classique | v. 1907-1980 | Huile à touches larges qui devient réaliste de loin, perspective atmosphérique, lumière unifiée, détail concentré au point focal |
| `matte-numerique-photoreel` | Matte numérique photoréaliste | années 1990 à aujourd'hui | Rendu quasi photo, textures réelles, profondeur par plans de brume, lumière cinéma |

### Décors d'animation

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `aquarelle-conte-europeen` | Aquarelle de livre de contes | 1930-1945 | Lavis bruns et verts, trait de crayon ou de plume visible, coins sombres, chaleur artisanale |
| `lavis-brume-poetique` | Lavis atmosphérique et brume | 1940-1945 | Formes suggérées, grands vides, détail réservé au centre, héritage de la peinture de paysage chinoise |
| `gothique-graphique` | Décor graphique à verticales | 1955-1960 | Verticales fortes, formes découpées, détail net à tous les plans, motifs médiévaux et estampes |
| `modernisme-aplats-50s` | Modernisme en aplats, années 50 | 1945-1965 | Formes géométriques, couleur libre, perspective aplatie, textures tamponnées |
| `poster-color-naturaliste` | Décor naturaliste à la gouache japonaise | 1980 à aujourd'hui | Gouache opaque, verts riches, nuages à bords doux, lumière d'été, détail végétal vivant |
| `nocturne-cyberpunk-cel` | Décor urbain nocturne, pinceau et aérographe | 1980-1995 | Densité architecturale, néons, halos à l'aérographe, rouges et cyans sur fond nuit |
| `encre-lavis-orientale` | Encre et lavis au pinceau | tradition ancienne ; animation 1960-1988 ; jeu 2006 | Noir d'encre dilué, papier de riz, traits calligraphiques, rehauts de couleur rares |
| `conte-slave-orne` | Conte illustré à cerne et ornements | 1899-1960 | Contour noir ferme, aplats d'aquarelle, frises folkloriques |
| `textures-peintes-sur-volumes` | Peinture projetée sur volumes 3D | 2018 à aujourd'hui | Volumes 3D, coups de pinceau visibles sur les surfaces, lumière peinte, couleurs contrastées |

### Jeux d'aventure et jeux peints

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `aventure-vga-peinte-scannee` | Aventure VGA, peinture numérisée | 1990-1994 | Peinture ou marqueur scanné, 256 couleurs, grain de tramage, résolution basse |
| `cartoon-perspective-tordue` | Cartoon à perspective tordue | 1993 (héritage années 50) | Murs penchés, angles impossibles, aplats saturés, ombres franches |
| `aventure-animee-peinte-97` | Aventure dessin animé peint, fin 90 | 1995-2000 | Courbes élancées, lumière théâtrale, peinture lisse et détaillée, décor de long métrage |
| `aventure-franco-anglaise-nette` | Décor d'aventure net, école européenne | 1996-2000 | Dessin d'architecture précis, cerne fin, peinture mate calme, lumière naturelle |
| `aquarelle-encre-poetique` | Aquarelle onirique et encre fine | 2014 à aujourd'hui | Flaques d'aquarelle, fond papier clair, trait très fin, silhouettes élancées |
| `jeu-lumineux-en-couches` | Peinture lumineuse en plans superposés | 2015 à aujourd'hui | Lueurs bioluminescentes, bords doux, avant-plans sombres, profondeur en couches |
| `huile-expressive-empatee` | Huile expressive à l'empâtement | 2019 à aujourd'hui | Touches épaisses, formes dissoutes, gris colorés, coulures |
| `dessin-sombre-cerne` | Dessin sombre à contours épais | 2017 à aujourd'hui | Gros contour noir, palette étroite, silhouettes en couches, halos pâles |

### Illustration et concept art

| id | Nom affiché | Années | Marqueur visuel principal |
|---|---|---|---|
| `age-dor-narratif-huile` | Illustration narrative à l'huile, Âge d'or | 1880-1940 | Grandes masses, clair-obscur franc, geste dramatique, touche visible |
| `glacis-neoclassique-lumineux` | Glacis lumineux et ciels cobalt | 1895-1935 | Glacis lisses, bleus intenses, lumière dorée, finition émaillée (procédé non recoupé en ligne) |
| `fantasy-heroique-huile` | Fantasy héroïque à l'huile | 1960-1990 | Clair-obscur violent, fond brossé presque abstrait, figure au centre très modelée |
| `realisme-imaginaire` | Réalisme de l'imaginaire | 1980 à aujourd'hui | Huile académique, lumière naturelle observée, détail crédible |
| `concept-gouache-sf-70` | Concept art SF à la gouache | 1975-1985 | Grandes formes sobres, échelle monumentale, mate, peu de couleurs |
| `gouache-design-futuriste` | Gouache de design futuriste | 1965-1995 | Reflets chromés, perspective industrielle précise, finition nette |
| `pulp-gouache-poche` | Couverture pulp à la gouache | 1940-1965 | Couleurs crues, lumière dure, fond sombre, papier imprimé |
| `speedpainting-numerique` | Concept art numérique à grosses touches | 1995 à aujourd'hui | Brosses texturées, bords perdus, valeurs d'abord, esquisse assumée |

## Écoles trop proches pour un modèle d'image

Jugement d'après les descriptions, non testé sur FLUX : à vérifier en générant la même graine et le même sujet pour chaque paire.

| Paire | Risque | Conseil |
|---|---|---|
| `matte-verre-classique` / `matte-numerique-photoreel` | Moyen | Garder les deux en forçant huile visible d'un côté, photo de l'autre |
| `lavis-brume-poetique` / `encre-lavis-orientale` | Fort | Le premier en couleur douce, le second noir et papier de riz |
| `gothique-graphique` / `modernisme-aplats-50s` | Moyen | Détail et verticales contre formes vides |
| `aventure-animee-peinte-97` / `aventure-franco-anglaise-nette` | Moyen | Courbes et lumière théâtrale contre architecture droite et jour calme |
| `aventure-animee-peinte-97` / `cartoon-perspective-tordue` | Moyen | Peinture modelée contre aplats cernés |
| `aquarelle-encre-poetique` / `aquarelle-conte-europeen` | Moyen | Pastel sur blanc contre brun sur papier ancien |
| `fantasy-heroique-huile` / `age-dor-narratif-huile` | Fort | Fusionnables si les essais ne les séparent pas |
| `concept-gouache-sf-70` / `gouache-design-futuriste` | Moyen | Mat et monumental contre chrome brillant ; les deux clauses penchent vers la science-fiction, à contrôler sur un portrait |
| `speedpainting-numerique` / `huile-expressive-empatee` | Moyen | Numérique lumineux contre pâte et couteau |

## Recommandations d'intégration

- La clause décrit la technique seule : la composer après le sujet et le type d'asset (« sujet, cadrage, puis clause »).
- Les clauses sont formulées en positif : FLUX n'a pas de prompt négatif exploitable et « no X » tend à faire apparaître X.
- Avec image de référence, ajouter une consigne commune du type « keep identity, pose and proportions, repaint entirely in this technique », puis la clause.
- Les noms d'œuvres et d'artistes restent dans la documentation ; pour l'interface, n'afficher que les noms descriptifs.
- `aventure-vga-peinte-scannee` recoupe le module Pixel art 90 : le distinguer par la peinture scannée. Un quantificateur de palette en filtre donnerait un résultat plus sûr que le prompt seul. Une école EGA 16 couleurs tramée (Loom, Mark Ferrari) est écartée ici car elle relève du module Pixel art.
- Lot de départ si 27 est trop long à illustrer : retirer `matte-numerique-photoreel`, `age-dor-narratif-huile`, `speedpainting-numerique`.

## Fiches détaillées

### Matte painting et décors de cinéma

#### `matte-verre-classique` : Matte sur verre, cinéma classique

- Années : v. 1907-1980
- Références : N. Dawn, P. Ellenshaw, A. Whitlock ; Mary Poppins (1964), Earthquake (1974)
- Signes visuels : Huile à touches larges qui devient réaliste de loin, perspective atmosphérique, lumière unifiée, détail concentré au point focal
- Sources : [1] [2]

Clause de prompt :

```text
traditional oil matte painting on glass, broad confident brush dabs that read as photographic from a distance, unified atmospheric perspective, softly diffused light, detail concentrated at the focal area, lost edges in the periphery, subtle vintage film stock colour
```

#### `matte-numerique-photoreel` : Matte numérique photoréaliste

- Années : années 1990 à aujourd'hui
- Références : Matte painting de blockbusters, projection sur géométrie 3D
- Signes visuels : Rendu quasi photo, textures réelles, profondeur par plans de brume, lumière cinéma
- Sources : [1] [3]

Clause de prompt :

```text
photorealistic digital matte painting, seamless blend of photographic textures and painted detail, layered depth planes separated by volumetric haze, cinematic directional lighting, physically plausible materials, fine grain, restrained filmic colour grading, crisp foreground against soft distance
```

### Décors d'animation

#### `aquarelle-conte-europeen` : Aquarelle de livre de contes

- Années : 1930-1945
- Références : G. Tenggren, premiers longs métrages animés
- Signes visuels : Lavis bruns et verts, trait de crayon ou de plume visible, coins sombres, chaleur artisanale
- Sources : aucune source en ligne consultée

Clause de prompt :

```text
antique storybook watercolour, translucent earthy washes over fine pencil and pen linework, muted browns, ochres and sage greens, cold-pressed paper texture, warm pool of light with darkened vignetted edges, intricate hand-crafted detail
```

#### `lavis-brume-poetique` : Lavis atmosphérique et brume

- Années : 1940-1945
- Références : Tyrus Wong, Bambi (1942)
- Signes visuels : Formes suggérées, grands vides, détail réservé au centre, héritage de la peinture de paysage chinoise
- Sources : [4]

Clause de prompt :

```text
minimal atmospheric wash painting, soft misty gradients, forms merely suggested by a few delicate brushstrokes, large areas of quiet negative space, detail only around the focal point, limited harmonious palette, dreamy diffused light, gentle wet-into-wet edges
```

#### `gothique-graphique` : Décor graphique à verticales

- Années : 1955-1960
- Références : Eyvind Earle, La Belle au bois dormant (1959)
- Signes visuels : Verticales fortes, formes découpées, détail net à tous les plans, motifs médiévaux et estampes
- Sources : [5] [6]

Clause de prompt :

```text
stylized tapestry-like gouache, strong vertical rhythm, angular geometric silhouettes, razor-sharp detail from foreground to distance, flat layered planes, meticulous stippled and dry-brush foliage patterns, deep jewel greens with cool accents, medieval decorative design
```

#### `modernisme-aplats-50s` : Modernisme en aplats, années 50

- Années : 1945-1965
- Références : Studio UPA, Mary Blair, Maurice Noble
- Signes visuels : Formes géométriques, couleur libre, perspective aplatie, textures tamponnées
- Sources : [7] [8]

Clause de prompt :

```text
mid-century modern gouache illustration, flat bold geometric shapes, flattened perspective, unexpected saturated colour blocks, thin offset linework drifting from the colour, sponged and dry-brushed textures, playful asymmetrical composition, generous simplified areas
```

#### `poster-color-naturaliste` : Décor naturaliste à la gouache japonaise

- Années : 1980 à aujourd'hui
- Références : Kazuo Oga, Studio Ghibli
- Signes visuels : Gouache opaque, verts riches, nuages à bords doux, lumière d'été, détail végétal vivant
- Sources : [9] [10]

Clause de prompt :

```text
japanese animation background painted in opaque poster colour, lush layered greens, soft wet-blended skies, fluffy clouds, crisp dabbed foliage detail over broad base washes, clear natural daylight, gentle nostalgic calm, visible hand brushwork
```

#### `nocturne-cyberpunk-cel` : Décor urbain nocturne, pinceau et aérographe

- Années : 1980-1995
- Références : Akira (1988), OVA de science-fiction
- Signes visuels : Densité architecturale, néons, halos à l'aérographe, rouges et cyans sur fond nuit
- Sources : [11]

Clause de prompt :

```text
late 1980s japanese cel-era background art, poster colour and airbrush, extremely dense hand-painted detail, glowing neon halos, soft airbrushed smog, deep indigo shadows with red and cyan accent lights, precise perspective, slight film grain
```

#### `encre-lavis-orientale` : Encre et lavis au pinceau

- Années : tradition ancienne ; animation 1960-1988 ; jeu 2006
- Références : Studio d'animation de Shanghai, Okami (2006)
- Signes visuels : Noir d'encre dilué, papier de riz, traits calligraphiques, rehauts de couleur rares
- Sources : [12] [13]

Clause de prompt :

```text
east asian ink wash painting on absorbent rice paper, expressive calligraphic brush strokes varying from wet black to pale grey, feathered bleeding edges, vast untouched paper, sparse touches of mineral colour, economy of gesture
```

#### `conte-slave-orne` : Conte illustré à cerne et ornements

- Années : 1899-1960
- Références : Ivan Bilibine ; décors de contes soviétiques
- Signes visuels : Contour noir ferme, aplats d'aquarelle, frises folkloriques
- Sources : [14]

Clause de prompt :

```text
ornamental folk tale illustration, firm even black ink outlines, flat controlled watercolour fills, intricate decorative folk patterns, woodblock-inspired stylized shapes, muted northern palette, elaborate patterned border motifs, elegant two-dimensional composition
```

#### `textures-peintes-sur-volumes` : Peinture projetée sur volumes 3D

- Années : 2018 à aujourd'hui
- Références : Arcane (Fortiche)
- Signes visuels : Volumes 3D, coups de pinceau visibles sur les surfaces, lumière peinte, couleurs contrastées
- Sources : [15] [16]

Clause de prompt :

```text
hand-painted textures over three-dimensional forms, visible angular brush strokes on every surface, painted light and shadow, rich complementary colour contrast, glowing rim lights, gritty layered detail, cinematic depth of field, stylized realism
```

### Jeux d'aventure et jeux peints

#### `aventure-vga-peinte-scannee` : Aventure VGA, peinture numérisée

- Années : 1990-1994
- Références : Monkey Island 2 (décors au marqueur de P. Chan et S. Purcell), King's Quest V et VI
- Signes visuels : Peinture ou marqueur scanné, 256 couleurs, grain de tramage, résolution basse
- Sources : [17] [18]

Clause de prompt :

```text
early 1990s adventure game background, traditional marker and paint artwork scanned and reduced to a 256 colour palette, visible dithering grain, low resolution softness, rich saturated night blues and warm lamp light, clear stage-like composition
```

#### `cartoon-perspective-tordue` : Cartoon à perspective tordue

- Années : 1993 (héritage années 50)
- Références : Day of the Tentacle (P. Chan), Maurice Noble
- Signes visuels : Murs penchés, angles impossibles, aplats saturés, ombres franches
- Sources : [19] [20]

Clause de prompt :

```text
zany animated cartoon background, wildly skewed perspective, leaning walls and bent angles, exaggerated wedge shapes, bold saturated flat colour with simple hard shadows, clean dark outlines, elastic comedic design, strong readable silhouettes
```

#### `aventure-animee-peinte-97` : Aventure dessin animé peint, fin 90

- Années : 1995-2000
- Références : The Curse of Monkey Island (1997, Bill Tiller)
- Signes visuels : Courbes élancées, lumière théâtrale, peinture lisse et détaillée, décor de long métrage
- Sources : [21] [22]

Clause de prompt :

```text
late 1990s feature animation game background, smooth detailed digital painting, elongated swooping curves, theatrical coloured lighting, lush twilight gradients, whimsical tapered architecture and props, soft modelled volumes, rich storybook atmosphere
```

#### `aventure-franco-anglaise-nette` : Décor d'aventure net, école européenne

- Années : 1996-2000
- Références : Les Chevaliers de Baphomet (1996)
- Signes visuels : Dessin d'architecture précis, cerne fin, peinture mate calme, lumière naturelle
- Sources : [23]

Clause de prompt :

```text
european animated adventure background, precise architectural drawing with fine dark linework, calm matte painted colour, realistic proportions and perspective, soft natural daylight, gentle cel-like shadows, clean readable detail, travel illustration mood
```

#### `aquarelle-encre-poetique` : Aquarelle onirique et encre fine

- Années : 2014 à aujourd'hui
- Références : Child of Light (2014), Gris (2018, Conrad Roset)
- Signes visuels : Flaques d'aquarelle, fond papier clair, trait très fin, silhouettes élancées
- Sources : [24]

Clause de prompt :

```text
ethereal watercolour with delicate fine pen linework, luminous pigment blooms and spreading stains on white paper, pastel palette punctuated by one deep accent, airy negative space, slender elegant shapes, weightless dreamlike atmosphere
```

#### `jeu-lumineux-en-couches` : Peinture lumineuse en plans superposés

- Années : 2015 à aujourd'hui
- Références : Ori and the Blind Forest
- Signes visuels : Lueurs bioluminescentes, bords doux, avant-plans sombres, profondeur en couches
- Sources : [25]

Clause de prompt :

```text
luminous layered digital painting, glowing bioluminescent light sources, dark framing foreground silhouettes, several soft parallax depth planes fading into coloured haze, deep blue and teal shadows, floating light particles, silky soft edges
```

#### `huile-expressive-empatee` : Huile expressive à l'empâtement

- Années : 2019 à aujourd'hui
- Références : Disco Elysium (direction artistique A. Rostov)
- Signes visuels : Touches épaisses, formes dissoutes, gris colorés, coulures
- Sources : [25] [26]

Clause de prompt :

```text
expressionist oil painting, thick impasto and palette knife strokes, fragmented loose edges, scraped and dripping paint, desaturated teal greys broken by rust and ochre, visible canvas, melancholic weathered mood, forms dissolving into abstraction
```

#### `dessin-sombre-cerne` : Dessin sombre à contours épais

- Années : 2017 à aujourd'hui
- Références : Hollow Knight
- Signes visuels : Gros contour noir, palette étroite, silhouettes en couches, halos pâles
- Sources : [26]

Clause de prompt :

```text
hand-drawn gothic storybook art, bold black contour lines, restrained monochromatic cool palette, flat fills with soft shading, layered ink silhouettes receding into pale fog, small warm glows, elegant simple rounded shapes
```

### Illustration et concept art

#### `age-dor-narratif-huile` : Illustration narrative à l'huile, Âge d'or

- Années : 1880-1940
- Références : Howard Pyle, N. C. Wyeth
- Signes visuels : Grandes masses, clair-obscur franc, geste dramatique, touche visible
- Sources : [27]

Clause de prompt :

```text
golden age narrative book illustration in oil, large simple value masses, strong directional sunlight against deep shadow, visible vigorous brushwork, warm earth palette with vivid accents, dramatic low viewpoint, textured canvas, heroic storytelling mood
```

#### `glacis-neoclassique-lumineux` : Glacis lumineux et ciels cobalt

- Années : 1895-1935
- Références : Maxfield Parrish
- Signes visuels : Glacis lisses, bleus intenses, lumière dorée, finition émaillée (procédé non recoupé en ligne)
- Sources : [27]

Clause de prompt :

```text
luminous glazed oil illustration, many thin transparent layers producing an enamel-smooth surface, intense cobalt skies, golden evening light on edges, crisp idealised forms, symmetrical serene composition, porcelain-like gradations, romantic stillness
```

#### `fantasy-heroique-huile` : Fantasy héroïque à l'huile

- Années : 1960-1990
- Références : Frank Frazetta
- Signes visuels : Clair-obscur violent, fond brossé presque abstrait, figure au centre très modelée
- Sources : [27] [28]

Clause de prompt :

```text
heroic fantasy oil painting, powerful sculptural forms sharply lit from one side, smoky loosely brushed near-abstract backdrop, earthy umber and amber palette with blood red accents, dynamic triangular composition, raw primal energy
```

#### `realisme-imaginaire` : Réalisme de l'imaginaire

- Années : 1980 à aujourd'hui
- Références : James Gurney (Dinotopia)
- Signes visuels : Huile académique, lumière naturelle observée, détail crédible
- Sources : [29]

Clause de prompt :

```text
academic realist oil painting of an imagined world, observed natural outdoor light with warm reflected bounce and cool shadows, careful anatomy and construction, believable materials, soft aerial perspective, polished but painterly detail
```

#### `concept-gouache-sf-70` : Concept art SF à la gouache

- Années : 1975-1985
- Références : Ralph McQuarrie
- Signes visuels : Grandes formes sobres, échelle monumentale, mate, peu de couleurs
- Sources : [30] [31]

Clause de prompt :

```text
1970s science fiction production painting in gouache on board, matte opaque paint, monumental simple shapes against graded skies, tiny scale markers, restrained palette, crisp masked edges with economical brush detail, quiet cinematic framing
```

#### `gouache-design-futuriste` : Gouache de design futuriste

- Années : 1965-1995
- Références : Syd Mead
- Signes visuels : Reflets chromés, perspective industrielle précise, finition nette
- Sources : [32]

Clause de prompt :

```text
retro-futurist industrial design rendering in gouache, immaculate perspective, gleaming chrome and glossy reflective surfaces, sweeping streamlined curves, airbrushed gradients, sparkling specular highlights, optimistic palette, precise hard edges, smooth meticulous finish
```

#### `pulp-gouache-poche` : Couverture pulp à la gouache

- Années : 1940-1965
- Références : Robert McGinnis et l'édition de poche
- Signes visuels : Couleurs crues, lumière dure, fond sombre, papier imprimé
- Sources : [33]

Clause de prompt :

```text
mid-century paperback cover painting in gouache on illustration board, bold quick brushstrokes, raw saturated colours, harsh theatrical lighting, smoothly modelled focal subject against a loosely scrubbed dark ground, dramatic tension, slightly aged print
```

#### `speedpainting-numerique` : Concept art numérique à grosses touches

- Années : 1995 à aujourd'hui
- Références : Craig Mullins
- Signes visuels : Brosses texturées, bords perdus, valeurs d'abord, esquisse assumée
- Sources : [34]

Clause de prompt :

```text
loose digital concept painting, broad textured brush strokes, strong value design, lost and found edges, sharp detail only at the focal point, rough unfinished margins, atmospheric cinematic light, quick confident layered colour
```

## Sources

Consultées via recherche web le 16/12/2026 (extraits de résultats, pages non relues en entier). Les années et attributions sans renvoi précis relèvent des connaissances générales et sont à vérifier avant tout affichage public.

- [1] <https://www.futurelearn.com/courses/vfx-for-filmmakers/0/steps/13286>
- [2] <https://theasc.com/magazine/july00/whitlock/pg1.htm>
- [3] <https://vfxvoice.com/new-tools-keep-expanding-the-canvas-for-todays-matte-painters/>
- [4] <https://www.npr.org/2015/03/28/395328714/the-chinese-paper-son-who-inspired-the-look-of-disneys-bambi>
- [5] <https://d23.com/walt-disney-legend/eyvind-earle/>
- [6] <https://www.waltdisney.org/blog/eyvind-earle-artistic-devotion-distinction-sleeping-beauty>
- [7] <https://animationobsessive.substack.com/p/what-the-upa-style-actually-is>
- [8] <https://www.illustrationhistory.org/artists/mary-blair>
- [9] <https://en.wikipedia.org/wiki/Kazuo_Oga>
- [10] <https://www.openculture.com/2021/01/a-look-inside-the-painting-process-of-the-studio-ghibli-artist-kazuo-oga.html>
- [11] <https://gurneyjourney.blogspot.com/2019/03/painting-backgrounds-of-akira.html>
- [12] <https://animationobsessive.substack.com/p/animating-chinese-ink-wash-paintings>
- [13] <https://www.themarysue.com/?p=902391>
- [14] <https://en.wikipedia.org/wiki/Ivan_Bilibin>
- [15] <https://80.lv/articles/arcane-artists-show-how-they-combine-traditional-art-3d-for-backgrounds>
- [16] <https://redsharknews.com/why-netflixs-arcane-looks-so-good-how-fortiche-ramped-up-the-animation-pipeline>
- [17] <https://www.adventuregamestudio.co.uk/forums/critics-lounge/about-backgrounds-in-lucasarts-adventure-games>
- [18] <https://kingsquest.fandom.com/wiki/KQ6_development>
- [19] <https://en.wikipedia.org/wiki/Day_of_the_Tentacle>
- [20] <https://en.wikipedia.org/wiki/Peter_Chan_(artist)>
- [21] <https://en.wikipedia.org/wiki/Bill_Tiller>
- [22] <https://mixnmojo.com/features/interviews/The-Mondo-Vintage-Bill-Tiller-Interview>
- [23] <https://en.wikipedia.org/wiki/Broken_Sword:_The_Shadow_of_the_Templars>
- [24] <https://news.xbox.com/en-us/?p=4396>
- [25] <https://mcvuk.com/business-news/we-knew-immediately-that-we-needed-to-make-a-game-with-a-striking-and-unique-look-to-accompany-the-writing-a-look-that-would-balance-the-mundane-with-the-unfamiliar-and-strange-the-art/>
- [26] <https://digitalsynopsis.com/design/2d-game-art-styles/>
- [27] <https://www.illustrationhistory.org/artists/frank-frazetta>
- [28] <https://www.illustrationhistory.org/artists/genre/fantasy>
- [29] <https://drawpaintacademy.com/james-gurney/>
- [30] <https://en.wikipedia.org/wiki/Ralph_McQuarrie>
- [31] <https://lucasmuseum.org/art-and-artists/artworks/7>
- [32] <https://en.wikipedia.org/wiki/Syd_Mead>
- [33] <https://www.smithsonianmag.com/arts-culture/guys-and-molls-86688117/>
- [34] <https://en.wikipedia.org/wiki/Craig_Mullins>

## Ajout : personnages de l'animation japonaise à la gouache

#### `personnage-anime-gouache` : Personnage animé doux sur fond à la gouache

- Années : 1980 à aujourd'hui
- Références : Studio Ghibli (personnages)
- Signes visuels : Trait fin et souple, aplats clairs à une seule ombre, visages simples et expressifs, fond peint à la gouache

Clause de prompt :

```text
hand-drawn japanese animation cel, thin soft clean linework, flat gentle colors with a single soft shadow tone, simple rounded expressive faces, small warm highlights in the eyes, natural proportions, painted poster colour background, quiet warm daylight
```
