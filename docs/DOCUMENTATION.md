# mPIXELS — Documentation complète

Application macOS native du DESKTOP MAC TOOLKIT dédiée à la création guidée d'assets graphiques par plugins de rendu spécialisés.

Auteurs : Starbudweiser & Gemini (Google). Licence MIT.

---

## 1. Présentation et principes directeurs

mPIXELS rassemble dans une interface unique et guidée la production d'assets graphiques pour le jeu vidéo, l'illustration, le web et les interfaces. L'application repose sur quatre choix simples :

1. **Un parcours guidé en 4 étapes, identique dans tous les styles.** L'utilisateur indique le type d'asset (Décor, Personnage, Objet / Icône ou Portrait), décrit son idée, glisse éventuellement une ou plusieurs images d'inspiration, puis choisit le format de sortie (`512`, `1024`, `2048`, fond transparent PNG ou fond vert chroma, proportion `4/3` ou `16/9` pour les décors).
2. **Une base Master HD systématique, suivie de filtres non destructifs temps réel.** Le moteur de génération produit toujours un rendu fin et détaillé comme base minimale. Si un projet demande un aspect plus ancien ou plus épuré (SVGA 98, VGA 92, 8-bit, trame BD, aplats vectoriels), la transformation s'applique en post-traitement instantané sans relancer le calcul IA.
3. **Des lots de propositions comparables d'un coup d'œil.** Chaque création produit de 2 à 8 variantes distinctes. L'utilisateur choisit celle qui lui convient, peut la décliner en 4 nouvelles propositions proches, la prévisualiser sur un décor du projet, puis l'exporter.
4. **Une autonomie complète entre local, Cloud et agents.** Au premier lancement, mPIXELS audite le Mac, réutilise les outils et modèles déjà en cache, propose de télécharger ses propres modèles locaux si nécessaire, accepte les services Cloud avec clés chiffrées dans le Trousseau macOS, et s'ouvre aux agents externes via un serveur MCP intégré et `mpixels-cli`.

![Atelier principal de mPIXELS en mode sombre Flat Round Doux](illustrations/ecran_01_atelier_sombre.png)

*L'atelier principal en design Flat Round Doux (rayon 8 px par défaut, accent ambre `#e8a257`). Les réglages avancés du module restent repliés tant qu'on n'en a pas besoin.*

![Atelier principal en mode clair sable](illustrations/ecran_01_atelier_clair.png)

*Le thème clair sable (`#ece3d0` / `#f7f1e3`, accent `#d98c3c`) suit automatiquement les réglages macOS ou se choisit dans les Préférences.*

---

## 2. La philosophie « Plugins » des modules de rendu

Le cœur de mPIXELS est conçu comme un hôte neutre autour duquel viennent se greffer des **plugins de rendu** (extension `.mpixelsmod`). Chaque plugin encapsule tout le savoir-faire d'une discipline graphique précise, pendant que l'application conserve la même ergonomie simple pour tous.

### Pourquoi une architecture en plugins ?

- **Un même geste pour des métiers différents.** Passer du pixel art rétro à la ligne claire BD ou à l'icône vectorielle ne force jamais l'utilisateur à réapprendre un nouvel écran. Les 4 étapes de la colonne gauche, les images d'inspiration, la Bible de projet, l'historique et la planche de propositions restent identiques.
- **Séparation stricte entre style de rendu et moteur IA.** Un plugin ne verrouille pas l'utilisateur sur un modèle particulier. Il déclare comment traduire une idée simple en consignes adaptées pour FLUX local, Gemini, OpenAI ou un agent CLI. Quand un meilleur modèle apparaît, tous les plugins existants en profitent sans réécriture.
- **Chaîne de finition spécifique par plugin.** Après la génération du Master HD, chaque plugin exécute sa propre chaîne de filtres temps réel non destructifs et ses propres formats d'export (PNG transparent, PNG indexé, fond vert chroma, SVG vectoriel).
- **Extensibilité sans toucher au cœur de l'application.** Ajouter un nouveau style graphique revient à déposer un dossier ou un paquet `.mpixelsmod` dans `~/Library/Application Support/mPIXELS/Modules/`. L'application le détecte, vérifie sa compatibilité avec l'audit du Mac et l'affiche dans le catalogue `+ Style`.
- **Passerelle inter-modules.** Une proposition validée dans un plugin peut être envoyée en un clic comme image d'inspiration dans un autre plugin (`Vers autre style...`), afin de décliner un même personnage ou objet en pixel art, en ligne claire et en icône vectorielle tout en préservant son identité visuelle.

