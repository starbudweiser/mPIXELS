"""mPIXELS, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Créer des images de jeu, de BD ou d'interface sur son Mac, à partir d'une idée ou d'une photo.",
         "Make game, comic and interface art on your Mac, from an idea or a photo."))
d.toc()

# 1
d.opener("1", ("Pourquoi mPIXELS", "Why mPIXELS"),
         ("Chaque style graphique a ses outils, ses réglages et ses consignes à rédiger. mPIXELS garde le même parcours pour tous et vous laisse choisir le style.",
          "Every art style comes with its own tools, settings and prompts to write. mPIXELS keeps one workflow for all of them and lets you pick the style."),
         "why.jpg", ("Présentation", "Overview"))

d.add(title(("Présentation", "Overview"), ("Ce que fait mPIXELS", "What mPIXELS does")) +
      cards([("Huit modules de rendu", "Pixel art, fiche personnage, ligne claire, vecteur plat, isométrique, peinture matte, comics et dessin animé, avec plus de 90 écoles graphiques en vignettes.",
              "Eight render modules", "Pixel art, character sheet, clear line, flat vector, isometric, matte painting, comics and cartoon, with more than 90 art schools shown as thumbnails."),
             ("Deux interfaces", "Leisure montre une image, une roue de styles et un bouton à maintenir. Experte donne tous les réglages de l'atelier.",
              "Two interfaces", "Leisure shows one image, a wheel of styles and a button you hold. Expert gives you every studio setting."),
             ("Local, Cloud ou agent", "Les modèles tournent sur le Mac. Gemini, OpenAI et Fal.ai sont facultatifs et affichent un coût avant de lancer.",
              "Local, cloud or agent", "Models run on your Mac. Gemini, OpenAI and Fal.ai are optional and show a cost before they start."),
             ("Un personnage, plusieurs poses", "Un personnage validé est redessiné en poses détourées, réunies sur une planche PNG avec son découpage JSON.",
              "One character, several poses", "An approved character is redrawn in cut-out poses, gathered on a PNG sheet with its JSON layout.")]),
      ("Présentation", "Overview"))

d.add(title(("Bibliothèque", "Library"), ("Des idées prêtes à l'emploi", "Ready-made ideas")) +
      shot("galerie", ("La galerie de prompts, filtrée par module et type d'image.", "The prompt gallery, filtered by module and kind of image."), width="86%") +
      text("384 prompts en quatre langues, avec ou sans image de départ.", "384 prompts in four languages, with or without a starting image."),
      ("Présentation", "Overview"))

# 2
d.opener("2", ("Comment ça marche", "How it works"),
         ("Une idée, un style, quelques propositions, puis la finition sur celle que vous gardez.",
          "An idea, a style, a few proposals, then finishing on the one you keep."),
         "how.jpg", ("Fonctionnement", "How it works"), right=True)

d.add(title(("Fonctionnement", "How it works"), ("En quatre étapes", "In four steps")) +
      steps([("<b>Choisir quoi créer.</b> Décor, personnage, objet ou portrait, dans le module de votre choix.",
              "<b>Choose what to make.</b> Scene, character, object or portrait, in the module you want."),
             ("<b>Décrire l'idée.</b> Écrivez-la ou prenez une idée prête, et ajoutez au besoin des images d'inspiration.",
              "<b>Describe the idea.</b> Write it or take a ready one, and add reference images if you like."),
             ("<b>Comparer.</b> Lancez de 2 à 8 propositions. Les filtres du module s'appliquent en direct, sans nouveau calcul.",
              "<b>Compare.</b> Run 2 to 8 proposals. The module's filters apply live, with no new render."),
             ("<b>Finaliser et exporter.</b> Passez la proposition choisie en HD, puis exportez-la : PNG transparent ou fond vert, SVG pour le vecteur, PDF pour la fiche personnage.",
              "<b>Finish and export.</b> Render the chosen proposal in HD, then export it: transparent or green-screen PNG, SVG for vector art, PDF for the character sheet.")]) +
      note(("L'historique garde chaque lot avec ses masters HD, et la Bible du projet retient vos références et vos recettes.",
            "History keeps every batch with its HD masters, and the project Bible holds your references and presets.")),
      ("Fonctionnement", "How it works"))

# 3
d.opener("3", ("En bref", "At a glance"),
         ("La fiche technique et les limites de mPIXELS.", "Technical facts and the limits of mPIXELS."),
         "brief.jpg", ("En bref", "At a glance"))

d.add(title(("En bref", "At a glance"), ("Fiche technique", "Facts and limits")) +
      table((["Sujet", "Détail"], ["Topic", "Detail"]),
            [(["Version", "1.3.6 · licence MIT"], ["Version", "1.3.6 · MIT license"]),
             (["Système", "macOS 15 ou plus · Apple Silicon"], ["System", "macOS 15 or later · Apple Silicon"]),
             (["Langues", "français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"]),
             (["Moteurs locaux", "Z-Image Turbo, FIBO Edit, FLUX 3 Klein"], ["Local engines", "Z-Image Turbo, FIBO Edit, FLUX 3 Klein"]),
             (["Automatisation", "serveur MCP et commande mpixels-cli"], ["Automation", "MCP server and mpixels-cli command"])]) +
      h3(("Les limites", "The limits")) +
      bullets([("La cohérence des poses n'est pas garantie : un détail peut changer de côté.", "Pose consistency is not guaranteed: a detail can switch sides."),
               ("Les services Cloud sont payants et reçoivent vos images de référence.", "Cloud services are paid and receive your reference images."),
               ("Le lecteur de style Claude Code envoie les exemples à Anthropic.", "The Claude Code style reader sends the examples to Anthropic."),
               ("Les modèles gardent leurs licences : FIBO (CC BY-NC) est réservé au non commercial et peut être désactivé.", "Models keep their own licenses: FIBO (CC BY-NC) is non-commercial only and can be turned off.")]),
      ("En bref", "At a glance"))

d.chapter("4", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mPIXELS fait partie du DESKTOP MAC TOOLKIT.", "mPIXELS is part of the DESKTOP MAC TOOLKIT.") +
      text(["mPIXELS est publié sous <b>licence MIT</b>, en l'état et sans garantie. Le code source est sur <b>github.com/starbudweiser/mPIXELS</b>."],
           ["mPIXELS is released under the <b>MIT license</b>, as is and without warranty. Source code is at <b>github.com/starbudweiser/mPIXELS</b>."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : entièrement facultatif. github.com/sponsors/starbudweiser",
            "<b>♥ Support the project</b>: entirely optional. github.com/sponsors/starbudweiser")) +
      stats([("8", ("modules de rendu", "render modules")), ("90+", ("écoles graphiques", "art schools")), ("384", ("prompts prêts", "ready prompts")), ("4", ("langues", "languages"))]),
      ("Licence", "License"))
