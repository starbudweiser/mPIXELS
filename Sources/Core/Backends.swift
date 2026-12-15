import Foundation

public struct GenerationRequest {
    public var module: LoadedRenderModule
    public var assetType: AssetType
    public var prompt: String
    public var references: [String]
    public var likeAssetPath: String?
    public var baseResolution: Int
    public var customWidth: Int?
    public var customHeight: Int?
    public var decorRatio: DecorRatio
    public var background: OutputBackground
    public var variantCount: Int
    public var baseSeed: Int
    public var execMode: ExecMode
    public var cloudProvider: CloudProvider
    public var externalCLICommand: String
    public var source: String // "ui" | "mcp" | "cli"
    public var sheetMode: CharacterSheetMode
    public var sheetStyle: CharacterSheetStyle
    public var styleOverlayModule: LoadedRenderModule?
    public var characterTitle: String

    public init(
        module: LoadedRenderModule,
        assetType: AssetType,
        prompt: String,
        references: [String] = [],
        likeAssetPath: String? = nil,
        baseResolution: Int = 1024,
        customWidth: Int? = nil,
        customHeight: Int? = nil,
        decorRatio: DecorRatio = .r169,
        background: OutputBackground = .transparent,
        variantCount: Int = 4,
        baseSeed: Int = Int.random(in: 1000...9999),
        execMode: ExecMode = .local,
        cloudProvider: CloudProvider = .gemini,
        externalCLICommand: String = "",
        source: String = "ui",
        sheetMode: CharacterSheetMode = .fast,
        sheetStyle: CharacterSheetStyle = .photoreal,
        styleOverlayModule: LoadedRenderModule? = nil,
        characterTitle: String = ""
    ) {
        self.module = module
        self.assetType = assetType
        self.prompt = prompt
        self.references = references
        self.likeAssetPath = likeAssetPath
        self.baseResolution = baseResolution
        self.customWidth = customWidth
        self.customHeight = customHeight
        self.decorRatio = decorRatio
        self.background = background
        self.variantCount = max(1, min(8, variantCount))
        self.baseSeed = baseSeed
        self.execMode = execMode
        self.cloudProvider = cloudProvider
        self.externalCLICommand = externalCLICommand
        self.source = source
        self.sheetMode = sheetMode
        self.sheetStyle = sheetStyle
        self.styleOverlayModule = styleOverlayModule
        self.characterTitle = characterTitle
    }
}

public enum GenerationEngine {
    /// Catalogue de modèles locaux curatés téléchargeables si l'utilisateur n'a pas encore d'outil local.
    public struct CuratedLocalModel: Identifiable, Codable {
        public var id: String
        public var name: String
        public var summary: String
        public var sizeLabel: String
        public var ramLabel: String
        public var hfRepo: String
    }

    public static let curatedLocalModels: [CuratedLocalModel] = [
        CuratedLocalModel(id: "flux-3-klein", name: "FLUX 3 Klein (MLX)", summary: "Génération multi-références rapide, qualité Master HD recommandée.", sizeLabel: "8,4 Go", ramLabel: "16 Go RAM", hfRepo: "black-forest-labs/FLUX.1-schnell"),
        CuratedLocalModel(id: "birefnet-alpha", name: "BiRefNet Détourage Alpha", summary: "Détourage propre sur fonds complexes en complément du fond vert.", sizeLabel: "920 Mo", ramLabel: "4 Go RAM", hfRepo: "ZhengPeng7/BiRefNet"),
        CuratedLocalModel(id: "sdxl-retro-fine", name: "SDXL Fine Style", summary: "Alternative légère pour séries rapides de 6 à 8 variantes.", sizeLabel: "6,5 Go", ramLabel: "12 Go RAM", hfRepo: "stabilityai/sdxl-turbo")
    ]

