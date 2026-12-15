import AppKit
import SwiftUI

enum MainScreen: String {
    case studio, audit, history, catalog
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var screen: MainScreen = .studio
    @Published var showSettingsSheet: Bool = false

    // Apparence (Flat Round Doux par défaut, rayon 8)
    @Published var themeMode: AppThemeMode = .dark
    @Published var cornerRadius: Double = 8.0
    @Published var languageVersion: Int = 0

    // Modules & projets
    @Published var modules: [LoadedRenderModule] = []
    @Published var activeModuleId: String = "pixel-art-90s"
    @Published var projects: [ProjectRecord] = []
    @Published var activeProjectId: String = "default"
    @Published var batches: [BatchRecord] = []

    // État de l'atelier guidé
    @Published var assetType: AssetType = .portrait
    @Published var promptText: String = ""
    @Published var promptExpanded: Bool = false
    @Published var activeRecipeName: String? = nil
    @Published var sessionReferences: [ReferenceImage] = []
    @Published var likeAssetPath: String? = nil
    @Published var baseResolution: Int = 1024
    @Published var customWidth: String = "1024"
    @Published var customHeight: String = "1024"
    @Published var decorRatio: DecorRatio = .r169
    @Published var background: OutputBackground = .transparent
    @Published var showAdvanced: Bool = false
    @Published var variantCount: Int = 4
    @Published var baseSeed: String = ""

    // Planche de propositions & prévisualisation
    @Published var currentBatch: BatchRecord? = nil
    @Published var selectedVariantId: String = "A"
    @Published var activeFilterId: String = "hd"
    @Published var singleViewMode: Bool = false
    @Published var showOnDecor: Bool = false
    @Published var showGrid: Bool = false
    @Published var zoomFactor: Int = 1 // 1 = Ajusté, 2 = ×2, 4 = ×4
    @Published var previewTick: Int = 0

    // Exécution, audit & retours utilisateur
    @Published var execMode: ExecMode = .local
    @Published var cloudProvider: CloudProvider = .gemini
    @Published var externalCLICommand: String = ""
    @Published var auditReport: HostAuditReport
    @Published var isGenerating: Bool = false
    @Published var progressCurrent: Int = 0
    @Published var progressTotal: Int = 4
    @Published var statusBanner: String? = nil
    @Published var pendingCloudConfirm: Bool = false

    private var syncObserver: NSObjectProtocol?

