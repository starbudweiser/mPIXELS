"""mPIXELS, créer un style (FR | EN)."""
from socle_pdf import *

d = Doc("plugins", ("Créer un style", "Making a style"), "cover-plugins.jpg")
d.cover(("Ce que contient un module de rendu, et comment en faire un.", "What a render module contains, and how to make one."))
d.toc()

d.opener("1", ("Les modules", "Modules"), ("Un même atelier, des styles interchangeables.", "One studio, swappable styles."), "start.jpg", ("Principe", "Basics"))
d.add(title(("Principe", "Basics"), ("Ce que l'appli fait, ce que le module apporte", "What the app does, what the module adds")) +
      text("L'appli gère les quatre étapes, les références, l'historique, la file des calculs et les exports. Un module apporte le texte de style, ses filtres en temps réel, ses formats d'export et sa bibliothèque de prompts. Sept modules sont livrés.",
           "The app handles the four steps, references, history, the compute queue and exports. A module brings the style text, its live filters, its export formats and its prompt library. Seven modules ship with the app."),
      ("Principe", "Basics"))
d.add(title(("Dossier", "Folder"), ("Les fichiers d'un module", "The files in a module")) +
      table((["Fichier", "Rôle"], ["File", "Role"]),
            [(["module.json", "Types, tailles, filtres, exports"], ["module.json", "Types, sizes, filters, exports"]),
             (["prompts/default.txt", "Texte du style"], ["prompts/default.txt", "Style text"]),
             (["prompts/library.json", "Idées prêtes, 4 langues"], ["prompts/library.json", "Ready ideas, 4 languages"]),
             (["lang/*.json", "Noms et libellés"], ["lang/*.json", "Names and labels"])]) +
      text("Placez le dossier dans ~/Library/Application Support/mPIXELS/Modules, ou importez-le depuis le catalogue.",
           "Put the folder in ~/Library/Application Support/mPIXELS/Modules, or import it from the catalogue."),
      ("Principe", "Basics"))

d.opener("2", ("Trois façons", "Three ways"), ("Au choix selon votre envie de régler.", "Depending on how much you want to tune."), "lab.jpg", ("Créer", "Making"))
d.add(title(("Créer", "Making"), ("Trois façons de faire un module", "Three ways to make a module")) +
      steps([("Le Laboratoire : des images d'exemple suffisent.", "The Lab: example images are enough."),
             ("Un agent IA, avec le prompt maître de docs/KIT_PROMPTING_PLUGIN.md.", "An AI agent, with the master prompt in docs/KIT_PROMPTING_PLUGIN.md."),
             ("À la main, en suivant docs/GUIDE_PLUGINS.md.", "By hand, following docs/GUIDE_PLUGINS.md.")]) +
      text("Vérifiez un module avec : mpixels-cli modules validate <dossier>", "Check a module with: mpixels-cli modules validate <folder>"),
      ("Créer", "Making"))

d.chapter("3", ("Licence et soutien", "License and support"))
d.add(title(("Licence", "License"), ("Libre et gratuit", "Free and open source")) +
      identity("mPIXELS fait partie du DESKTOP MAC TOOLKIT.", "mPIXELS is part of the DESKTOP MAC TOOLKIT."),
      ("Licence", "License"))