    public static func generateBatch(
        request: GenerationRequest,
        projectDir: URL,
        onProgress: ((Int, Int) -> Void)? = nil
    ) throws -> BatchRecord {
        let batchId = "lot_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 100...999))"
        let batchDir = projectDir.appendingPathComponent("batches/\(batchId)", isDirectory: true)
        try FileManager.default.createDirectory(at: batchDir, withIntermediateDirectories: true)

        let dims = ModuleRegistry.dimensions(
            baseResolution: request.baseResolution,
            assetType: request.assetType,
            decorRatio: request.decorRatio,
            isCharacterSheet: request.module.supportsCharacterSheet
        )
        let targetW = request.customWidth ?? dims.0
        let targetH = request.customHeight ?? dims.1

        var allRefs = request.references.filter { FileManager.default.fileExists(atPath: $0) }
        if let like = request.likeAssetPath, FileManager.default.fileExists(atPath: like), !allRefs.contains(like) {
            allRefs.insert(like, at: 0)
        }

        // Mode Production Fiche Personnage : génération séquentielle verrouillée (Face -> 3/4 -> Profil -> Dos -> Expressions) + assemblage Master HD & PDF
        if request.module.supportsCharacterSheet && request.sheetMode == .production {
            return try generateProductionCharacterSheet(
                request: request,
                batchId: batchId,
                batchDir: batchDir,
                targetW: targetW,
                targetH: targetH,
                initialRefs: allRefs,
                onProgress: onProgress
            )
        }

        let fullPrompt = ModuleRegistry.shared.composePrompt(
            module: request.module,
            assetType: request.assetType,
            userPrompt: request.prompt,
            background: request.background,
            decorRatio: request.decorRatio,
            hasLikeAsset: request.likeAssetPath != nil,
            referenceCount: allRefs.count,
            sheetStyle: request.sheetStyle,
            styleOverlayModule: request.styleOverlayModule
        )

        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        var variants: [VariantRecord] = []

        for idx in 0..<request.variantCount {
            onProgress?(idx + 1, request.variantCount)
            let letter = letters[idx]
            let seed = request.baseSeed + idx
            let masterURL = batchDir.appendingPathComponent("v\(letter)_master.png")
            let alphaURL = batchDir.appendingPathComponent("v\(letter)_alpha.png")
            let previewURL = batchDir.appendingPathComponent("v\(letter)_preview.png")

            try runSingleImage(
                prompt: fullPrompt,
                references: allRefs,
                width: targetW,
                height: targetH,
                seed: seed,
                outputURL: masterURL,
                mode: request.execMode,
                cloudProvider: request.cloudProvider,
                externalCLI: request.externalCLICommand
            )

            // Post-traitement initial : alpha (si non décor et non fiche studio) + aperçu Master HD
            let keepFullBackdrop = request.assetType == .decor || (request.module.supportsCharacterSheet && request.background != .chromaGreen)
            let effectiveBG: OutputBackground = keepFullBackdrop ? .chromaGreen : request.background
            if keepFullBackdrop {
                try? FileManager.default.copyItem(at: masterURL, to: alphaURL)
                try? FileManager.default.copyItem(at: masterURL, to: previewURL)
            } else {
                try PostProcess.apply(
                    sourcePath: masterURL.path,
                    outputPath: alphaURL.path,
                    operations: [],
                    width: targetW,
                    height: targetH,
                    background: .transparent,
                    format: "png-rgba"
                )
                try PostProcess.apply(
                    sourcePath: effectiveBG == .transparent ? alphaURL.path : masterURL.path,
                    outputPath: previewURL.path,
                    operations: [],
                    width: targetW,
                    height: targetH,
                    background: effectiveBG,
                    format: effectiveBG == .transparent ? "png-rgba" : "png-chroma-green"
                )
            }

            let pal = PostProcess.extractPalette(sourcePath: alphaURL.path, count: 8)
            variants.append(VariantRecord(
                id: letter,
                label: L.t("board.proposal", letter),
                seed: seed,
                masterPath: masterURL.path,
                alphaPath: alphaURL.path,
                previewPath: previewURL.path,
                paletteHex: pal
            ))
        }

        let defaultFilter = request.module.manifest.filters.first?.id ?? "hd"
        let batch = BatchRecord(
            id: batchId,
            createdAt: Date(),
            moduleId: request.module.id,
            assetType: request.assetType,
            prompt: request.prompt,
            width: targetW,
            height: targetH,
            decorRatio: request.decorRatio,
            background: request.background,
            activeFilterId: defaultFilter,
            selectedVariantId: variants.first?.id ?? "A",
            source: request.source,
            likeAssetId: request.likeAssetPath,
            references: allRefs,
            variants: variants
        )

        let metaURL = batchDir.appendingPathComponent("meta.json")
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try enc.encode(batch).write(to: metaURL, options: .atomic)
        return batch
    }

