import Foundation

/// Laboratoire : lire un style sur des images d'exemple, l'essayer, l'enregistrer comme module de rendu.
public enum StyleLab {
    public enum Reader: String, CaseIterable, Identifiable {
        case local, claude
        public var id: String { rawValue }
    }

    private static var fluxDir: String {
        ProcessInfo.processInfo.environment["FLUX_DIR"] ?? NSHomeDirectory() + "/Modèles IA/FLUX3-Klein"
    }
    private static var visionPython: String { fluxDir + "/.venv/bin/python" }
    private static var visionModel: String { fluxDir + "/FLUX-3-Image-Klein-pup-MLX-4bit" }

    public static func isAvailable(_ reader: Reader) -> Bool {
        switch reader {
        case .local:
            return FileManager.default.fileExists(atPath: visionPython) && FileManager.default.fileExists(atPath: visionModel + "/config.json")
        case .claude:
            return HostAuditor.which("claude") != nil
        }
    }

    private static func fail(_ msg: String) -> NSError {
        NSError(domain: "mPIXELS", code: 60, userInfo: [NSLocalizedDescriptionKey: msg])
    }

    private static func run(_ exe: String, _ args: [String], cwd: URL? = nil) throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        p.currentDirectoryURL = cwd
        let out = Pipe()
        let errURL = FileManager.default.temporaryDirectory.appendingPathComponent("mpixels-lab-\(UUID().uuidString).log")
        FileManager.default.createFile(atPath: errURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: errURL) }
        p.standardOutput = out
        p.standardError = try FileHandle(forWritingTo: errURL)
        p.standardInput = FileHandle.nullDevice
        try p.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            let err = (try? String(contentsOf: errURL, encoding: .utf8)) ?? ""
            throw fail(String(err.suffix(300)))
        }
        return String(data: data, encoding: .utf8) ?? ""
    }

    /// Nombre d'images d'exemple lues pour un style. Le lecteur local en voit 4 à la fois :
    /// au-delà, style_reader.py les regroupe en 4 planches, sans en laisser de côté.
    public static let maxExamples = 12

    /// Description anglaise du style commun aux images (sans le sujet).
    public static func readStyle(images: [String], reader: Reader) throws -> String {
        guard images.count <= maxExamples else { throw fail("\(maxExamples) images au plus (\(images.count) données)") }
        let paths = images
        let text: String
        switch reader {
        case .local:
            var args = [visionPython, Paths.resourcesDir.appendingPathComponent("worker/style_reader.py").path, "--model", visionModel]
            paths.forEach { args += ["--image", $0] }
            let out: String
            if let queue = HostAuditor.which("calcul-lourd") {
                out = try run(queue, args)
            } else {
                out = try run(visionPython, Array(args.dropFirst()))
            }
            text = out.components(separatedBy: "STYLE:").last ?? ""
        case .claude:
            guard let claude = HostAuditor.which("claude") else { throw fail("claude ?") }
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("mpixels-style-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: dir) }
            var names: [String] = []
            for (i, p) in paths.enumerated() {
                let name = "style\(i + 1).\((p as NSString).pathExtension)"
                try FileManager.default.copyItem(atPath: p, toPath: dir.appendingPathComponent(name).path)
                names.append(name)
            }
            let ask = "Read the image files \(names.joined(separator: ", ")) in the current folder. Reply with only one paragraph of 40 to 70 words describing the art style they share, usable in an image generation prompt: medium, linework, technique, colour palette, shading, texture, era. Never mention the subject, people, objects, clothing, composition, text or artist names. Never mention lighting set-ups, time of day, night, weather, sky, clouds, stars, atmosphere, haze, glow or backgrounds, and never write instructions about what to include or exclude."
            text = try run(claude, ["-p", ask, "--allowedTools", "Read", "--strict-mcp-config"], cwd: dir)
        }
        let clean = sanitizeStyle(text)
        guard !clean.isEmpty else { throw fail("—") }
        return clean
    }

    /// Le style d'un module sert pour tous les types de sujet. On retire donc les phrases qui
    /// décrivent une scène (nuit, ciel, brume, fonds) ou qui donnent des consignes de contenu
    /// (« Do not include any people… ») : sinon un personnage sur fond vert reçoit un halo,
    /// des nuages, ou la consigne de ne montrer personne.
    public static func sanitizeStyle(_ text: String) -> String {
        let meta = ["do not include", "don't include", "exclud", "omit", "never ", "no people", "subjects", "reference",
                    "these images", "the images", "paragraph", "margin", "panel", "grid", "collage", "contact sheet", "tiles"]
        let scene = try? NSRegularExpression(pattern: "\\b(backgrounds?|night|nocturnal|dusk|dawn|sky|skies|clouds?|stars?|starry|storm|stormy|weather|atmospher\\w*|haze|hazy|fog|foggy|mist|misty|smoke|glow\\w*|lamplight|illuminat\\w*|moonlight|sunlight)\\b", options: [.caseInsensitive])
        let hasScene = { (t: String) -> Bool in scene?.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil }
        let flat = text.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\"", with: "")
        var sentences: [String] = []
        flat.enumerateSubstrings(in: flat.startIndex..., options: .bySentences) { sub, _, _, _ in
            guard let s = sub?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return }
            let low = " " + s.lowercased()
            if meta.contains(where: { low.contains($0) }) { return }
            guard hasScene(s) else { sentences.append(s); return }
            // Phrase mêlée (« une palette ocre, avec une lumière dorée contre des nuits… ») : on garde ses
            // morceaux sans décor, s'il en reste une vraie phrase.
            let body = s.hasSuffix(".") ? String(s.dropLast()) : s
            let parts = body.replacingOccurrences(of: " with ", with: ", ").replacingOccurrences(of: " against ", with: ", ")
                .replacingOccurrences(of: " contrasting ", with: ", ").components(separatedBy: ", ")
                .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " ,")) }.filter { !$0.isEmpty }
            var kept = parts.filter { !hasScene($0) }
            guard kept.count < parts.count, kept.joined(separator: " ").split(separator: " ").count >= 4 else { return }
            if let last = kept.last, last.lowercased().hasPrefix("and ") { kept[kept.count - 1] = String(last.dropFirst(4)) }
            var out = kept.joined(separator: ", ") + "."
            out = out.prefix(1).uppercased() + out.dropFirst()
            sentences.append(out)
        }
        return sentences.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Traits distinctifs du sujet d'une image, pour le redessiner dans une école au lieu de repeindre la photo.
    public static func describeSubject(image: String, assetType: AssetType, brief: String = "") throws -> String {
        var ask: String
        switch assetType {
        case .portrait, .sprite:
            ask = "List only the distinctive physical features of this person or character for a character designer, one sentence of at most 45 words: apparent age, face shape, hairline and hairstyle, hair colour, eyebrows, eyes, nose, beard, glasses, clothing. No background, no name."
        case .object:
            ask = "Name only the main object of this image, its parts and their main colours, one sentence of at most 25 words. Never mention its shape, size, proportions, wear, scratches, texture, lighting or background."
        case .decor:
            ask = "Give only the layout of the place in this image, one sentence of at most 40 words: which buildings and elements there are and where they stand, from left to right. Never mention any colour, material, texture, light, weather or time of day."
        }
        // Le descriptif ne doit pas citer ce que la demande écrite cache ou change (barbe, visage, couleurs).
        let wish = brief.trimmingCharacters(in: .whitespacesAndNewlines)
        if !wish.isEmpty && (assetType == .portrait || assetType == .sprite) {
            ask += " The designer's brief is: \"\(wish.prefix(600))\". Leave out of your list every feature that this brief hides, covers or changes (for example a beard under a balaclava, a skin or hair colour, a costume colour)."
        }
        var args = [visionPython, Paths.resourcesDir.appendingPathComponent("worker/style_reader.py").path, "--model", visionModel, "--image", image, "--ask", ask]
        let out: String
        if let queue = HostAuditor.which("calcul-lourd") {
            out = try run(queue, args)
        } else {
            args.removeFirst()
            out = try run(visionPython, args)
        }
        let text = (out.components(separatedBy: "STYLE:").last ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        // Le modèle de lecture recopie parfois la consigne après sa réponse : on coupe à la première phrase de ce genre
        var kept: [String] = []
        for sentence in text.components(separatedBy: ". ") {
            if ["Include", "Do not", "Exactly", "No ", "Never"].contains(where: { sentence.hasPrefix($0) }) { break }
            kept.append(sentence)
        }
        let clean = kept.joined(separator: ". ").trimmingCharacters(in: CharacterSet(charactersIn: ". \n"))
        guard !clean.isEmpty else { throw fail("—") }
        return clean + "."
    }

    /// Essaie le style : sur l'image de l'utilisateur, ou sur un personnage d'exemple.
    public static func tryStyle(_ style: String, subject: String?) throws -> String {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("mpixels-essai-\(UUID().uuidString).png")
        let prompt = subject == nil
            ? "Head-and-shoulders portrait of an adventurer. Art style: \(style)"
            : "Repaint the subject of the first image entirely in this art style: \(style) Keep the face, identity, pose and framing of the first image."
        try GenerationEngine.renderLocal(prompt: prompt, references: subject.map { [$0] } ?? [], width: 768, height: 768, seed: 7, outputURL: out)
        return out.path
    }

    /// Enregistre le style comme module de rendu utilisateur, sur la base d'un module livré.
    @discardableResult
    public static func saveModule(name: String, style: String, examples: [String]) throws -> String {
        let fm = FileManager.default
        let base = Paths.bundledModulesDir.appendingPathComponent("peinture-matte-90s")
        let id = "lab-" + UUID().uuidString.prefix(8).lowercased()
        let dir = Paths.userModulesDir.appendingPathComponent(id, isDirectory: true)
        let data = try Data(contentsOf: base.appendingPathComponent("module.json"))
        guard var manifest = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw fail("module.json") }
        manifest["id"] = id
        manifest["symbol"] = "flask"
        manifest["filters"] = (manifest["filters"] as? [[String: Any]]) ?? []
        try fm.createDirectory(at: dir.appendingPathComponent("prompts"), withIntermediateDirectories: true)
        try fm.createDirectory(at: dir.appendingPathComponent("examples"), withIntermediateDirectories: true)
        try fm.copyItem(at: base.appendingPathComponent("lang"), to: dir.appendingPathComponent("lang"))
        for lang in L.supported {
            let u = dir.appendingPathComponent("lang/\(lang).json")
            var t = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: u))) ?? [:]
            t["module.name"] = name
            t["module.short"] = name
            t["module.summary"] = style
            try JSONEncoder().encode(t).write(to: u, options: .atomic)
        }
        try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted]).write(to: dir.appendingPathComponent("module.json"))
        let kept = sanitizeStyle(style)
        let cleanStyle = (kept.isEmpty ? style : kept).replacingOccurrences(of: "{", with: "(").replacingOccurrences(of: "}", with: ")")
        try "\(cleanStyle) {asset_context} {background_clause} Subject: {prompt}"
            .write(to: dir.appendingPathComponent("prompts/default.txt"), atomically: true, encoding: .utf8)
        let library = base.appendingPathComponent("prompts/library.json")
        if fm.fileExists(atPath: library.path) {
            try fm.copyItem(at: library, to: dir.appendingPathComponent("prompts/library.json"))
        }
        for (i, p) in examples.prefix(maxExamples).enumerated() {
            try? fm.copyItem(atPath: p, toPath: dir.appendingPathComponent("examples/\(i + 1).\((p as NSString).pathExtension)").path)
        }
        ModuleRegistry.shared.reload()
        return id
    }
}
