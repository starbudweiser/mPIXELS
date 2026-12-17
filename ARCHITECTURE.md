# Architecture de mPIXELS

Application macOS native appartenant au **DESKTOP MAC TOOLKIT**, dédiée à la création guidée d'assets graphiques par modules de rendu spécialisés.

---

## 1. Décisions produit et design validées

- **Design** : **Flat Round Doux** (rayon par défaut `8 px`, réglable en direct dans les Préférences : `0` Carré · `8` Doux · `16` Rond · `24` Très rond + curseur libre), thèmes **Sombre / Clair sable / Auto**.
- **Couleur d'accent** : **Ambre** (`#e8a257` sombre / `#d98c3c` clair sable), lettre minuscule `m` de **mPIXELS** en ambre partout sauf dans les menus déroulants.
- **Iconographie** : icônes vectoriels uniquement (SF Symbols / SVG au trait). Icône d'appli plate fond ambre `#e8a257` + motif blanc `#FFFFFF` (mode sombre macOS). Icône de barre de menus en couleur (ambre) avec triple choix de présence : **Barre de menus / Dock / Les deux** (`statusItem.socleShow(menu)`).
- **Auteurs (« À propos »)** : `Starbudweiser & Gemini (Google)`.
- **Langues** : français (référence), anglais, espagnol, italien — aucune chaîne visible écrite en dur.

---

## 2. Vue d'ensemble des composants

```mermaid
flowchart LR
    UI["mPIXELS.app (SwiftUI + AppKit)"] --> Core["Core Engine (Swift)"]
    CLI["mpixels-cli (Binaire SPM)"] --> Core
    MCP["Serveur MCP (stdio / socket)"] --> Core

    Core --> Audit["HostAuditor (Matériel, outils, modèles, agents)"]
    Core --> Projects["ProjectStore (Bible, recettes, historique HD)"]
    Core --> Modules["ModuleRegistry (Plugins de rendu)"]
    Core --> Queue["GenerationQueue (calcul-lourd local / Cloud)"]

    Queue --> Local["Backends Locaux (flux-image / MLX / modèles téléchargés)"]
    Queue --> Cloud["Backends Cloud (Gemini / OpenAI / Fal.ai · Trousseau)"]
    Queue --> Agent["Passerelle Agent externe"]

    Core --> Post["PostProcessEngine (Filtres temps réel, détourage, despill)"]
```

### Binaires & empaquetage (compatible APFS insensible à la casse)
- `mPIXELS.app/Contents/MacOS/mPIXELS` : interface macOS (SwiftUI + AppKit), présence barre de menus / Dock, mise à jour auto GitHub Releases, fenêtre « À propos ».
- `mPIXELS.app/Contents/MacOS/mpixels-cli` : exécutable distinct (sans conflit de casse APFS) servant à la fois :
  - d'outil CLI (`mpixels-cli audit`, `generate`, `filter`, `export`, `modules`, `presets`),
  - de serveur MCP (`mpixels-cli mcp`) connectable en 1 clic à Claude Code et Antigravity.
