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
            "comics-moderne"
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
            try p.run()
            p.waitUntilExit()
            guard p.terminationStatus == 0 else {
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
        let dest = Paths.userModulesDir.appendingPathComponent(manifest.id, isDirectory: true)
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

    /// Construit le prompt final Master HD à partir des choix guidés.
    public func composePrompt(
        module: LoadedRenderModule,
        assetType: AssetType,
        userPrompt: String,
        background: OutputBackground,
        decorRatio: DecorRatio,
        hasLikeAsset: Bool,
        referenceCount: Int,
        sheetStyle: CharacterSheetStyle = .photoreal,
        styleOverlayModule: LoadedRenderModule? = nil
    ) -> String {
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
                refClause = " Strictly preserve the facial identity, hairstyle, build, and costume details of the provided reference image(s)."
            }
            return "\(module.promptTemplate) \(sheetContext) \(styleClause) \(bgClause) Character: \(userPrompt.trimmingCharacters(in: .whitespacesAndNewlines))\(refClause)"
        }

        let assetContext: String
        switch assetType {
        case .decor:
            assetContext = "Full-bleed environment background scene (\(decorRatio.rawValue) composition), rich depth, no UI text, no borders."
        case .sprite:
            assetContext = "Full-body character sprite centered with clear stance and clean silhouette, no ground shadow clipping, no text."
        case .object:
            assetContext = "Single centered game object or icon, clean readable silhouette, subtle highlights, no hands, no text."
        case .portrait:
            assetContext = "Head-and-shoulders dialogue portrait facing forward or three-quarter, expressive face, crisp lighting, no text."
        }

        let bgClause: String
        if assetType == .decor {
            bgClause = "Complete painted background edge to edge."
        } else {
            bgClause = "Isolated on a completely flat uniform bright green screen background (#22B562) for clean keying, no green spill on subject."
        }

        var refClause = ""
        if referenceCount > 0 {
            refClause = " Follow the art style, palette and identity of the provided reference image(s)."
        }
        if hasLikeAsset {
            refClause += " Match the exact camera framing, lighting direction and visual scale of the reference asset."
        }

        return module.promptTemplate
            .replacingOccurrences(of: "{asset_context}", with: assetContext)
            .replacingOccurrences(of: "{background_clause}", with: bgClause)
            .replacingOccurrences(of: "{prompt}", with: userPrompt.trimmingCharacters(in: .whitespacesAndNewlines) + refClause)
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
