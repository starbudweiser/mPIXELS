import Foundation
import CryptoKit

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
    public var useFastDraft: Bool
    /// Avec une école choisie : lire les traits de l'image puis redessiner le sujet (au lieu de la retoucher).
    public var redesignSubject: Bool = false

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
        characterTitle: String = "",
        useFastDraft: Bool = true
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
        self.useFastDraft = useFastDraft
    }
}

public enum GenerationEngine {
    /// Plus grand côté autorisé en sortie (pas de 4096 pour l'instant).
    public static let maxOutputEdge = 2048

    /// Catalogue de modèles locaux curatés téléchargeables si l'utilisateur n'a pas encore d'outil local.
    public struct CuratedLocalModel: Identifiable, Codable {
        public var id: String
        public var folderName: String
        public var name: String
        public var summary: String
        public var sizeLabel: String
        public var ramLabel: String
        public var hfRepo: String
        /// Liste exacte de fichiers à télécharger (si non nil, seuls ces fichiers sont pris — évite de télécharger tout un dépôt).
        public var exactFiles: [String]?
    }

    public static let curatedLocalModels: [CuratedLocalModel] = [
        CuratedLocalModel(
            id: "z-image-turbo-mlx-4bit",
            folderName: "Z-Image-Turbo-mflux-4bit",
            name: "Z-Image-Turbo (MLX 4-bit · Rapide)",
            summary: "Choix multiples ultra-rapides (4 étapes, 1 seul chargement mémoire), puis finalisation Master HD avec FLUX.",
            sizeLabel: "5,9 Go",
            ramLabel: "12 Go RAM",
            hfRepo: "filipstrand/Z-Image-Turbo-mflux-4bit",
            exactFiles: nil
        ),
        CuratedLocalModel(
            id: "flux-3-klein",
            folderName: "FLUX-3-Image-Klein-MLX-8bit",
            name: "FLUX 3 Klein (MLX 8-bit)",
            summary: "Génération multi-références utilisée par flux-image (Master HD).",
            sizeLabel: "10,5 Go",
            ramLabel: "16 Go RAM",
            hfRepo: "VisualInference/FLUX-3-Image-Klein-MLX-8bit",
            exactFiles: nil
        ),
        CuratedLocalModel(
            id: "fibo-2-edit",
            folderName: "FIBO2-Edit-Turbo-MLX-4bit",
            name: "FIBO 2 Edit Turbo (MLX 4-bit)",
            summary: "Variantes rapides. Licence CC BY-NC 4.0 : usage non commercial seulement.",
            sizeLabel: "4,8 Go",
            ramLabel: "12 Go RAM",
            hfRepo: "Ouinche/FIBO2-Edit-Turbo-MLX-4bit",
            exactFiles: nil
        ),
        CuratedLocalModel(
            id: "birefnet-alpha",
            folderName: "BiRefNet",
            name: "BiRefNet Détourage Alpha (ONNX FP16)",
            summary: "Détourage alpha sur fonds complexes (réutilise ~/Modèles IA/BiRefNet s'il existe).",
            sizeLabel: "467 Mo",
            ramLabel: "4 Go RAM",
            hfRepo: "onnx-community/BiRefNet-ONNX",
            exactFiles: ["onnx/model_fp16.onnx"]
        ),
        CuratedLocalModel(
            id: "sdxl-turbo",
            folderName: "SDXL-Turbo",
            name: "SDXL Turbo (Alternative légère)",
            summary: "Uniquement proposé si ni FLUX ni FIBO ne sont installés sur ce Mac.",
            sizeLabel: "6,9 Go",
            ramLabel: "12 Go RAM",
            hfRepo: "stabilityai/sdxl-turbo",
            exactFiles: ["sd_xl_turbo_1.0_fp16.safetensors"]
        )
    ]

    /// Retourne le dossier cible exact d'un modèle en respectant le dossier central détecté (ex. ~/Modèles IA) ou personnalisé.
    public static func destinationURL(for model: CuratedLocalModel, installRoot: String) -> URL {
        URL(fileURLWithPath: installRoot, isDirectory: true).appendingPathComponent(model.folderName, isDirectory: true)
    }

    /// Retourne uniquement les modèles complémentaires indispensables manquants après analyse complète du système hôte.
    public static func visibleCuratedModels(for report: HostAuditReport) -> [CuratedLocalModel] {
        let allNames = (report.cachedModels + report.installedLocalModels).map { $0.lowercased() }

        let hasFastDraft = report.fastDraftModelPath != nil && report.mfluxPythonPath != nil
        let hasImageGen = report.fluxImagePath != nil
            || allNames.contains { $0.contains("flux") || $0.contains("sdxl") || $0.contains("sd3") || $0.contains("qwen-image") }
        let hasImageEdit = report.fiboImagePath != nil
            || allNames.contains { $0.contains("fibo") || $0.contains("flux-3") || $0.contains("flux3") }
        let hasAlphaMatting = report.birefnetModelPath != nil
            || allNames.contains { $0.contains("birefnet") || $0.contains("rmbg") || $0.contains("ben2") || $0.contains("matanyone") }

        var missing: [CuratedLocalModel] = []
        if !hasFastDraft {
            if let m = curatedLocalModels.first(where: { $0.id == "z-image-turbo-mlx-4bit" }) { missing.append(m) }
        }
        if !hasImageGen {
            let genId = report.ramGB >= 16 ? "flux-3-klein" : "sdxl-turbo"
            if let m = curatedLocalModels.first(where: { $0.id == genId }) { missing.append(m) }
        }
        if !hasImageEdit {
            if let m = curatedLocalModels.first(where: { $0.id == "fibo-2-edit" }) { missing.append(m) }
        }
        if !hasAlphaMatting {
            if let m = curatedLocalModels.first(where: { $0.id == "birefnet-alpha" }) { missing.append(m) }
        }
        return missing
    }

    /// Téléchargeur natif Hugging Face via URLSession (aucune dépendance huggingface-cli / pip requise).
    /// Installe dans le dossier détecté des modèles existants (ex. ~/Modèles IA/<Modèle>), ou dans Application Support/mPIXELS/Models s'il n'y en a pas.
    public static func downloadLocalModel(
        _ model: CuratedLocalModel,
        installRoot: String? = nil,
        onProgress: @escaping @Sendable (Double, String) -> Void
    ) async throws {
        let root = installRoot ?? HostAuditor.resolveModelsInstallRoot().path
        let destDir = destinationURL(for: model, installRoot: root)
        try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)

        // Marque immédiatement le dossier comme géré par mPIXELS (et en cours de téléchargement)
        // pour qu'il reste visible, reprenable et désinstallable même en cas d'interruption.
        let managedMarker = destDir.appendingPathComponent(".mpixels_managed")
        let downloadingMarker = destDir.appendingPathComponent(".downloading")
        let completeMarker = destDir.appendingPathComponent(".complete")
        try? FileManager.default.removeItem(at: completeMarker)
        try? "\(model.id)\n".write(to: managedMarker, atomically: true, encoding: .utf8)
        try? "downloading\n".write(to: downloadingMarker, atomically: true, encoding: .utf8)
        recordManagedInstall(model: model, destDir: destDir, isComplete: false)