![Catalogue des modules plugins de mPIXELS](illustrations/ecran_04_catalogue_modules.png)

*Le catalogue `+ Style` présente les plugins inclus, leur compatibilité matérielle et permet d'importer de nouveaux paquets `.mpixelsmod`.*

### Les 6 plugins inclus dès la version 1.0

| Plugin (`id`) | Usage principal | Filtres temps réel non destructifs | Formats d'export |
|---|---|---|---|
| **Pixel Art 90–2000** (`pixel-art-90s`) | Jeux d'aventure, portraits HD, sprites, objets, décors 4/3 et 16/9 | `Master HD`, `SVGA 98` (64 coul.), `VGA 92` (32 coul., Bayer doux), `8-bit` (16 coul., Bayer 4×4) | PNG RGBA transparent, PNG indexé, PNG fond vert `#22B562` |
| **Ligne claire & BD** (`ligne-claire`) | Portraits de dialogue, bulles, illustrations éditoriales, bandes dessinées | `Original HD`, `Encrage fin`, `Trame BD`, `Papier journal` | PNG RGBA transparent, PNG fond vert |
| **Vecteur plat & Icônes** (`vecteur-plat`) | Icônes d'applis, badges, interfaces, pictogrammes, logos | `Original HD`, `Aplats 12 coul.`, `Aplats 6 coul.`, `Monochrome` | **SVG vectoriel natif**, PNG RGBA transparent |
| **Isométrique 2.5D** (`isometrique-25d`) | Bâtiments, tuiles, accessoires, cartes tactiques en projection 2:1 | `Master HD`, `Rétro iso`, `Aplat tactique`, grille isométrique 2:1 superposable | PNG RGBA transparent, PNG fond vert |
| **Peinture matte 90s** (`peinture-matte-90s`) | Décors peints à la main, plans cinématiques, illustrations riches | `Master HD`, `Gouache`, `Grain toile`, `Pellicule 90s` | PNG 16/9 et 4/3, PNG RGBA |
| **Comics US moderne** (`comics-moderne`) | Personnages, portraits, scènes dynamiques et couvertures style comics américain actuel | `Master HD`, `Encrage fort`, `Trame Ben-Day`, `Noir & Blanc` | PNG RGBA transparent, PNG fond vert, 4/3 & 16/9 |

Pour créer ou personnaliser un plugin `.mpixelsmod`, consultez le document dédié : [GUIDE_PLUGINS.md](GUIDE_PLUGINS.md).

---

## 3. Gros plan sur le module Pixel Art 90–2000

Conçu à partir du pipeline de production du jeu *Le Seau de Rivebois*, ce module répond aux contraintes concrètes du jeu vidéo rétro et néo-rétro.

### Master HD comme standard minimum, dégradation à la demande

L'application génère toujours des variantes en qualité **Master HD** (traits propres, visage expressif, modelé par clusters nets, sans bouillie de tramage). Les filtres de dégradation s'appliquent ensuite en temps réel dans la barre supérieure des propositions :

![Comparaison entre le Master HD et les trois filtres de dégradation rétro](illustrations/degradation_comparatif.png)

*Un seul calcul IA produit le Master HD (à gauche). Les versions SVGA 98, VGA 92 et 8-bit sont calculées localement en quelques millisecondes et restent réversibles à tout moment.*

### Gestion native de la transparence et du fond vert chroma

Pour les portraits, personnages et objets, l'étape 4 propose un choix direct :

- **Transparent (PNG)** : détourage alpha automatique avec suppression des reflets verts (*despill*) sur les bords délicats (cheveux, fourrures, contours sombres). L'export produit directement un fichier `.PNG` RGBA prêt à intégrer.
- **Fond vert (détourage)** : conserve un arrière-plan vert chroma uni (`#22B562`) pour les workflows nécessitant un détourage manuel dans Photoshop, After Effects ou un moteur tiers.

Pour les **Décors**, cette ligne laisse automatiquement sa place au choix de proportion **`4/3`** (`512×384`, `1024×768`, `2048×1536`) ou **`16/9`** (`512×288`, `1024×576`, `2048×1152`).

---

## 4. Audit du Mac, exécution locale et services Cloud

Au premier lancement, mPIXELS inspecte l'environnement sans modifier aucun fichier et affiche un bilan clair.

