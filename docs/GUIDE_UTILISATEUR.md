# mPIXELS : guide utilisateur

Version 1.3.6 · macOS 15 ou plus (Apple Silicon) · DESKTOP MAC TOOLKIT

## 1. Présentation

mPIXELS crée des images de jeu, de bande dessinée ou d'interface à partir d'une idée ou d'une photo. Huit modules de rendu partagent le même parcours, et le calcul peut se faire sur le Mac, dans un service Cloud ou par un agent.

## 2. Installation et premier lancement

1. Téléchargez l'archive de la dernière version sur `github.com/starbudweiser/mPIXELS`, puis placez `mPIXELS.app` dans vos Applications.
2. Au premier lancement, l'audit du Mac détecte le matériel, les outils locaux, les modèles déjà présents et les agents compatibles. Il ne modifie aucun fichier.
3. S'il manque des modèles, téléchargez-les depuis les Réglages. Le transfert continue si vous fermez la fenêtre, et chaque fichier est vérifié avant usage.

L'audit reste accessible par « Audit du Mac... » dans le menu de la barre de menus.

## 3. Les deux interfaces

La bascule en haut à droite passe de Leisure à Experte.

### Leisure (par défaut)

**Prisme**

1. Choisissez Personnage, Objet ou Lieu.
2. Déposez une image ou décrivez votre idée.
3. Tournez la roue des styles.
4. Maintenez « Forger » : plus vous tenez, plus il y a de variantes (de 1 à 4).

**Troupe**

Un personnage validé peut être dessiné en huit poses, détourées sur fond transparent. Cliquez une pose pour la poser sur la planche, puis exportez « Planche + JSON ».

### Experte

1. **Quoi créer ?** Choisissez le module, puis Décor, Personnage, Objet ou Portrait. Une recette enregistrée peut tout préremplir.
2. **Décrivez votre idée.** Le bouton « Agrandir » donne plus de place.
3. **Images d'inspiration.** Ajoutez des fichiers, glissez-les sur la colonne de gauche ou imitez une de vos créations.
4. **Format de sortie.** 512, 1024 ou 2048 px, fond transparent ou fond vert. Les décors se font en 4:3 ou 16:9.

Lancez ensuite de 2 à 8 propositions. Au-dessus, les filtres du module s'appliquent en direct. Un double-clic ouvre une proposition en vue unique.

Actions sur la proposition choisie : finaliser en HD, demander des variantes, l'envoyer « Vers autre style... », dessiner une planche de poses, exporter.

Pendant un calcul local, la zone d'attente montre au choix des particules, le mini-jeu Casse-Pixels ou la progression.

### Présentation Aventure

C'est une autre vue de l'atelier : un mur des styles pour explorer, puis une phrase à compléter (« Je veux... façon... à partir de... ») pour composer.

## 4. Les modules

| Module | Usage | Sorties |
|---|---|---|
| Pixel Art 90–2000 | jeux d'aventure, sprites, portraits, décors | PNG transparent, indexé ou fond vert |
| Fiche Personnage | planche de référence (vues, expressions, tenues) | PNG, PDF |
| Ligne claire et BD | portraits de dialogue, illustrations | PNG transparent ou fond vert |
| Vecteur plat et icônes | icônes, badges, pictogrammes | SVG, PNG |
| Isométrique 2.5D | bâtiments, tuiles, accessoires en projection 2:1 | PNG transparent ou fond vert |
| Peinture matte 90s | décors peints | PNG |
| Comics US moderne | personnages, couvertures | PNG transparent ou fond vert |
| Dessin animé | des années 30 aux séries télé | PNG transparent ou fond vert |

Chaque module propose des écoles graphiques avec vignettes, plus de 90 en tout. Avec un style et une image, l'application lit le sujet et le redessine.

### Fiche Personnage

Le mode Rapide crée la planche d'un coup. Le mode Production dessine cinq vues et verrouille Profil, Dos et Expressions sur la vue de face. La fiche peut être épinglée dans la Bible et exportée en PDF.

## 5. Idées prêtes

384 prompts, soit 12 par module et par type d'image, dans les quatre langues. Six partent d'une image que vous fournissez, six se suffisent à eux-mêmes. Trois idées et un tirage au hasard s'affichent sous la consigne ; la galerie montre tout. Un clic affiche le prompt, un double-clic l'utilise.

## 6. Laboratoire : apprendre un style

1. Déposez 1 à 12 exemples, et si vous voulez votre propre image.
2. « Lire les exemples » écrit une description du style, que vous pouvez corriger. La lecture se fait sur le Mac ou avec Claude Code ; dans ce second cas, les exemples sont envoyés à Anthropic.
3. « Essayer » applique le style à votre image.
4. « Enregistrer comme style » ajoute un module.

Pour écrire un module à la main, voir [GUIDE_PLUGINS.md](GUIDE_PLUGINS.md).

## 7. Historique et Bible du projet

- L'historique conserve chaque lot avec ses masters HD. Un clic le recharge sans nouveau calcul.
- La Bible garde les références épinglées, ajoutées à chaque génération du projet, et le dossier d'export.
- Une recette enregistre module, taille, fond, filtre et options.

## 8. Moteurs

- **Local** : Z-Image Turbo et FIBO Edit pour les aperçus rapides, FLUX 3 Klein pour la finalisation HD. Un seul calcul lourd à la fois ; « Annuler » l'arrête.
- **Cloud** (facultatif) : Gemini, OpenAI, Fal.ai. Les clés restent dans le Trousseau macOS, et un coût estimé est demandé à confirmer avant chaque lot.
- **Agent ou CLI** : votre propre commande, lancée sans passer par le shell.

## 9. Réglages

- Thème Sombre, Clair sable ou Auto, et rayon des arrondis.
- Présence dans la barre de menus, le Dock ou les deux.
- Langue : français, anglais, espagnol, italien ou celle du système.
- Mises à jour : vérifiées chaque heure, installées seulement si la signature et Gatekeeper les valident, jamais pendant une génération.

## 10. Agents : MCP et `mpixels-cli`

`mpixels-cli mcp` lance le serveur MCP. La commande `mpixels-cli help` liste toutes les options.

```bash
mpixels-cli generate --module pixel-art-90s --type portrait --ref visage.png --variants 4
mpixels-cli export --batch lot_012 --variant B --filter era --out assets/portrait.png
```

`generate` rend des brouillons rapides ; `finalize` les redessine en HD. Les outils MCP n'écrivent que des images, dans votre dossier personnel ou sur un disque externe. La liste complète est dans [DOCUMENTATION.md](DOCUMENTATION.md).

## 11. Limites et licences

- La cohérence des poses n'est pas garantie : un détail peut changer de côté, et une pose peut rester proche de l'image de départ. « Redessiner » recommence la série.
- Les modèles gardent leurs licences. FIBO (CC BY-NC) est réservé au non commercial et peut être désactivé dans les réglages.
- mPIXELS est publié sous licence MIT, sans garantie.