        let token = readOptionalHFToken()
        guard let treeURL = URL(string: "https://huggingface.co/api/models/\(model.hfRepo)/tree/main?recursive=true") else {
            throw NSError(domain: "mPIXELS", code: 60, userInfo: [NSLocalizedDescriptionKey: "URL de modèle invalide"])
        }
        var treeReq = URLRequest(url: treeURL)
        treeReq.timeoutInterval = 30
        if let tok = token { treeReq.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization") }

        onProgress(0.02, "Connexion à Hugging Face...")
        let (treeData, treeResp) = try await URLSession.shared.data(for: treeReq)
        if let http = treeResp as? HTTPURLResponse, http.statusCode >= 400 {
            let reason = http.statusCode == 401 || http.statusCode == 403
                ? "Dépôt protégé (jeton Hugging Face requis dans ~/.cache/huggingface/token)"
                : "Erreur Hugging Face (HTTP \(http.statusCode))"
            throw NSError(domain: "mPIXELS", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: reason])
        }

        struct HFItem: Decodable {
            struct LFS: Decodable { let oid: String? }
            let type: String
            let path: String
            let size: Int64?
            let lfs: LFS?
        }
        let allItems = try JSONDecoder().decode([HFItem].self, from: treeData)
        let files: [HFItem]
        if let exact = model.exactFiles, !exact.isEmpty {
            let wanted = Set(exact)
            files = allItems.filter { $0.type == "file" && wanted.contains($0.path) }
        } else {
            files = allItems.filter { item in
                guard item.type == "file" else { return false }
                let low = item.path.lowercased()
                if low.hasPrefix(".") || low.contains(".git") || low.hasSuffix(".md") || low.hasSuffix(".png") || low.hasSuffix(".jpg") { return false }
                // Évite de télécharger en double les anciens formats .bin/.ckpt si des .safetensors sont présents
                if low.hasSuffix(".bin") || low.hasSuffix(".ckpt") || low.hasSuffix(".msgpack") || low.hasSuffix(".h5") { return false }
                return low.hasSuffix(".safetensors") || low.hasSuffix(".json") || low.hasSuffix(".txt") || low.hasSuffix(".onnx") || low.hasSuffix(".model") || low.hasSuffix(".jinja") || low.hasSuffix(".tiktoken") || low.hasSuffix(".spm")
            }
        }
        guard !files.isEmpty else {
            throw NSError(domain: "mPIXELS", code: 62, userInfo: [NSLocalizedDescriptionKey: "Aucun fichier de modèle téléchargeable trouvé sur \(model.hfRepo)"])
        }

        let totalBytes = max(1, files.reduce(Int64(0)) { $0 + ($1.size ?? 0) })
        var doneBytes: Int64 = 0

        let destRootPath = destDir.standardizedFileURL.path + "/"
        for file in files {
            try Task.checkCancellation()
            if file.path.hasPrefix("/") || file.path.contains("..") {
                continue
            }
            let targetURL = destDir.appendingPathComponent(file.path).standardizedFileURL
            guard targetURL.path.hasPrefix(destRootPath) else {
                continue
            }
            try FileManager.default.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)

            let expectedSize = file.size ?? 0
            if expectedSize > 0,
               let attrs = try? FileManager.default.attributesOfItem(atPath: targetURL.path),
               let existingSize = attrs[.size] as? Int64,
               existingSize == expectedSize {
                doneBytes += expectedSize
                let pct = min(0.99, Double(doneBytes) / Double(totalBytes))
                onProgress(pct, "\(file.path) (déjà présent)")
                continue
            }

            let encodedPath = file.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? file.path
            guard let fileURL = URL(string: "https://huggingface.co/\(model.hfRepo)/resolve/main/\(encodedPath)?download=true") else { continue }
            var req = URLRequest(url: fileURL)
            req.timeoutInterval = 3600
            if let tok = token { req.setValue("Bearer \(tok)", forHTTPHeaderField: "Authorization") }

            let fileStartBytes = doneBytes
            let labelName = URL(fileURLWithPath: file.path).lastPathComponent
            let dlMB = Double(fileStartBytes) / 1_048_576.0
            let totMB = Double(totalBytes) / 1_048_576.0
            onProgress(min(0.99, Double(fileStartBytes) / Double(totalBytes)), String(format: "%@ (%.0f / %.0f Mo)", labelName, dlMB, totMB))

            // Téléchargement natif sur disque (pas de boucle octet par octet), progression par délégué.
            let progressDelegate = DownloadProgressDelegate { written in
                let cur = fileStartBytes + written
                let pct = min(0.99, Double(cur) / Double(totalBytes))
                onProgress(pct, String(format: "%@ — %.0f / %.0f Mo (%.0f%%)", labelName, Double(cur) / 1_048_576.0, totMB, pct * 100.0))
            }
            let (downloaded, resp) = try await URLSession.shared.download(for: req, delegate: progressDelegate)
            defer { try? FileManager.default.removeItem(at: downloaded) }
            if let http = resp as? HTTPURLResponse, http.statusCode >= 400 {
                throw NSError(domain: "mPIXELS", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Échec sur \(labelName) (HTTP \(http.statusCode))"])
            }
            try Task.checkCancellation()
            let fileDone = ((try? FileManager.default.attributesOfItem(atPath: downloaded.path)[.size]) as? Int64) ?? 0
            guard expectedSize == 0 || fileDone == expectedSize else {
                throw NSError(domain: "mPIXELS", code: 63, userInfo: [NSLocalizedDescriptionKey: "\(labelName) incomplet (\(fileDone) / \(expectedSize) octets). Relancez le téléchargement."])
            }
            // Poids (fichiers LFS) : empreinte SHA-256 publiée par Hugging Face, contrôlée avant installation.
            if let expected = file.lfs?.oid?.lowercased(), expected.count == 64 {
                onProgress(min(0.99, Double(fileStartBytes + fileDone) / Double(totalBytes)), "\(labelName) — vérification de l'empreinte…")
                let actual = try sha256Hex(of: downloaded)
                guard actual == expected else {
                    throw NSError(domain: "mPIXELS", code: 64, userInfo: [NSLocalizedDescriptionKey: "\(labelName) : empreinte SHA-256 différente de celle publiée. Fichier refusé."])
                }
            }
            if FileManager.default.fileExists(atPath: targetURL.path) {
                try FileManager.default.removeItem(at: targetURL)
            }
            try FileManager.default.moveItem(at: downloaded, to: targetURL)
            doneBytes = fileStartBytes + max(expectedSize, fileDone)
        }

        try? FileManager.default.removeItem(at: downloadingMarker)
        try "ok\n".write(to: completeMarker, atomically: true, encoding: .utf8)
        recordManagedInstall(model: model, destDir: destDir, isComplete: true)

        // Enregistre l'empreinte initiale auprès de verif-poids si présent sur ce Mac (intégration transparente au pipeline utilisateur)
        if let verif = HostAuditor.which("verif-poids") {
            let vp = Process()
            vp.executableURL = URL(fileURLWithPath: verif)
            vp.arguments = [destDir.path]
            _ = try? ProcRunner.run(vp)
        }

        // Si c'est Z-Image-Turbo MLX, s'assurer que le moteur Python mflux est prêt (venv isolé partagé)
        if model.id == "z-image-turbo-mlx-4bit", HostAuditor.findMfluxPython() == nil {
            onProgress(0.95, "Installation du moteur MLX (mflux)...")
            try installMfluxRuntime()
        }

