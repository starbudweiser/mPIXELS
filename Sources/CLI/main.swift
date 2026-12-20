import Foundation
import ImageIO

// mpixels-cli : outil en ligne de commande ET serveur MCP JSON-RPC (stdio) partageant le cœur mPIXELSCore.

func printJSON(_ obj: Any) {
    if let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
       let str = String(data: data, encoding: .utf8) {
        print(str)
    }
}

let usage = """
Usage : mpixels-cli <commande> [options]

Machine et modules
  audit                                   Matériel, modèles locaux, Cloud et agents (JSON)
  modules list                            Modules de rendu, filtres et formats d'export
  modules validate <chemin>               Valide un paquet .mpixelsmod
  modules import <chemin>                 Installe un module (.mpixelsmod ou dossier)
  presets [projet]                        Recettes du projet actif

Styles et idées
  schools [--module <id>]                 Styles proposés, par module
  prompts --module <id> [--type <t>]      Idées de prompts prêtes à l'emploi

Création
  generate --module <id> --prompt <texte>
           [--type portrait|decor|sprite|object] [--school <id>] [--idea <id>]
           [--size 512|1024|2048] [--ratio 4:3|16:9] [--background transparent|chroma-green]
           [--variants 1..8] [--ref <image>]... [--like <image>] [--preset <id>]
           Avec --school et --ref, l'image est lue puis redessinée dans le style.
  poses <image> [--out <dossier>] [--poses walk,run,...] [--module <id> --school <id>]
                                          Planche de poses, découpée sur fond transparent
  describe <image> [--type <t>]           Traits du sujet lus par le modèle de vision local

Laboratoire
  style read --ref <image>... [--reader local|claude]
  style save --name <nom> --style <texte> [--ref <image>]...

Lots et export
  history [--limit 20]                    Derniers lots du projet actif
  finalize --batch <id> [--variant <A..H>] [--size <bord>] [--again]
                                          Redessine un brouillon rapide en Master HD
  filter --batch <id> --variant <A..H> --filter <id>
  export --batch <id> --variant <A..H> [--filter <id>] [--format png-rgba|png-chroma-green|png-indexed|svg] [--out <chemin>]

  mcp                                     Serveur MCP sur stdio (JSON-RPC 2.0)
  help                                    Cette liste
"""

func cliError(_ message: String) -> NSError {
    NSError(domain: "mPIXELS", code: 15, userInfo: [NSLocalizedDescriptionKey: message])
}

// MARK: - Actions communes à la ligne de commande et au serveur MCP

func requireModule(_ id: String?) throws -> LoadedRenderModule {
    // L'appli se rabat sur le premier module ; en ligne de commande, un identifiant faux doit échouer
    guard let id, let module = ModuleRegistry.shared.modules.first(where: { $0.id == id }) else {
        throw cliError("Module introuvable : \(id ?? "(option --module manquante)")")
    }
    return module
}

func requireSchool(_ id: String, _ module: LoadedRenderModule) throws -> ArtSchool {
    guard let school = SchoolCatalog.school(id, in: module) else {
        throw cliError("Style introuvable dans \(module.id) : \(id)")
    }
    return school
}

func requireImage(_ path: String?) throws -> String {
    guard let path, FileManager.default.fileExists(atPath: path) else {
        throw cliError("Image introuvable : \(path ?? "(aucune)")")
    }
    return URL(fileURLWithPath: path).path
}

func listSchools(_ moduleId: String?) throws -> [String: Any] {
    let modules = try moduleId.map { [try requireModule($0)] } ?? ModuleRegistry.shared.modules
    return ["modules": modules.map { m -> [String: Any] in
        ["module": m.id, "schools": SchoolCatalog.schools(for: m).map {
            ["id": $0.id, "name": $0.localizedName, "family": $0.localizedFamily, "years": $0.years]
        }]
    }]
}

func listPrompts(_ moduleId: String?, type: String?) throws -> [String: Any] {
    let module = try requireModule(moduleId)
    let types = type.flatMap { AssetType(rawValue: $0) }.map { [$0] } ?? [.portrait, .sprite, .object, .decor]
    return ["module": module.id, "prompts": types.flatMap { t in
        PromptLibrary.ideas(for: module, type: t).map {
            ["id": $0.id, "type": t.rawValue, "title": $0.localizedTitle, "needsPhoto": $0.needsPhoto, "prompt": $0.localizedPrompt] as [String: Any]
        }
    }]
}

