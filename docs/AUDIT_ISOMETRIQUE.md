# Audit des écoles graphiques : Isométrique 2.5D

Écoles pour le module `isometrique-25d`. La demande porte sur les années 1980 à aujourd'hui ; quelques écoles dessinées plus anciennes sont ajoutées parce qu'elles donnent des rendus nettement distincts. Les clauses décrivent seulement la technique, avec ou sans image de référence.

## Synthèse par famille

| Famille | Période | Écoles (id) | Trait commun |
|---|---|---|---|
| Racines dessinées | avant 1980 | `rouleau-toit-ouvert`, `architecture-regle-chinoise`, `planche-technique-eclatee`, `axonometrie-architecte`, `carte-picturale-vol-oiseau` | Projection parallèle sur papier |
| Pixel art et premiers jeux | 1982 à 2005 | `arcade-isometrie-naissante`, `micro-bichrome-salles`, `tuiles-strategie-16bits`, `batisseur-ville-256`, `tactique-heros-sprites`, `hotel-pixel-social`, `pixorama-ville-dense` | Grille 2:1, palette limitée |
| Prérendu et jeux peints | 1995 à aujourd'hui | `prerendu-3d-annees-90`, `donjon-sombre-prerendu`, `fond-peint-jeu-de-role`, `peint-main-contraste`, `hd2d-maquette-pixel` | Rendu précalculé ou peinture |
| Volume contemporain | 2009 à aujourd'hui | `voxel-cubes`, `low-poly-diorama`, `architecture-impossible-pastel`, `maquette-tilt-shift`, `piece-cosy-rendu-doux`, `papier-plie-diorama` | 3D stylisée et matières |
| Illustration vectorielle | 2010 à aujourd'hui | `infographie-flat-iso`, `ligne-monochrome-iso`, `riso-isometrique` | Aplats pour écrans et éditions |

## Racines dessinées

### 1. Rouleau peint à toit ôté

- id : `rouleau-toit-ouvert`
- Années : XIe au XIXe siècle
- Références : Fukinuki yatai des rouleaux yamato-e
- Signes visuels : Vue plongeante oblique, toits absents, nuages dorés, aplats
- Clause de prompt : `Classical Japanese handscroll painting, buildings seen from above in parallel oblique projection with roofs removed to reveal interiors, fine ink outlines, flat mineral pigments, stylized golden cloud bands, woven silk texture, quiet narrative scene without vanishing point`

### 2. Peinture architecturale à la règle

- id : `architecture-regle-chinoise`
- Années : Xe au XVIIIe siècle
- Références : Jiehua, rouleaux de villes
- Signes visuels : Charpentes et tuiles au trait fin, encre et lavis, foule minuscule
- Clause de prompt : `Chinese ruled line architectural painting, pavilions and bridges drawn with precise fine brush lines in consistent parallel projection, intricate roof tiles and brackets, pale ink washes with muted green and ochre, aged silk, many tiny details`

### 3. Vue éclatée technique

- id : `planche-technique-eclatee`
- Années : 1940 à aujourd'hui
- Références : Notices de montage, manuels d'atelier
- Signes visuels : Pièces écartées sur leurs axes, traits noirs à deux épaisseurs, fond blanc
- Clause de prompt : `Technical exploded view in true thirty degree isometric projection, parts separated along their assembly axes with thin guide lines, clean black ink linework of two weights, white background, light grey flat shading, engineering manual precision, no labels`

### 4. Axonométrie d'architecte

- id : `axonometrie-architecte`
- Années : 1920 à aujourd'hui
- Références : Van Doesburg, Bayer, maquettes d'agence
- Signes visuels : Volumes blancs, coupes, arbres en boules, une couleur d'accent
- Clause de prompt : `Architectural axonometric drawing, building volumes and cutaway floors in precise parallel projection, fine uniform black lines, mostly white surfaces with one accent color, soft flat cast shadows, simple spherical trees and tiny scale figures, presentation board clarity`

### 5. Carte de ville en vol d'oiseau

