# mPIXELS — Documentation complète

Application macOS native du DESKTOP MAC TOOLKIT dédiée à la création guidée d'assets graphiques par plugins de rendu spécialisés.

Auteurs : Starbudweiser & Gemini (Google), avec Claude Code (Anthropic). Licence MIT.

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

### Les 8 plugins inclus

| Plugin (`id`) | Usage principal | Filtres temps réel non destructifs | Formats d'export |
|---|---|---|---|
| **Pixel Art 90–2000** (`pixel-art-90s`) | Jeux d'aventure, portraits HD, sprites, objets, décors 4/3 et 16/9 | `Master HD`, `SVGA 98` (64 coul.), `VGA 92` (32 coul., Bayer doux), `8-bit` (16 coul., Bayer 4×4) | PNG RGBA transparent, PNG indexé, PNG fond vert `#22B562` |
| **Fiche Personnage** (`fiche-personnage`) | Planches de référence d'un personnage (vues, expressions, tenues) | Rendus photo, 3D, concept ou BD | PNG, PDF |
| **Ligne claire & BD** (`ligne-claire`) | Portraits de dialogue, bulles, illustrations éditoriales, bandes dessinées | `Original HD`, `Encrage fin`, `Trame BD`, `Papier journal` | PNG RGBA transparent, PNG fond vert |
| **Vecteur plat & Icônes** (`vecteur-plat`) | Icônes d'applis, badges, interfaces, pictogrammes, logos | `Original HD`, `Aplats 12 coul.`, `Aplats 6 coul.`, `Monochrome` | **SVG vectoriel natif**, PNG RGBA transparent |
| **Isométrique 2.5D** (`isometrique-25d`) | Bâtiments, tuiles, accessoires, cartes tactiques en projection 2:1 | `Master HD`, `Rétro iso`, `Aplat tactique`, grille isométrique 2:1 superposable | PNG RGBA transparent, PNG fond vert |
| **Peinture matte 90s** (`peinture-matte-90s`) | Décors peints à la main, plans cinématiques, illustrations riches | `Master HD`, `Gouache`, `Grain toile`, `Pellicule 90s` | PNG 16/9 et 4/3, PNG RGBA |
| **Comics US moderne** (`comics-moderne`) | Personnages, portraits, scènes dynamiques et couvertures style comics américain actuel | `Master HD`, `Encrage fort`, `Trame Ben-Day`, `Noir & Blanc` | PNG RGBA transparent, PNG fond vert, 4/3 & 16/9 |
| **Dessin animé** (`dessin-anime`) | Personnages et décors façon dessin animé, du caoutchouc des années 30 aux séries télé | `Master HD`, `Aplats cel` (24 coul.), `Trait renforcé`, `Pellicule TV`, `Noir & Blanc` | PNG RGBA transparent, PNG fond vert |

Chaque plugin propose aussi ses **écoles graphiques** (plus de 90 au total), chacune avec sa vignette : voir la section 10.

Pour créer ou personnaliser un plugin `.mpixelsmod`, consultez le document dédié : [GUIDE_PLUGINS.md](GUIDE_PLUGINS.md).

---

## 3. Gros plan sur le module Pixel Art 90–2000

La sortie va jusqu'à 2048 px de côté.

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

## 4. Bibliothèque de prompts

Chaque plugin fournit 12 idées prêtes à l'emploi par type d'asset (décor, personnage, objet, portrait), soit 384 en tout, dans les quatre langues. Six s'appuient sur une image fournie (un visage, un lieu, un objet à vous) et six se suffisent à elles-mêmes.

- **Dans la colonne** : sous la consigne, trois idées, un bouton `Au hasard` et `Voir d'autres idées`. Un clic remplit la consigne, qui reste modifiable.
- **Galerie** : des vignettes filtrées par style, type d'asset et avec ou sans image. Un clic affiche le prompt, un double-clic l'utilise.

## 5. Laboratoire : apprendre un style

Le Laboratoire s'ouvre depuis le menu des styles.

1. Déposez 1 à 12 exemples d'un style, et si vous voulez votre propre image.
2. `Lire les exemples` écrit une description du style, que vous pouvez corriger. La lecture se fait sur le Mac, avec le modèle de vision fourni avec FLUX 3 Klein, ou avec Claude Code (les exemples partent alors chez Anthropic).
3. `Essayer` applique la description à votre image avec FLUX.
4. `Enregistrer comme style` crée un module de rendu à côté des huit autres, avec sa propre bibliothèque de prompts.

## 6. Audit du Mac, exécution locale et services Cloud

