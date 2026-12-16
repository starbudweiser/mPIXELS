import Foundation

// mpixels-cli : outil en ligne de commande ET serveur MCP JSON-RPC (stdio) partageant le cœur mPIXELSCore.

func printJSON(_ obj: Any) {
    if let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
       let str = String(data: data, encoding: .utf8) {
        print(str)
    }
}

func runCLI() {
    let args = Array(CommandLine.arguments.dropFirst())
    guard let cmd = args.first else {
        print("""
        Usage: mpixels-cli <command> [options]
          audit [--json]                  Audit matériel, modèles locaux, Cloud et agents
          modules list                    Liste les plugins .mpixelsmod installés
          modules validate <path>         Valide un paquet .mpixelsmod
          presets [projectId]             Liste les recettes du projet actif
          generate --module <id> --prompt <txt> [--type portrait|decor|sprite|object] [--size 1024] [--ratio 16:9] [--background transparent|chroma-green] [--variants 4] [--ref <path>] [--like <path>] [--preset <id>]
          filter --batch <id> --variant <A..H> --filter <id>
          export --batch <id> --variant <A..H> [--filter <id>] [--format png-rgba|png-chroma-green|png-indexed|svg] --out <path>
          mcp                             Démarre le serveur MCP sur stdio (JSON-RPC 2.0)
        """)
        exit(0)
    }

    switch cmd {
    case "audit":
        let report = HostAuditor.runAudit(customModelsDir: ProjectStore.shared.config.customModelsDir)
        if let data = try? JSONEncoder().encode(report),
           let obj = try? JSONSerialization.jsonObject(with: data) {
            printJSON(obj)
        }

    case "modules":
        let sub = args.dropFirst().first ?? "list"
        if sub == "validate", let target = args.dropFirst(2).first {
            let errs = ModuleRegistry.shared.validate(at: URL(fileURLWithPath: target))
            printJSON(["valid": errs.isEmpty, "errors": errs])
            exit(errs.isEmpty ? 0 : 1)
        } else {
            let list = ModuleRegistry.shared.modules.map { m -> [String: Any] in
                [
                    "id": m.id,
                    "name": m.name,
                    "version": m.manifest.version,
                    "filters": m.manifest.filters.map { ["id": $0.id, "label": m.filterLabel($0)] },
                    "exports": m.manifest.exports,
                    "userInstalled": m.isUserInstalled
                ]
            }
            printJSON(["modules": list])
        }

    case "presets":
        let projId = args.dropFirst().first ?? ProjectStore.shared.activeProject.id
        let proj = ProjectStore.shared.projects.first { $0.id == projId } ?? ProjectStore.shared.activeProject
        let list = proj.presets.map { p -> [String: Any] in
            ["id": p.id, "name": p.name, "module": p.moduleId, "type": p.assetType.rawValue, "resolution": p.resolution, "ratio": p.decorRatio.rawValue, "background": p.background.rawValue, "filter": p.filterId]
        }
        printJSON(["project": proj.name, "presets": list])

    case "generate":
        let opts = parseFlags(Array(args.dropFirst()))
        do {
            let batch = try executeGenerate(opts: opts, source: "cli")
            printJSON([
                "ok": true,
                "batchId": batch.id,
                "module": batch.moduleId,
                "width": batch.width,
                "height": batch.height,
                "variants": batch.variants.map { ["id": $0.id, "seed": $0.seed, "master": $0.masterPath, "preview": $0.previewPath] }
            ])
        } catch {
            printJSON(["ok": false, "error": error.localizedDescription])
            exit(1)
        }

    case "export":
        let opts = parseFlags(Array(args.dropFirst()))
        do {
            let outPath = try executeExport(opts: opts)
            printJSON(["ok": true, "out": outPath])
        } catch {
            printJSON(["ok": false, "error": error.localizedDescription])
            exit(1)
        }

    case "mcp":
        runMCPServer()

    default:
        fputs("Commande inconnue : \(cmd)\n", stderr)
        exit(2)
    }
}