    init() {
        let store = ProjectStore.shared
        self.themeMode = AppThemeMode(rawValue: store.config.themeMode) ?? .dark
        self.cornerRadius = store.config.cornerRadius
        self.execMode = store.config.execMode
        self.cloudProvider = store.config.cloudProvider
        self.externalCLICommand = store.config.externalCLICommand
        self.activeProjectId = store.config.activeProjectId
        self.activeModuleId = store.config.activeModuleId
        self.modules = ModuleRegistry.shared.modules
        self.projects = store.projects
        self.auditReport = HostAuditor.runAudit()

        let loadedBatches = store.loadBatches(for: self.activeProjectId)
        self.batches = loadedBatches
        self.currentBatch = loadedBatches.first
        if let first = loadedBatches.first {
            self.selectedVariantId = first.selectedVariantId
            self.activeFilterId = first.activeFilterId
        }
        syncCustomDimensions()

        // Premier lancement : ouvrir sur l'audit guidé si non encore complété (sauf argument CLI --screen)
        if !store.config.hasCompletedAudit && !CommandLine.arguments.contains("--screen") {
            self.screen = .audit
        }

        // Synchro live quand un agent MCP ou mpixels-cli crée un lot
        syncObserver = DistributedNotificationCenter.default().addObserver(
            forName: ProjectStore.syncNotification,
            object: Paths.appFolderName,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reloadFromDisk() }
        }
    }

    var activeModule: LoadedRenderModule {
        modules.first { $0.id == activeModuleId } ?? modules[0]
    }

    var activeProject: ProjectRecord {
        projects.first { $0.id == activeProjectId } ?? projects[0]
    }

    var allActiveReferences: [ReferenceImage] {
        activeProject.bibleReferences + sessionReferences
    }

    func palette(colorScheme: ColorScheme) -> ThemePalette {
        let dark: Bool
        switch themeMode {
        case .dark: dark = true
        case .light: dark = false
        case .auto: dark = (colorScheme == .dark)
        }
        return ThemePalette(isDark: dark, radius: CGFloat(cornerRadius))
    }

    func persistConfig() {
        let store = ProjectStore.shared
        store.config.themeMode = themeMode.rawValue
        store.config.cornerRadius = cornerRadius
        store.config.execMode = execMode
        store.config.cloudProvider = cloudProvider
        store.config.externalCLICommand = externalCLICommand
        store.config.activeProjectId = activeProjectId
        store.config.activeModuleId = activeModuleId
        store.saveConfig()
        applyWindowAppearance()
    }

    func applyWindowAppearance() {
        let appearance = themeMode.nsAppearance
        NSApp.appearance = appearance
        for w in NSApp.windows {
            w.appearance = appearance
            let isDark = (themeMode == .dark) || (themeMode == .auto && NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua)
            w.backgroundColor = isDark ? NSColor(hex: 0x131316) : NSColor(hex: 0xECE3D0)
        }
    }

    func completeAudit() {
        ProjectStore.shared.config.hasCompletedAudit = true
        persistConfig()
        screen = .studio
    }

    func refreshAudit() {
        auditReport = HostAuditor.runAudit()
    }

    func reloadFromDisk() {
        ModuleRegistry.shared.reload()
        modules = ModuleRegistry.shared.modules
        ProjectStore.shared.reloadProjects()
        projects = ProjectStore.shared.projects
        batches = ProjectStore.shared.loadBatches(for: activeProjectId)
        if currentBatch == nil, let latest = batches.first {
            openBatch(latest)
        }
    }

    func selectModule(_ id: String) {
        activeModuleId = id
        activeFilterId = activeModule.manifest.filters.first?.id ?? "hd"
        persistConfig()
    }

    func selectProject(_ id: String) {
        activeProjectId = id
        persistConfig()
        batches = ProjectStore.shared.loadBatches(for: id)
        currentBatch = batches.first
        if let b = currentBatch {
            selectedVariantId = b.selectedVariantId
            activeFilterId = b.activeFilterId
        }
    }

    func syncCustomDimensions() {
        let d = ModuleRegistry.dimensions(baseResolution: baseResolution, assetType: assetType, decorRatio: decorRatio)
        customWidth = String(d.0)
        customHeight = String(d.1)
    }

    func applyPreset(_ preset: RecipePreset) {
        activeModuleId = preset.moduleId
        assetType = preset.assetType
        baseResolution = preset.resolution
        decorRatio = preset.decorRatio
        background = preset.background
        activeFilterId = preset.filterId
        activeRecipeName = preset.name
        syncCustomDimensions()
        persistConfig()
        screen = .studio
    }

    func saveCurrentAsPreset(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var proj = activeProject
        let id = trimmed.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
        let preset = RecipePreset(id: id.isEmpty ? UUID().uuidString : id, name: trimmed, moduleId: activeModuleId, assetType: assetType, resolution: baseResolution, decorRatio: decorRatio, background: background, filterId: activeFilterId)
        proj.presets.removeAll { $0.id == preset.id }
        proj.presets.insert(preset, at: 0)
        try? ProjectStore.shared.saveProject(proj)
        projects = ProjectStore.shared.projects
        activeRecipeName = trimmed
        flashStatus("Recette « \(trimmed) » enregistrée")
    }

    func addReferenceFiles(_ urls: [URL], pinToBible: Bool) {
        let projDir = ProjectStore.shared.projectDirectory(id: activeProjectId).appendingPathComponent("references", isDirectory: true)
        try? FileManager.default.createDirectory(at: projDir, withIntermediateDirectories: true)
        var proj = activeProject
        for u in urls {
            let dest = projDir.appendingPathComponent("\(Int(Date().timeIntervalSince1970))_\(u.lastPathComponent)")
            try? FileManager.default.copyItem(at: u, to: dest)
            let lbl = u.deletingPathExtension().lastPathComponent
            let ref = ReferenceImage(id: UUID().uuidString, label: String(lbl.prefix(12)), path: dest.path, isPinnedToBible: pinToBible)
            if pinToBible {
                proj.bibleReferences.append(ref)
            } else {
                sessionReferences.append(ref)
            }
        }
        if pinToBible {
            try? ProjectStore.shared.saveProject(proj)
            projects = ProjectStore.shared.projects
        }
    }

    func removeReference(_ ref: ReferenceImage) {
        if ref.isPinnedToBible {
            var proj = activeProject
            proj.bibleReferences.removeAll { $0.id == ref.id }
            try? ProjectStore.shared.saveProject(proj)
            projects = ProjectStore.shared.projects
        } else {
            sessionReferences.removeAll { $0.id == ref.id }
        }
    }

    func triggerGenerate(likeVariant: VariantRecord? = nil) {
        let trimmed = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isGenerating else { return }
        if execMode == .cloud && !pendingCloudConfirm {
            pendingCloudConfirm = true
            return
        }
        pendingCloudConfirm = false
        runGeneration(likeVariant: likeVariant)
    }

    func confirmCloudAndGenerate() {
        pendingCloudConfirm = false
        runGeneration(likeVariant: nil)
    }

    private func runGeneration(likeVariant: VariantRecord?) {
        let mod = activeModule
        let proj = activeProject
        let projDir = ProjectStore.shared.projectDirectory(id: proj.id)
        var refs = allActiveReferences.map { $0.path }
        if let lv = likeVariant {
            refs.insert(lv.masterPath, at: 0)
        }
        let parsedSeed = Int(baseSeed) ?? Int.random(in: 1000...9999)
        let req = GenerationRequest(
            module: mod,
            assetType: assetType,
            prompt: promptText,
            references: refs,
            likeAssetPath: likeVariant?.masterPath ?? likeAssetPath,
            baseResolution: baseResolution,
            customWidth: Int(customWidth),
            customHeight: Int(customHeight),
            decorRatio: decorRatio,
            background: background,
            variantCount: variantCount,
            baseSeed: parsedSeed,
            execMode: execMode,
            cloudProvider: cloudProvider,
            externalCLICommand: externalCLICommand,
            source: "ui"
        )

        isGenerating = true
        progressCurrent = 0
        progressTotal = variantCount
        statusBanner = nil

        Task.detached(priority: .userInitiated) {
            do {
                let batch = try GenerationEngine.generateBatch(request: req, projectDir: projDir) { cur, tot in
                    Task { @MainActor in
                        AppState.shared.progressCurrent = cur
                        AppState.shared.progressTotal = tot
                    }
                }
                await MainActor.run {
                    let s = AppState.shared
                    s.isGenerating = false
                    s.batches.insert(batch, at: 0)
                    s.openBatch(batch)
                    ProjectStore.shared.notifyChange()
                }
            } catch {
                await MainActor.run {
                    let s = AppState.shared
                    s.isGenerating = false
                    s.flashStatus(error.localizedDescription)
                }
            }
        }
    }

    func openBatch(_ batch: BatchRecord) {
        currentBatch = batch
        activeModuleId = batch.moduleId
        assetType = batch.assetType
        promptText = batch.prompt
        decorRatio = batch.decorRatio
        background = batch.background
        activeFilterId = batch.activeFilterId
        selectedVariantId = batch.selectedVariantId
        customWidth = String(batch.width)
        customHeight = String(batch.height)
        screen = .studio
    }

    /// Applique instantanément un filtre non destructif (ou changement de fond) sur les Masters HD du lot courant.
    func applyLiveFilter(_ filterId: String) {
        activeFilterId = filterId
        guard var batch = currentBatch,
              let mod = modules.first(where: { $0.id == batch.moduleId }) else { return }
        let ops = mod.manifest.filters.first(where: { $0.id == filterId })?.operations ?? []
        let bg = batch.assetType == .decor ? OutputBackground.chromaGreen : background
        batch.activeFilterId = filterId
        batch.background = background

        Task.detached(priority: .userInitiated) {
            for v in batch.variants {
                let src = (bg == .transparent && batch.assetType != .decor) ? v.alphaPath : v.masterPath
                try? PostProcess.apply(
                    sourcePath: src,
                    outputPath: v.previewPath,
                    operations: ops,
                    width: min(batch.width, 512),
                    height: min(batch.height, 512),
                    background: bg,
                    format: bg == .transparent ? "png-rgba" : "png-chroma-green"
                )
            }
            await MainActor.run {
                AppState.shared.currentBatch = batch
                try? ProjectStore.shared.saveBatch(batch, projectId: AppState.shared.activeProjectId)
                AppState.shared.previewTick += 1
            }
        }
    }

    /// Passerelle inter-modules : envoie la proposition retenue comme image d'inspiration vers un autre plugin.
    func sendSelectedToModule(_ targetModuleId: String) {
        guard let batch = currentBatch,
              let v = batch.variants.first(where: { $0.id == selectedVariantId }) else { return }
        let ref = ReferenceImage(id: UUID().uuidString, label: "Ref \(v.id)", path: v.masterPath, isPinnedToBible: false)
        sessionReferences.insert(ref, at: 0)
        selectModule(targetModuleId)
        flashStatus("Proposition \(v.id) envoyée vers \(activeModule.shortName)")
    }

    func exportSelectedVariant(asSVG: Bool = false) {
        guard let batch = currentBatch,
              let v = batch.variants.first(where: { $0.id == selectedVariantId }),
              let mod = modules.first(where: { $0.id == batch.moduleId }) else { return }

        let panel = NSSavePanel()
        panel.directoryURL = URL(fileURLWithPath: activeProject.exportFolderPath)
        let ext = asSVG ? "svg" : "png"
        panel.nameFieldStringValue = "\(mod.id)_\(batch.assetType.rawValue)_\(v.id.lowercased()).\(ext)"
        if panel.runModal() == .OK, let dest = panel.url {
            let ops = mod.manifest.filters.first(where: { $0.id == activeFilterId })?.operations ?? []
            let bg = batch.assetType == .decor ? OutputBackground.chromaGreen : background
            let fmt = asSVG ? "svg" : (bg == .chromaGreen ? "png-chroma-green" : "png-rgba")
            let src = (bg == .transparent && batch.assetType != .decor) ? v.alphaPath : v.masterPath
            do {
                try PostProcess.apply(sourcePath: src, outputPath: dest.path, operations: ops, width: batch.width, height: batch.height, background: bg, format: fmt)
                flashStatus(L.t("action.exported", dest.lastPathComponent))
            } catch {
                flashStatus(error.localizedDescription)
            }
        }
    }

    func importPluginPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let loaded = try ModuleRegistry.shared.importModule(from: url)
                modules = ModuleRegistry.shared.modules
                selectModule(loaded.id)
                flashStatus("Plugin « \(loaded.name) » importé")
            } catch {
                flashStatus(error.localizedDescription)
            }
        }
    }

    func flashStatus(_ msg: String) {
        statusBanner = msg
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if statusBanner == msg { statusBanner = nil }
        }
    }
}