    /// Mode Production : génère les vues clés séparément (en verrouillant la Face comme référence maîtresse), assemble la planche HD et produit le PDF multi-pages.
    private static func generateProductionCharacterSheet(
        request: GenerationRequest,
        batchId: String,
        batchDir: URL,
        targetW: Int,
        targetH: Int,
        initialRefs: [String],
        onProgress: ((Int, Int) -> Void)?
    ) throws -> BatchRecord {
        let viewsDir = batchDir.appendingPathComponent("vues", isDirectory: true)
        try FileManager.default.createDirectory(at: viewsDir, withIntermediateDirectories: true)

        let styleClause: String
        if let overlay = request.styleOverlayModule, overlay.id != request.module.id {
            let hint = overlay.promptTemplate
                .replacingOccurrences(of: "{asset_context}", with: "")
                .replacingOccurrences(of: "{background_clause}", with: "")
                .replacingOccurrences(of: "{prompt}", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            styleClause = "Visual style of \(overlay.name): \(hint)"
        } else {
            styleClause = request.sheetStyle.promptClause
        }

        let bgClause = request.background == .chromaGreen
            ? "Clean uniform green screen studio background (#22B562)."
            : "Clean uniform neutral light-grey studio backdrop (#ECEAE5)."

        let viewSpecs: [(key: String, label: String, w: Int, h: Int, angle: String)] = [
            ("face", "FACE", 768, 1024, "Full-body front orthographic view facing directly forward, neutral A-pose, centered head-to-toe."),
            ("trois_quarts", "3/4", 768, 1024, "Full-body three-quarter front view of the EXACT same character, matching face, hair, proportions and outfit."),
            ("profil", "PROFIL", 768, 1024, "Full-body strict side profile view facing right of the EXACT same character, matching height and costume."),
            ("dos", "DOS", 768, 1024, "Full-body back view of the EXACT same character, matching hairstyle from behind, coat/outfit back and height."),
            ("expressions", "EXPRESSIONS", 1024, 768, "3x2 grid of 6 facial expression close-ups (neutral, happy, angry, surprised, sad, focused) of the EXACT same character.")
        ]

        var refs = initialRefs
        var assembledInput: [(label: String, path: String)] = []
        var subMap: [String: String] = [:]

        for (idx, spec) in viewSpecs.enumerated() {
            onProgress?(idx + 1, viewSpecs.count)
            let outURL = viewsDir.appendingPathComponent("\(spec.key).png")
            let refNote = refs.isEmpty ? "" : " Strictly match the exact character identity, face, hair, colors and outfit from the reference image(s)."
            let viewPrompt = "\(request.module.promptTemplate) \(spec.angle) \(styleClause) \(bgClause) Character: \(request.prompt)\(refNote)"
            try runSingleImage(
                prompt: viewPrompt,
                references: refs,
                width: spec.w,
                height: spec.h,
                seed: request.baseSeed + idx,
                outputURL: outURL,
                mode: request.execMode,
                cloudProvider: request.cloudProvider,
                externalCLI: request.externalCLICommand
            )
            // Verrouille la vue Face en tête des références pour garantir la constance des vues suivantes
            if idx == 0 {
                refs.insert(outURL.path, at: 0)
            }
            assembledInput.append((label: spec.label, path: outURL.path))
            subMap[spec.key] = outURL.path
        }

        let masterURL = batchDir.appendingPathComponent("vA_master.png")
        let alphaURL = batchDir.appendingPathComponent("vA_alpha.png")
        let previewURL = batchDir.appendingPathComponent("vA_preview.png")
        let pdfURL = batchDir.appendingPathComponent("vA_fiche_personnage.pdf")

        let title = request.characterTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "CHARACTER REFERENCE SHEET"
            : request.characterTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let styleName = request.styleOverlayModule?.name ?? request.sheetStyle.title

        try PostProcess.assembleCharacterSheet(
            views: assembledInput,
            outputPNG: masterURL.path,
            outputPDF: pdfURL.path,
            title: title,
            subtitle: "mPIXELS · \(styleName) · MODE PRODUCTION · \(viewSpecs.count) VUES",
            width: max(1600, targetW),
            height: max(900, targetH)
        )
        try? FileManager.default.copyItem(at: masterURL, to: alphaURL)
        try? FileManager.default.copyItem(at: masterURL, to: previewURL)

        let pal = PostProcess.extractPalette(sourcePath: subMap["face"] ?? masterURL.path, count: 8)
        let variants = [
            VariantRecord(
                id: "A",
                label: L.t("sheet.mode.production"),
                seed: request.baseSeed,
                masterPath: masterURL.path,
                alphaPath: alphaURL.path,
                previewPath: previewURL.path,
                paletteHex: pal,
                subViewPaths: subMap,
                pdfPath: pdfURL.path
            )
        ]

        let batch = BatchRecord(
            id: batchId,
            createdAt: Date(),
            moduleId: request.module.id,
            assetType: request.assetType,
            prompt: request.prompt,
            width: targetW,
            height: targetH,
            decorRatio: request.decorRatio,
            background: request.background,
            activeFilterId: "hd",
            selectedVariantId: "A",
            source: request.source,
            likeAssetId: request.likeAssetPath,
            references: refs,
            variants: variants
        )
        let metaURL = batchDir.appendingPathComponent("meta.json")
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try enc.encode(batch).write(to: metaURL, options: .atomic)
        return batch
    }

    private static func runSingleImage(
        prompt: String,
        references: [String],
        width: Int,
        height: Int,
        seed: Int,
        outputURL: URL,
        mode: ExecMode,
        cloudProvider: CloudProvider,
        externalCLI: String
    ) throws {
        switch mode {
        case .local:
            try runLocalFlux(prompt: prompt, references: references, width: width, height: height, seed: seed, outputURL: outputURL)
        case .cloud:
            try runCloud(provider: cloudProvider, prompt: prompt, references: references, width: width, height: height, outputURL: outputURL)
        case .agent:
            try runExternalCLI(command: externalCLI, prompt: prompt, references: references, width: width, height: height, seed: seed, outputURL: outputURL)
        }
    }

    private static func runLocalFlux(prompt: String, references: [String], width: Int, height: Int, seed: Int, outputURL: URL) throws {
        guard let flux = HostAuditor.which("flux-image") else {
            throw NSError(domain: "mPIXELS", code: 30, userInfo: [NSLocalizedDescriptionKey: "Outil local flux-image non détecté. Ouvrez Audit du Mac pour installer un modèle local ou activer un service Cloud."])
        }
        // Respect strict de la règle : 1 calcul lourd à la fois via calcul-lourd s'il existe
        let genW = min(max(width, 512), 1280)
        let genH = min(max(height, 512), 1280)
        let sizeArg = "\((genW / 16) * 16)x\((genH / 16) * 16)"

        var fluxArgs = [prompt, "-s", sizeArg, "--seed", String(seed), "-o", outputURL.path]
        for ref in references.prefix(4) {
            fluxArgs.append(contentsOf: ["-i", ref])
        }

        let p = Process()
        if let queueBin = HostAuditor.which("calcul-lourd") {
            p.executableURL = URL(fileURLWithPath: queueBin)
            p.arguments = [flux] + fluxArgs
        } else {
            p.executableURL = URL(fileURLWithPath: flux)
            p.arguments = fluxArgs
        }
        let errPipe = Pipe()
        p.standardOutput = Pipe()
        p.standardError = errPipe
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0, FileManager.default.fileExists(atPath: outputURL.path) else {
            let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw NSError(domain: "mPIXELS", code: 31, userInfo: [NSLocalizedDescriptionKey: "Génération locale échouée : \(err)"])
        }
    }

    private static func runCloud(provider: CloudProvider, prompt: String, references: [String], width: Int, height: Int, outputURL: URL) throws {
        guard let apiKey = Keychain.load(key: "cloud.\(provider.rawValue)") else {
            throw NSError(domain: "mPIXELS", code: 40, userInfo: [NSLocalizedDescriptionKey: "Clé API absente dans le Trousseau pour \(provider.displayName)."])
        }
        switch provider {
        case .gemini:
            let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-image-preview:generateContent?key=\(apiKey)")!
            var parts: [[String: Any]] = [["text": prompt]]
            for ref in references.prefix(3) {
                if let d = try? Data(contentsOf: URL(fileURLWithPath: ref)) {
                    parts.append(["inline_data": ["mime_type": "image/png", "data": d.base64EncodedString()]])
                }
            }
            let body: [String: Any] = [
                "contents": [["parts": parts]],
                "generationConfig": ["responseModalities": ["IMAGE"]]
            ]
            let data = try httpPostJSON(url: url, headers: [:], body: body)
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let cands = json["candidates"] as? [[String: Any]],
                  let content = cands.first?["content"] as? [String: Any],
                  let outParts = content["parts"] as? [[String: Any]],
                  let inline = outParts.compactMap({ $0["inlineData"] as? [String: Any] ?? $0["inline_data"] as? [String: Any] }).first,
                  let b64 = inline["data"] as? String,
                  let imgData = Data(base64Encoded: b64) else {
                throw NSError(domain: "mPIXELS", code: 41, userInfo: [NSLocalizedDescriptionKey: "Réponse Gemini sans image exploitable."])
            }
            try imgData.write(to: outputURL, options: .atomic)

        case .openai:
            let url = URL(string: "https://api.openai.com/v1/images/generations")!
            let sz = width == height ? "1024x1024" : (width > height ? "1536x1024" : "1024x1536")
            let body: [String: Any] = ["model": "gpt-image-1", "prompt": prompt, "size": sz, "n": 1]
            let data = try httpPostJSON(url: url, headers: ["Authorization": "Bearer \(apiKey)"], body: body)
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let items = json["data"] as? [[String: Any]],
                  let b64 = items.first?["b64_json"] as? String,
                  let imgData = Data(base64Encoded: b64) else {
                throw NSError(domain: "mPIXELS", code: 42, userInfo: [NSLocalizedDescriptionKey: "Réponse OpenAI sans image exploitable."])
            }
            try imgData.write(to: outputURL, options: .atomic)

        case .fal:
            let url = URL(string: "https://fal.run/fal-ai/flux-pro/v1.1")!
            let body: [String: Any] = ["prompt": prompt, "image_size": ["width": min(width, 1440), "height": min(height, 1440)]]
            let data = try httpPostJSON(url: url, headers: ["Authorization": "Key \(apiKey)"], body: body)
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let images = json["images"] as? [[String: Any]],
                  let imgUrlStr = images.first?["url"] as? String,
                  let imgUrl = URL(string: imgUrlStr) else {
                throw NSError(domain: "mPIXELS", code: 43, userInfo: [NSLocalizedDescriptionKey: "Réponse Fal.ai invalide."])
            }
            let imgData = try Data(contentsOf: imgUrl)
            try imgData.write(to: outputURL, options: .atomic)
        }
    }

    private static func runExternalCLI(command: String, prompt: String, references: [String], width: Int, height: Int, seed: Int, outputURL: URL) throws {
        let cmd = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else {
            try runLocalFlux(prompt: prompt, references: references, width: width, height: height, seed: seed, outputURL: outputURL)
            return
        }
        let expanded = cmd
            .replacingOccurrences(of: "{prompt}", with: prompt.replacingOccurrences(of: "\"", with: "\\\""))
            .replacingOccurrences(of: "{out}", with: outputURL.path)
            .replacingOccurrences(of: "{width}", with: String(width))
            .replacingOccurrences(of: "{height}", with: String(height))
            .replacingOccurrences(of: "{seed}", with: String(seed))
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["-lc", expanded]
        try p.run(); p.waitUntilExit()
        guard p.terminationStatus == 0, FileManager.default.fileExists(atPath: outputURL.path) else {
            throw NSError(domain: "mPIXELS", code: 50, userInfo: [NSLocalizedDescriptionKey: "Commande CLI externe échouée."])
        }
    }

    private static func httpPostJSON(url: URL, headers: [String: String], body: [String: Any]) throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 120
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let sem = DispatchSemaphore(value: 0)
        var outData: Data?
        var outErr: Error?
        URLSession.shared.dataTask(with: req) { d, resp, e in
            if let e = e { outErr = e }
            else if let http = resp as? HTTPURLResponse, http.statusCode >= 300 {
                let txt = d.flatMap { String(data: $0, encoding: .utf8) } ?? "HTTP \(http.statusCode)"
                outErr = NSError(domain: "mPIXELS", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: txt])
            } else {
                outData = d
            }
            sem.signal()
        }.resume()
        sem.wait()
        if let e = outErr { throw e }
        return outData ?? Data()
    }
}
