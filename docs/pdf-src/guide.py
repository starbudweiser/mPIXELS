"""mPIXELS, guide de l'utilisateur (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide de l'utilisateur", "User guide"), "cover-guide.jpg")
d.cover(("Créer des images de jeu, de BD ou d'interface sur son Mac, avec une photo, un style et un bouton.",
         "Make game, comic and interface art on your Mac, with one photo, one style and one button."))
d.toc()

d.opener("1", ("Leisure", "Leisure"), ("Une image, une roue de styles, un bouton.", "One image, a wheel of styles, one button."), "leisure.jpg", ("Leisure", "Leisure"))
d.add(title(("Leisure", "Leisure"), ("L'interface par défaut", "The default interface")) +
      shot("leisure", ("Votre image au centre, les styles sur la roue, Forger à droite.", "Your image in the middle, styles on the wheel, Forge on the right.")) +
      text("Déposez une photo ou décrivez votre idée, choisissez Personnage, Objet ou Lieu, puis faites tourner la roue des styles. Maintenez Forger : plus vous tenez, plus il y a de variantes. Les propositions arrivent en aperçu rapide, puis la finalisation en HD se fait sur celle que vous gardez.",
           "Drop a photo or describe your idea, pick Character, Object or Place, then spin the wheel of styles. Hold Forge: the longer you hold, the more variants you get. Proposals come back as quick previews, and the one you keep is finished in HD."),
      ("Leisure", "Leisure"))
d.add(title(("Troupe", "Troupe"), ("Un personnage, plusieurs poses", "One character, several poses")) +
      shot("troupe", ("L'onglet Troupe garde vos personnages validés.", "The Troupe tab keeps your approved characters.")) +
      steps([("Validez un personnage : il rejoint la troupe.", "Approve a character: it joins the troupe."),
             ("Dessinez ses poses : marche, course, de dos, assis et d'autres.", "Draw its poses: walking, running, from behind, sitting and more."),
             ("Chaque pose sort détourée sur fond transparent, avec le même visage.", "Each pose comes out cut on a transparent background, with the same face."),
             ("Exportez la planche en PNG avec sa description JSON, prête pour un jeu.", "Export the sheet as a PNG with its JSON layout, ready for a game.")]),
      ("Leisure", "Leisure"))

d.opener("2", ("Experte", "Expert"), ("Tous les réglages de l'atelier.", "Every studio setting."), "start.jpg", ("Experte", "Expert"), right=True)
d.add(title(("Atelier", "Studio"), ("La fenêtre principale", "The main window")) +
      shot("atelier", ("Les quatre étapes à gauche, les propositions à droite.", "The four steps on the left, the proposals on the right.")) +
      text("Choisissez un module, puis le type d'image : décor, personnage, objet ou portrait. Décrivez votre idée, ajoutez au besoin vos images d'inspiration et lancez de 2 à 8 propositions. Au-dessus, les rendus du module (Master HD, encrage, trame, noir et blanc) s'appliquent en direct. En bas : finaliser en HD, faire des variantes, passer à un autre style, dessiner une planche de poses ou exporter.",
           "Pick a module, then the kind of image: scene, character, object or portrait. Describe your idea, add inspiration images if you like and run 2 to 8 proposals. Above, the module's renders (Master HD, inking, halftone, black and white) apply live. At the bottom: finish in HD, make variants, switch to another style, draw a pose sheet or export."),
      ("Experte", "Expert"))
d.add(title(("Styles", "Styles"), ("Des écoles dans chaque module", "Schools inside every module")) +
      shot("styles", ("Un double-clic adopte l'école.", "Double-click to adopt a school.")) +
      text("Les huit modules contiennent plus de 90 écoles graphiques : cartoon des années 40, aventure peinte, pixel art VGA, ligne claire, comics de l'âge d'or. Chaque vignette montre le même modèle dessiné dans ce style. Le mode Redessiner lit votre image et redessine le sujet dans l'école choisie.",
           "The eight modules hold more than 90 art schools: 1940s cartoons, painted adventure games, VGA pixel art, clear line, golden-age comics. Each thumbnail shows the same model drawn in that style. Redraw mode reads your image and draws the subject again in the chosen school."),
      ("Experte", "Expert"))
d.add(title(("Historique", "History"), ("Rien ne se perd", "Nothing gets lost")) +
      shot("historique", ("Chaque lot garde ses masters HD.", "Every batch keeps its HD masters.")) +
      text("L'historique conserve chaque lot, avec sa consigne et ses masters. Un clic recharge un lot dans l'atelier pour changer de rendu ou le réexporter. La Bible du projet garde les références épinglées et les recettes enregistrées, que l'agent MCP peut aussi utiliser.",
           "History keeps every batch, with its prompt and its masters. One click reloads a batch into the studio to change the render or export it again. The project Bible keeps pinned references and saved recipes, which the MCP agent can use too."),
      ("Experte", "Expert"))

d.opener("3", ("Idées prêtes", "Ready ideas"), ("384 prompts, sans rien rédiger.", "384 prompts, nothing to write."), "ideas.jpg", ("Bibliothèque", "Library"))
d.add(title(("Bibliothèque", "Library"), ("La galerie de prompts", "The prompt gallery")) +
      shot("galerie", ("Un clic montre le prompt, un double-clic l'utilise.", "Click to read the prompt, double-click to use it.")) +
      text("Il y a 12 idées par module et par type d'image, dans les quatre langues. La moitié part d'une image que vous fournissez, l'autre se suffit à elle-même. Sous la consigne, une liste courte propose aussi trois idées et un tirage au hasard.",
           "There are 12 ideas per module and kind of image, in all four languages. Half start from an image you provide, the other half stand on their own. Under the prompt field, a short list also offers three ideas and a random pick."),
      ("Idées", "Ideas"))

d.opener("4", ("Laboratoire", "Lab"), ("Apprendre un style à partir d'exemples.", "Learn a style from examples."), "lab.jpg", ("Laboratoire", "Lab"), right=True)
d.add(title(("Laboratoire", "Lab"), ("Votre propre style", "Your own style")) +
      shot("labo", ("Votre image, les exemples, l'essai et la description du style.", "Your image, the examples, the test and the style description.")) +
      steps([("Déposez 1 à 12 exemples, puis faites-les lire.", "Drop 1 to 12 examples, then have them read."),
             ("Corrigez la description et essayez-la sur votre image.", "Edit the description and try it on your image."),
             ("Enregistrez : le style rejoint la liste des modules.", "Save it: the style joins the module list.")]),
      ("Laboratoire", "Lab"))
d.add(title(("Confidentialité", "Privacy"), ("Où partent vos images", "Where your images go")) +
      text("En local, rien ne quitte le Mac : la lecture du style utilise le modèle de vision livré avec FLUX 3 Klein. Si vous choisissez Claude Code, les images d'exemple sont envoyées à Anthropic. Les services Cloud reçoivent vos références et demandent confirmation avant toute dépense.",
           "Locally, nothing leaves the Mac: style reading uses the vision model shipped with FLUX 3 Klein. If you choose Claude Code, the example images are sent to Anthropic. Cloud services receive your references and ask before spending anything."),
      ("Laboratoire", "Lab"))

d.chapter("5", ("Moteurs et mises à jour", "Engines and updates"))
d.add(title(("Moteurs", "Engines"), ("Local d'abord", "Local first")) +
      table((["Moteur", "Usage"], ["Engine", "Use"]),
            [(["Z-Image Turbo", "Aperçus rapides sans référence"], ["Z-Image Turbo", "Quick previews without a reference"]),
             (["FIBO Edit", "Aperçus rapides avec vos images"], ["FIBO Edit", "Quick previews with your images"]),
             (["FLUX 3 Klein", "Finalisation HD, jusqu'à 2048 px"], ["FLUX 3 Klein", "HD finishing, up to 2048 px"]),
             (["Cloud (facultatif)", "Gemini, OpenAI, Fal.ai, avec devis"], ["Cloud (optional)", "Gemini, OpenAI, Fal.ai, with a quote"])]) +
      text("Les modèles se téléchargent depuis les Réglages ; le transfert continue si vous fermez la fenêtre, et chaque fichier est vérifié par son empreinte avant usage. Un seul calcul lourd tourne à la fois, et Annuler l'arrête vraiment.",
           "Models download from Settings; the transfer keeps going if you close the window, and every file is checked against its hash before use. Only one heavy job runs at a time, and Cancel really stops it."),
      ("Moteurs", "Engines"))
d.add(title(("Mises à jour", "Updates"), ("Automatiques et vérifiées", "Automatic and verified")) +
      text("mPIXELS cherche une nouvelle version chaque heure. Elle ne s'installe que si sa signature et Gatekeeper la valident, jamais pendant une génération, et l'ancienne version reste en place si l'échange échoue.",
           "mPIXELS checks for a new version every hour. It only installs once its signature and Gatekeeper approve it, never during a generation, and the old version stays in place if the swap fails.") +
      h3(("Pilotage par une IA", "Driven by an AI")) +
      text("La commande mpixels-cli et son serveur MCP génèrent, listent les modules et exportent depuis un agent comme Claude Code. Ils n'écrivent que des images, dans votre dossier personnel ou sur un disque externe.",
           "The mpixels-cli command and its MCP server generate, list modules and export from an agent such as Claude Code. They only write images, in your home folder or on an external drive."),
      ("Moteurs", "Engines"))

d.chapter("6", ("Licence et soutien", "License and support"))
d.add(title(("Licence", "License"), ("Libre et gratuit", "Free and open source")) +
      identity("mPIXELS fait partie du DESKTOP MAC TOOLKIT. Soutenir : github.com/sponsors/starbudweiser", "mPIXELS is part of the DESKTOP MAC TOOLKIT. Support: github.com/sponsors/starbudweiser"),
      ("Licence", "License"))