- id : `carte-picturale-vol-oiseau`
- Années : 1945 à 1975
- Références : Hermann Bollmann
- Signes visuels : Chaque façade dessinée, rues élargies, arbres, papier de carte
- Clause de prompt : `Hand drawn pictorial city map in axonometric bird's eye view, every building with its windows and roof drawn individually, widened streets, dense rows of small trees, fine ink lines with pale tinted fills, printed map paper, extremely detailed`

## Pixel art et premiers jeux

### 6. Arcade en blocs des débuts

- id : `arcade-isometrie-naissante`
- Années : 1982 à 1984
- Références : Zaxxon, Q*bert
- Signes visuels : Cubes en trois teintes, fond noir, couleurs primaires, ombre décalée
- Clause de prompt : `Early arcade isometric pixel graphics, large chunky low resolution pixels, playfield built of simple cubes with three flat tones per face, saturated primary colors on solid black, tiny blocky sprites, hard drop shadows, no anti aliasing`

### 7. Salles monochromes sur micro 8 bits

- id : `micro-bichrome-salles`
- Années : 1983 à 1988
- Références : Filmation : Knight Lore, Head over Heels
- Signes visuels : Une couleur sur noir, contours, trames, salle en losange
- Clause de prompt : `Eight bit home computer isometric room, a single bright ink color on black, one bit pixel line drawing with dotted dither textures, diamond shaped floor with two back walls and archway doors, stacked blocks and spikes, crisp aliased pixels`

### 8. Tuiles de terrain 16 bits

- id : `tuiles-strategie-16bits`
- Années : 1989 à 1995
- Références : Populous, jeux de dieu sur micro
- Signes visuels : Relief en gradins, petites tuiles, palette de 16 à 32 couleurs, sprites minuscules
- Clause de prompt : `Sixteen bit strategy game landscape, small repeating two to one diamond terrain tiles forming stepped hills, shorelines and fields, limited palette of thirty two colors, dithered grass and water, very tiny sprites, visible map edge showing soil layers`

### 9. Ville de gestion en 256 couleurs

- id : `batisseur-ville-256`
- Années : 1993 à 2002
- Références : SimCity 2000, jeux de gestion et de parc
- Signes visuels : Bâtiments modulaires denses, fenêtres au pixel, couleurs sages
- Clause de prompt : `Nineties management game pixel art, dense grid of modular buildings on two to one tiles, one pixel windows and roof details, muted two hundred fifty six color palette, consistent upper left light, orderly roads, readable miniature urban planning view`

### 10. Arène tactique à sprites trapus

- id : `tactique-heros-sprites`
- Années : 1993 à 2000
- Références : Final Fantasy Tactics, Tactics Ogre
- Signes visuels : Plateau flottant en blocs, personnages à grosse tête, textures peintes
- Clause de prompt : `Japanese tactical role playing diorama, a floating square battlefield of raised stone and grass blocks with exposed cliff sides, short large headed pixel sprites with dark outlines, hand painted low resolution textures, warm parchment tones, dark gradient backdrop`

### 11. Pixel social aux contours nets

- id : `hotel-pixel-social`
- Années : 2000 à 2008
- Références : Habbo, mondes de discussion
- Signes visuels : Contour noir 1 px, aplats sans trame, mobilier en blocs
- Clause de prompt : `Early social world pixel art, clean one pixel black outlines, flat fills with exactly two shade steps and no dithering, strict two to one diagonals, blocky furniture in an open cornered room, toy like little avatars, bright candy colors`

### 12. Grande fresque de pixels saturée

- id : `pixorama-ville-dense`
- Années : 1997 à aujourd'hui
- Références : eBoy
- Signes visuels : Densité extrême, couleurs pures, véhicules, foule, aucune perspective atmosphérique
- Clause de prompt : `Extremely dense isometric pixel panorama, hundreds of crisp tiny buildings, vehicles and people packed edge to edge, pure saturated pop colors, hard one pixel outlines, uniform sharpness everywhere, no atmosphere or depth fading, playful visual overload`