![Écran d'audit du Mac et de configuration des moteurs](illustrations/ecran_02_audit_mac.png)

*L'audit détecte le matériel Apple Silicon, les outils locaux déjà présents, les modèles en cache et les agents compatibles.*

- **Mode local autonome** : si `flux-image`, Python/Pillow et des modèles en cache (comme FLUX 3 Klein) sont déjà présents sur le Mac, mPIXELS les réutilise directement sans doublon. Si aucun outil local n'est installé, l'application propose une sélection de modèles à télécharger et exécute la génération par elle-même. Tous les calculs lourds locaux passent par la file `calcul-lourd` (un seul calcul lourd à la fois sur le Mac).
- **Mode Cloud** : connecteurs optionnels pour Google Gemini (Nano Banana), OpenAI GPT-Image et Fal.ai. Les clés API sont stockées exclusivement dans le Trousseau macOS. Avant toute dépense, l'estimation de coût par lot s'affiche et demande confirmation.
- **Mode Agent / CLI externe** : permet de raccorder une passerelle CLI personnalisée ou un agent tiers.

---

## 5. Projets, Bible de style et historique non destructif

L'écran **Historique & Bible** regroupe la mémoire visuelle de chaque projet.

![Historique des lots et Bible de style du projet](illustrations/ecran_03_historique_bible.png)

- **Bible du projet** : dossier d'export par défaut, références de style et palette maîtresse **épinglées** (injectées automatiquement dans chaque nouvelle génération du projet).
- **Cohérence de série (`Comme un asset...`)** : aligne la taille relative, le cadrage et l'éclairage d'un nouvel asset sur un asset déjà validé.
- **Aperçu `Sur décor`** : pose les variantes détourées devant un décor du projet pour contrôler la lisibilité en situation réelle.
- **Recettes nommées** : enregistre une combinaison complète (module, résolution, fond, filtre, options) pour la recharger d'un clic ou par son nom en CLI/MCP (`--preset rivebois-portrait-hd`).
- **Historique visuel synchronisé** : conserve les Masters HD de chaque lot, qu'il provienne de l'interface ou d'un agent MCP (repéré par la pastille `Agent MCP`).

---

## 6. Pilotage par agent : serveur MCP et `mpixels-cli`

mPIXELS embarque un binaire compagnon `mpixels-cli` (distinct de `mPIXELS` afin d'éviter tout conflit sur volume APFS insensible à la casse).

### Outils MCP exposés (`mpixels-cli mcp`)

| Outil MCP | Rôle |
|---|---|
| `mpixels_audit_host` | Retourne l'état du matériel, des modèles locaux, des services Cloud et des modules installés. |
| `mpixels_list_modules` | Liste les plugins `.mpixelsmod` disponibles, leurs filtres et leurs formats d'export. |
| `mpixels_list_presets` | Liste les recettes enregistrées pour un projet donné. |
| `mpixels_generate_variants` | Lance un lot de 2 à 8 variantes Master HD (avec prompt, références, `like_asset`, résolution, ratio, fond ou recette). |
| `mpixels_apply_filter` | Applique un filtre temps réel non destructif sur un Master HD existant. |
| `mpixels_export_asset` | Exporte une variante choisie vers un chemin cible (`.PNG` RGBA/indexé/vert ou `.SVG`). |

### Exemples en ligne de commande

```bash
# Auditer le Mac et les modules disponibles
mpixels-cli audit --json

# Générer 4 variantes Pixel Art HD en s'appuyant sur une recette et deux références
mpixels-cli generate \
  --module pixel-art-90s \
  --preset rivebois-portrait-hd \
  --size 1024 \
  --background transparent \
  --variants 4 \
  --ref visage.png --ref style_90s.png \
  --prompt "Portrait de face d'un noble souriant en velours prune"

# Appliquer le filtre VGA 92 sur la variante B et exporter
mpixels-cli export --batch lot_012 --variant B --filter vga --out assets/portrait_noble.png
```

---

## 7. Réglages visuels, présence macOS et mises à jour

![Fenêtre des Préférences et fenêtre À propos de mPIXELS](illustrations/ecran_05_reglages_apropos.png)

- **Thème et arrondis** : choix entre **Sombre**, **Clair sable** et **Auto**, plus réglage en direct du **rayon des arrondis** (`Carré 0`, `Doux 8` par défaut, `Rond 16`, `Très rond 24` ou curseur libre).
- **Présence sur le Mac** : choix entre **Barre de menus** (icône couleur ambre, menu ouvert sur l'écran actif par `socleShow`), **Dock** ou **Les deux**.
- **Quatre langues** : français, anglais, espagnol et italien (langue du système par défaut).
- **Mises à jour automatiques** : vérification quotidienne sur GitHub Releases avec contrôle de la signature Developer ID avant remplacement.
