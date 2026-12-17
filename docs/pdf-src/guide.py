"""mPIXELS, guide de l'utilisateur (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide de l'utilisateur", "User guide"), "cover-guide.jpg")
d.cover(("Créer des images de jeu, de BD ou d'interface sur son Mac, avec des idées prêtes à lancer.",
         "Make game, comic and interface art on your Mac, with ideas ready to run."))
d.toc()

d.opener("1", ("Créer", "Creating"), ("Quatre étapes, les mêmes dans tous les styles.", "Four steps, the same in every style."), "start.jpg", ("Atelier", "Studio"))
d.add(title(("Atelier", "Studio"), ("La fenêtre principale", "The main window")) +
      shot("atelier", ("La colonne de gauche porte les quatre étapes.", "The left column holds the four steps.")) +
      text("Choisissez un style, puis le type d'image : décor, personnage, objet ou portrait. Décrivez votre idée, ajoutez au besoin vos images, réglez le format jusqu'à 2048 px. Chaque lot donne de 2 à 8 propositions.",
           "Pick a style, then the kind of image: scene, character, object or portrait. Describe your idea, add your own images if you like, set the size up to 2048 px. Each batch returns 2 to 8 proposals."),
      ("Créer", "Creating"))

d.opener("2", ("Idées prêtes", "Ready ideas"), ("336 prompts, sans rien rédiger.", "336 prompts, nothing to write."), "ideas.jpg", ("Bibliothèque", "Library"))
d.add(title(("Bibliothèque", "Library"), ("La galerie de prompts", "The prompt gallery")) +
      shot("galerie", ("Un clic montre le prompt, un double-clic l'utilise.", "Click to read the prompt, double-click to use it.")) +
      text("Il y a 12 idées par style et par type d'image. La moitié part d'une image que vous fournissez, l'autre se suffit à elle-même. Sous la consigne, une liste courte propose aussi trois idées et un tirage au hasard.",
           "There are 12 ideas per style and kind of image. Half start from an image you provide, the other half stand on their own. Under the prompt field, a short list also offers three ideas and a random pick."),
      ("Idées", "Ideas"))

d.opener("3", ("Laboratoire", "Lab"), ("Apprendre un style à partir d'exemples.", "Learn a style from examples."), "lab.jpg", ("Laboratoire", "Lab"))
d.add(title(("Laboratoire", "Lab"), ("Votre propre style", "Your own style")) +
      shot("labo", ("Image, exemple, essai et description du style.", "Image, example, test and style description.")) +
      steps([("Déposez 1 à 4 exemples, puis faites-les lire.", "Drop 1 to 4 examples, then have them read."),
             ("Corrigez la description et essayez-la sur votre image.", "Edit the description and try it on your image."),
             ("Enregistrez : le style rejoint la liste des modules.", "Save it: the style joins the module list.")]),
      ("Laboratoire", "Lab"))
d.add(title(("Confidentialité", "Privacy"), ("Où partent vos images", "Where your images go")) +
      text("En local, rien ne quitte le Mac : la lecture du style utilise le modèle de vision livré avec FLUX 3 Klein. Si vous choisissez Claude Code, les images d'exemple sont envoyées à Anthropic. Les services Cloud reçoivent vos références et demandent confirmation avant toute dépense.",
           "Locally, nothing leaves the Mac: style reading uses the vision model shipped with FLUX 3 Klein. If you choose Claude Code, the example images are sent to Anthropic. Cloud services receive your references and ask before spending anything."),
      ("Laboratoire", "Lab"))

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence", "License"), ("Libre et gratuit", "Free and open source")) +
      identity("mPIXELS fait partie du DESKTOP MAC TOOLKIT. Soutenir : github.com/sponsors/starbudweiser", "mPIXELS is part of the DESKTOP MAC TOOLKIT. Support: github.com/sponsors/starbudweiser"),
      ("Licence", "License"))