## Prérendu et jeux peints

### 13. Sprites 3D précalculés

- id : `prerendu-3d-annees-90`
- Années : 1995 à 2001
- Références : Stratégie temps réel et gestion de la fin des années 90
- Signes visuels : Volumes lisses réduits, ombres nettes, bruit de palette
- Clause de prompt : `Late nineties prerendered isometric game art, early three dimensional models baked into small sprites, smooth plasticky shading softened by palette dithering and slight pixel noise, sharp cast shadows in one direction, grassy tiled ground, medium resolution`

### 14. Donjon sombre à halo de torche

- id : `donjon-sombre-prerendu`
- Années : 1996 à 2001
- Références : Diablo, Fallout
- Signes visuels : Brun, rouille, noir, halo de lumière, pierre et débris
- Clause de prompt : `Grim isometric dungeon crawler art, weathered stone, rust and bone rendered in gritty prerendered detail, small pool of warm torchlight fading quickly into black, desaturated brown palette, heavy shadows, oppressive mood, grainy medium resolution`

### 15. Décor peint de jeu de rôle

- id : `fond-peint-jeu-de-role`
- Années : 1998 à 2020
- Références : Baldur's Gate, Pillars of Eternity
- Signes visuels : Fond unique peint, textures riches, lumière naturelle, sans grille
- Clause de prompt : `Painted background for a classic computer role playing game, one seamless richly detailed high angle scene with no tile repetition, realistic stone, timber and foliage, subtle painterly brushwork, natural warm window light and cool shadows, lived in clutter`

### 16. Isométrie peinte aux ombres d'encre

- id : `peint-main-contraste`
- Années : 2010 à aujourd'hui
- Références : Hades, Bastion
- Signes visuels : Contours épais, ombres noires franches, néons rouges et verts, BD
- Clause de prompt : `Hand painted action game art seen from a high three quarter angle, bold black ink shadow shapes, thick confident outlines, comic book rendering, glowing crimson and emerald accents against deep purple darkness, ornate broken architecture, dramatic rim light`

### 17. Sprites pixel dans un décor 3D

- id : `hd2d-maquette-pixel`
- Années : 2018 à aujourd'hui
- Références : HD-2D : Octopath Traveler, Triangle Strategy
- Signes visuels : Personnages en pixels, lumières volumétriques, flou de profondeur
- Clause de prompt : `Modern hybrid retro diorama, flat pixel art character sprites standing inside a three dimensional environment with pixel textures, shallow depth of field, glowing bloom lights, drifting dust particles, rich volumetric sunbeams, cinematic evening color grading`

## Volume contemporain

### 18. Monde en voxels

- id : `voxel-cubes`
- Années : 2009 à aujourd'hui
- Références : MagicaVoxel, jeux à cubes
- Signes visuels : Tout en petits cubes, éclairage doux global
- Clause de prompt : `Voxel art diorama, every object and character assembled from small identical cubes on a three dimensional grid, stair stepped curves, flat colored cube faces, soft global illumination and ambient occlusion, orthographic camera, floating square base`

### 19. Îlot en low poly

- id : `low-poly-diorama`
- Années : 2013 à aujourd'hui
- Références : Dioramas low poly de jeux et de réseaux d'artistes
- Signes visuels : Facettes visibles, couleurs unies, îlot flottant
- Clause de prompt : `Low polygon floating island diorama, visibly faceted surfaces with flat shading and solid untextured colors, cone trees and angular rocks, orthographic isometric camera, bright soft sunlight, clean pastel background, exposed layered earth underneath`

### 20. Architecture impossible aux pastels

- id : `architecture-impossible-pastel`
- Années : 2014 à aujourd'hui
- Références : Monument Valley, Escher
- Signes visuels : Tours, escaliers paradoxaux, aplats, grand fond vide
- Clause de prompt : `Serene impossible architecture puzzle in perfect isometric projection, slender towers, arches and staircases connecting in paradoxical ways, smooth flat faces in soft coral, teal and sand, subtle gradients, very few details, tiny solitary figure, vast empty sky`

