import Foundation

public enum HostAuditor {
    private static var cachedWorkerPython: (path: String?, hasPil: Bool, hasORT: Bool)? = nil
    private static let workerPythonLock = NSLock()
    nonisolated(unsafe) private static var mlxProbe: [String: Bool] = [:]

    /// Venv et modèle FLUX 3 Klein installés par flux-image ($FLUX_DIR, sinon ~/Modèles IA/FLUX3-Klein) :
    /// permettent de générer tout un lot en un seul chargement du modèle.
    public static func findFluxBatchRuntime() -> (python: String, model: String)? {
        let dir = ProcessInfo.processInfo.environment["FLUX_DIR"]
            ?? (NSHomeDirectory() + "/Modèles IA/FLUX3-Klein")
        let py = dir + "/.venv/bin/python"
        let model = dir + "/FLUX-3-Image-Klein-MLX-8bit"
        guard FileManager.default.isExecutableFile(atPath: py),
              FileManager.default.fileExists(atPath: model + "/transformer") else { return nil }
        return (py, model)
    }

    /// L'interpréteur choisi pour le worker sait-il charger MLX ? Sinon la branche FIBO est sautée
    /// et la génération passe au moteur suivant au lieu d'échouer. Résultat mis en cache.
    public static func pythonHasMLX(_ py: String) -> Bool {
        workerPythonLock.lock(); defer { workerPythonLock.unlock() }
        if let hit = mlxProbe[py] { return hit }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: py)
        p.arguments = ["-c", "import mlx.core"]
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        var ok = false
        if (try? p.run()) != nil { p.waitUntilExit(); ok = p.terminationStatus == 0 }
        mlxProbe[py] = ok
        return ok
    }

    /// Sélectionne le meilleur interpréteur Python 3 du Mac (privilégie celui ayant PIL + numpy + onnxruntime pour BiRefNet).
    /// Résultat mis en cache pour la durée du processus afin d'éviter de relancer python3 à chaque ouverture des Réglages.
    public static func bestWorkerPython() -> (path: String?, hasPil: Bool, hasORT: Bool) {
        workerPythonLock.lock(); defer { workerPythonLock.unlock() }
        if let hit = cachedWorkerPython { return hit }
        let candidates = [
            "/Library/Frameworks/Python.framework/Versions/3.12/bin/python3",
            "/Library/Frameworks/Python.framework/Versions/3.13/bin/python3",
            "/Library/Frameworks/Python.framework/Versions/3.11/bin/python3",
            "/opt/homebrew/bin/python3",
            "/usr/local/bin/python3",
            "/usr/bin/python3"
        ].filter { FileManager.default.isExecutableFile(atPath: $0) }

        var fallbackPy: String? = nil
        var fallbackPil = false
        for py in candidates {
            let (pil, ort) = probePythonCapabilities(py)
            if pil && ort {
                let res = (py, true, true)
                cachedWorkerPython = res
                return res
            }
            if pil && !fallbackPil {
                fallbackPy = py
                fallbackPil = true
            } else if fallbackPy == nil {
                fallbackPy = py
            }
        }
        let res = (fallbackPy, fallbackPil, false)
        cachedWorkerPython = res
        return res
    }

    public static func runAudit(customModelsDir: String? = nil) -> HostAuditReport {
        let chip = sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
        let ramGB = Int(round(Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0))
        let freeDiskGB = freeSpaceGB(at: URL(fileURLWithPath: NSHomeDirectory()))

        let detectedRoot = detectExistingModelsRoot()
        let resolved = resolveModelsInstallRoot(customPath: customModelsDir, detectedRoot: detectedRoot)

        let flux = which("flux-image")
        let fibo = which("fibo-image")
        let fastDraft = findFastDraftModelPath(extraRoot: resolved.path)
        let mfluxPy = findMfluxPython()
        let birefnet = findBiRefNetModelPath(extraRoot: resolved.path)
        let calculLourd = which("calcul-lourd")
        let pyInfo = bestWorkerPython()
        let py = pyInfo.path
        let ffmpeg = which("ffmpeg")
        let hasPil = pyInfo.hasPil

        let cached = scanHuggingFaceCache()
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let hasClaude = FileManager.default.fileExists(atPath: home.appendingPathComponent(".claude").path)
        let hasAgy = FileManager.default.fileExists(atPath: home.appendingPathComponent(".gemini").path)

        let claudeConfigured = checkMCPConfigured(at: home.appendingPathComponent(".claude.json"))
            || checkMCPConfigured(at: home.appendingPathComponent(".claude/settings.json"))
        let agyConfigured = checkMCPConfigured(at: home.appendingPathComponent(".gemini/antigravity/mcp_config.json"))

        let cliPath = ["/usr/local/bin/mpixels-cli", "/opt/homebrew/bin/mpixels-cli", home.appendingPathComponent(".local/bin/mpixels-cli").path]
            .first { FileManager.default.isExecutableFile(atPath: $0) }

        let scanDirs = Array(Set([
            Paths.localModelsDir,
            Paths.sharedAppSupportModelsDir,
            URL(fileURLWithPath: resolved.path, isDirectory: true)
        ]))
        let installedLocal = Array(Set(
            scanDirs.flatMap { dir in
                (try? FileManager.default.contentsOfDirectory(atPath: dir.path))?.filter { name in
                    guard !name.hasPrefix(".") else { return false }
                    let marker = dir.appendingPathComponent(name).appendingPathComponent(".complete")
                    return FileManager.default.fileExists(atPath: marker.path)
                } ?? []
            }
        )).sorted()

        let configuredCloud = CloudProvider.allCases.filter { Keychain.hasKey(for: $0) }.map { $0.rawValue }

        return HostAuditReport(
            chipName: chip,
            ramGB: ramGB,
            freeDiskGB: freeDiskGB,
            hasMetal: true,
            fluxImagePath: flux,
            fiboImagePath: fibo,
            fastDraftModelPath: fastDraft,
            mfluxPythonPath: mfluxPy,
            birefnetModelPath: birefnet,
            detectedModelsRoot: detectedRoot,
            resolvedModelsInstallRoot: resolved.path,
            modelsRootSource: resolved.source,
            calculLourdPath: calculLourd,
            python3Path: py,
            hasPillowAndNumpy: hasPil,
            ffmpegPath: ffmpeg,
            cachedModels: cached,
            hasClaudeCode: hasClaude,
            hasAntigravity: hasAgy,
            claudeMCPConfigured: claudeConfigured,
            antigravityMCPConfigured: agyConfigured,
            cliInstalledPath: cliPath,
            installedLocalModels: installedLocal,
            configuredCloudProviders: configuredCloud
        )
    }

    public static func mcpConfigSnippet() -> String {
        let bin = Paths.cliBinaryURL.path
        return """
        {
          "mcpServers": {
            "mpixels": {
              "command": "\(bin)",
              "args": ["mcp"]
            }
          }
        }
        """
    }

    /// Installe le lien symbolique mpixels-cli dans ~/.local/bin (sans sudo).
    public static func installCLISymlink() throws -> String {
        let localBin = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".local/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: localBin, withIntermediateDirectories: true)
        let link = localBin.appendingPathComponent("mpixels-cli")
        if FileManager.default.fileExists(atPath: link.path) {
            try FileManager.default.removeItem(at: link)
        }
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: Paths.cliBinaryURL)
        return link.path
    }

    /// Enregistre le serveur MCP mPIXELS dans la configuration de l'agent cible (Claude Code ou Antigravity).
    public static func registerMCP(for target: String) throws -> String {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let configURL: URL
        if target == "claude" {
            configURL = home.appendingPathComponent(".claude.json")
        } else {
            let dir = home.appendingPathComponent(".gemini/antigravity", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            configURL = dir.appendingPathComponent("mcp_config.json")
        }

        var root: [String: Any] = [:]
        if FileManager.default.fileExists(atPath: configURL.path) {
            // Fichier présent mais illisible (écriture en cours, JSON à commentaires) : on refuse
            // d'écrire plutôt que d'écraser toute la configuration de l'hôte.
            guard let data = try? Data(contentsOf: configURL),
                  let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw NSError(domain: "mPIXELS", code: 90, userInfo: [NSLocalizedDescriptionKey: "Configuration illisible, rien n'a été modifié : \(configURL.path)"])
            }
            root = existing
            let backup = configURL.appendingPathExtension("mpixels-bak")
            try? FileManager.default.removeItem(at: backup)
            try? FileManager.default.copyItem(at: configURL, to: backup)
        }
        var servers = root["mcpServers"] as? [String: Any] ?? [:]
        servers["mpixels"] = [
            "command": Paths.cliBinaryURL.path,
            "args": ["mcp"]
        ]
        root["mcpServers"] = servers
        let out = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        try out.write(to: configURL, options: .atomic)
        return configURL.path
    }

    /// Détecte le dossier central où les modèles IA locaux de l'utilisateur sont déjà rangés (ex. ~/Modèles IA).
    public static func detectExistingModelsRoot() -> String? {
        let fm = FileManager.default
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let candidates = [
            home.appendingPathComponent("Modèles IA"),
            home.appendingPathComponent("Models"),
            home.appendingPathComponent("AI-Models"),
            home.appendingPathComponent("ComfyUI/models")
        ]
        for dir in candidates {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue else { continue }
            let items = (try? fm.contentsOfDirectory(atPath: dir.path))?.filter { !$0.hasPrefix(".") } ?? []
            if !items.isEmpty {
                return dir.path
            }
        }
        return nil
    }

    /// Résout intelligemment le dossier d'installation des nouveaux modèles :
    /// 1) Dossier personnalisé s'il est défini, 2) dossier détecté des modèles existants, 3) dossier Application Support/mPIXELS/Models.
    public static func resolveModelsInstallRoot(customPath: String? = nil, detectedRoot: String? = nil) -> (path: String, source: String) {
        if let custom = customPath?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return (custom, "custom")
        }
        if let detected = detectedRoot ?? detectExistingModelsRoot() {
            return (detected, "detected")
        }
        return (Paths.sharedAppSupportModelsDir.path, "default")
    }

    /// Réutilise ~/Modèles IA/BiRefNet/model_fp16.onnx s'il existe déjà sur ce Mac, sinon le modèle téléchargé par mPIXELS.
    public static func findBiRefNetModelPath(extraRoot: String? = nil) -> String? {
        let effectiveExtra = extraRoot ?? ProjectStore.shared.config.customModelsDir
        let home = URL(fileURLWithPath: NSHomeDirectory())
        var candidates = [
            home.appendingPathComponent("Modèles IA/BiRefNet/model_fp16.onnx"),
            home.appendingPathComponent("Modèles IA/BiRefNet/onnx/model_fp16.onnx"),
            home.appendingPathComponent("Modèles IA/BiRefNet/model.onnx"),
            Paths.sharedAppSupportModelsDir.appendingPathComponent("BiRefNet/onnx/model_fp16.onnx"),
            Paths.sharedAppSupportModelsDir.appendingPathComponent("birefnet-alpha/onnx/model_fp16.onnx"),
            Paths.localModelsDir.appendingPathComponent("birefnet-alpha/onnx/model_fp16.onnx"),
            Paths.localModelsDir.appendingPathComponent("birefnet-alpha/model_fp16.onnx")
        ]
        if let extra = effectiveExtra, !extra.isEmpty {
            let base = URL(fileURLWithPath: extra, isDirectory: true)
            candidates.insert(base.appendingPathComponent("BiRefNet/model_fp16.onnx"), at: 0)
            candidates.insert(base.appendingPathComponent("BiRefNet/onnx/model_fp16.onnx"), at: 1)
        }
        for url in candidates {
            if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
               let sz = attrs[.size] as? Int64, sz > 1_000_000 {
                return url.path
            }
        }
        return nil
    }

    /// Détecte un modèle ultra-rapide MLX 4-bit (Z-Image-Turbo) déjà présent sur ce Mac ou téléchargé par mPIXELS.
    public static func findFastDraftModelPath(extraRoot: String? = nil) -> String? {
        let effectiveExtra = extraRoot ?? ProjectStore.shared.config.customModelsDir
        let fm = FileManager.default
        let home = URL(fileURLWithPath: NSHomeDirectory())
        var candidates: [URL] = [
            home.appendingPathComponent("Modèles IA/Z-Image-Turbo-mflux-4bit"),
            home.appendingPathComponent("Modèles IA/z-image-turbo-mlx-4bit"),
            Paths.sharedAppSupportModelsDir.appendingPathComponent("Z-Image-Turbo-mflux-4bit"),
            Paths.sharedAppSupportModelsDir.appendingPathComponent("z-image-turbo-mlx-4bit"),
            Paths.localModelsDir.appendingPathComponent("Z-Image-Turbo-mflux-4bit"),
            Paths.localModelsDir.appendingPathComponent("z-image-turbo-mlx-4bit"),
            home.appendingPathComponent(".cache/mflux/Z-Image-Turbo-mflux-4bit")
        ]
        if let extra = effectiveExtra, !extra.isEmpty {
            let base = URL(fileURLWithPath: extra, isDirectory: true)
            candidates.insert(base.appendingPathComponent("Z-Image-Turbo-mflux-4bit"), at: 0)
            candidates.insert(base.appendingPathComponent("z-image-turbo-mlx-4bit"), at: 1)
        }
        // Vérifie aussi le cache Hugging Face snapshots
        let hfSnap = home.appendingPathComponent(".cache/huggingface/hub/models--filipstrand--Z-Image-Turbo-mflux-4bit/snapshots")
        if let snaps = try? fm.contentsOfDirectory(atPath: hfSnap.path) {
            for s in snaps where !s.hasPrefix(".") {
                candidates.append(hfSnap.appendingPathComponent(s))
            }
        }
        for dir in candidates where fm.fileExists(atPath: dir.path) {
            if isCompleteZImageTurboDirectory(dir) {
                return dir.path
            }
        }
        return nil
    }

    /// Vérifie qu'un dossier Z-Image-Turbo est réellement complet (aucun .part / .downloading, et poids text_encoder + transformer + vae présents).
    public static func isCompleteZImageTurboDirectory(_ dir: URL) -> Bool {
        let fm = FileManager.default
        if directoryHasIncompleteDownload(dir) { return false }
        let managed = dir.appendingPathComponent(".mpixels_managed")
        let complete = dir.appendingPathComponent(".complete")
        if fm.fileExists(atPath: managed.path) && !fm.fileExists(atPath: complete.path) {
            return false
        }
        // Z-Image-Turbo MLX requiert au minimum text_encoder, transformer et vae avec des poids .safetensors
        let requiredSubdirs = ["text_encoder", "transformer", "vae"]
        for sub in requiredSubdirs {
            let subURL = dir.appendingPathComponent(sub, isDirectory: true)
            guard fm.fileExists(atPath: subURL.path), directoryContainsSafetensors(subURL) else {
                return false
            }
        }
        return true
    }

    /// Retourne vrai si le dossier contient un marqueur .downloading ou au moins un fichier .part incomplet.
    public static func directoryHasIncompleteDownload(_ dir: URL) -> Bool {
        let fm = FileManager.default
        if fm.fileExists(atPath: dir.appendingPathComponent(".downloading").path) {
            return true
        }
        guard let en = fm.enumerator(at: dir, includingPropertiesForKeys: nil, options: []) else { return false }
        for case let url as URL in en {
            if url.pathExtension.lowercased() == "part" {
                return true
            }
        }
        return false
    }

    /// Détecte un interpréteur Python disposant de mflux (venv mPIXELS, uv tool, ou CLI système).
    public static func findMfluxPython() -> String? {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        var candidates = [
            Paths.mfluxRuntimeDir.appendingPathComponent("bin/python").path,
            Paths.mfluxRuntimeDir.appendingPathComponent("bin/python3").path,
            "\(home)/.local/share/uv/tools/mflux/bin/python",
            "\(home)/.local/share/uv/tools/mflux/bin/python3"
        ]
        if let cli = which("mflux-generate-z-image-turbo") {
            let sibling = URL(fileURLWithPath: cli).resolvingSymlinksInPath().deletingLastPathComponent().appendingPathComponent("python3").path
            candidates.append(sibling)
        }
        for py in candidates where fm.isExecutableFile(atPath: py) {
            return py
        }
        return nil
    }

    private static func directoryContainsSafetensors(_ dir: URL) -> Bool {
        let fm = FileManager.default
        guard let en = fm.enumerator(at: dir, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) else { return false }
        for case let url as URL in en {
            if url.pathExtension.lowercased() == "safetensors",
               let vals = try? url.resourceValues(forKeys: [.fileSizeKey]),
               (vals.fileSize ?? 0) > 10_000_000 {
                return true
            }
        }
        return false
    }

    /// Détecte le dossier local de FIBO 2.0 Edit Turbo (MLX 4-bit) s'il est installé sur ce Mac.
    /// Poids FIBO sous CC BY-NC 4.0 : actif par défaut (mPIXELS vise le contenu non commercial), désactivable.
    public static var fiboAllowed: Bool { UserDefaults.standard.object(forKey: "allowFibo") as? Bool ?? true }

    public static func findFiboModelPath(extraRoot: String? = nil) -> String? {
        let effectiveExtra = extraRoot ?? ProjectStore.shared.config.customModelsDir
        let fm = FileManager.default
        let home = URL(fileURLWithPath: NSHomeDirectory())
        var candidates: [URL] = [
            home.appendingPathComponent("Modèles IA/FIBO2-Edit-Turbo-MLX-4bit"),
            Paths.sharedAppSupportModelsDir.appendingPathComponent("FIBO2-Edit-Turbo-MLX-4bit"),
            Paths.localModelsDir.appendingPathComponent("FIBO2-Edit-Turbo-MLX-4bit")
        ]
        if let extra = effectiveExtra, !extra.isEmpty {
            candidates.insert(URL(fileURLWithPath: extra, isDirectory: true).appendingPathComponent("FIBO2-Edit-Turbo-MLX-4bit"), at: 0)
        }
        for dir in candidates where fm.fileExists(atPath: dir.appendingPathComponent("fibo2_generate.py").path) {
            if !directoryHasIncompleteDownload(dir) && fm.fileExists(atPath: dir.appendingPathComponent("transformer").path) {
                return dir.path
            }
        }
        return nil
    }

    public static func which(_ name: String) -> String? {
        let home = NSHomeDirectory()
        let dirs = [
            "\(home)/.local/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin"
        ]
        for d in dirs {
            let p = "\(d)/\(name)"
            if FileManager.default.isExecutableFile(atPath: p) { return p }
        }
        return nil
    }

    private static func sysctlString(_ name: String) -> String? {
        var size: size_t = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    private static func freeSpaceGB(at url: URL) -> Int {
        if let vals = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let bytes = vals.volumeAvailableCapacityForImportantUsage, bytes > 0 {
            return Int(bytes / 1_073_741_824)
        }
        if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
           let num = attrs[.systemFreeSize] as? NSNumber {
            return Int(num.int64Value / 1_073_741_824)
        }
        return 0
    }

    private static func probePythonCapabilities(_ py: String) -> (hasPil: Bool, hasORT: Bool) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: py)
        p.arguments = ["-c", "import PIL, numpy; print('PIL');\ntry:\n import onnxruntime; print('ORT')\nexcept Exception:\n pass"]
        let outPipe = Pipe()
        p.standardOutput = outPipe
        p.standardError = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        do {
            try p.run(); p.waitUntilExit()
            let txt = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            return (txt.contains("PIL"), txt.contains("ORT"))
        } catch {
            return (false, false)
        }
    }

    private static func scanHuggingFaceCache() -> [String] {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        var found: [String] = []
        let keywords = ["flux", "fibo", "z-image", "schnell", "sdxl", "sd3", "birefnet", "rmbg", "ben2", "matanyone", "pixal", "qwen-image", "realesrgan", "controlnet", "depth"]

        func matches(_ name: String) -> Bool {
            let low = name.lowercased()
            return keywords.contains { low.contains($0) }
        }

        // 1. Cache Hugging Face (~/.cache/huggingface/hub)
        let hfDir = home.appendingPathComponent(".cache/huggingface/hub")
        if let items = try? FileManager.default.contentsOfDirectory(atPath: hfDir.path) {
            for item in items where item.hasPrefix("models--") {
                let clean = item.replacingOccurrences(of: "models--", with: "").replacingOccurrences(of: "--", with: "/")
                if matches(clean) { found.append(clean) }
            }
        }

        // 2. Dossier local ~/Modèles IA (et équivalents courants : ~/.cache/mflux, ~/ComfyUI/models/checkpoints)
        let extraDirs = [
            home.appendingPathComponent("Modèles IA"),
            home.appendingPathComponent(".cache/mflux"),
            home.appendingPathComponent("ComfyUI/models/checkpoints"),
            home.appendingPathComponent("ComfyUI/models/unet")
        ]
        for dir in extraDirs {
            guard let items = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { continue }
            for item in items where !item.hasPrefix(".") && !item.hasSuffix(".sh") && !item.hasSuffix(".log") && !item.hasSuffix(".command") {
                if matches(item) {
                    let itemURL = dir.appendingPathComponent(item)
                    if directoryHasIncompleteDownload(itemURL) { continue }
                    let shortDir = dir.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
                    let entry = "\(item) (\(shortDir))"
                    let alreadySimilar = found.contains { $0.lowercased().contains(item.lowercased()) }
                    if !alreadySimilar { found.append(entry) }
                }
            }
        }

        return found.sorted()
    }

    private static func checkMCPConfigured(at url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let servers = json["mcpServers"] as? [String: Any] else { return false }
        return servers["mpixels"] != nil
    }
}