func parseFlags(_ args: [String]) -> [String: [String]] {
    var out: [String: [String]] = [:]
    var i = 0
    while i < args.count {
        let a = args[i]
        if a.hasPrefix("--") {
            let k = String(a.dropFirst(2))
            if i + 1 < args.count && !args[i + 1].hasPrefix("--") {
                out[k, default: []].append(args[i + 1])
                i += 2
            } else {
                out[k, default: []].append("true")
                i += 1
            }
        } else {
            i += 1
        }
    }
    return out
}

func executeGenerate(opts: [String: [String]], source: String) throws -> BatchRecord {
    let store = ProjectStore.shared
    let proj = store.activeProject
    var modId = opts["module"]?.first ?? store.config.activeModuleId
    var assetType = AssetType(rawValue: opts["type"]?.first ?? "portrait") ?? .portrait
    var res = Int(opts["size"]?.first ?? "1024") ?? 1024
    var ratio = DecorRatio(rawValue: opts["ratio"]?.first ?? "16:9") ?? .r169
    var bg = OutputBackground(rawValue: opts["background"]?.first ?? "transparent") ?? .transparent

    if let presetId = opts["preset"]?.first,
       let preset = proj.presets.first(where: { $0.id == presetId || $0.name.lowercased() == presetId.lowercased() }) {
        modId = preset.moduleId
        assetType = preset.assetType
        res = preset.resolution
        ratio = preset.decorRatio
        bg = preset.background
    }

    guard let module = ModuleRegistry.shared.module(id: modId) else {
        throw NSError(domain: "mPIXELS", code: 10, userInfo: [NSLocalizedDescriptionKey: "Module introuvable : \(modId)"])
    }
    let rawPrompt = (opts["prompt"]?.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    let variants = Int(opts["variants"]?.first ?? "4") ?? 4
    var refs = proj.bibleReferences.map { $0.path }
    refs.append(contentsOf: opts["ref"] ?? [])
    guard !rawPrompt.isEmpty || !refs.isEmpty else {
        throw NSError(domain: "mPIXELS", code: 11, userInfo: [NSLocalizedDescriptionKey: "Paramètre --prompt ou --ref obligatoire"])
    }
    let prompt = rawPrompt.isEmpty
        ? "Faithfully transform the provided reference image into this visual style while preserving identity and pose."
        : rawPrompt

    let req = GenerationRequest(
        module: module,
        assetType: assetType,
        prompt: prompt,
        references: refs,
        likeAssetPath: opts["like"]?.first,
        baseResolution: res,
        decorRatio: ratio,
        background: bg,
        variantCount: variants,
        execMode: store.config.execMode,
        cloudProvider: store.config.cloudProvider,
        externalCLICommand: store.config.externalCLICommand,
        source: source
    )
    let batch = try GenerationEngine.generateBatch(request: req, projectDir: store.projectDirectory(id: proj.id))
    store.notifyChange()
    return batch
}

func executeExport(opts: [String: [String]]) throws -> String {
    let store = ProjectStore.shared
    let proj = store.activeProject
    let batches = store.loadBatches(for: proj.id)
    guard let batchId = opts["batch"]?.first,
          let batch = batches.first(where: { $0.id == batchId }) else {
        throw NSError(domain: "mPIXELS", code: 12, userInfo: [NSLocalizedDescriptionKey: "Lot introuvable"])
    }
    let vid = opts["variant"]?.first ?? batch.selectedVariantId
    guard let variant = batch.variants.first(where: { $0.id == vid }) else {
        throw NSError(domain: "mPIXELS", code: 13, userInfo: [NSLocalizedDescriptionKey: "Variante introuvable"])
    }
    guard let mod = ModuleRegistry.shared.module(id: batch.moduleId) else {
        throw NSError(domain: "mPIXELS", code: 14, userInfo: [NSLocalizedDescriptionKey: "Module introuvable"])
    }
    let filterId = opts["filter"]?.first ?? batch.activeFilterId
    let ops = mod.manifest.filters.first(where: { $0.id == filterId })?.operations ?? []
    let outPath = opts["out"]?.first ?? URL(fileURLWithPath: proj.exportFolderPath).appendingPathComponent("\(batch.id)_\(vid).png").path
    let fmt = opts["format"]?.first ?? (outPath.hasSuffix(".svg") ? "svg" : (batch.background == .chromaGreen ? "png-chroma-green" : "png-rgba"))
    let src = (batch.background == .transparent && batch.assetType != .decor) ? variant.alphaPath : variant.masterPath
    try PostProcess.apply(
        sourcePath: src,
        outputPath: outPath,
        operations: ops,
        width: batch.width,
        height: batch.height,
        background: batch.background,
        format: fmt
    )
    return outPath
}

// MARK: - Serveur MCP JSON-RPC 2.0 sur stdio

func writeMCP(_ obj: [String: Any]) {
    if let data = try? JSONSerialization.data(withJSONObject: obj),
       let line = String(data: data, encoding: .utf8) {
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }
}

func mcpToolList() -> [[String: Any]] {
    [
        [
            "name": "mpixels_audit_host",
            "description": "Audit Mac hardware, local models, Cloud keys, and installed mPIXELS plugins.",
            "inputSchema": ["type": "object", "properties": [:]]
        ],
        [
            "name": "mpixels_list_modules",
            "description": "List all installed .mpixelsmod render plugins, their real-time filters, and export formats.",
            "inputSchema": ["type": "object", "properties": [:]]
        ],
        [
            "name": "mpixels_list_presets",
            "description": "List saved style recipes (presets) for the active mPIXELS project.",
            "inputSchema": ["type": "object", "properties": [:]]
        ],
        [
            "name": "mpixels_generate_variants",
            "description": "Generate 2 to 8 Master HD graphic asset variants using a chosen mPIXELS render plugin.",
            "inputSchema": [
                "type": "object",
                "required": ["prompt"],
                "properties": [
                    "module": ["type": "string", "description": "Plugin id: pixel-art-90s, fiche-personnage, ligne-claire, vecteur-plat, isometrique-25d, peinture-matte-90s, comics-moderne"],
                    "prompt": ["type": "string", "description": "Description of the asset to create"],
                    "type": ["type": "string", "enum": ["decor", "sprite", "object", "portrait"]],
                    "size": ["type": "integer", "enum": [512, 1024, 2048]],
                    "ratio": ["type": "string", "enum": ["4:3", "16:9"]],
                    "background": ["type": "string", "enum": ["transparent", "chroma-green"]],
                    "variants": ["type": "integer", "minimum": 1, "maximum": 8],
                    "references": ["type": "array", "items": ["type": "string"]],
                    "like_asset": ["type": "string"],
                    "preset": ["type": "string"]
                ]
            ]
        ],
        [
            "name": "mpixels_export_asset",
            "description": "Apply a non-destructive plugin filter and export a chosen variant from a batch to PNG or SVG.",
            "inputSchema": [
                "type": "object",
                "required": ["batch", "variant", "out"],
                "properties": [
                    "batch": ["type": "string"],
                    "variant": ["type": "string"],
                    "filter": ["type": "string"],
                    "format": ["type": "string", "enum": ["png-rgba", "png-chroma-green", "png-indexed", "svg"]],
                    "out": ["type": "string"]
                ]
            ]
        ]
    ]
}

func runMCPServer() {
    while let line = readLine(strippingNewline: true) {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { continue }
        guard let data = trimmed.data(using: .utf8),
              let req = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let method = req["method"] as? String else { continue }
        let id = req["id"]

        switch method {
        case "initialize":
            if let id = id {
                writeMCP([
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": [
                        "protocolVersion": "2024-11-05",
                        "capabilities": ["tools": [:]],
                        "serverInfo": ["name": "mPIXELS", "version": "1.0.0"]
                    ]
                ])
            }
        case "notifications/initialized":
            continue
        case "tools/list":
            if let id = id {
                writeMCP(["jsonrpc": "2.0", "id": id, "result": ["tools": mcpToolList()]])
            }
        case "tools/call":
            guard let id = id else { continue }
            let params = req["params"] as? [String: Any] ?? [:]
            let name = params["name"] as? String ?? ""
            let args = params["arguments"] as? [String: Any] ?? [:]
            let result = handleMCPTool(name: name, args: args)
            writeMCP(["jsonrpc": "2.0", "id": id, "result": result])
        default:
            if let id = id {
                writeMCP(["jsonrpc": "2.0", "id": id, "error": ["code": -32601, "message": "Method not found: \(method)"]])
            }
        }
    }
}