### 21. Maquette photographiée en macro

- id : `maquette-tilt-shift`
- Années : 2010 à aujourd'hui
- Références : Maquettes physiques, effet tilt-shift
- Signes visuels : Flou haut et bas, matières de maquette, figurines
- Clause de prompt : `Macro photograph of a handmade physical scale model viewed from a high angle, strong tilt shift blur above and below the focal band, painted resin, flock grass and tiny figurines, glossy highlights, sunny saturated colors, miniature scale feeling`

### 22. Pièce douillette en coupe

- id : `piece-cosy-rendu-doux`
- Années : 2019 à aujourd'hui
- Références : Tendance des chambres isométriques en 3D
- Signes visuels : Deux murs, mobilier rond, lumière de lampe, pastel
- Clause de prompt : `Cozy cutaway room render, two walls and a floor forming an open cube, rounded matte clay like furniture, many small personal objects and plants, warm lamp glow with soft bounced light and ambient occlusion, pastel palette, plain background`

### 23. Diorama en papier découpé et plié

- id : `papier-plie-diorama`
- Années : 2012 à aujourd'hui
- Références : Maquettes papier, pop-up
- Signes visuels : Plis, tranches, grain du carton, ombres réelles
- Clause de prompt : `Isometric paper craft diorama, structures folded and glued from thick matte colored cardstock, crisp creases, white cut edges, visible paper fibers, layered flat foliage, small tabs, soft real shadows from a single studio light, plain tabletop`

## Illustration vectorielle

### 24. Infographie isométrique d'entreprise

- id : `infographie-flat-iso`
- Années : 2014 à aujourd'hui
- Références : Illustrations de sites de services
- Signes visuels : Aplats sans contour, plateformes, petites personnes, bleu et violet
- Clause de prompt : `Flat vector isometric infographic, clean thirty degree geometry with three flat tones per object and no outlines, floating platforms, devices and small simplified people, blue and violet corporate palette with one warm accent, white background`

### 25. Trait isométrique monochrome

- id : `ligne-monochrome-iso`
- Années : 2015 à aujourd'hui
- Références : Schémas de documentation technique et jeux au trait
- Signes visuels : Trait seul d'épaisseur constante, aucune ombre, fond uni
- Clause de prompt : `Monoline isometric drawing, uniform thin strokes in a single dark ink on a plain cream background, strict thirty degree axes, no fills or shadows, sparse hatching on a few side faces, airy and diagrammatic, every edge clearly closed`

### 26. Isométrie en encres risographiques

- id : `riso-isometrique`
- Années : 2015 à aujourd'hui
- Références : Affiches de micro-édition
- Signes visuels : Deux encres, grain, décalage, papier
- Clause de prompt : `Isometric illustration printed by risograph, two spot inks in fluorescent orange and deep blue overprinting into dark brown, grainy stipple shading on side faces, slight misregistration, simple blocky architecture, uncoated off white paper`

## Écoles trop proches pour un modèle d'image

Jugement d'auditeur, à confirmer par des rendus à graine fixe.

| Paire ou groupe | Risque | Ce qui les sépare | Si les rendus se confondent |
|---|---|---|---|
| `tuiles-strategie-16bits`, `batisseur-ville-256`, `pixorama-ville-dense` | élevé | relief naturel ; grille urbaine sage ; densité et couleurs pures | fusionner les deux premières |
| `arcade-isometrie-naissante`, `micro-bichrome-salles` | moyen | couleurs primaires en cubes ; encre unique et trames | les deux restent viables |
| `hotel-pixel-social`, `batisseur-ville-256` | moyen | intérieur à contour noir ; ville sans contour | garder les deux |
| `prerendu-3d-annees-90`, `donjon-sombre-prerendu`, `fond-peint-jeu-de-role` | élevé | sprites sur gazon ; torche et noir ; scène peinte d'un bloc | fusionner la première avec la deuxième |
| `low-poly-diorama`, `voxel-cubes` | faible | facettes contre cubes | rien à faire |
| `piece-cosy-rendu-doux`, `maquette-tilt-shift`, `papier-plie-diorama` | moyen | rendu mat ; photo et flou ; plis et tranches | insister sur la matière |
| `infographie-flat-iso`, `axonometrie-architecte`, `ligne-monochrome-iso`, `planche-technique-eclatee` | élevé entre les trois dernières | accent coloré et ombres ; trait sur crème ; pièces écartées | retirer le trait monochrome |
| `rouleau-toit-ouvert`, `architecture-regle-chinoise` | moyen | toits ôtés et nuages dorés ; charpentes et lavis | les deux restent viables |

