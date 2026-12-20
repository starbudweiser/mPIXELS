import Foundation

public final class ModuleRegistry {
    public static let shared = ModuleRegistry()
    public private(set) var modules: [LoadedRenderModule] = []

    public init() {
        reload()
    }

    public func reload() {
        var found: [LoadedRenderModule] = []
        let preferredOrder = [
            "pixel-art-90s",
            "fiche-personnage",
            "ligne-claire",
            "vecteur-plat",
            "isometrique-25d",
            "peinture-matte-90s",
            "comics-moderne",
            "dessin-anime"
        ]

        func scan(_ root: URL, isUser: Bool) {
            guard let items = try? FileManager.default.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { return }
            for dir in items {
                let manifestURL = dir.appendingPathComponent("module.json")
                guard FileManager.default.fileExists(atPath: manifestURL.path),
                      let data = try? Data(contentsOf: manifestURL),
                      let manifest = try? JSONDecoder().decode(RenderModuleManifest.self, from: data) else {
                    continue
                }
                let promptURL = dir.appendingPathComponent("prompts/default.txt")
                let tpl = (try? String(contentsOf: promptURL, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "{prompt}"
                let mod = LoadedRenderModule(manifest: manifest, directory: dir, promptTemplate: tpl, isUserInstalled: isUser)
                found.removeAll { $0.id == mod.id }
                found.append(mod)
            }
        }

        scan(Paths.bundledModulesDir, isUser: false)
        scan(Paths.userModulesDir, isUser: true)

        found.sort { a, b in
            let ia = preferredOrder.firstIndex(of: a.id) ?? 999
            let ib = preferredOrder.firstIndex(of: b.id) ?? 999
            if ia != ib { return ia < ib }
            return a.id < b.id
        }
        modules = found
    }

    public func module(id: String) -> LoadedRenderModule? {
        modules.first { $0.id == id } ?? modules.first
    }

    /// Valide un dossier ou paquet .mpixelsmod avant import ou via CLI.
    public func validate(at url: URL) -> [String] {
        var errors: [String] = []
        let manifestURL = url.appendingPathComponent("module.json")
        guard FileManager.default.fileExists(atPath: manifestURL.path) else {
            return ["module.json introuvable"]
        }
        do {
            let data = try Data(contentsOf: manifestURL)
            let m = try JSONDecoder().decode(RenderModuleManifest.self, from: data)
            if m.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { errors.append("id vide") }
            if m.filters.isEmpty { errors.append("au moins un filtre requis") }
            if m.resolutions.isEmpty { errors.append("résolutions manquantes") }
            let promptURL = url.appendingPathComponent("prompts/default.txt")
            if !FileManager.default.fileExists(atPath: promptURL.path) {
                errors.append("prompts/default.txt manquant")
            }
            for lang in L.supported {
                let lu = url.appendingPathComponent("lang/\(lang).json")
                if !FileManager.default.fileExists(atPath: lu.path) {
                    errors.append("lang/\(lang).json manquant")
                }
            }
        } catch {
            errors.append("module.json invalide : \(error.localizedDescription)")
        }
        return errors
    }

    /// Importe un plugin (.mpixelsmod dossier ou archive zip) dans le dossier Modules de l'utilisateur.
    public func importModule(from sourceURL: URL) throws -> LoadedRenderModule {
        var folderToCopy = sourceURL
        var tempDir: URL?
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: sourceURL.path, isDirectory: &isDir)

        if !isDir.boolValue {
            let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("mpixels-import-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
            tempDir = tmp
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            p.arguments = ["-x", "-k", sourceURL.path, tmp.path]
            guard (try? ProcRunner.run(p))?.status == 0 else {
                try? FileManager.default.removeItem(at: tmp)
                throw NSError(domain: "mPIXELS", code: 1, userInfo: [NSLocalizedDescriptionKey: "Archive .mpixelsmod invalide"])
            }
            if FileManager.default.fileExists(atPath: tmp.appendingPathComponent("module.json").path) {
                folderToCopy = tmp
            } else if let sub = try? FileManager.default.contentsOfDirectory(at: tmp, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]).first {
                folderToCopy = sub
            }
        }

        defer { if let t = tempDir { try? FileManager.default.removeItem(at: t) } }

        let errs = validate(at: folderToCopy)
        if !errs.isEmpty {
            throw NSError(domain: "mPIXELS", code: 2, userInfo: [NSLocalizedDescriptionKey: errs.joined(separator: ", ")])
        }

        let data = try Data(contentsOf: folderToCopy.appendingPathComponent("module.json"))
        let manifest = try JSONDecoder().decode(RenderModuleManifest.self, from: data)
        // L'id vient d'un fichier tiers : il ne doit jamais sortir du dossier des modules.
        let safeId = ProjectStore.safePathComponent(manifest.id, fallback: "")
        guard !safeId.isEmpty, safeId == manifest.id, safeId.count <= 64 else {
            throw NSError(domain: "mPIXELS", code: 2, userInfo: [NSLocalizedDescriptionKey: "Identifiant de module invalide : \(manifest.id)"])
        }
        let root = Paths.userModulesDir.standardizedFileURL
        let dest = root.appendingPathComponent(safeId, isDirectory: true).standardizedFileURL
        guard dest.deletingLastPathComponent().path == root.path else {
            throw NSError(domain: "mPIXELS", code: 2, userInfo: [NSLocalizedDescriptionKey: "Identifiant de module invalide"])
        }
        if FileManager.default.fileExists(atPath: dest.path) {
            try FileManager.default.removeItem(at: dest)
        }
        try FileManager.default.copyItem(at: folderToCopy, to: dest)
        reload()
        guard let loaded = module(id: manifest.id) else {
            throw NSError(domain: "mPIXELS", code: 3, userInfo: [NSLocalizedDescriptionKey: "Échec du chargement du module importé"])
        }
        return loaded
    }

    /// Détecte les consignes explicites de cadrage / angle / pose en FR, EN, ES, IT
    /// et retourne une directive anglaise impérative à placer en tête de prompt (crucial pour FIBO Edit & FLUX).
    public static func extractCameraPoseDirective(from userPrompt: String) -> (directive: String?, isThreeQuarter: Bool, isExplicitAngle: Bool) {
        let low = userPrompt.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        var parts: [String] = []
        var is34 = false
        var explicitAngle = false

        if low.contains("trois-quart") || low.contains("trois quart") || low.contains("3/4")
            || low.contains("three-quarter") || low.contains("three quarter")
            || low.contains("tres cuartos") || low.contains("tre quarti") {
            is34 = true
            explicitAngle = true
            parts.append("a clear 45-degree three-quarter view (head and shoulders clearly turned at 45 degrees, NOT front-facing)")
        } else if low.contains("de profil") || low.contains("side profile") || low.contains("strict profile")
            || low.contains("de perfil") || low.contains("di profilo") {
            explicitAngle = true
            parts.append("a strict 90-degree side profile view looking sideways (NOT front-facing)")
        } else if low.contains("de dos") || low.contains("vue de dos") || low.contains("back view")
            || low.contains("from behind") || low.contains("de espaldas") || low.contains("di schiena") {
            explicitAngle = true
            parts.append("a back view seen from behind")
        } else if low.contains("de face") || low.contains("cadre de face") || low.contains("front view")
            || low.contains("front-facing") || low.contains("de frente") || low.contains("frontale") {
            explicitAngle = true
            parts.append("a direct balanced front-facing view looking straight at the camera")
        }

        if low.contains("corps entier") || low.contains("en pied") || low.contains("full body") || low.contains("full-body")
            || low.contains("cuerpo entero") || low.contains("figura intera") {
            parts.append("full-body head-to-toe framing")
        }
        if low.contains("contre-plongee") || low.contains("contre plongee") || low.contains("low angle") || low.contains("low-angle") {
            parts.append("dramatic low-angle camera looking slightly upward")
        } else if low.contains("plongee") || low.contains("vue du dessus") || low.contains("high angle") || low.contains("top-down") {
            parts.append("elevated high-angle camera looking downward")
        }
        if low.contains("pose dynamique") || low.contains("dynamic pose") || low.contains("action pose") {
            parts.append("expressive dynamic body posture with clear motion and energy")
        }

        guard !parts.isEmpty else { return (nil, false, false) }
        return (parts.joined(separator: ", "), is34, explicitAngle)
    }

    /// Nuances artistiques distinctes par proposition (A, B, C, D...) pour offrir un vrai choix visuel,
    /// même avec une image de référence sur FIBO 2 Turbo ou FLUX.
    public static func variantArtisticDirection(index: Int, assetType: AssetType, isThreeQuarter: Bool, isExplicitAngle: Bool) -> String {
        if isThreeQuarter {
            let dirs = [
                "facing right (45-degree three-quarter turn to the right), warm golden key lighting, confident subtle expression",
                "facing left (45-degree three-quarter turn to the left), dramatic cool-amber rim lighting, focused expressive gaze",
                "facing right (35-degree three-quarter turn to the right, slight head tilt), crisp high-contrast cinematic lighting, slight charismatic smile",
                "facing left (50-degree three-quarter turn to the left, deeper profile emphasis), rich atmospheric side lighting, serious determined expression",
                "facing right (45-degree turn, slightly wider shoulders framing), soft directional studio light, relaxed natural expression",
                "facing left (45-degree turn, tighter dramatic close framing), bold chiaroscuro lighting, intense gaze",
                "facing right (40-degree turn, slight upward chin angle), warm sunset rim light, bold heroic expression",
                "facing left (40-degree turn, slight downward gaze), crisp cool rim light, thoughtful expression"
            ]
            return dirs[index % dirs.count]
        }

        switch assetType {
        case .portrait:
            let dirs = isExplicitAngle ? [
                "warm golden key lighting, calm confident expression, crisp shading",
                "dramatic cool-amber side rim lighting, focused intense expression, bolder contrast",
                "soft directional studio light from left, subtle warm smile, rich color depth",
                "cinematic high-contrast rim light from right, serious charismatic expression, fine detail emphasis"
            ] : [
                "slight natural three-quarter turn to the right, warm golden key lighting, confident subtle smile",
                "slight natural three-quarter turn to the left, dramatic cool-amber rim lighting, intense focused gaze",
                "balanced front-facing framing, soft directional studio light, warm expressive look",
                "subtle dynamic head tilt facing slightly right, crisp high-contrast side lighting, determined expression"
            ]
            return dirs[index % dirs.count]

        case .sprite:
            let dirs = [
                "classic three-quarter heroic ready stance facing right, warm directional lighting",
                "dynamic action-ready stance facing slightly left, dramatic rim lighting and bold contrast",
                "confident relaxed stance facing three-quarter right, vibrant color accents",
                "alert defensive stance with distinct silhouette readability, crisp high-contrast shading"
            ]
            return dirs[index % dirs.count]

        case .object:
            let dirs = [
                "clean iconic three-quarter hero angle, warm top-left specular highlight",
                "slightly elevated isometric-style angle, crisp dramatic rim light and rich material contrast",
                "bold front-three-quarter presentation, vibrant saturated finish and crisp edges",
                "angled dynamic hero display with ornate subtle surface highlights"
            ]
            return dirs[index % dirs.count]

        case .decor:
            let dirs = [
                "warm golden-hour atmospheric lighting, balanced wide establishing composition",
                "cool twilight / dramatic mood lighting, stronger foreground depth framing",
                "crisp bright daylight clarity, rich environmental storytelling details",
                "cinematic high-contrast rim lighting, slightly shifted camera vantage point"
            ]
            return dirs[index % dirs.count]
        }
    }

    /// Construit le prompt final Master HD (ou variante indexée) à partir des choix guidés.
    public func composePrompt(
        module: LoadedRenderModule,
        assetType: AssetType,
        userPrompt: String,
        background: OutputBackground,
        decorRatio: DecorRatio,
        hasLikeAsset: Bool,
        referenceCount: Int,
        sheetStyle: CharacterSheetStyle = .photoreal,
        styleOverlayModule: LoadedRenderModule? = nil,
        variantIndex: Int? = nil,
        variantCount: Int = 1
    ) -> String {
        let cleanUserPrompt = userPrompt.trimmingCharacters(in: .whitespacesAndNewlines)

        if module.supportsCharacterSheet {
            let sheetContext: String
            switch assetType {
            case .decor:
                sheetContext = "Complete production character reference sheet (16:9 horizontal studio board) showing full-body orthographic turnaround (front, three-quarter, side profile, back) aligned on the same ground line, plus 3 expressive facial close-ups and signature costume props on a clean neutral studio backdrop."
            case .sprite:
                sheetContext = "Full-body 360-degree orthographic turnaround model sheet: front view, three-quarter view, side profile view, and back view of the exact same character standing in neutral A-pose, strictly aligned head height and feet line on a clean neutral studio backdrop."
            case .portrait:
                sheetContext = "Character facial expression sheet showing a 3x2 grid of 6 consistent head-and-shoulders portraits of the exact same character: neutral, happy, angry, surprised, sad, and focused/determined, uniform studio lighting, no text."
            case .object:
                sheetContext = "Character costume breakdown and signature props sheet: detailed close-ups of fabrics, emblems, accessories, gear and alternate outfit elements belonging to the character, clean neutral studio backdrop."
            }

            let styleClause: String
            if let overlay = styleOverlayModule, overlay.id != module.id {
                let overlayHint = overlay.promptTemplate
                    .replacingOccurrences(of: "{asset_context}", with: "")
                    .replacingOccurrences(of: "{background_clause}", with: "")
                    .replacingOccurrences(of: "{prompt}", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                styleClause = "Render this entire character sheet in the visual style of \(overlay.name): \(overlayHint)"
            } else {
                styleClause = sheetStyle.promptClause
            }

            let bgClause = background == .chromaGreen
                ? "Clean uniform green screen studio background (#22B562) behind the character views for keying."
                : "Clean uniform neutral light-grey studio backdrop (#ECEAE5) with zero clutter."

            var refClause = ""
            if referenceCount > 0 {
                refClause = " Strictly preserve the facial identity, eyeglasses, hairstyle, build, and costume details of <image_1>."
            }
            var varClause = ""
            if let vi = variantIndex, variantCount > 1 {
                let sheetVars = [
                    "Design take A: classic iconic proportions and warm studio lighting.",
                    "Design take B: slightly sleeker silhouette, refined costume accents and crisp rim lighting.",
                    "Design take C: stronger heroic posture, richer fabric contrast and vivid color harmony.",
                    "Design take D: distinct subtle styling variations in outfit details and dynamic studio key light."
                ]
                varClause = " " + sheetVars[vi % sheetVars.count]
            }
            return Self.colorPriorityClause(cleanUserPrompt) + "\(module.promptTemplate) \(sheetContext) \(styleClause) \(bgClause) Character: \(cleanUserPrompt)\(refClause)\(varClause)"
        }

        // Les consignes de pose (tête et épaules tournées, expression) ne concernent que les personnages :
        // « vue de trois-quarts » pour un objet ou un décor ne doit pas y faire apparaître un buste.
        let poseInfo = (assetType == .portrait || assetType == .sprite)
            ? Self.extractCameraPoseDirective(from: cleanUserPrompt)
            : (directive: nil, isThreeQuarter: false, isExplicitAngle: false)
        let varDir: String? = (variantIndex != nil && variantCount > 1)
            ? Self.variantArtisticDirection(index: variantIndex!, assetType: assetType, isThreeQuarter: poseInfo.isThreeQuarter, isExplicitAngle: poseInfo.isExplicitAngle)
            : nil

        let assetContext: String
        switch assetType {
        case .decor:
            assetContext = "Full-bleed environment background scene (\(decorRatio.rawValue) composition), rich depth, no UI text, no borders."
        case .sprite:
            assetContext = "Full-body character sprite centered with clear stance and clean silhouette, no ground shadow clipping, no text."
        case .object:
            assetContext = "Single centered game object or icon, clean readable silhouette, subtle highlights, no hands, no text."
        case .portrait:
            if poseInfo.isExplicitAngle {
                assetContext = "Head-and-shoulders dialogue portrait, expressive face, crisp lighting, no text."
            } else {
                assetContext = "Head-and-shoulders dialogue portrait, expressive face, crisp lighting, no text."
            }
        }

        let bgClause: String
        if assetType == .decor {
            bgClause = "Complete painted background edge to edge."
        } else {
            bgClause = "Isolated on a completely flat uniform bright green screen background (#22B562) for clean keying, no green spill on subject. Hard clean silhouette: no glow, no light rays, no sparkles, no particles, no haze, smoke or aura around the subject."
        }

        // Directives d'action en TÊTE de prompt lorsqu'il y a une image de référence :
        // indispensable pour que FIBO 2 Edit et FLUX 3 réorientent réellement la pose (ex. 3/4, profil)
        // et opèrent une vraie transformation de style (au lieu de calquer la photo de face).
        var leadAction = ""
        if referenceCount > 0 {
            let imgTags = (1...min(referenceCount, 4)).map { "<image_\($0)>" }.joined(separator: " and ")
            if let poseDir = poseInfo.directive {
                let extraVar = varDir.map { ", \($0)" } ?? ""
                leadAction = "Turn and re-pose the subject from \(imgTags) into \(poseDir)\(extraVar), and completely redraw them in the target art style below (NOT a photograph, preserve exact facial likeness, eyeglasses, hair, beard and recognizable features). "
            } else if let vd = varDir {
                leadAction = "Re-pose and completely redraw the subject from \(imgTags) (\(vd)) in the target art style below (NOT a photograph, preserve exact facial likeness, eyeglasses, hair, beard and recognizable features). "
            } else {
                leadAction = "Completely redraw and transform the subject from \(imgTags) into the target art style below (NOT a photograph, preserve exact facial likeness, eyeglasses, hair, beard and recognizable features). "
            }
        } else if let poseDir = poseInfo.directive {
            let extraVar = varDir.map { " (\($0))" } ?? ""
            leadAction = "Camera and pose: \(poseDir)\(extraVar). "
        } else if let vd = varDir {
            leadAction = "Artistic framing and lighting: \(vd). "
        }

        var refClause = ""
        if hasLikeAsset && variantCount > 1 {
            refClause = " Create a fresh creative variation inspired by the style and identity of the first reference image."
        } else if hasLikeAsset {
            refClause = " Match the composition, pose and color harmony of the first reference image while elevating detail to Master HD."
        }

        let body = module.promptTemplate
            .replacingOccurrences(of: "{asset_context}", with: assetContext)
            .replacingOccurrences(of: "{background_clause}", with: bgClause)
            .replacingOccurrences(of: "{prompt}", with: cleanUserPrompt + refClause)

        return Self.colorPriorityClause(cleanUserPrompt) + leadAction + body
    }

    /// Les couleurs écrites dans la demande (« robe verte », « green wool dress ») passent avant la palette
    /// du module : sans cela, un style à palette marquée (ardoise, ocre) repeint tout le sujet à ses couleurs.
    /// On recopie en tête de prompt les morceaux de la demande qui nomment une couleur.
    public static func colorPriorityClause(_ userPrompt: String) -> String {
        let colors = ["red", "crimson", "scarlet", "orange", "yellow", "golden", "gold", "green", "emerald", "olive", "teal",
                      "turquoise", "cyan", "blue", "navy", "azure", "purple", "violet", "lilac", "pink", "magenta", "brown",
                      "beige", "tan", "white", "black", "grey", "gray", "silver", "copper", "bronze", "ginger", "auburn", "blond", "blonde",
                      "rouge", "orangé", "jaune", "doré", "dorée", "vert", "verte", "verts", "vertes", "bleu", "bleue", "bleus", "bleues",
                      "violet", "violette", "rose", "marron", "brun", "brune", "blanc", "blanche", "noir", "noire", "gris", "grise",
                      "argenté", "argentée", "roux", "rousse", "blonds"]
        let low = userPrompt.lowercased()
        var chunks = [low]
        for sep in [",", ";", ":", " and ", " with ", " holding ", " et ", " avec ", " tenant "] {
            chunks = chunks.flatMap { $0.components(separatedBy: sep) }
        }
        var found: [String] = []
        for c in chunks {
            let words = c.split(whereSeparator: { !$0.isLetter && $0 != "-" && $0 != "'" }).map(String.init)
            guard let i = words.firstIndex(where: { colors.contains($0) }) else { continue }
            // La couleur et le nom qu'elle qualifie : quelques mots autour, sans articles en tête.
            let lo = max(0, i - 2), hi = min(words.count, i + 4)
            var phrase = Array(words[lo..<hi])
            while let f = phrase.first, ["a", "an", "the", "of", "in", "un", "une", "le", "la", "les", "de", "du", "des", "over", "on", "sur"].contains(f) { phrase.removeFirst() }
            let p = phrase.joined(separator: " ")
            if !p.isEmpty && !found.contains(p) { found.append(p) }
        }
        guard !found.isEmpty else { return "" }
        return "Exact colors required, they override the style palette: \(found.prefix(6).joined(separator: "; ")). The style palette applies only to everything else. "
    }

    public static func dimensions(baseResolution: Int, assetType: AssetType, decorRatio: DecorRatio, isCharacterSheet: Bool = false) -> (Int, Int) {
        if isCharacterSheet {
            let h = decorRatio == .r43 ? Int(round(Double(baseResolution) * 3.0 / 4.0)) : Int(round(Double(baseResolution) * 9.0 / 16.0))
            return (baseResolution, h)
        }
        switch assetType {
        case .decor:
            let h = decorRatio == .r43 ? Int(round(Double(baseResolution) * 3.0 / 4.0)) : Int(round(Double(baseResolution) * 9.0 / 16.0))
            return (baseResolution, h)
        case .sprite:
            let w = Int(round(Double(baseResolution) * 3.0 / 4.0))
            return (w, baseResolution)
        case .object, .portrait:
            return (baseResolution, baseResolution)
        }
    }
}