func describeImage(_ path: String?, type: String?) throws -> [String: Any] {
    let image = try requireImage(path)
    guard StyleLab.isAvailable(.local) else { throw cliError("Modèle de vision local non installé") }
    let kind = type.flatMap { AssetType(rawValue: $0) } ?? .portrait
    return ["image": image, "description": try StyleLab.describeSubject(image: image, assetType: kind)]
}

func makePoseSheet(image: String?, out: String?, poses: [String], moduleId: String?, schoolId: String?) throws -> [String: Any] {
    let reference = try requireImage(image)
    let known = PoseSheet.poses.map(\.id)
    let unknown = poses.filter { !known.contains($0) }
    guard unknown.isEmpty else { throw cliError("Poses inconnues : \(unknown.joined(separator: ", ")). Disponibles : \(known.joined(separator: ", "))") }
    let chosen = poses.isEmpty ? Array(PoseSheet.poses.prefix(8)) : PoseSheet.poses.filter { poses.contains($0.id) }
    var style = ""
    if let schoolId {
        let school = try requireSchool(schoolId, try requireModule(moduleId))
        style = [school.clause, school.figure].compactMap { $0 }.joined(separator: ", ")
    }
    let dir = out.map { URL(fileURLWithPath: $0) } ?? PoseSheet.folder(for: reference)
    let traits = StyleLab.isAvailable(.local) ? try StyleLab.describeSubject(image: reference, assetType: .sprite) : ""
    var files: [String] = []
    for lot in PoseSheet.lots(chosen) {
        files += try PoseSheet.draw(lot, reference: reference, style: style, traits: traits, seed: 5, into: dir).map(\.path)
    }
    return ["folder": dir.path, "files": files]
}

func readStyle(refs: [String], reader: String?) throws -> [String: Any] {
    let images = try refs.map { try requireImage($0) }
    guard !images.isEmpty else { throw cliError("Au moins une image --ref est nécessaire") }
    let chosen = reader.flatMap { StyleLab.Reader(rawValue: $0) } ?? .local
    guard StyleLab.isAvailable(chosen) else { throw cliError("Lecteur indisponible : \(chosen.rawValue)") }
    return ["reader": chosen.rawValue, "images": images.count, "style": try StyleLab.readStyle(images: images, reader: chosen)]
}

func saveStyle(name: String?, style: String?, refs: [String]) throws -> [String: Any] {
    guard let name, !name.isEmpty, let style, !style.isEmpty else { throw cliError("--name et --style sont obligatoires") }
    return ["module": try StyleLab.saveModule(name: name, style: style, examples: try refs.map { try requireImage($0) })]
}

func listHistory(_ limit: Int) -> [String: Any] {
    let store = ProjectStore.shared
    let proj = store.activeProject
    let batches = store.loadBatches(for: proj.id).sorted { $0.createdAt > $1.createdAt }.prefix(max(1, limit))
    return ["project": proj.name, "batches": batches.map { b -> [String: Any] in
        ["id": b.id, "module": b.moduleId, "school": b.schoolId ?? "", "type": b.assetType.rawValue, "prompt": b.prompt,
         "variants": b.variants.map { ["id": $0.id, "master": $0.masterPath] }]
    }]
}

func applyFilter(opts: [String: [String]]) throws -> String {
    guard let batch = opts["batch"]?.first, let filter = opts["filter"]?.first else { throw cliError("--batch et --filter sont obligatoires") }
    var o = opts
    if o["out"] == nil {
        let store = ProjectStore.shared
        let variant = ProjectStore.safePathComponent(opts["variant"]?.first ?? "A", fallback: "A")
        o["out"] = [store.projectDirectory(id: store.activeProject.id)
            .appendingPathComponent("batches/\(ProjectStore.safePathComponent(batch, fallback: "lot"))/\(variant)_\(ProjectStore.safePathComponent(filter, fallback: "filtre")).png").path]
        o["variant"] = [variant]
    }
    return try executeExport(opts: o)
}