func handleMCPTool(name: String, args: [String: Any]) -> [String: Any] {
    func textResult(_ obj: Any, isError: Bool = false) -> [String: Any] {
        let str: String
        if let s = obj as? String { str = s }
        else if let d = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
                let s = String(data: d, encoding: .utf8) { str = s }
        else { str = "{}" }
        return ["content": [["type": "text", "text": str]], "isError": isError]
    }

    switch name {
    case "mpixels_audit_host":
        let r = HostAuditor.runAudit()
        if let d = try? JSONEncoder().encode(r), let o = try? JSONSerialization.jsonObject(with: d) {
            return textResult(o)
        }
        return textResult("Audit indisponible", isError: true)

    case "mpixels_list_modules":
        ModuleRegistry.shared.reload()
        let mods = ModuleRegistry.shared.modules.map { m -> [String: Any] in
            ["id": m.id, "name": m.name, "filters": m.manifest.filters.map { $0.id }, "exports": m.manifest.exports]
        }
        return textResult(["modules": mods])

    case "mpixels_list_presets":
        ProjectStore.shared.reloadProjects()
        let p = ProjectStore.shared.activeProject
        return textResult(["project": p.name, "presets": p.presets.map { ["id": $0.id, "name": $0.name, "module": $0.moduleId] }])

    case "mpixels_generate_variants":
        var opts: [String: [String]] = [:]
        if let v = args["module"] as? String { opts["module"] = [v] }
        if let v = args["prompt"] as? String { opts["prompt"] = [v] }
        if let v = args["type"] as? String { opts["type"] = [v] }
        if let v = args["size"] as? Int { opts["size"] = [String(v)] }
        if let v = args["ratio"] as? String { opts["ratio"] = [v] }
        if let v = args["background"] as? String { opts["background"] = [v] }
        if let v = args["variants"] as? Int { opts["variants"] = [String(v)] }
        if let v = args["references"] as? [String] { opts["ref"] = v }
        if let v = args["like_asset"] as? String { opts["like"] = [v] }
        if let v = args["preset"] as? String { opts["preset"] = [v] }
        do {
            let batch = try executeGenerate(opts: opts, source: "mcp")
            return textResult([
                "batchId": batch.id,
                "module": batch.moduleId,
                "variants": batch.variants.map { ["id": $0.id, "master": $0.masterPath, "preview": $0.previewPath] }
            ])
        } catch {
            return textResult(error.localizedDescription, isError: true)
        }

    case "mpixels_export_asset":
        var opts: [String: [String]] = [:]
        if let v = args["batch"] as? String { opts["batch"] = [v] }
        if let v = args["variant"] as? String { opts["variant"] = [v] }
        if let v = args["filter"] as? String { opts["filter"] = [v] }
        if let v = args["format"] as? String { opts["format"] = [v] }
        if let v = args["out"] as? String { opts["out"] = [v] }
        do {
            let out = try executeExport(opts: opts)
            return textResult(["exported": out])
        } catch {
            return textResult(error.localizedDescription, isError: true)
        }

    default:
        return textResult("Outil inconnu : \(name)", isError: true)
    }
}

runCLI()