        onProgress(1.0, "\(model.name) installé dans \(destDir.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"))")
    }

    // MARK: - Registre & désinstallation des modèles installés par mPIXELS

    private static var managedRegistryURL: URL {
        Paths.sharedAppSupportModelsDir.appendingPathComponent(".mpixels_installed.json")
    }

    /// Vérifie si un dossier modèle géré est complet ou interrompu.
    public static func isModelDirectoryComplete(modelId: String, dir: URL) -> Bool {
        if HostAuditor.directoryHasIncompleteDownload(dir) { return false }
        if modelId == "z-image-turbo-mlx-4bit" {
            return HostAuditor.isCompleteZImageTurboDirectory(dir)
        }
        return FileManager.default.fileExists(atPath: dir.appendingPathComponent(".complete").path)
    }

    /// Retourne la liste des modèles installés (ou partiellement téléchargés) par mPIXELS (jamais les modèles préexistants de l'utilisateur).
    public static func managedInstalledModels() -> [ManagedLocalModelRecord] {
        let fm = FileManager.default
        var byPath: [String: ManagedLocalModelRecord] = [:]

        if let data = try? Data(contentsOf: managedRegistryURL),
           let decoded = try? JSONDecoder().decode([ManagedLocalModelRecord].self, from: data) {
            for var rec in decoded where fm.fileExists(atPath: rec.path) {
                rec.isComplete = isModelDirectoryComplete(modelId: rec.id, dir: URL(fileURLWithPath: rec.path))
                byPath[rec.path] = rec
            }
        }

        // Découvre aussi les dossiers portant .mpixels_managed OU un dossier curaté incomplet (.part / .downloading)
        let scanRoots = Set([
            Paths.sharedAppSupportModelsDir.path,
            Paths.localModelsDir.path,
            HostAuditor.resolveModelsInstallRoot(customPath: ProjectStore.shared.config.customModelsDir).path
        ])
        for root in scanRoots {
            guard let items = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for item in items where !item.hasPrefix(".") {
                let dir = URL(fileURLWithPath: root, isDirectory: true).appendingPathComponent(item, isDirectory: true)
                let managedMarker = dir.appendingPathComponent(".mpixels_managed")
                let curatedMatch = curatedLocalModels.first { $0.folderName == item || $0.id == item }
                let hasIncompleteCurated = curatedMatch != nil && HostAuditor.directoryHasIncompleteDownload(dir)

                if fm.fileExists(atPath: managedMarker.path) || hasIncompleteCurated {
                    let mid = (try? String(contentsOf: managedMarker, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
                        ?? curatedMatch?.id
                        ?? item
                    let name = curatedLocalModels.first(where: { $0.id == mid })?.name ?? item
                    let complete = isModelDirectoryComplete(modelId: mid, dir: dir)
                    if var existing = byPath[dir.path] {
                        existing.isComplete = complete
                        byPath[dir.path] = existing
                    } else {
                        byPath[dir.path] = ManagedLocalModelRecord(id: mid, name: name, path: dir.path, isComplete: complete)
                    }
                }
            }
        }
        return byPath.values.sorted { $0.name < $1.name }
    }

    private static func recordManagedInstall(model: CuratedLocalModel, destDir: URL, isComplete: Bool) {
        var list = managedInstalledModels()
        list.removeAll { $0.id == model.id || $0.path == destDir.path }
        list.append(ManagedLocalModelRecord(id: model.id, name: model.name, path: destDir.path, installedAt: Date(), isComplete: isComplete))
        if let data = try? JSONEncoder().encode(list) {
            try? data.write(to: managedRegistryURL, options: .atomic)
        }
    }

    /// Supprime définitivement un modèle installé (ou interrompu) par mPIXELS pour libérer l'espace disque, sans jamais toucher aux modèles préexistants.
    public static func uninstallManagedModel(_ record: ManagedLocalModelRecord) throws {
        let fm = FileManager.default
        let targetURL = URL(fileURLWithPath: record.path, isDirectory: true).standardizedFileURL
        let home = URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true).standardizedFileURL
        guard targetURL.path != home.path,
              targetURL.path != "/",
              targetURL.path != Paths.sharedAppSupportModelsDir.standardizedFileURL.path,
              targetURL.path != home.appendingPathComponent("Modèles IA").standardizedFileURL.path else {
            throw NSError(domain: "mPIXELS", code: 70, userInfo: [NSLocalizedDescriptionKey: "Chemin de désinstallation protégé."])
        }

        let marker = targetURL.appendingPathComponent(".mpixels_managed")
        let tracked = managedInstalledModels().contains { $0.path == record.path }
        let isIncompleteCurated = curatedLocalModels.contains { $0.folderName == targetURL.lastPathComponent || $0.id == record.id }
            && HostAuditor.directoryHasIncompleteDownload(targetURL)
        guard fm.fileExists(atPath: marker.path) || tracked || isIncompleteCurated else {
            throw NSError(domain: "mPIXELS", code: 71, userInfo: [NSLocalizedDescriptionKey: "Ce modèle n'a pas été installé par mPIXELS et ne sera pas supprimé automatiquement."])
        }

        if fm.fileExists(atPath: targetURL.path) {
            try fm.removeItem(at: targetURL)
        }

        // Nettoie aussi le venv isolé mflux si c'était Z-Image-Turbo
        if record.id == "z-image-turbo-mlx-4bit", fm.fileExists(atPath: Paths.mfluxRuntimeDir.path) {
            try? fm.removeItem(at: Paths.mfluxRuntimeDir)
        }

        var remaining = managedInstalledModels()
        remaining.removeAll { $0.id == record.id || $0.path == record.path }
        if let data = try? JSONEncoder().encode(remaining) {
            try? data.write(to: managedRegistryURL, options: .atomic)
        }
    }

    /// Calcule la taille disque réelle d'un dossier modèle (ex. « 5,9 Go »).
    public static func formattedDirectorySize(at path: String) -> String {
        let fm = FileManager.default
        let url = URL(fileURLWithPath: path, isDirectory: true)
        guard let en = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey], options: []) else {
            return "—"
        }
        var total: Int64 = 0
        for case let f as URL in en {
            if let v = try? f.resourceValues(forKeys: [.fileSizeKey]), let sz = v.fileSize {
                total += Int64(sz)
            }
        }
        let gb = Double(total) / 1_073_741_824.0
        if gb >= 1.0 {
            return String(format: "%.1f Go", gb).replacingOccurrences(of: ".", with: ",")
        }
        let mb = max(1.0, Double(total) / 1_048_576.0)
        return String(format: "%.0f Mo", mb)
    }

    /// Version de mflux validée avec fast_batch_worker.py (API ZImageTurbo) : figée pour ne pas casser à la prochaine sortie.
    static let mfluxPinned = "mflux==0.24.0"

    /// Installe mflux dans un venv isolé ~/Library/Application Support/mPIXELS/Runtime/mflux-venv.
    private static func installMfluxRuntime() throws {
        let venvDir = Paths.mfluxRuntimeDir
        try FileManager.default.createDirectory(at: venvDir.deletingLastPathComponent(), withIntermediateDirectories: true)
        let pyBin = venvDir.appendingPathComponent("bin/python").path

        if let uv = HostAuditor.which("uv") {
            let p1 = Process()
            p1.executableURL = URL(fileURLWithPath: uv)
            p1.arguments = ["venv", "--python", "3.12", venvDir.path]
            if try ProcRunner.run(p1).status != 0 {
                let p1b = Process()
                p1b.executableURL = URL(fileURLWithPath: uv)
                p1b.arguments = ["venv", venvDir.path]
                try ProcRunner.run(p1b)
            }
            let p2 = Process()
            p2.executableURL = URL(fileURLWithPath: uv)
            p2.arguments = ["pip", "install", "--python", pyBin, mfluxPinned]
            let (rc2, err) = try ProcRunner.run(p2)
            guard rc2 == 0 else {
                throw NSError(domain: "mPIXELS", code: 66, userInfo: [NSLocalizedDescriptionKey: "Installation de mflux échouée : \(err.prefix(180))"])
            }
            return
        }

        guard let py3 = HostAuditor.which("python3") else {
            throw NSError(domain: "mPIXELS", code: 67, userInfo: [NSLocalizedDescriptionKey: "python3 ou uv requis pour installer mflux"])
        }
        let p1 = Process()
        p1.executableURL = URL(fileURLWithPath: py3)
        p1.arguments = ["-m", "venv", venvDir.path]
        try ProcRunner.run(p1)

        let pipBin = venvDir.appendingPathComponent("bin/pip").path
        let p2 = Process()
        p2.executableURL = URL(fileURLWithPath: pipBin)
        p2.arguments = ["install", mfluxPinned]
        let (rc2, err) = try ProcRunner.run(p2)
        guard rc2 == 0 else {
            throw NSError(domain: "mPIXELS", code: 68, userInfo: [NSLocalizedDescriptionKey: "pip install mflux échoué : \(err.prefix(180))"])
        }
    }

    private static func readOptionalHFToken() -> String? {
        let home = NSHomeDirectory()
        for rel in [".cache/huggingface/token", ".huggingface/token"] {
            let path = "\(home)/\(rel)"
            if let s = try? String(contentsOfFile: path, encoding: .utf8) {
                let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
                if !t.isEmpty { return t }
            }
        }
        return nil
    }

    public static func generateBatch(
        request: GenerationRequest,
        projectDir: URL,
        onProgress: ((Int, Int) -> Void)? = nil,
        onVariantReady: ((VariantRecord) -> Void)? = nil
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
        let targetW = min(max(request.customWidth ?? dims.0, 256), maxOutputEdge)
        let targetH = min(max(request.customHeight ?? dims.1, 256), maxOutputEdge)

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

        var userPrompt = request.prompt
        var redesigned = false
        if request.redesignSubject, let subject = allRefs.last, StyleLab.isAvailable(.local) {
            let traits = try StyleLab.describeSubject(image: subject, assetType: request.assetType, brief: request.prompt.hasPrefix("Faithfully transform") ? "" : request.prompt)
            let wanted = request.prompt.hasPrefix("Faithfully transform") ? "" : " \(request.prompt)"
            // La description de l'image de référence ne doit jamais l'emporter sur la demande écrite :
            // sans cette consigne, la barbe, le visage ou les couleurs lus sur la référence revenaient malgré « pas de barbe, tout en noir ».
            let priority = wanted.isEmpty ? "" : "PRIORITY INSTRUCTIONS, they override the description below and the art style palette whenever they conflict (covered or hidden features stay hidden, stated colours stay as stated):\(wanted)\n"
            userPrompt = "\(priority)an original game \(request.assetType == .object ? "object" : request.assetType == .decor ? "location" : "character") \(request.assetType == .decor ? "with this layout" : "designed from this description"): \(traits) Full redesign in this art style, not a photograph. \(request.assetType == .decor ? "Colors, materials and shapes come only from this art style, not from reality. No people." : request.assetType == .object ? "The shape, proportions and surface detail come only from this art style, not from reality. The object alone on a plain background." : "")\(wanted)"
            allRefs = []
            redesigned = true
        }

        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        let activeLetters = Array(letters.prefix(request.variantCount))

        // Un prompt artistiquement nuancé par proposition (A, B, C, D...) pour un vrai choix visuel + rotation 3/4 explicite
        let variantPrompts: [String] = (0..<request.variantCount).map { idx in
            ModuleRegistry.shared.composePrompt(
                module: request.module,
                assetType: request.assetType,
                userPrompt: userPrompt,
                background: request.background,
                decorRatio: request.decorRatio,
                hasLikeAsset: request.likeAssetPath != nil,
                referenceCount: allRefs.count,
                sheetStyle: request.sheetStyle,
                styleOverlayModule: request.styleOverlayModule,
                variantIndex: request.variantCount > 1 && !redesigned ? idx : nil,
                variantCount: request.variantCount
            )
        }
        let promptsJSONURL = batchDir.appendingPathComponent("prompts.json")
        if let pData = try? JSONSerialization.data(withJSONObject: variantPrompts, options: [.prettyPrinted]) {
            try? pData.write(to: promptsJSONURL, options: .atomic)
        }

        var variants: [VariantRecord] = []

        // Mode rapide multi-variantes (512 px max, puis Finaliser en HD à la résolution cible choisie) :
        // 1) Sans image de référence + Z-Image-Turbo installé -> Z-Image-Turbo MLX 4-bit (4 étapes, 1 chargement, ~2 s/image)
        // 2) Avec image(s) de référence + FIBO 2.0 Edit Turbo installé -> FIBO 2 Turbo MLX 4-bit (4 étapes, 1 seul chargement, ~5 s/image)
        // 3) Repli -> FLUX 3 Klein rapide (512 px, 6 étapes)
        if request.execMode == .local,
           request.useFastDraft,
           request.variantCount > 1,
           !redesigned,
           allRefs.isEmpty,
           let fastModelPath = HostAuditor.findFastDraftModelPath(),
           let mfluxPy = HostAuditor.findMfluxPython(),
           FileManager.default.fileExists(atPath: Paths.fastBatchWorkerScript.path) {
            variants = try runFastBatchZImage(
                mfluxPython: mfluxPy,
                modelDir: fastModelPath,
                prompts: variantPrompts,
                promptsJSONPath: promptsJSONURL.path,
                references: allRefs,
                targetW: targetW,
                targetH: targetH,
                request: request,
                batchDir: batchDir,
                letters: activeLetters,
                onProgress: onProgress,
                onVariantReady: onVariantReady
            )
        } else if request.execMode == .local,
                  request.useFastDraft,
                  request.variantCount > 1,
                  !redesigned,
                  let fiboDir = HostAuditor.fiboAllowed ? HostAuditor.findFiboModelPath() : nil,
                  let fiboPy = HostAuditor.bestWorkerPython().path,
                  HostAuditor.pythonHasMLX(fiboPy),
                  FileManager.default.fileExists(atPath: Paths.fiboBatchWorkerScript.path) {
            variants = try runFastBatchFibo(
                pythonBin: fiboPy,
                modelDir: fiboDir,
                prompts: variantPrompts,
                promptsJSONPath: promptsJSONURL.path,
                references: allRefs,
                targetW: targetW,
                targetH: targetH,
                request: request,
                batchDir: batchDir,
                letters: activeLetters,
                onProgress: onProgress,
                onVariantReady: onVariantReady
            )
        } else if request.execMode == .local,
                  request.useFastDraft,
                  request.variantCount > 1,
                  HostAuditor.which("flux-image") != nil {
            let maxDraftEdge = 512.0
            let ratioScale = min(1.0, maxDraftEdge / Double(max(targetW, targetH)))
            let draftW = max(256, (Int(round(Double(targetW) * ratioScale)) / 16) * 16)
            let draftH = max(256, (Int(round(Double(targetH) * ratioScale)) / 16) * 16)
            AppLog.write("FAST_FLUX start: size=\(draftW)x\(draftH) steps=6 refs=\(allRefs.count) variants=\(request.variantCount)")

            let makeVariant: (String, Int, URL) throws -> VariantRecord = { letter, seed, masterURL in
                try postProcessVariant(
                    letter: letter,
                    seed: seed,
                    masterURL: masterURL,
                    alphaURL: batchDir.appendingPathComponent("v\(letter)_alpha.png"),
                    previewURL: batchDir.appendingPathComponent("v\(letter)_preview.png"),
                    targetW: draftW,
                    targetH: draftH,
                    request: request,
                    isFastDraft: true,
                    engineLabel: "FLUX 3 · Rapide 512"
                )
            }
            if let runtime = HostAuditor.findFluxBatchRuntime(),
               FileManager.default.fileExists(atPath: Paths.fluxBatchWorkerScript.path) {
                // Un seul chargement du modèle pour tout le lot (au lieu d'un flux-image par variante).
                let letterList = Array(letters.prefix(request.variantCount))
                variants = try runFluxBatch(
                    runtime: runtime,
                    promptsJSONPath: promptsJSONURL.path,
                    references: allRefs,
                    width: draftW, height: draftH,
                    steps: redesigned ? nil : 6,
                    seeds: (0..<request.variantCount).map { request.baseSeed + $0 },
                    letters: letterList,
                    batchDir: batchDir,
                    onProgress: onProgress,
                    makeVariant: makeVariant,
                    onVariantReady: onVariantReady
                )
            } else {
                for idx in 0..<request.variantCount {
                    onProgress?(idx + 1, request.variantCount)
                    let letter = letters[idx]
                    let seed = request.baseSeed + idx
                    let masterURL = batchDir.appendingPathComponent("v\(letter)_master.png")
                    try runLocalFlux(
                        prompt: variantPrompts[idx],
                        references: allRefs,
                        width: draftW,
                        height: draftH,
                        seed: seed,
                        outputURL: masterURL,
                        steps: redesigned ? nil : 6
                    )
                    let variant = try makeVariant(letter, seed, masterURL)
                    variants.append(variant)
                    onVariantReady?(variant)
                }
            }
            AppLog.write("FAST_FLUX OK: \(variants.count) variantes générées")
        } else {
            for idx in 0..<request.variantCount {
                onProgress?(idx + 1, request.variantCount)
                let letter = letters[idx]
                let seed = request.baseSeed + idx
                let masterURL = batchDir.appendingPathComponent("v\(letter)_master.png")
                let alphaURL = batchDir.appendingPathComponent("v\(letter)_alpha.png")
                let previewURL = batchDir.appendingPathComponent("v\(letter)_preview.png")

                try runSingleImage(
                    prompt: variantPrompts[idx],
                    references: allRefs,
                    width: targetW,
                    height: targetH,
                    seed: seed,
                    outputURL: masterURL,
                    mode: request.execMode,
                    cloudProvider: request.cloudProvider,
                    externalCLI: request.externalCLICommand
                )

                let variant = try postProcessVariant(
                    letter: letter,
                    seed: seed,
                    masterURL: masterURL,
                    alphaURL: alphaURL,
                    previewURL: previewURL,
                    targetW: targetW,
                    targetH: targetH,
                    request: request,
                    isFastDraft: false,
                    engineLabel: request.execMode == .local ? "FLUX 3 Klein" : request.cloudProvider.displayName
                )
                variants.append(variant)
                onVariantReady?(variant)
            }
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
            references: redesigned ? request.references : allRefs,
            variants: variants
        )

        let metaURL = batchDir.appendingPathComponent("meta.json")
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try enc.encode(batch).write(to: metaURL, options: .atomic)
        return batch
    }

    /// Finalise en Master HD (FLUX 3 Klein, pleine résolution choisie) une proposition générée en mode rapide.
    public static func finalizeVariantHD(
        batch: BatchRecord,
        variant: VariantRecord,
        module: LoadedRenderModule,
        activeFilterOps: [FilterOperation],
        execMode: ExecMode,
        cloudProvider: CloudProvider,
        externalCLI: String,
        targetWidth: Int? = nil,
        targetHeight: Int? = nil,
        sheetStyle: CharacterSheetStyle = .photoreal,
        styleOverlayModule: LoadedRenderModule? = nil
    ) throws -> VariantRecord {
        let outW = min(max(targetWidth ?? batch.width, 256), maxOutputEdge)
        let outH = min(max(targetHeight ?? batch.height, 256), maxOutputEdge)

        let masterURL = URL(fileURLWithPath: variant.masterPath)
        let alphaURL = URL(fileURLWithPath: variant.alphaPath)
        let previewURL = URL(fileURLWithPath: variant.previewPath)
        let batchDir = masterURL.deletingLastPathComponent()

        // Conserve une copie du brouillon choisi pour verrouiller fidèlement la pose (ex. 3/4), la composition et la palette
        let draftGuideURL = batchDir.appendingPathComponent("v\(variant.id)_draft_guide.png")
        try? FileManager.default.removeItem(at: draftGuideURL)
        try? FileManager.default.copyItem(at: masterURL, to: draftGuideURL)

        var refs = batch.references.filter { FileManager.default.fileExists(atPath: $0) }
        if FileManager.default.fileExists(atPath: draftGuideURL.path) {
            refs.insert(draftGuideURL.path, at: 0)
        }

        let basePrompt = ModuleRegistry.shared.composePrompt(
            module: module,
            assetType: batch.assetType,
            userPrompt: batch.prompt,
            background: batch.background,
            decorRatio: batch.decorRatio,
            hasLikeAsset: true,
            referenceCount: refs.count,
            sheetStyle: sheetStyle,
            styleOverlayModule: styleOverlayModule,
            variantIndex: nil,
            variantCount: 1
        )
        let hdPrompt = "Master HD high-resolution refinement strictly faithful to the exact pose, camera angle, framing, expression and style of the first reference image (<image_1>). Keep the same face, age, gender, mood and outfit: add no glasses, beard, stubble, scar, jewellery or accessory that the first reference does not show. \(basePrompt)"

        try runSingleImage(
            prompt: hdPrompt,
            references: refs,
            width: outW,
            height: outH,
            seed: variant.seed,
            outputURL: masterURL,
            mode: execMode,
            cloudProvider: cloudProvider,
            externalCLI: externalCLI
        )

        let keepFullBackdrop = batch.assetType == .decor || (module.supportsCharacterSheet && batch.background != .chromaGreen)
        let effectiveBG: OutputBackground = keepFullBackdrop ? .chromaGreen : batch.background
        if keepFullBackdrop {
            try? FileManager.default.removeItem(at: alphaURL)
            try? FileManager.default.copyItem(at: masterURL, to: alphaURL)
        } else {
            try PostProcess.apply(
                sourcePath: masterURL.path,
                outputPath: alphaURL.path,
                operations: [],
                width: outW,
                height: outH,
                background: .transparent,
                format: "png-rgba"
            )
        }

        let maxEdge: Double = module.supportsCharacterSheet ? 1200.0 : 640.0
        let scale = min(1.0, maxEdge / Double(max(outW, outH)))
        let pw = max(1, Int(round(Double(outW) * scale)))
        let ph = max(1, Int(round(Double(outH) * scale)))
        let previewSrc = (!keepFullBackdrop && effectiveBG == .transparent) ? alphaURL.path : masterURL.path
        try PostProcess.apply(
            sourcePath: previewSrc,
            outputPath: previewURL.path,
            operations: activeFilterOps,
            width: pw,
            height: ph,
            background: keepFullBackdrop ? .transparent : effectiveBG,
            format: (!keepFullBackdrop && effectiveBG == .chromaGreen) ? "png-chroma-green" : "png-rgba",
            keepOpaqueBackdrop: keepFullBackdrop
        )

        let pal = PostProcess.extractPalette(sourcePath: alphaURL.path, count: 8)
        var updated = variant
        updated.paletteHex = pal
        updated.isFastDraft = false
        updated.engineLabel = execMode == .local ? "FLUX 3 Klein · HD" : cloudProvider.displayName
        return updated
    }

    private static func postProcessVariant(
        letter: String,
        seed: Int,
        masterURL: URL,
        alphaURL: URL,
        previewURL: URL,
        targetW: Int,
        targetH: Int,
        request: GenerationRequest,
        isFastDraft: Bool,
        engineLabel: String
    ) throws -> VariantRecord {
        let keepFullBackdrop = request.assetType == .decor || (request.module.supportsCharacterSheet && request.background != .chromaGreen)
        let effectiveBG: OutputBackground = keepFullBackdrop ? .chromaGreen : request.background
        let procW = isFastDraft ? min(targetW, 768) : targetW
        let procH = isFastDraft ? min(targetH, 768) : targetH

        if keepFullBackdrop {
            try? FileManager.default.removeItem(at: alphaURL)
            try? FileManager.default.copyItem(at: masterURL, to: alphaURL)
            try? FileManager.default.removeItem(at: previewURL)
            try? FileManager.default.copyItem(at: masterURL, to: previewURL)
        } else {
            try PostProcess.apply(
                sourcePath: masterURL.path,
                outputPath: alphaURL.path,
                operations: [],
                width: procW,
                height: procH,
                background: .transparent,
                format: "png-rgba"
            )
            try PostProcess.apply(
                sourcePath: effectiveBG == .transparent ? alphaURL.path : masterURL.path,
                outputPath: previewURL.path,
                operations: [],
                width: procW,
                height: procH,
                background: effectiveBG,
                format: effectiveBG == .transparent ? "png-rgba" : "png-chroma-green"
            )
        }

        let pal = PostProcess.extractPalette(sourcePath: alphaURL.path, count: 8)
        return VariantRecord(
            id: letter,
            label: L.t("board.proposal", letter),
            seed: seed,
            masterPath: masterURL.path,
            alphaPath: alphaURL.path,
            previewPath: previewURL.path,
            paletteHex: pal,
            isFastDraft: isFastDraft,
            engineLabel: engineLabel
        )
    }

    /// Lot FLUX 3 Klein en un seul chargement (flux_batch_worker.py dans le venv de flux-image), sous calcul-lourd.
    private static func runFluxBatch(
        runtime: (python: String, model: String),
        promptsJSONPath: String,
        references: [String],
        width: Int, height: Int,
        steps: Int?,
        seeds: [Int],
        letters: [String],
        batchDir: URL,
        onProgress: ((Int, Int) -> Void)?,
        makeVariant: (String, Int, URL) throws -> VariantRecord,
        onVariantReady: ((VariantRecord) -> Void)?
    ) throws -> [VariantRecord] {
        var args = [Paths.fluxBatchWorkerScript.path,
                    "--model", runtime.model,
                    "--prompts-json", promptsJSONPath,
                    "--seeds", seeds.map(String.init).joined(separator: ","),
                    "--letters", letters.joined(separator: ","),
                    "--width", String(width), "--height", String(height),
                    "--out-dir", batchDir.path]
        if let steps { args += ["--steps", String(steps)] }
        for ref in references.prefix(4) { args += ["--image", ref] }
        let p = Process()
        if let queue = HostAuditor.which("calcul-lourd") {
            p.executableURL = URL(fileURLWithPath: queue)
            p.arguments = [runtime.python] + args
        } else {
            p.executableURL = URL(fileURLWithPath: runtime.python)
            p.arguments = args
        }
        let outPipe = Pipe()
        p.standardOutput = outPipe
        p.standardInput = FileHandle.nullDevice
        let errURL = ProcRunner.redirectStderr(p)
        onProgress?(1, letters.count)
        try p.run()
        ProcRunner.register(p)
        defer { ProcRunner.unregister(p) }

        var variants: [VariantRecord] = []
        var postErrors: [String] = []
        var buffer = Data()
        let handle = outPipe.fileHandleForReading
        while true {
            let chunk = handle.availableData
            if chunk.isEmpty { break }
            buffer.append(chunk)
            while let nl = buffer.firstIndex(of: 0x0A) {
                let line = buffer.subdata(in: 0..<nl)
                buffer.removeSubrange(0...nl)
                guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                      let idx = obj["ready"] as? Int, let letter = obj["letter"] as? String,
                      let seed = obj["seed"] as? Int, let path = obj["path"] as? String else { continue }
                do {
                    let v = try makeVariant(letter, seed, URL(fileURLWithPath: path))
                    variants.append(v)
                    onVariantReady?(v)
                } catch {
                    postErrors.append("\(letter) : \(error.localizedDescription)")
                }
                if idx + 2 <= letters.count { onProgress?(idx + 2, letters.count) }
            }
        }
        p.waitUntilExit()
        let stderrText = ProcRunner.consumeStderr(errURL)
        if Task.isCancelled { throw CancellationError() }
        guard p.terminationStatus == 0, !variants.isEmpty else {
            let err = postErrors.isEmpty ? stderrText : postErrors.joined(separator: " ; ")
            AppLog.write("FLUX_BATCH FAILED (rc=\(p.terminationStatus)): \(err)")
            throw NSError(domain: "mPIXELS", code: 36, userInfo: [NSLocalizedDescriptionKey: "Lot FLUX échoué : \(err.suffix(240))"])
        }
        AppLog.write("FLUX_BATCH OK: \(variants.count) variantes en un chargement")
        return variants
    }

    /// Exécute fast_batch_worker.py (Z-Image-Turbo MLX 4-bit) en un seul chargement mémoire, sous calcul-lourd.
    private static func runFastBatchZImage(
        mfluxPython: String,
        modelDir: String,
        prompts: [String],
        promptsJSONPath: String,
        references: [String],
        targetW: Int,
        targetH: Int,
        request: GenerationRequest,
        batchDir: URL,
        letters: [String],
        onProgress: ((Int, Int) -> Void)?,
        onVariantReady: ((VariantRecord) -> Void)?
    ) throws -> [VariantRecord] {
        // Dimensions brouillon rapides systématiquement en 512 px max (ratio conservé, multiple de 16), quelle que soit la résolution HD choisie (1024 / 2048)
        let maxDraftEdge = 512.0
        let ratioScale = min(1.0, maxDraftEdge / Double(max(targetW, targetH)))
        let draftW = max(256, (Int(round(Double(targetW) * ratioScale)) / 16) * 16)
        let draftH = max(256, (Int(round(Double(targetH) * ratioScale)) / 16) * 16)

        let seeds = (0..<letters.count).map { request.baseSeed + $0 }
        let hasRef = references.first.map { FileManager.default.fileExists(atPath: $0) } ?? false
        let stepsArg = hasRef ? "8" : "4"
        var workerArgs = [
            Paths.fastBatchWorkerScript.path,
            "--model-dir", modelDir,
            "--prompt", prompts.first ?? "",
            "--prompts-json", promptsJSONPath,
            "--width", String(draftW),
            "--height", String(draftH),
            "--steps", stepsArg,
            "--seeds", seeds.map(String.init).joined(separator: ","),
            "--letters", letters.joined(separator: ","),
            "--out-dir", batchDir.path
        ]
        if let firstRef = references.first, hasRef {
            workerArgs.append(contentsOf: ["--image", firstRef, "--image-strength", "0.38"])
        }
        AppLog.write("FAST_BATCH start: model=\(modelDir) size=\(draftW)x\(draftH) steps=\(stepsArg) ref=\(hasRef) variants=\(letters.count)")

        let p = Process()
        if let queueBin = HostAuditor.which("calcul-lourd") {
            p.executableURL = URL(fileURLWithPath: queueBin)
            p.arguments = [mfluxPython] + workerArgs
        } else {
            p.executableURL = URL(fileURLWithPath: mfluxPython)
            p.arguments = workerArgs
        }
        let outPipe = Pipe()
        p.standardOutput = outPipe
        p.standardInput = FileHandle.nullDevice
        let errURL = ProcRunner.redirectStderr(p)

        onProgress?(1, letters.count)
        try p.run()
        ProcRunner.register(p)
        defer { ProcRunner.unregister(p) }

        var variants: [VariantRecord] = []
        var postErrors: [String] = []
        var lineBuffer = Data()
        let outHandle = outPipe.fileHandleForReading

        while true {
            let chunk = outHandle.availableData
            if chunk.isEmpty { break }
            lineBuffer.append(chunk)
            while let nl = lineBuffer.firstIndex(of: 0x0A) {
                let lineData = lineBuffer.subdata(in: 0..<nl)
                lineBuffer.removeSubrange(0...nl)
                guard let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                      let idx = obj["ready"] as? Int,
                      let letter = obj["letter"] as? String,
                      let seed = obj["seed"] as? Int,
                      let path = obj["path"] as? String else { continue }

                let masterURL = URL(fileURLWithPath: path)
                let alphaURL = batchDir.appendingPathComponent("v\(letter)_alpha.png")
                let previewURL = batchDir.appendingPathComponent("v\(letter)_preview.png")
                do {
                    let variant = try postProcessVariant(
                    letter: letter,
                    seed: seed,
                    masterURL: masterURL,
                    alphaURL: alphaURL,
                    previewURL: previewURL,
                    targetW: draftW,
                    targetH: draftH,
                    request: request,
                    isFastDraft: true,
                    engineLabel: "Z-Image Turbo"
                    )
                    variants.append(variant)
                    onVariantReady?(variant)
                    if idx + 2 <= letters.count {
                        onProgress?(idx + 2, letters.count)
                    }
                } catch {
                    postErrors.append("\(letter) : \(error.localizedDescription)")
                    AppLog.write("POST_PROCESS \(letter) FAILED: \(error.localizedDescription)")
                }
            }
        }

        p.waitUntilExit()
        let stderrText = ProcRunner.consumeStderr(errURL)
        if Task.isCancelled { throw CancellationError() }
        guard p.terminationStatus == 0, !variants.isEmpty else {
            let err = postErrors.isEmpty ? stderrText : postErrors.joined(separator: " ; ")
            AppLog.write("FAST_BATCH FAILED (rc=\(p.terminationStatus)): \(err)")
            throw NSError(domain: "mPIXELS", code: 35, userInfo: [NSLocalizedDescriptionKey: "Moteur rapide Z-Image Turbo échoué : \(err.prefix(240))"])
        }
        AppLog.write("FAST_BATCH OK: \(variants.count) variantes générées")
        return variants
    }

    /// Exécute fibo_batch_worker.py (FIBO 2.0 Edit Turbo MLX 4-bit, 4 étapes) en UN SEUL chargement mémoire pour toutes les variantes.
    private static func runFastBatchFibo(
        pythonBin: String,
        modelDir: String,
        prompts: [String],
        promptsJSONPath: String,
        references: [String],
        targetW: Int,
        targetH: Int,
        request: GenerationRequest,
        batchDir: URL,
        letters: [String],
        onProgress: ((Int, Int) -> Void)?,
        onVariantReady: ((VariantRecord) -> Void)?
    ) throws -> [VariantRecord] {
        let maxDraftEdge = 512.0
        let ratioScale = min(1.0, maxDraftEdge / Double(max(targetW, targetH)))
        let draftW = max(256, (Int(round(Double(targetW) * ratioScale)) / 16) * 16)
        let draftH = max(256, (Int(round(Double(targetH) * ratioScale)) / 16) * 16)

        let seeds = (0..<letters.count).map { request.baseSeed + $0 }
        var workerArgs = [
            Paths.fiboBatchWorkerScript.path,
            "--model-dir", modelDir,
            "--prompt", prompts.first ?? "",
            "--prompts-json", promptsJSONPath,
            "--width", String(draftW),
            "--height", String(draftH),
            "--steps", "4",
            "--seeds", seeds.map(String.init).joined(separator: ","),
            "--letters", letters.joined(separator: ","),
            "--out-dir", batchDir.path
        ]
        for ref in references.prefix(4) where FileManager.default.fileExists(atPath: ref) {
            workerArgs.append(contentsOf: ["-i", ref])
        }
        AppLog.write("FAST_FIBO start: size=\(draftW)x\(draftH) steps=4 refs=\(references.count) variants=\(letters.count)")

        let p = Process()
        if let queueBin = HostAuditor.which("calcul-lourd") {
            p.executableURL = URL(fileURLWithPath: queueBin)
            p.arguments = [pythonBin] + workerArgs
        } else {
            p.executableURL = URL(fileURLWithPath: pythonBin)
            p.arguments = workerArgs
        }
        let outPipe = Pipe()
        p.standardOutput = outPipe
        p.standardInput = FileHandle.nullDevice
        let errURL = ProcRunner.redirectStderr(p)

        onProgress?(1, letters.count)
        try p.run()
        ProcRunner.register(p)
        defer { ProcRunner.unregister(p) }

        var variants: [VariantRecord] = []
        var postErrors: [String] = []
        var lineBuffer = Data()
        let outHandle = outPipe.fileHandleForReading

        while true {
            let chunk = outHandle.availableData
            if chunk.isEmpty { break }
            lineBuffer.append(chunk)
            while let nl = lineBuffer.firstIndex(of: 0x0A) {
                let lineData = lineBuffer.subdata(in: 0..<nl)
                lineBuffer.removeSubrange(0...nl)
                guard let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                      let idx = obj["ready"] as? Int,
                      let letter = obj["letter"] as? String,
                      let seed = obj["seed"] as? Int,
                      let path = obj["path"] as? String else { continue }

                let masterURL = URL(fileURLWithPath: path)
                let alphaURL = batchDir.appendingPathComponent("v\(letter)_alpha.png")
                let previewURL = batchDir.appendingPathComponent("v\(letter)_preview.png")
                do {
                    let variant = try postProcessVariant(
                    letter: letter,
                    seed: seed,
                    masterURL: masterURL,
                    alphaURL: alphaURL,
                    previewURL: previewURL,
                    targetW: draftW,
                    targetH: draftH,
                    request: request,
                    isFastDraft: true,
                    engineLabel: "FIBO 2 Turbo"
                    )
                    variants.append(variant)
                    onVariantReady?(variant)
                    if idx + 2 <= letters.count {
                        onProgress?(idx + 2, letters.count)
                    }
                } catch {
                    postErrors.append("\(letter) : \(error.localizedDescription)")
                    AppLog.write("POST_PROCESS \(letter) FAILED: \(error.localizedDescription)")
                }
            }
        }

        p.waitUntilExit()
        let stderrText = ProcRunner.consumeStderr(errURL)
        if Task.isCancelled { throw CancellationError() }
        guard p.terminationStatus == 0, !variants.isEmpty else {
            let err = postErrors.isEmpty ? stderrText : postErrors.joined(separator: " ; ")
            AppLog.write("FAST_FIBO FAILED (rc=\(p.terminationStatus)): \(err)")
            throw NSError(domain: "mPIXELS", code: 36, userInfo: [NSLocalizedDescriptionKey: "Moteur rapide FIBO 2 Turbo échoué : \(err.prefix(240))"])
        }
        AppLog.write("FAST_FIBO OK: \(variants.count) variantes générées")
        return variants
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

    public static func renderLocal(prompt: String, references: [String], width: Int, height: Int, seed: Int, outputURL: URL) throws {
        try runLocalFlux(prompt: prompt, references: references, width: width, height: height, seed: seed, outputURL: outputURL)
    }

    private static func runLocalFlux(prompt: String, references: [String], width: Int, height: Int, seed: Int, outputURL: URL, steps: Int? = nil) throws {
        guard let flux = HostAuditor.which("flux-image") else {
            throw NSError(domain: "mPIXELS", code: 30, userInfo: [NSLocalizedDescriptionKey: "Outil local flux-image non détecté. Ouvrez Audit du Mac pour installer un modèle local ou activer un service Cloud."])
        }
        // Respect strict de la règle : 1 calcul lourd à la fois via calcul-lourd s'il existe
        // Génération native jusqu'à 2048 px (validé : 2048² en ~3 min, pic 21 Go).
        let genW = min(max(width, 256), maxOutputEdge)
        let genH = min(max(height, 256), maxOutputEdge)
        let sizeArg = "\((genW / 16) * 16)x\((genH / 16) * 16)"

        var fluxArgs = [prompt, "-s", sizeArg, "--seed", String(seed), "-o", outputURL.path]
        if let st = steps {
            fluxArgs.append(contentsOf: ["--steps", String(st)])
        }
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
        let (rc, err) = try ProcRunner.run(p)
        guard rc == 0, FileManager.default.fileExists(atPath: outputURL.path) else {
            AppLog.write("LOCAL_FLUX FAILED (rc=\(p.terminationStatus)): \(err)")
            throw NSError(domain: "mPIXELS", code: 31, userInfo: [NSLocalizedDescriptionKey: "Génération locale échouée : \(err)"])
        }
    }

    private static func runCloud(provider: CloudProvider, prompt: String, references: [String], width: Int, height: Int, outputURL: URL) throws {
        guard let apiKey = Keychain.load(key: "cloud.\(provider.rawValue)") else {
            throw NSError(domain: "mPIXELS", code: 40, userInfo: [NSLocalizedDescriptionKey: "Clé API absente dans le Trousseau pour \(provider.displayName)."])
        }
        switch provider {
        case .gemini:
            let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-image-preview:generateContent")!
            var parts: [[String: Any]] = [["text": prompt]]
            for ref in references.prefix(3) {
                if let d = try? Data(contentsOf: URL(fileURLWithPath: ref)) {
                    let ext = URL(fileURLWithPath: ref).pathExtension.lowercased()
                    let mime = ["jpg": "image/jpeg", "jpeg": "image/jpeg", "webp": "image/webp", "heic": "image/heic"][ext] ?? "image/png"
                    parts.append(["inline_data": ["mime_type": mime, "data": d.base64EncodedString()]])
                }
            }
            let body: [String: Any] = [
                "contents": [["parts": parts]],
                "generationConfig": ["responseModalities": ["IMAGE"]]
            ]
            let data = try httpPostJSON(url: url, headers: ["x-goog-api-key": apiKey], body: body)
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
        // Pas de shell : le gabarit est découpé en arguments, puis chaque marqueur est remplacé en une
        // seule passe. Le prompt ne peut donc ni injecter de commande ni casser les guillemets.
        var argv = splitCommandTemplate(cmd)
        guard !argv.isEmpty else {
            throw NSError(domain: "mPIXELS", code: 50, userInfo: [NSLocalizedDescriptionKey: "Commande CLI externe vide."])
        }
        let values = ["prompt": prompt, "out": outputURL.path, "width": String(width),
                      "height": String(height), "seed": String(seed)]
        argv = argv.map { fillPlaceholders($0, values) }
        let exe = argv.removeFirst()
        let p = Process()
        if exe.contains("/") {
            p.executableURL = URL(fileURLWithPath: (exe as NSString).expandingTildeInPath)
        } else if let found = HostAuditor.which(exe) {
            p.executableURL = URL(fileURLWithPath: found)
        } else {
            throw NSError(domain: "mPIXELS", code: 50, userInfo: [NSLocalizedDescriptionKey: "Commande introuvable : \(exe)"])
        }
        p.arguments = argv
        var env = ProcessInfo.processInfo.environment
        env["MPIXELS_PROMPT"] = prompt
        env["MPIXELS_OUT"] = outputURL.path
        p.environment = env
        let (rc, err) = try ProcRunner.run(p)
        guard rc == 0, FileManager.default.fileExists(atPath: outputURL.path) else {
            throw NSError(domain: "mPIXELS", code: 50, userInfo: [NSLocalizedDescriptionKey: "Commande CLI externe échouée (code \(rc)) : \(err.suffix(240))"])
        }
    }

    /// Découpe un gabarit de commande en arguments (guillemets simples et doubles, antislash).
    static func splitCommandTemplate(_ s: String) -> [String] {
        var out: [String] = []; var cur = ""; var has = false
        var quote: Character? = nil; var escape = false
        for ch in s {
            if escape { cur.append(ch); escape = false; continue }
            if ch == "\\" && quote != "'" { escape = true; has = true; continue }
            if let q = quote {
                if ch == q { quote = nil } else { cur.append(ch) }
                continue
            }
            if ch == "'" || ch == "\"" { quote = ch; has = true; continue }
            if ch == " " || ch == "\t" || ch == "\n" {
                if has || !cur.isEmpty { out.append(cur); cur = ""; has = false }
                continue
            }
            cur.append(ch)
        }
        if has || !cur.isEmpty { out.append(cur) }
        return out
    }

    /// Remplace {prompt}, {out}, {width}, {height}, {seed} en une passe (le texte inséré n'est pas relu).
    static func fillPlaceholders(_ arg: String, _ values: [String: String]) -> String {
        var result = ""; var i = arg.startIndex
        while i < arg.endIndex {
            if arg[i] == "{", let close = arg[i...].firstIndex(of: "}") {
                let key = String(arg[arg.index(after: i)..<close])
                if let v = values[key] { result += v; i = arg.index(after: close); continue }
            }
            result.append(arg[i]); i = arg.index(after: i)
        }
        return result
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

/// Relaie la progression d'un téléchargement `URLSession.download(for:delegate:)`.
final class DownloadProgressDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let onWrite: (Int64) -> Void
    private var lastTick = Date.distantPast
    init(onWrite: @escaping (Int64) -> Void) { self.onWrite = onWrite }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        let now = Date()
        guard now.timeIntervalSince(lastTick) >= 0.25 else { return }
        lastTick = now
        onWrite(totalBytesWritten)
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}
}

/// SHA-256 d'un fichier lu par blocs de 8 Mo (pas de chargement complet en mémoire).
func sha256Hex(of url: URL) throws -> String {
    let fh = try FileHandle(forReadingFrom: url)
    defer { try? fh.close() }
    var hasher = SHA256()
    while true {
        try Task.checkCancellation()
        let chunk = try autoreleasepool { try fh.read(upToCount: 8 << 20) } ?? Data()
        if chunk.isEmpty { break }
        hasher.update(data: chunk)
    }
    return hasher.finalize().map { String(format: "%02x", $0) }.joined()
}