## Notes pour l'application

- L'isométrie vraie (axes à 30°) et la dimétrie 2:1 des jeux (environ 26,6°) diffèrent. La grille d'aperçu est en 2:1 : les écoles techniques et vectorielles à 30° ne s'y aligneront pas exactement. Prévoir la grille selon l'école.
- Les modèles d'image tiennent mal une projection parallèle stricte. Ajouter à la partie commune du prompt « orthographic, no vanishing point ».
- `rouleau-toit-ouvert`, `architecture-regle-chinoise` et `carte-picturale-vol-oiseau` sont des projections obliques ou axonométriques, pas des isométries. `peint-main-contraste` et `hd2d-maquette-pixel` sont des vues plongeantes, parfois en perspective : à garder comme 2.5D, avec la grille désactivée.
- `planche-technique-eclatee` convient à l'objet. Pour un personnage ou un portrait, désactiver l'éclaté ou masquer l'école.
- Portraits : en isométrie, proposer un buste en volume sur socle. Les écoles pixel perdent la ressemblance avec une image de référence.
- Le filtre « rétro » (pixelisation) dégrade les écoles en trait fin et en papier. Le limiter à la famille pixel.
- Les références citées servent à l'interface, jamais au prompt. La recherche a couvert Zaxxon, Q*bert, Filmation, Populous, SimCity, Diablo, Habbo, eBoy, Bollmann, les rouleaux japonais, le jiehua, Monument Valley et HD-2D. Les autres attributions (Tactics Ogre, Pillars of Eternity, Hades, Bastion, Octopath, Triangle Strategy, MagicaVoxel pour les années) et les bornes d'années des styles viennent de connaissances générales non revérifiées. Aucune source trouvée ne confirme que le jiehua relève d'une projection parallèle au sens strict.

## Sources

- [Graphismes isométriques en jeu vidéo, Wikipédia](https://en.wikipedia.org/wiki/Isometric_video_game_graphics)
- [2.5D, Wikipédia](https://en.wikipedia.org/wiki/2.5D)
- [Axonométrie, Aalto](https://digitaldesign.aalto.fi/digital-design-workflows/vector/2d-cad-drafting/drawing-3d-axonometry/)
- [Fukinuki yatai, Wikipédia](https://en.wikipedia.org/wiki/Fukinuki_yatai)
- [Peinture yamato-e, Met](https://www.metmuseum.org/en/essays/yamato-e-painting)
- [Jiehua, Wikipédia](https://en.wikipedia.org/wiki/Jiehua)
- [Bollmann, ICA Commission on Map Design](https://mapdesign.icaci.org/?p=540)
- [Cartes Bollmann, Geographicus](https://geographicus.com/P/RareMaps/bollmann)
- [Habbo, Engadget](https://www.engadget.com/2019-05-13-habbo-hotel-wandering-the-halls.html)
- [eBoy, Boing Boing](https://bbs.boingboing.net/t/hello-eboy-massive-compendium-of-the-premier-isometric-pixel-illustrator-group/39984)
- [HD-2D, HandWiki](https://handwiki.org/wiki/HD-2D)
- [Monument Valley, Wikipédia](https://en.wikipedia.org/wiki/Monument_Valley_(video_game))