func runCLI() {
    let args = Array(CommandLine.arguments.dropFirst())
    guard let cmd = args.first else {
        print(usage)
        exit(0)
    }
    if cmd == "help" || cmd == "--help" || cmd == "-h" { print(usage); return }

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
        } else if sub == "import", let target = args.dropFirst(2).first {
            do {
                let m = try ModuleRegistry.shared.importModule(from: URL(fileURLWithPath: target))
                printJSON(["ok": true, "id": m.id, "name": m.name])
            } catch {
                printJSON(["ok": false, "error": error.localizedDescription])
                exit(1)
            }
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
                "variants": batch.variants.map { ["id": $0.id, "seed": $0.seed, "master": $0.masterPath, "preview": $0.previewPath,
                                                  "draft": $0.isFastDraft == true] },
                "next": batch.variants.contains { $0.isFastDraft == true }
                    ? "Brouillons rapides : mpixels-cli finalize --batch \(batch.id) --variant <A..H> avant l'export" : ""
            ])
        } catch {
            printJSON(["ok": false, "error": error.localizedDescription])
            exit(1)
        }

    case "finalize":
        let opts = parseFlags(Array(args.dropFirst()))
        do {
            printJSON(try executeFinalize(opts: opts))
        } catch {
            printJSON(["ok": false, "error": error.localizedDescription])
            exit(1)
        }

    case "schools", "prompts", "describe", "poses", "style", "history", "filter":
        let rest = Array(args.dropFirst())
        let opts = parseFlags(rest)
        let first = rest.first.flatMap { $0.hasPrefix("--") ? nil : $0 }
        do {
            switch cmd {
            case "schools": printJSON(try listSchools(opts["module"]?.first))
            case "prompts": printJSON(try listPrompts(opts["module"]?.first, type: opts["type"]?.first))
            case "describe": printJSON(try describeImage(first, type: opts["type"]?.first))
            case "poses":
                let poses = opts["poses"]?.first?.split(separator: ",").map { String($0) } ?? []
                printJSON(try makePoseSheet(image: first, out: opts["out"]?.first, poses: poses,
                                            moduleId: opts["module"]?.first, schoolId: opts["school"]?.first))
            case "style":
                if first == "read" { printJSON(try readStyle(refs: opts["ref"] ?? [], reader: opts["reader"]?.first)) }
                else if first == "save" { printJSON(try saveStyle(name: opts["name"]?.first, style: opts["style"]?.first, refs: opts["ref"] ?? [])) }
                else { throw cliError("Usage : mpixels-cli style read|save") }
            case "history": printJSON(listHistory(Int(opts["limit"]?.first ?? "") ?? 20))
            default: printJSON(["ok": true, "out": try applyFilter(opts: opts)])
            }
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

    let module = try requireModule(modId)
    var rawPrompt = (opts["prompt"]?.first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    if let ideaId = opts["idea"]?.first {
        guard let idea = PromptLibrary.ideas(for: module, type: assetType).first(where: { $0.id == ideaId }) else {
            throw cliError("Idée introuvable pour \(module.id) / \(assetType.rawValue) : \(ideaId)")
        }
        rawPrompt = [idea.localizedPrompt, rawPrompt].filter { !$0.isEmpty }.joined(separator: " ")
    }
    let schoolId = opts["school"]?.first
    if let schoolId { _ = try requireSchool(schoolId, module) }
    let variants = Int(opts["variants"]?.first ?? "4") ?? 4
    var refs = proj.bibleReferences.map { $0.path }
    refs.append(contentsOf: opts["ref"] ?? [])
    guard !rawPrompt.isEmpty || !refs.isEmpty else {
        throw NSError(domain: "mPIXELS", code: 11, userInfo: [NSLocalizedDescriptionKey: "Paramètre --prompt ou --ref obligatoire"])
    }
    let prompt = rawPrompt.isEmpty
        ? "Faithfully transform the provided reference image into this visual style while preserving identity and pose."
        : rawPrompt

    var req = GenerationRequest(
        module: module.applying(schoolId, type: assetType),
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
    req.redesignSubject = schoolId != nil && opts["like"] == nil && !(opts["ref"] ?? []).isEmpty
    var batch = try GenerationEngine.generateBatch(request: req, projectDir: store.projectDirectory(id: proj.id))
    if let schoolId {
        batch.schoolId = schoolId
        try store.saveBatch(batch, projectId: proj.id)
    }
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
    let ops = mod.applying(batch.schoolId, type: batch.assetType).manifest.filters.first(where: { $0.id == filterId })?.operations ?? []
    let outPath = opts["out"]?.first ?? URL(fileURLWithPath: proj.exportFolderPath).appendingPathComponent("\(batch.id)_\(vid).png").path
    let fmt = opts["format"]?.first ?? (outPath.hasSuffix(".svg") ? "svg" : (batch.background == .chromaGreen ? "png-chroma-green" : "png-rgba"))
    // Demande de PNG transparent pour un sujet fait sur fond vert : on part de la version détourée.
    let wantsAlpha = batch.assetType != .decor && (batch.background == .transparent || fmt == "png-rgba")
    let src = wantsAlpha ? variant.alphaPath : variant.masterPath
    // Brouillon rapide non finalisé : taille réelle du master (pas d'agrandissement flou en 2048).
    var outW = batch.width, outH = batch.height
    if variant.isFastDraft == true,
       let s = CGImageSourceCreateWithURL(URL(fileURLWithPath: variant.masterPath) as CFURL, nil),
       let props = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any],
       let pw = props[kCGImagePropertyPixelWidth] as? Int, let ph = props[kCGImagePropertyPixelHeight] as? Int {
        outW = pw; outH = ph
    }
    try PostProcess.apply(
        sourcePath: src,
        outputPath: outPath,
        operations: ops,
        width: outW,
        height: outH,
        background: wantsAlpha && fmt == "png-rgba" ? .transparent : batch.background,
        format: fmt
    )
    return outPath
}

/// Finalise en Master HD une proposition faite en mode rapide (même moteur que le bouton de l'atelier).
/// --size fixe le grand côté ; sinon la taille demandée à la génération.
func executeFinalize(opts: [String: [String]]) throws -> [String: Any] {
    let store = ProjectStore.shared
    let proj = store.activeProject
    guard let batchId = opts["batch"]?.first,
          var batch = store.loadBatches(for: proj.id).first(where: { $0.id == batchId }) else {
        throw cliError("Lot introuvable")
    }
    let vid = opts["variant"]?.first ?? batch.selectedVariantId
    guard let idx = batch.variants.firstIndex(where: { $0.id == vid }) else { throw cliError("Variante introuvable") }
    // --again : repart du brouillon conservé lors de la finalisation précédente.
    if opts["again"] != nil {
        let master = URL(fileURLWithPath: batch.variants[idx].masterPath)
        let guide = master.deletingLastPathComponent().appendingPathComponent("v\(vid)_draft_guide.png")
        guard FileManager.default.fileExists(atPath: guide.path) else { throw cliError("Pas de brouillon conservé pour \(vid)") }
        try? FileManager.default.removeItem(at: master)
        try FileManager.default.copyItem(at: guide, to: master)
        batch.variants[idx].isFastDraft = true
    }
    guard batch.variants[idx].isFastDraft == true else {
        return ["ok": true, "already": true, "master": batch.variants[idx].masterPath, "width": batch.width, "height": batch.height]
    }
    guard let base = ModuleRegistry.shared.module(id: batch.moduleId) else { throw cliError("Module introuvable") }
    let mod = base.applying(batch.schoolId, type: batch.assetType)
    var w = batch.width, h = batch.height
    if let edge = opts["size"]?.first.flatMap({ Int($0) }) {
        let k = Double(edge) / Double(max(w, h))
        w = Int((Double(w) * k).rounded()); h = Int((Double(h) * k).rounded())
    }
    w = min(max(w, 256), GenerationEngine.maxOutputEdge); h = min(max(h, 256), GenerationEngine.maxOutputEdge)
    let ops = mod.manifest.filters.first(where: { $0.id == batch.activeFilterId })?.operations ?? []
    let upgraded = try GenerationEngine.finalizeVariantHD(
        batch: batch, variant: batch.variants[idx], module: mod, activeFilterOps: ops,
        execMode: store.config.execMode, cloudProvider: store.config.cloudProvider,
        externalCLI: store.config.externalCLICommand, targetWidth: w, targetHeight: h)
    batch.width = w; batch.height = h
    batch.variants[idx] = upgraded
    try store.saveBatch(batch, projectId: proj.id)
    store.notifyChange()
    return ["ok": true, "batch": batch.id, "variant": vid, "master": upgraded.masterPath, "width": w, "height": h]
}

// MARK: - Garde-fous des chemins reçus d'un agent MCP

/// Un agent (éventuellement manipulé par injection de prompt) ne doit pas pouvoir écraser un
/// fichier quelconque ni envoyer un fichier local qui n'est pas une image.
func mcpCheckOutput(_ path: String?) throws {
    guard let path else { return }
    let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL
    let ext = url.pathExtension.lowercased()
    guard ["png", "svg", "jpg", "jpeg", "webp", "pdf"].contains(ext) else {
        throw cliError("Sortie refusée : extension .\(ext) non autorisée (png, svg, jpg, webp, pdf)")
    }
    if FileManager.default.fileExists(atPath: url.path), !mcpIsImage(url.path), ext != "pdf", ext != "svg" {
        throw cliError("Sortie refusée : \(url.lastPathComponent) existe et n'est pas une image")
    }
}

func mcpCheckDirectory(_ path: String?) throws {
    guard let path else { return }
    let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath).standardizedFileURL
    var isDir: ObjCBool = false
    if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue {
        throw cliError("Dossier de sortie refusé : \(url.lastPathComponent) est un fichier")
    }
    guard url.path.hasPrefix(NSHomeDirectory() + "/") || url.path.hasPrefix("/Volumes/") else {
        throw cliError("Dossier de sortie refusé hors du dossier utilisateur")
    }
}