- `mPIXELS.app/Contents/Resources/worker/` : script Python autonome (Pillow + NumPy, ou CoreImage/Metal pour l'aperçu temps réel) dédié au post-traitement haute précision (détourage chroma + despill, alignement de grille pixel, quantification palette maîtresse, tramage Bayer / Floyd-Steinberg, export PNG RGBA / indexé).

---

## 3. Système de modules par type de rendu

Chaque module est un bundle autonome chargé depuis `Resources/Modules/<id>/` ou `~/Library/Application Support/mPIXELS/Modules/<id>/`.

### Contrat `module.json`
```json
{
  "id": "pixel-art-90s",
  "version": "1.0.0",
  "nameKey": "mod.pixel90s.name",
  "assetTypes": ["decor", "sprite", "object", "portrait"],
  "resolutions": [512, 1024, 2048],
  "decorRatios": ["4:3", "16:9"],
  "supportsTransparency": true,
  "supportsChromaGreen": true,
  "masterQuality": "hd-pixel-crisp",
  "backends": ["local-flux-cli", "local-mlx", "cloud-gemini", "cloud-openai", "cloud-fal"],
  "filters": [
    { "id": "hd", "labelKey": "filter.master_hd" },
    { "id": "svga", "labelKey": "filter.svga98", "gridDiv": 2, "colors": 64, "dither": "none" },
    { "id": "vga", "labelKey": "filter.vga92", "gridDiv": 3, "colors": 32, "dither": "bayer2" },
    { "id": "oldie", "labelKey": "filter.oldie8", "gridDiv": 5, "colors": 16, "dither": "bayer4" }
  ],
  "exports": ["png-rgba", "png-indexed", "png-chroma-green"]
}
```

### Les 8 plugins livrés (`.mpixelsmod`)
1. **`pixel-art-90s` — Pixel Art 90–2000** : Master HD fin + filtres rétro temps réel (`Master HD` · `SVGA 98` · `VGA 92` · `8-bit`), détourage alpha natif + *despill* / fond vert chroma, décors `4/3` & `16/9`, export PNG RGBA / indexé / fond vert.
2. **`fiche-personnage` — Fiche personnage** : planches de référence (vues, expressions, tenues), rendus photo, 3D, concept ou BD, export PNG et PDF.
3. **`ligne-claire` — Ligne claire & BD** : encrage noir régulier, aplats mats, filtres temps réel (`Original HD` · `Encrage fin` · `Trame BD` · `Papier journal`).
4. **`vecteur-plat` — Vecteur plat & Icônes** : aplats géométriques nets, filtres (`Original HD` · `Aplats 12c` · `Aplats 6c` · `Monochrome`) et export **SVG vectoriel natif** + PNG RGBA.
5. **`isometrique-25d` — Isométrique 2.5D** : projection 2:1 constante, grille isométrique 2:1 superposable, filtres (`Master HD` · `Rétro iso` · `Aplat tactique`).
6. **`peinture-matte-90s` — Peinture matte 90s** : décors et scènes peints façon aventure PC classique, filtres (`Master HD` · `Gouache` · `Grain toile` · `Pellicule 90s`).
7. **`comics-moderne` — Comics US moderne** : encrage dynamique à noirs profonds, éclairages tranchés, filtres (`Master HD` · `Encrage fort` · `Trame Ben-Day` · `Noir & Blanc`).
8. **`dessin-anime` — Dessin animé** : du caoutchouc des années 30 aux séries télé, filtres (`Master HD` · `Aplats cel` · `Trait renforcé` · `Pellicule TV` · `Noir & Blanc`).

Chaque module déclare aussi ses écoles graphiques (`prompts/schools.json`, vignettes dans `prompts/schools/`), lues par `Sources/Core/Schools.swift`.

Pour chaque plugin, la génération produit **toujours** un Master HD très fin comme qualité minimale, puis la chaîne déclarative de filtres non destructifs s'applique en temps réel sans recalcul IA.

### Passerelle inter-modules & extensibilité
- Toute proposition validée peut être envoyée d'un clic comme image d'inspiration vers un autre module (`Ligne claire`, `Vecteur plat`, etc.) sans quitter la fenêtre.
- Les modules futurs implémentent le même protocole Swift `AssetRenderModule` (constructeur de prompt + filtres post-traitement + exporteurs).

---

### Bibliothèque et Laboratoire
- `Sources/Core/PromptLibrary.swift` lit `prompts/library.json` et les vignettes de chaque module.
- `Sources/Core/StyleLab.swift` lit un style (`worker/style_reader.py` en local, ou `claude -p`), l'essaie avec FLUX et l'enregistre comme module utilisateur.
- `Sources/App/LibraryViews.swift`, `LabView.swift` : galerie, liste, choix d'une création à imiter, Laboratoire.
- `tools/gen_thumbs.py` génère les vignettes manquantes.

---

## 4. Audit du système hôte & modes d'exécution

Exécuté automatiquement au premier lancement puis relançable à tout moment (`Prêt · Local ▾` → `Audit du Mac`) :

1. **Matériel** : puce Apple Silicon (`sysctl`), RAM unifiée, espace disque libre, disponibilité Metal.
2. **Outils locaux** : détection de `flux-image`, `calcul-lourd`, `python3` + Pillow/NumPy, `ffmpeg`.
3. **Cache modèles IA** : inspection non intrusive des caches existants (`~/.cache/huggingface`, dossier modèles local) pour réutiliser FLUX 3 Klein / LoRA sans doublon.
4. **Agents & MCP** : détection de Claude Code (`~/.claude`) et Antigravity (`~/.gemini`) avec proposition d'enregistrement MCP en 1 clic.
5. **Trois modes d'exécution** :
   - **Local autonome** : réutilise vos outils/modèles détectés, ou propose de télécharger une sélection curatée de modèles directement depuis l'appli (respect strict de `calcul-lourd` : 1 calcul lourd à la fois sur le Mac).
   - **Services Cloud** : Gemini (Nano Banana), OpenAI GPT-Image, Fal.ai — clés stockées uniquement dans le Trousseau macOS (`Keychain`), estimation de coût affichée et confirmation avant toute dépense.
   - **Agent / CLI externe** : délégation possible vers un outil CLI configuré ou un agent MCP.

---

## 5. Données, projets & synchronisation MCP/CLI

Stockage local sous `~/Library/Application Support/mPIXELS/` (séparé pour `.dev` : `mPIXELS Dev/`) :

```text
mPIXELS/
  config.json              # préférences UI (thème, rayon, présence), backend actif, budgets
  projects/
    <project-id>/
      project.json         # nom, dossier d'export, préfixes, références épinglées (Bible)
      presets/             # recettes nommées (ex. rivebois-portrait-hd.json)
      references/          # copies ou liens vers images d'inspiration & palette maîtresse
      batches/
        <batch-id>/
          meta.json        # module, prompt, graines, source (ui | mcp | cli), filtre actif
          v0_master.png    # Masters HD conservés (non destructifs)
          v0_alpha.png     # Version détourée prête pour filtres temps réel
```

- **Synchronisation visuelle MCP/CLI** : le serveur MCP et `mpixels-cli` écrivent dans le même `ProjectStore` et notifient l'appli via `DistributedNotificationCenter` (ou watcher FSEvents) : chaque lot créé par un agent apparaît aussitôt dans l'historique de mPIXELS.
- **Outils MCP exposés** :
  - `mpixels_audit_host`
  - `mpixels_list_modules` / `mpixels_list_presets`
  - `mpixels_generate_variants` (supporte `module`, `asset_type`, `prompt`, `references[]`, `like_asset`, `resolution`, `ratio`, `background`, `variants`, `preset`)
  - `mpixels_apply_filter` (applique `hd`/`svga`/`vga`/`oldie` sur un master existant)
  - `mpixels_export_asset` (exporte vers un chemin cible en PNG transparent / fond vert / indexé).

---

## 6. Organisation du code & cycle de build

```text
mPIXELS/
  Package.swift            # 2 produits SPM : mPIXELS (app) + mpixels-cli (CLI/MCP)
  Sources/
    App/                   # Interface SwiftUI
      App.swift            # Délégué, fenêtre, menus, options de capture (--screen, --ui, --capture…)
      AppState.swift       # État partagé, lancement et annulation des générations
      LeisureView.swift, TroupeView.swift, PoseViews.swift      # Interface Leisure, troupe, planche de poses
      StudioView.swift, SchoolViews.swift, LibraryViews.swift   # Interface Experte, écoles, galerie de prompts
      LabView.swift, SecondaryViews.swift                       # Laboratoire, Réglages, historique, catalogue
      WaitingArcadeView.swift, SplashView.swift                 # Écran d'attente (particules, casse-briques), splash
      ModelDownloader.swift # Téléchargement de modèle suivi hors des Réglages
      ImageCache.swift     # Cache d'images plafonné
      Updater.swift        # Mise à jour GitHub Releases : signature + Gatekeeper, échange sûr
      Presence.swift, Theme.swift, AboutWindow.swift, ModeSwitch.swift
    Core/                  # Bibliothèque partagée par l'app et mpixels-cli
      Backends.swift       # Moteurs local (FLUX, Z-Image, FIBO), Cloud, CLI externe, téléchargements vérifiés (SHA-256)
      ProcRunner.swift     # Processus enfants : stderr en fichier, registre, arrêt global
      HostAuditor.swift, ProjectStore.swift, ModuleRegistry.swift, PostProcess.swift
      PromptLibrary.swift, Schools.swift, StyleLab.swift, PoseSheet.swift, L10n.swift, Keychain.swift, Paths.swift, Models.swift
    CLI/
      main.swift           # Commandes CLI + serveur MCP JSON-RPC stdio (garde-fous sur les chemins)
  Resources/
    Lang/{fr,en,es,it}.json
    Modules/<8 modules>/   # module.json, prompts/, lang/
    worker/                # pixel_worker.py (post-traitement), flux_batch_worker.py (lot FLUX en un chargement),
                           # fast_batch_worker.py, fibo_batch_worker.py, style_reader.py
    splash/                # troupe.png, logo.png, logo-cubes.png
  docs/                    # Documentation, guides PDF (pdf-src → pdf, modèle Socle)
  build_app.sh             # Compile + signe Developer ID (mPIXELS.app et mPIXELS Dev.app)
  release.sh               # Notarisation + archive GitHub Release
  tests/run_tests.sh       # i18n (4 langues), post-process, contrat module, MCP, worker Python
```

---

## 7. Plan de réalisation par étapes (après votre « go »)

1. **Socle projet & UI fidèle à la maquette** : `Package.swift`, `Theme.swift` (Flat Round Doux rayon dynamique + ambre + Sombre/Clair sable), `L10n` (4 langues), fenêtre principale, `Presence.swift`, `AboutWindow.swift`, `Updater.swift`, icônes appli/dossier/barre de menus.
2. **Audit hôte & gestionnaire de modèles/Cloud** : `HostAuditor.swift`, écran d'audit guidé, détection `flux-image`/`calcul-lourd`/caches/agents, téléchargement autonome de modèles locaux, Trousseau Cloud.
3. **Cœur modulaire + module `Pixel Art 90–2000`** : `ModuleRegistry`, `ProjectStore` (Bible + recettes + historique Masters HD + « Comme un asset »), génération 2–8 variantes, détourage alpha + despill + fond vert chroma, filtres rétro temps réel (`Master HD` / `SVGA 98` / `VGA 92` / `8-bit`), aperçu « Sur décor », export PNG.
4. **CLI `mpixels-cli` & serveur MCP** : sous-commandes CLI, serveur MCP stdio, enregistrement 1 clic pour Claude Code / Antigravity, synchronisation live avec l'historique UI.
5. **Contrôle visuel, tests `.dev` & installation locale** : tests automatisés (4 langues, filtres, MCP), comparaison capture vraie fenêtre vs maquette dans les deux thèmes, test en `mPIXELS Dev.app`, installation locale via `build_all.sh mPIXELS`.