Au premier lancement, mPIXELS inspecte l'environnement sans modifier aucun fichier et affiche un bilan clair.

![Écran d'audit du Mac et de configuration des moteurs](illustrations/ecran_02_audit_mac.png)

*L'audit détecte le matériel Apple Silicon, les outils locaux déjà présents, les modèles en cache et les agents compatibles.*

- **Mode local autonome** : si `flux-image`, Python/Pillow et des modèles en cache (comme FLUX 3 Klein) sont déjà présents sur le Mac, mPIXELS les réutilise directement sans doublon. Si aucun outil local n'est installé, l'application propose une sélection de modèles à télécharger et exécute la génération par elle-même. Tous les calculs lourds locaux passent par la file `calcul-lourd` (un seul calcul lourd à la fois sur le Mac), et `Annuler` arrête vraiment le processus en cours.
- **Téléchargement des modèles** : depuis les Réglages, un seul à la fois. Il continue si l'on ferme la fenêtre et sa progression se retrouve en la rouvrant. Chaque fichier est comparé à l'empreinte SHA-256 publiée par Hugging Face avant d'être gardé. `mflux` est installé en version figée (0.24.0).
- **Lots FLUX** : un lot de variantes charge FLUX 3 Klein une seule fois (worker `flux_batch_worker.py`), environ 23 % plus vite que quatre appels séparés.
- **Mode Cloud** : connecteurs optionnels pour Google Gemini (Nano Banana), OpenAI GPT-Image et Fal.ai. Les clés API sont stockées exclusivement dans le Trousseau macOS. Avant toute dépense, l'estimation de coût par lot s'affiche et demande confirmation.
- **Mode Agent / CLI externe** : permet de raccorder une passerelle CLI personnalisée ou un agent tiers. Le modèle de commande est découpé en arguments sans passer par le shell : un prompt ne peut pas exécuter de commande. Il reçoit aussi `MPIXELS_PROMPT` et `MPIXELS_OUT` en variables d'environnement.

---

## 7. Projets, Bible de style et historique non destructif

L'écran **Historique & Bible** regroupe la mémoire visuelle de chaque projet.

![Historique des lots et Bible de style du projet](illustrations/ecran_03_historique_bible.png)

- **Bible du projet** : dossier d'export par défaut, références de style et palette maîtresse **épinglées** (injectées automatiquement dans chaque nouvelle génération du projet).
- **Imiter une de mes créations** : à l'étape 3, on choisit une création par son image. La nouvelle reprend son cadrage, ses couleurs et sa lumière.
- **Aperçu `Sur décor`** : pose les variantes détourées devant un décor du projet pour contrôler la lisibilité en situation réelle.
- **Recettes nommées** : enregistre une combinaison complète (module, résolution, fond, filtre, options) pour la recharger d'un clic ou par son nom en CLI/MCP (`--preset rivebois-portrait-hd`).
- **Historique visuel synchronisé** : conserve les Masters HD de chaque lot, qu'il provienne de l'interface ou d'un agent MCP (repéré par la pastille `Agent MCP`).

---

## 8. Pilotage par agent : serveur MCP et `mpixels-cli`

mPIXELS embarque un binaire compagnon `mpixels-cli` (distinct de `mPIXELS` afin d'éviter tout conflit sur volume APFS insensible à la casse).

### Outils MCP exposés (`mpixels-cli mcp`)

| Outil MCP | Rôle |
|---|---|
| `mpixels_audit_host` | État du matériel, des modèles locaux, des services Cloud et des agents. |
| `mpixels_list_modules` | Modules de rendu, filtres et formats d'export. |
| `mpixels_list_presets` | Recettes du projet actif. |
| `mpixels_list_schools` | Styles proposés par chaque module. |
| `mpixels_list_prompts` | Idées de prompts d'un module, par type d'image. |
| `mpixels_generate_variants` | Lot de 1 à 8 variantes, avec style (`school`), idée (`idea`), références, `like_asset` ou recette. Avec un style et une référence, le sujet est redessiné. |
| `mpixels_describe_subject` | Traits d'un personnage ou d'un objet, plan d'un décor, lus en local. |
| `mpixels_pose_sheet` | Planche de poses d'un personnage validé, découpée sur fond transparent. |
| `mpixels_read_style` | Style d'images d'exemple, lu en local ou par Claude. |
| `mpixels_save_style` | Enregistre un style comme module utilisateur. |
| `mpixels_list_history` | Derniers lots du projet actif. |
| `mpixels_apply_filter` | Applique un filtre à une variante sans toucher au Master. |
| `mpixels_finalize_hd` | Redessine en Master HD un brouillon rapide, fidèle à sa pose et à son cadrage. À appeler avant l'export. |
| `mpixels_export_asset` | Exporte une variante en PNG (RGBA, indexé, fond vert) ou SVG. |

### Commandes en ligne

| Commande | Rôle |
|---|---|
| `audit` | Audit du Mac, en JSON. |
| `modules list`, `modules validate <chemin>`, `modules import <chemin>` | Modules installés, contrôle et import d'un dossier ou d'un `.mpixelsmod` (un identifiant qui sort du dossier des modules est refusé). |
| `presets [projet]` | Recettes. |
| `schools [--module]` | Styles proposés. |
| `prompts --module [--type]` | Idées de prompts. |
| `generate` | Lot de variantes (`--school`, `--idea`, `--ref`, `--like`, `--preset`, `--size`, `--ratio`, `--background`, `--variants`). |
| `poses <image> [--out] [--poses] [--module --school]` | Planche de poses. |
| `describe <image> [--type]` | Lecture du sujet. |
| `style read --ref … [--reader]`, `style save --name --style` | Laboratoire. |
| `history [--limit]` | Derniers lots. |
| `filter --batch --variant --filter` | Filtre sur une variante. |
| `export --batch --variant [--filter] [--format] [--out]` | Export. |
| `mcp` | Serveur MCP sur stdio. |
| `help` | Liste complète des options. |

Les outils MCP n'écrivent que des images (`png`, `svg`, `jpg`, `webp`, `pdf`), dans le dossier personnel ou sur un disque externe, et refusent d'écraser un fichier qui n'est pas une image. Les références passées à un outil doivent être de vraies images.

### Exemples

```bash
mpixels-cli schools --module pixel-art-90s

mpixels-cli generate --module pixel-art-90s --school aventure-cartoon-anguleux \
  --type portrait --ref visage.png --variants 4

mpixels-cli poses personnage.png --out poses/ --poses walk,run,sit

mpixels-cli finalize --batch lot_012 --variant B

mpixels-cli export --batch lot_012 --variant B --filter era --out assets/portrait.png
```

`generate` rend des brouillons rapides (le champ `draft` le signale) : `finalize` les redessine en HD, `--again` repart du brouillon si le résultat ne convient pas.

---

## 9. Réglages visuels, présence macOS et mises à jour

![Fenêtre des Préférences et fenêtre À propos de mPIXELS](illustrations/ecran_05_reglages_apropos.png)

- **Thème et arrondis** : choix entre **Sombre**, **Clair sable** et **Auto**, plus réglage en direct du **rayon des arrondis** (`Carré 0`, `Doux 8` par défaut, `Rond 16`, `Très rond 24` ou curseur libre).
- **Présence sur le Mac** : choix entre **Barre de menus** (icône couleur ambre, menu ouvert sur l'écran actif par `socleShow`), **Dock** ou **Les deux**.
- **Quatre langues** : français, anglais, espagnol et italien (langue du système par défaut).
- **Mises à jour automatiques** : vérification chaque heure sur GitHub Releases. La nouvelle version ne s'installe que si sa signature Developer ID (équipe `35KLMK53PN`) et Gatekeeper la valident, jamais pendant une génération. L'échange se fait par copie puis renommage : si une étape échoue, l'ancienne version reste en place.

---

## 10. Interface Leisure, styles et planche de poses

L'application s'ouvre sur l'interface **Leisure**. La bascule en haut à droite, ou les réglages, ramènent à l'atelier complet, dit **Experte**.

- **Prisme** : choisissez le sujet (personnage, objet ou lieu), déposez une image ou décrivez-le, faites tourner la roue des styles. La lame de l'arche compare votre image et le résultat. Maintenez « Forger » : plus longtemps, plus de variantes (de 1 à 4).
- **Troupe** : le personnage validé est dessiné en huit poses, découpées sur fond transparent. Cliquez une pose pour la mettre sur la planche, puis exportez-la en PNG avec son fichier de découpage JSON.

Avec un style et une image, l'application lit le sujet et le redessine au lieu de retoucher la photo. Pour un décor, elle n'en garde que le plan ; pour un objet, sa nature, ses pièces et ses couleurs.

La cohérence des poses n'est pas garantie : un détail peut changer de côté, et une pose peut rester proche de l'image de départ. « Redessiner » recommence la série.

Les modèles gardent leurs propres licences. mPIXELS vise le contenu non commercial ; FIBO, sous licence CC BY-NC, peut être désactivé dans les réglages.