func mcpIsImage(_ path: String) -> Bool {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return false }
    return CGImageSourceGetCount(src) > 0 && CGImageSourceGetType(src) != nil
}

func mcpCheckImages(_ paths: [String]) throws {
    for p in paths {
        let full = (p as NSString).expandingTildeInPath
        guard mcpIsImage(full) else { throw cliError("Référence refusée (pas une image) : \((full as NSString).lastPathComponent)") }
    }
}

// MARK: - Serveur MCP JSON-RPC 2.0 sur stdio

func writeMCP(_ obj: [String: Any]) {
    if let data = try? JSONSerialization.data(withJSONObject: obj),
       let line = String(data: data, encoding: .utf8) {
        FileHandle.standardOutput.write(Data((line + "\n").utf8))
    }
}

func mcpTool(_ name: String, _ description: String, _ properties: [String: Any] = [:], required: [String] = []) -> [String: Any] {
    ["name": name, "description": description,
     "inputSchema": ["type": "object", "properties": properties, "required": required]]
}

func mcpToolList() -> [[String: Any]] {
    let text: [String: Any] = ["type": "string"]
    let images: [String: Any] = ["type": "array", "items": ["type": "string"]]
    let type: [String: Any] = ["type": "string", "enum": ["decor", "sprite", "object", "portrait"]]
    return [
        mcpTool("mpixels_list_schools", "List the art styles offered by each render plugin.", ["module": text]),
        mcpTool("mpixels_list_prompts", "List the ready-made prompt ideas of a plugin.", ["module": text, "type": type], required: ["module"]),
        mcpTool("mpixels_describe_subject", "Describe an image (character, object or place layout) with the local vision model.",
                ["image": text, "type": type], required: ["image"]),
        mcpTool("mpixels_pose_sheet", "Draw a validated character in several poses and cut each one out on a transparent background. Poses: walk, run, back, sit, pickup, push, point, surprise, angry, sad, happy, think.",
                ["image": text, "out": text, "poses": images, "module": text, "school": text], required: ["image"]),
        mcpTool("mpixels_read_style", "Read the art style of example images.",
                ["references": images, "reader": ["type": "string", "enum": ["local", "claude"]]], required: ["references"]),
        mcpTool("mpixels_save_style", "Save a style description as a new user render plugin.",
                ["name": text, "style": text, "references": images], required: ["name", "style"]),
        mcpTool("mpixels_list_history", "List the latest generated batches of the active project.", ["limit": ["type": "integer"]]),
        mcpTool("mpixels_finalize_hd", "Redraw a fast draft variant as a full-resolution Master HD, faithful to its pose and framing. Run it before exporting a variant for production.",
                ["batch": text, "variant": text, "size": ["type": "integer"]], required: ["batch"]),
        mcpTool("mpixels_apply_filter", "Apply a plugin filter to a variant and write the result, leaving the master untouched.",
                ["batch": text, "variant": text, "filter": text, "out": text], required: ["batch", "filter"]),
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
                "required": [],
                "properties": [
                    "module": ["type": "string", "description": "Plugin id, see mpixels_list_modules"],
                    "prompt": ["type": "string", "description": "Description of the asset to create"],
                    "type": ["type": "string", "enum": ["decor", "sprite", "object", "portrait"]],
                    "size": ["type": "integer", "enum": [512, 1024, 2048]],
                    "ratio": ["type": "string", "enum": ["4:3", "16:9"]],
                    "background": ["type": "string", "enum": ["transparent", "chroma-green"]],
                    "variants": ["type": "integer", "minimum": 1, "maximum": 8],
                    "references": ["type": "array", "items": ["type": "string"]],
                    "like_asset": ["type": "string"],
                    "preset": ["type": "string"],
                    "school": ["type": "string", "description": "Art style id, see mpixels_list_schools. With references, the subject is redrawn in that style."],
                    "idea": ["type": "string", "description": "Ready-made prompt id, see mpixels_list_prompts"]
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
        if let v = args["school"] as? String { opts["school"] = [v] }
        if let v = args["idea"] as? String { opts["idea"] = [v] }
        do {
            try mcpCheckImages((opts["ref"] ?? []) + (opts["like"] ?? []))
            let batch = try executeGenerate(opts: opts, source: "mcp")
            return textResult([
                "batchId": batch.id,
                "module": batch.moduleId,
                "variants": batch.variants.map { ["id": $0.id, "master": $0.masterPath, "preview": $0.previewPath,
                                                  "draft": $0.isFastDraft == true] },
                "next": batch.variants.contains { $0.isFastDraft == true }
                    ? "Fast drafts: call mpixels_finalize_hd on the chosen variant before exporting it." : ""
            ])
        } catch {
            return textResult(error.localizedDescription, isError: true)
        }

    case "mpixels_finalize_hd":
        ModuleRegistry.shared.reload()
        ProjectStore.shared.reloadProjects()
        var opts: [String: [String]] = [:]
        if let v = args["batch"] as? String { opts["batch"] = [v] }
        if let v = args["variant"] as? String { opts["variant"] = [v] }
        if let v = args["size"] as? Int { opts["size"] = [String(v)] }
        do { return textResult(try executeFinalize(opts: opts)) }
        catch { return textResult(error.localizedDescription, isError: true) }

    case "mpixels_export_asset":
        var opts: [String: [String]] = [:]
        if let v = args["batch"] as? String { opts["batch"] = [v] }
        if let v = args["variant"] as? String { opts["variant"] = [v] }
        if let v = args["filter"] as? String { opts["filter"] = [v] }
        if let v = args["format"] as? String { opts["format"] = [v] }
        if let v = args["out"] as? String { opts["out"] = [v] }
        do {
            try mcpCheckOutput(opts["out"]?.first)
            let out = try executeExport(opts: opts)
            return textResult(["exported": out])
        } catch {
            return textResult(error.localizedDescription, isError: true)
        }

    case "mpixels_list_schools", "mpixels_list_prompts", "mpixels_describe_subject", "mpixels_pose_sheet",
         "mpixels_read_style", "mpixels_save_style", "mpixels_list_history", "mpixels_apply_filter":
        ModuleRegistry.shared.reload()
        ProjectStore.shared.reloadProjects()
        let str = { (key: String) -> String? in args[key] as? String }
        let refs = args["references"] as? [String] ?? []
        do {
            try mcpCheckImages(refs + [str("image")].compactMap { $0 })
            if name == "mpixels_apply_filter" { try mcpCheckOutput(str("out")) }
            if name == "mpixels_pose_sheet" { try mcpCheckDirectory(str("out")) }
            switch name {
            case "mpixels_list_schools": return textResult(try listSchools(str("module")))
            case "mpixels_list_prompts": return textResult(try listPrompts(str("module"), type: str("type")))
            case "mpixels_describe_subject": return textResult(try describeImage(str("image"), type: str("type")))
            case "mpixels_pose_sheet":
                return textResult(try makePoseSheet(image: str("image"), out: str("out"), poses: args["poses"] as? [String] ?? [],
                                                    moduleId: str("module"), schoolId: str("school")))
            case "mpixels_read_style": return textResult(try readStyle(refs: refs, reader: str("reader")))
            case "mpixels_save_style": return textResult(try saveStyle(name: str("name"), style: str("style"), refs: refs))
            case "mpixels_list_history": return textResult(listHistory(args["limit"] as? Int ?? 20))
            default:
                var opts: [String: [String]] = [:]
                for key in ["batch", "variant", "filter", "out"] { if let v = str(key) { opts[key] = [v] } }
                return textResult(["filtered": try applyFilter(opts: opts)])
            }
        } catch {
            return textResult(error.localizedDescription, isError: true)
        }

    default:
        return textResult("Outil inconnu : \(name)", isError: true)
    }
}

runCLI()
