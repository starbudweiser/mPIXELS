# État du développement de mPIXELS

Suivi étape par étape de la réalisation de **mPIXELS** (macOS SwiftUI/AppKit, Flat Round Doux, accent ambre `#e8a257`, 7 plugins `.mpixelsmod`, `mpixels-cli` + serveur MCP, 4 langues).

## Plan et avancement

- [x] **0. Maquettes & Documentation**
  - [x] Maquettes comparatives (`maquettes/maquettes.html`) — design validé : **Flat Round Doux** (rayon `8`, réglable `0–24`, ambre `#e8a257`).
  - [x] Maquettes détaillées 5 écrans (`maquettes/maquettes-detaillees.html`).
  - [x] Architecture (`ARCHITECTURE.md`), documentation complète (`docs/DOCUMENTATION.md`, `docs/GUIDE_PLUGINS.md`) et 2 PDF illustrés (`docs/pdf/`).
- [x] **1. Les 7 plugins `.mpixelsmod` réels & worker de traitement**
  - [x] `Resources/Modules/pixel-art-90s/` (Master HD, SVGA 98, VGA 92, 8-bit)
  - [x] `Resources/Modules/ligne-claire/` (Original HD, Encrage fin, Trame BD, Papier journal)
  - [x] `Resources/Modules/vecteur-plat/` (Original HD, Aplats 12c, Aplats 6c, Monochrome + export SVG)
  - [x] `Resources/Modules/isometrique-25d/` (Master HD, Rétro iso, Aplat tactique + grille iso 2:1)
  - [x] `Resources/Modules/peinture-matte-90s/` (Master HD, Gouache, Grain toile, Pellicule 90s)
  - [x] `Resources/Modules/comics-moderne/` (Master HD, Encrage fort, Trame Ben-Day, Noir & Blanc)
  - [x] `Resources/worker/pixel_worker.py` (toutes primitives de filtres, détourage + despill, export PNG/SVG)
- [x] **2. Cœur partagé `Sources/Core/` + `mpixels-cli` & Serveur MCP**
  - [x] `Paths.swift`, `L10n.swift` (`Resources/Lang/{fr,en,es,it}.json` — 161 clés × 4 langues)
  - [x] `ModuleRegistry.swift` (chargeur/validateur `.mpixelsmod` + import + passerelle inter-modules)
  - [x] `HostAuditor.swift` (matériel, outils locaux, caches IA, Claude Code & Antigravity, connexion MCP 1 clic)
  - [x] `Keychain.swift` + `Backends.swift` (Local `flux-image`/`calcul-lourd`, Cloud Gemini/OpenAI/Fal, Agent CLI)
  - [x] `ProjectStore.swift` (projets, Bible épinglée, recettes, historique Masters HD, sync MCP)
  - [x] `PostProcess.swift` (appel `pixel_worker.py` + extraction palette)
  - [x] `Sources/CLI/main.swift` (`mpixels-cli` + serveur MCP JSON-RPC stdio)
- [x] **3. Interface macOS SwiftUI / AppKit (`Sources/App/`)**
  - [x] `Theme.swift` (Flat Round Doux rayon dynamique `0–24`, ambre `#e8a257` / `#d98c3c`, Sombre/Clair sable/Auto, lettre `m` colorée)
  - [x] `Presence.swift` (icône barre de menus couleur ambre + `socleShow` + triple choix Barre/Dock/Les deux)
  - [x] `AboutWindow.swift` (`Starbudweiser & Gemini (Google)`, `♥ Soutenir le projet`) & `Updater.swift`
  - [x] Vues fidèles à la maquette : `StudioView`, `AuditView`, `HistoryBibleView`, `CatalogView`, `SettingsSheetView`
  - [x] Mode discret `--silent` et `--capture <png>` vérifié sur vraie fenêtre (Sombre + Clair sable)
- [x] **4. Icônes, scripts de build & tests**
  - [x] Icône plate fond ambre `#e8a257` + motif blanc `#FFFFFF` → `assets/AppIcon.icns` + icône dossier bleu nuit (`assets/FolderIcon.png`)
  - [x] `build_app.sh` (`mPIXELS.app` + `mPIXELS Dev.app` isolé), `release.sh`, `.github/FUNDING.yml`, `README.md`, `LICENSE`
  - [x] Tests automatisés (`tests/run_tests.sh`) : 4 langues, 7 plugins, worker filtres + SVG, CLI + serveur MCP
- [x] **5. Essai `.dev`, contrôle visuel et installation locale**
  - [x] Compilation zéro warning + tests passants + contrôle visuel sur `mPIXELS Dev.app`
  - [x] Installation locale dans `~/Applications/Applications Personnelles/mPIXELS.app`
  - [x] Notarisation & push GitHub (17/12/2026)
- [x] **6. Version 1.3 (16/12/2026)** : pose et variantes, HD 2048 maximum, hologramme, bibliothèque de prompts, « Imiter une création », Laboratoire
- [x] **7. Version 1.3.0 (17/12/2026)** : interfaces Leisure et Experte, styles par module, redessin, planche de poses, splash, CLI et MCP complétés, module Dessin animé
- [x] **8. Version 1.3.1 (17/12/2026)** : nouveau splash (la troupe sort du cartable, le logo passe du dessin aux cubes), logo dessiné dans la barre des deux interfaces, volet de comparaison sans liseré une fois replié
- [x] **9. Version 1.3.2 (17/12/2026)** : passe de débogage (processus qui ne se figent plus, annulation réelle, commande externe sans shell, garde-fous MCP et import de module), détourage rapide, interface plus légère ; téléchargement de modèle suivi hors des Réglages, empreintes SHA-256 vérifiées, mflux figé en 0.24.0, lot FLUX en un seul chargement, mise à jour vérifiée par signature avant échange
- [x] **10. Version 1.3.3 (19/12/2026)** : barre du haut à 52 px centrée sur les boutons de fenêtre, logo dessiné net.
- [x] **11. Version 1.3.4 (20/12/2026)** : test de production sur le Seau de Rivebois ; finalisation HD en CLI et MCP, style du Laboratoire sans consignes de scène, objets sans buste, détourage des poches et franges, export RGBA détouré.
- [x] **12. Version 1.3.5 (20/12/2026)** : planche de poses fiable pour un personnage au visage couvert (cagoule, masque, casque) : aucune bouche, dent ni peau redessinée, les émotions passent par les yeux et le corps ; deux bras exactement et bras non croisés malgré la référence ; la demande écrite passe avant la palette du style.
- [x] **13. Version 1.3.6 (20/12/2026)** : le Laboratoire lit jusqu'à 12 images d'exemple (regroupées en 4 planches pour le lecteur local), et prévient au-delà au lieu d'en ignorer sans le dire.
- [ ] Guides PDF à regénérer (ils décrivent l'ancienne interface)
- [x] Nouvelle icône « tourbillon »
