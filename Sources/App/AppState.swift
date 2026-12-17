import AppKit
import SwiftUI

/// Deux visages de l'appli : « Leisure » (par défaut) et l'atelier complet.
enum UIMode: String, CaseIterable {
    case leisure, expert
}

enum MainScreen: String {
    case studio, audit, history, catalog, lab
}

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    @Published var screen: MainScreen = .studio {
        didSet { if screen != oldValue { waitingFinishedPending = false } }
    }
    @Published var uiMode: UIMode = UIMode(rawValue: UserDefaults.standard.string(forKey: "uiMode") ?? "") ?? .leisure {
        didSet {
            UserDefaults.standard.set(uiMode.rawValue, forKey: "uiMode")
            // Quitter le Studio pendant une partie : l'écran d'attente ne doit pas y rester bloqué au retour.
            if uiMode != oldValue { waitingFinishedPending = false }
        }
    }
    /// Images de l'interface Leisure : une par sujet (personnage, objet, lieu).
    @Published var leisureSources: [String: String] = UserDefaults.standard.dictionary(forKey: "leisureSources") as? [String: String] ?? [:]
    private var refsOverride: [ReferenceImage]?
    @Published var showSettingsSheet: Bool = false
    @Published var showSchoolPicker: Bool = CommandLine.arguments.contains("--schools")
    @Published var schoolByModule: [String: String] = UserDefaults.standard.dictionary(forKey: "schools") as? [String: String] ?? [:]
    @Published var adventureMode: Bool = UserDefaults.standard.bool(forKey: "adventureMode") {
        didSet {
            UserDefaults.standard.set(adventureMode, forKey: "adventureMode")
            if adventureMode != oldValue { waitingFinishedPending = false }
        }
    }
    @Published var showLicenceNotice: Bool = !CommandLine.arguments.contains("--silent") && !UserDefaults.standard.bool(forKey: "licenceRead")
    @Published var showSplash: Bool = CommandLine.arguments.contains("--splash")
        || !(CommandLine.arguments.contains("--capture") || CommandLine.arguments.contains("--silent"))
    @Published var showPoseSheet: Bool = CommandLine.arguments.contains("--poses")
    @Published var showPromptGallery: Bool = CommandLine.arguments.contains("--gallery")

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

    // Options dédiées au module Fiche Personnage
    @Published var sheetMode: CharacterSheetMode = .fast
    @Published var sheetStyle: CharacterSheetStyle = .photoreal
    @Published var styleOverlayModuleId: String? = nil
    @Published var characterTitle: String = ""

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
    @Published var fastMultiVariant: Bool = true
    @Published var customModelsDir: String? = nil
    @Published var managedModels: [ManagedLocalModelRecord] = []
    @Published var auditReport: HostAuditReport
    @Published var isGenerating: Bool = false
    @Published var isFinalizingHD: Bool = false
    @Published var finalizingSourcePath: String? = nil
    @Published var activeRunIsFast: Bool = false
    @Published var progressCurrent: Int = 0
    @Published var progressTotal: Int = 4
    @Published var generationStartedAt: Date? = nil
    @Published var partialVariants: [VariantRecord] = []
    @Published var waitingPlayTouched: Bool = false
    @Published var waitingFinishedPending: Bool = false
    @Published var statusBanner: String? = nil
    @Published var statusIsError: Bool = false
    @Published var pendingCloudConfirm: Bool = false
    /// Variante « plus comme ça » en attente de la confirmation cloud.
    private var pendingLikeVariant: VariantRecord? = nil
    private var filterTask: Task<Void, Never>? = nil
    private var generationTask: Task<Void, Never>? = nil
    private var auditTask: Task<Void, Never>? = nil

    var hasFastDraftEngine: Bool {
        auditReport.fastDraftModelPath != nil && auditReport.mfluxPythonPath != nil
    }

    var activeEngineBadge: String {
        if isFinalizingHD {
            return L.t("fast.badge.hd")
        }
        if activeRunIsFast {
            if allActiveReferences.isEmpty && hasFastDraftEngine {
                return L.t("fast.badge.turbo")
            }
            if HostAuditor.fiboAllowed && Self.hasFiboModel {
                return "FIBO 2 Turbo · 4 étapes (512 px)"
            }
            return "FLUX 3 · Rapide 512 px"
        }
        switch execMode {
        case .local: return L.t("fast.badge.hd")
        case .cloud: return cloudProvider.displayName
        case .agent: return L.t("eng.mode.agent")
        }
    }

    private var syncObserver: NSObjectProtocol?

    /// Présence du modèle FIBO, relue au plus toutes les 30 s (le badge est réévalué deux fois par seconde).
    private static var fiboCheck: (date: Date, found: Bool) = (.distantPast, false)
    private static var hasFiboModel: Bool {
        if Date().timeIntervalSince(fiboCheck.date) > 30 {
            fiboCheck = (Date(), HostAuditor.findFiboModelPath() != nil)
        }
        return fiboCheck.found
    }

    /// Taille sur disque des modèles gérés, calculée en tâche de fond avec l'audit.
    @Published var modelSizes: [String: String] = [:]

    init() {
        let store = ProjectStore.shared
        self.themeMode = AppThemeMode(rawValue: store.config.themeMode) ?? .dark
        self.cornerRadius = store.config.cornerRadius
        self.execMode = store.config.execMode
        self.cloudProvider = store.config.cloudProvider
        self.externalCLICommand = store.config.externalCLICommand
        self.fastMultiVariant = store.config.fastMultiVariant ?? true
        self.customModelsDir = store.config.customModelsDir
        self.activeProjectId = store.config.activeProjectId
        self.activeModuleId = store.config.activeModuleId
        self.modules = ModuleRegistry.shared.modules
        self.projects = store.projects
        self.auditReport = HostAuditor.runAudit(customModelsDir: store.config.customModelsDir)
        self.managedModels = GenerationEngine.managedInstalledModels()

        let loadedBatches = store.loadBatches(for: self.activeProjectId)
        self.batches = loadedBatches
        self.currentBatch = loadedBatches.first
        if let first = loadedBatches.first {
            self.activeModuleId = first.moduleId
            self.assetType = first.assetType
            self.promptText = first.prompt
            self.decorRatio = first.decorRatio
            self.background = first.background
            self.selectedVariantId = first.selectedVariantId
            self.activeFilterId = first.activeFilterId
            self.customWidth = String(first.width)
            self.customHeight = String(first.height)
            let maxDim = max(first.width, first.height)
            if [512, 1024, 2048].contains(maxDim) { self.baseResolution = maxDim }
        } else {
            syncCustomDimensions()
        }

        // Premier lancement : ouvrir sur l'audit guidé si non encore complété (sauf argument CLI --screen)
        if !store.config.hasCompletedAudit && !CommandLine.arguments.contains("--screen") {
            self.screen = .audit
        }

        // Synchro live quand un agent MCP ou mpixels-cli crée un lot
        syncObserver = DistributedNotificationCenter.default().addObserver(
            forName: ProjectStore.syncNotification,
            object: Paths.appFolderName,
            queue: .main
        ) { [weak self] note in
            // Nos propres sauvegardes sont déjà à l'écran : on ne recharge que pour un autre processus (CLI, MCP).
            if let pid = note.userInfo?["pid"] as? Int, pid == Int(ProcessInfo.processInfo.processIdentifier) { return }
            Task { @MainActor in self?.scheduleReloadFromDisk() }
        }
    }

    var baseModule: LoadedRenderModule {
        modules.first { $0.id == activeModuleId } ?? modules[0]
    }

    /// Module actif, avec le style de l'école choisie.
    var activeModule: LoadedRenderModule {
        baseModule.applying(schoolByModule[activeModuleId], type: assetType)
    }

    var activeSchool: ArtSchool? {
        SchoolCatalog.school(schoolByModule[activeModuleId], in: baseModule)
    }

    func setSchool(_ id: String?) {
        schoolByModule[activeModuleId] = id
        UserDefaults.standard.set(schoolByModule, forKey: "schools")
        activeFilterId = activeModule.manifest.filters.first?.id ?? "hd"
    }

    func choose(_ choice: SchoolChoice) {
        if choice.moduleId != activeModuleId { selectModule(choice.moduleId) }
        setSchool(choice.schoolId)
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
        store.config.fastMultiVariant = fastMultiVariant
        store.config.customModelsDir = customModelsDir
        store.config.activeProjectId = activeProjectId
        store.config.activeModuleId = activeModuleId
        store.saveConfig()
        applyWindowAppearance()
    }

    func applyWindowAppearance() {
        let appearance = themeMode.nsAppearance
        NSApp.appearance = appearance
        for w in NSApp.windows {
            // Ne jamais peindre ni modifier la fenêtre système NSStatusBarWindow de la barre de menus !
            let cls = String(describing: type(of: w))
            guard w.canBecomeMain, !cls.contains("StatusBar"), !cls.contains("Popup") else { continue }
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

    /// Audit du Mac (lance des interpréteurs Python, parcourt les dossiers de modèles) : hors du thread principal.
    func refreshAudit() {
        let dir = customModelsDir
        auditTask?.cancel()
        auditTask = Task.detached(priority: .utility) {
            let report = HostAuditor.runAudit(customModelsDir: dir)
            let managed = GenerationEngine.managedInstalledModels()
            var sizes: [String: String] = [:]
            for rec in managed { sizes[rec.path] = GenerationEngine.formattedDirectorySize(at: rec.path) }
            if Task.isCancelled { return }
            let finalSizes = sizes
            await MainActor.run {
                AppState.shared.auditReport = report
                AppState.shared.managedModels = managed
                AppState.shared.modelSizes = finalSizes
            }
        }
    }

    func setCustomModelsDir(_ path: String?) {
        let clean = path?.trimmingCharacters(in: .whitespacesAndNewlines)
        customModelsDir = (clean?.isEmpty == false) ? clean : nil
        persistConfig()
        refreshAudit()
    }

    func uninstallManagedModel(_ record: ManagedLocalModelRecord) throws {
        try GenerationEngine.uninstallManagedModel(record)
        refreshAudit()
    }

    private var reloadPending = false
    /// Regroupe les notifications rapprochées (un agent qui enchaîne plusieurs lots).
    func scheduleReloadFromDisk() {
        guard !reloadPending else { return }
        reloadPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.reloadPending = false
            self?.reloadFromDisk()
        }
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
        if activeModule.supportsCharacterSheet {
            assetType = .decor
            decorRatio = .r169
            if baseResolution < 1024 { baseResolution = 1024 }
        } else {
            styleOverlayModuleId = nil
        }
        syncCustomDimensions()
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
        let d = ModuleRegistry.dimensions(
            baseResolution: baseResolution,
            assetType: assetType,
            decorRatio: decorRatio,
            isCharacterSheet: activeModule.supportsCharacterSheet
        )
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
        flashStatus(L.t("st.recipe_saved", trimmed))
    }

    func addReferenceFiles(_ urls: [URL], pinToBible: Bool) {
        let projDir = ProjectStore.shared.projectDirectory(id: activeProjectId).appendingPathComponent("references", isDirectory: true)
        try? FileManager.default.createDirectory(at: projDir, withIntermediateDirectories: true)
        var proj = activeProject
        for u in urls {
            let dest = projDir.appendingPathComponent("\(Int(Date().timeIntervalSince1970))_\(u.lastPathComponent)")
            try? FileManager.default.copyItem(at: u, to: dest)
            let rawLbl = u.deletingPathExtension().lastPathComponent
            let lbl = rawLbl.hasPrefix("drop_") ? "Ref \(sessionReferences.count + proj.bibleReferences.count + 1)" : String(rawLbl.prefix(12))
            let ref = ReferenceImage(id: UUID().uuidString, label: lbl, path: dest.path, isPinnedToBible: pinToBible)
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

    func leisureSource(_ type: AssetType) -> String? {
        leisureSources[type.rawValue].flatMap { FileManager.default.fileExists(atPath: $0) ? $0 : nil }
    }

    func setLeisureSource(_ path: String?, for type: AssetType) {
        leisureSources[type.rawValue] = path
        UserDefaults.standard.set(leisureSources, forKey: "leisureSources")
    }

    /// Forge de l'interface Leisure : le sujet choisi (ou sa description), dans le style de la roue.
    func leisureForge(count: Int) {
        guard !isGenerating else { return }
        variantCount = count
        likeAssetPath = nil
        let source = leisureSource(assetType)
        refsOverride = source.map { [ReferenceImage(id: "leisure", label: "Leisure", path: $0, isPinnedToBible: false)] } ?? []
        if source == nil && promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            promptText = L.t("lei.default.\(assetType.rawValue)")
        }
        triggerGenerate()
    }

    /// L'utilisateur a refusé la génération cloud : on oublie les réglages ponctuels.
    func cancelCloudConfirm() {
        pendingCloudConfirm = false
        pendingLikeVariant = nil
        refsOverride = nil
    }

    /// Arrête la génération en cours (et les processus qu'elle a lancés).
    func cancelGeneration() {
        generationTask?.cancel()
        ProcRunner.terminateAll()
    }

    /// Rouvre un lot sans quitter l'interface Leisure.
    func openInLeisure(_ batch: BatchRecord) {
        openBatch(batch)
    }

    func triggerGenerate(likeVariant: VariantRecord? = nil) {
        let trimmed = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (!trimmed.isEmpty || !(refsOverride ?? allActiveReferences).isEmpty), !isGenerating else { return }
        if execMode == .cloud && !pendingCloudConfirm {
            pendingLikeVariant = likeVariant
            pendingCloudConfirm = true
            return
        }
        pendingCloudConfirm = false
        runGeneration(likeVariant: likeVariant)
    }

    func confirmCloudAndGenerate() {
        pendingCloudConfirm = false
        let like = pendingLikeVariant
        pendingLikeVariant = nil
        runGeneration(likeVariant: like)
    }

    private func runGeneration(likeVariant: VariantRecord?) {
        let mod = activeModule
        let usedSchool = activeSchool?.id
        let proj = activeProject
        let usedProject = proj.id
        let projDir = ProjectStore.shared.projectDirectory(id: proj.id)
        let chosen = refsOverride ?? allActiveReferences
        refsOverride = nil
        var refs = chosen.map { $0.path }
        if let lv = likeVariant {
            refs.insert(lv.masterPath, at: 0)
        }
        let parsedSeed = Int(baseSeed) ?? Int.random(in: 1000...9999)
        let overlayMod = styleOverlayModuleId.flatMap { oid in modules.first(where: { $0.id == oid }) }
        let trimmedPrompt = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectivePrompt = trimmedPrompt.isEmpty
            ? "Faithfully transform the provided reference image into this visual style while preserving identity and pose."
            : trimmedPrompt
        let willUseFast = execMode == .local
            && fastMultiVariant
            && (hasFastDraftEngine || auditReport.fluxImagePath != nil)
            && !(mod.supportsCharacterSheet && sheetMode == .production)
            && variantCount > 1

        var req = GenerationRequest(
            module: mod,
            assetType: assetType,
            prompt: effectivePrompt,
            references: refs,
            likeAssetPath: likeVariant?.masterPath ?? likeAssetPath,
            baseResolution: baseResolution,
            customWidth: Int(customWidth),
            customHeight: Int(customHeight),
            decorRatio: decorRatio,
            background: background,
            variantCount: mod.supportsCharacterSheet && sheetMode == .production ? 1 : variantCount,
            baseSeed: parsedSeed,
            execMode: execMode,
            cloudProvider: cloudProvider,
            externalCLICommand: externalCLICommand,
            source: "ui",
            sheetMode: sheetMode,
            sheetStyle: sheetStyle,
            styleOverlayModule: overlayMod,
            characterTitle: characterTitle,
            useFastDraft: willUseFast
        )
        req.redesignSubject = usedSchool != nil && likeVariant == nil && likeAssetPath == nil && !chosen.isEmpty
        // L'image de l'utilisateur (ajoutée en dernier) est celle qu'on redessine

        isGenerating = true
        isFinalizingHD = false
        finalizingSourcePath = nil
        activeRunIsFast = willUseFast
        progressCurrent = 0
        progressTotal = (mod.supportsCharacterSheet && sheetMode == .production) ? 5 : variantCount
        generationStartedAt = Date()
        partialVariants = []
        waitingPlayTouched = false
        waitingFinishedPending = false
        statusBanner = nil

        generationTask = Task.detached(priority: .userInitiated) {
            do {
                var batch = try GenerationEngine.generateBatch(
                    request: req,
                    projectDir: projDir,
                    onProgress: { cur, tot in
                        Task { @MainActor in
                            AppState.shared.progressCurrent = cur
                            AppState.shared.progressTotal = tot
                        }
                    },
                    onVariantReady: { variant in
                        Task { @MainActor in
                            AppState.shared.partialVariants.append(variant)
                        }
                    }
                )
                batch.schoolId = usedSchool
                try? ProjectStore.shared.saveBatch(batch, projectId: usedProject)
                let done = batch
                await MainActor.run {
                    let s = AppState.shared
                    s.isGenerating = false
                    s.batches.insert(done, at: 0)
                    s.openBatch(done)
                    // Si l'utilisateur est en pleine partie de Casse-Pixels, ne pas lui couper sa balle brutalement : proposer le bouton "Voir les propositions"
                    if s.waitingPlayTouched {
                        s.waitingFinishedPending = true
                    } else {
                        s.waitingFinishedPending = false
                    }
                    ProjectStore.shared.notifyChange()
                }
            } catch {
                await MainActor.run {
                    let s = AppState.shared
                    s.isGenerating = false
                    s.isFinalizingHD = false
                    s.finalizingSourcePath = nil
                    s.waitingFinishedPending = false
                    if error is CancellationError || Task.isCancelled {
                        s.flashStatus(L.t("gen.cancelled"))
                    } else {
                        s.flashStatus(error.localizedDescription, isError: true)
                    }
                }
            }
        }
    }

    /// Finalise en Master HD (FLUX 3 Klein, pleine résolution) la proposition rapide actuellement choisie.
    func finalizeSelectedVariantHD() {
        guard !isGenerating,
              var batch = currentBatch,
              let idx = batch.variants.firstIndex(where: { $0.id == selectedVariantId }),
              let mod = modules.first(where: { $0.id == batch.moduleId })?.applying(batch.schoolId, type: batch.assetType) else { return }
        let targetVariant = batch.variants[idx]
        let filterOps = mod.manifest.filters.first(where: { $0.id == activeFilterId })?.operations ?? []
        let mode = execMode
        let prov = cloudProvider
        let cli = externalCLICommand
        let projId = activeProjectId
        let desiredW = min(max(Int(customWidth) ?? batch.width, 256), GenerationEngine.maxOutputEdge)
        let desiredH = min(max(Int(customHeight) ?? batch.height, 256), GenerationEngine.maxOutputEdge)
        let curSheetStyle = sheetStyle
        let curOverlayMod = styleOverlayModuleId.flatMap { oid in modules.first(where: { $0.id == oid }) }

        isGenerating = true
        isFinalizingHD = true
        activeRunIsFast = false
        finalizingSourcePath = targetVariant.masterPath
        progressCurrent = 1
        progressTotal = 1
        generationStartedAt = Date()
        partialVariants = []
        waitingPlayTouched = false
        waitingFinishedPending = false
        statusBanner = nil

        generationTask = Task.detached(priority: .userInitiated) {
            do {
                let upgraded = try GenerationEngine.finalizeVariantHD(
                    batch: batch,
                    variant: targetVariant,
                    module: mod,
                    activeFilterOps: filterOps,
                    execMode: mode,
                    cloudProvider: prov,
                    externalCLI: cli,
                    targetWidth: desiredW,
                    targetHeight: desiredH,
                    sheetStyle: curSheetStyle,
                    styleOverlayModule: curOverlayMod
                )
                batch.width = desiredW
                batch.height = desiredH
                batch.variants[idx] = upgraded
                try? ProjectStore.shared.saveBatch(batch, projectId: projId)
                await MainActor.run {
                    let s = AppState.shared
                    s.isGenerating = false
                    s.isFinalizingHD = false
                    s.finalizingSourcePath = nil
                    // L'utilisateur a pu ouvrir un autre lot pendant la finalisation : on ne l'y arrache pas.
                    if s.currentBatch?.id == batch.id { s.currentBatch = batch }
                    if let bi = s.batches.firstIndex(where: { $0.id == batch.id }) {
                        s.batches[bi] = batch
                    }
                    s.previewTick += 1
                    ImageCache.shared.invalidateAll()
                    if s.waitingPlayTouched {
                        s.waitingFinishedPending = true
                    }
                    s.flashStatus(L.t("fast.finalized_ok", upgraded.id))
                }
            } catch {
                await MainActor.run {
                    let s = AppState.shared
                    s.isGenerating = false
                    s.isFinalizingHD = false
                    s.finalizingSourcePath = nil
                    s.waitingFinishedPending = false
                    if error is CancellationError || Task.isCancelled {
                        s.flashStatus(L.t("gen.cancelled"))
                    } else {
                        s.flashStatus(error.localizedDescription, isError: true)
                    }
                }
            }
        }
    }

    func openBatch(_ batch: BatchRecord) {
        currentBatch = batch
        activeModuleId = batch.moduleId
        schoolByModule[batch.moduleId] = batch.schoolId
        assetType = batch.assetType
        promptText = batch.prompt
        decorRatio = batch.decorRatio
        background = batch.background
        activeFilterId = batch.activeFilterId
        selectedVariantId = batch.selectedVariantId
        customWidth = String(batch.width)
        customHeight = String(batch.height)
        let maxDim = max(batch.width, batch.height)
        if [512, 1024, 2048].contains(maxDim) { baseResolution = maxDim }
        screen = .studio
    }

    /// Applique instantanément un filtre non destructif (ou changement de fond / aperçu sur décor) sur les Masters HD du lot courant.
    func applyLiveFilter(_ filterId: String) {
        activeFilterId = filterId
        guard var batch = currentBatch,
              let mod = modules.first(where: { $0.id == batch.moduleId })?.applying(batch.schoolId, type: batch.assetType) else { return }
        let ops = mod.manifest.filters.first(where: { $0.id == filterId })?.operations ?? []
        let keepBackdrop = batch.assetType == .decor || (mod.supportsCharacterSheet && background != .chromaGreen)
        let wantsTransparentForDecor = showOnDecor && !keepBackdrop
        let effectivePreviewBG: OutputBackground = keepBackdrop ? .chromaGreen : (wantsTransparentForDecor ? .transparent : background)
        batch.activeFilterId = filterId
        batch.background = background

        // Conserve le ratio exact dans l'aperçu (évite d'écraser les planches 16:9)
        let maxEdge: Double = mod.supportsCharacterSheet ? 1200.0 : 640.0
        let scale = min(1.0, maxEdge / Double(max(batch.width, batch.height)))
        let pw = max(1, Int(round(Double(batch.width) * scale)))
        let ph = max(1, Int(round(Double(batch.height) * scale)))

        let projId = activeProjectId
        filterTask?.cancel()
        filterTask = Task.detached(priority: .userInitiated) {
            await withTaskGroup(of: Void.self) { group in
                for v in batch.variants {
                    group.addTask {
                        if Task.isCancelled { return }
                        let src = (!keepBackdrop && effectivePreviewBG == .transparent) ? v.alphaPath : v.masterPath
                        try? PostProcess.apply(
                            sourcePath: src,
                            outputPath: v.previewPath,
                            operations: ops,
                            width: pw,
                            height: ph,
                            background: keepBackdrop ? .transparent : effectivePreviewBG,
                            format: (!keepBackdrop && effectivePreviewBG == .chromaGreen) ? "png-chroma-green" : "png-rgba",
                            keepOpaqueBackdrop: keepBackdrop
                        )
                    }
                }
            }
            if Task.isCancelled { return }
            await MainActor.run {
                let s = AppState.shared
                // Un clic plus récent ou un autre lot ouvert entre-temps : ce résultat est périmé.
                guard s.currentBatch?.id == batch.id, s.activeFilterId == filterId else { return }
                ImageCache.shared.invalidateAll()
                s.currentBatch = batch
                try? ProjectStore.shared.saveBatch(batch, projectId: projId)
                s.previewTick += 1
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
        flashStatus(L.t("st.sent_to", v.id, activeModule.shortName))
    }

    /// Déclinaison directe dans Fiche Personnage : verrouille la fiche actuelle comme référence et applique le rendu d'un autre module installé.
    func declineSheetInModuleStyle(_ overlayModuleId: String) {
        guard let batch = currentBatch,
              let v = batch.variants.first(where: { $0.id == selectedVariantId }),
              let targetMod = modules.first(where: { $0.id == overlayModuleId }) else { return }
        let refPath = v.subViewPaths?["face"] ?? v.masterPath
        let ref = ReferenceImage(id: UUID().uuidString, label: "Base \(v.id)", path: refPath, isPinnedToBible: false)
        sessionReferences.removeAll { $0.path == refPath }
        sessionReferences.insert(ref, at: 0)
        styleOverlayModuleId = overlayModuleId
        flashStatus(L.t("sheet.decline.ready", targetMod.shortName))
    }

    /// Épingle la fiche/proposition retenue dans la Bible du projet actif.
    func pinSelectedToBible() {
        guard let batch = currentBatch,
              let v = batch.variants.first(where: { $0.id == selectedVariantId }) else { return }
        let src = v.subViewPaths?["face"] ?? v.masterPath
        addReferenceFiles([URL(fileURLWithPath: src)], pinToBible: true)
        flashStatus(L.t("sheet.pinned_bible"))
    }

    /// Exporte la fiche personnage en PDF haute définition (multi-pages si Mode Production).
    func exportSelectedAsPDF() {
        guard let batch = currentBatch,
              let v = batch.variants.first(where: { $0.id == selectedVariantId }) else { return }
        let panel = NSSavePanel()
        panel.directoryURL = URL(fileURLWithPath: activeProject.exportFolderPath)
        let slug = characterTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "fiche_personnage" : characterTitle.lowercased().replacingOccurrences(of: " ", with: "_")
        panel.nameFieldStringValue = "\(slug)_\(v.id.lowercased()).pdf"
        if panel.runModal() == .OK, let dest = panel.url {
            do {
                if let existing = v.pdfPath, FileManager.default.fileExists(atPath: existing) {
                    if FileManager.default.fileExists(atPath: dest.path) { try FileManager.default.removeItem(at: dest) }
                    try FileManager.default.copyItem(atPath: existing, toPath: dest.path)
                } else {
                    let extras = v.subViewPaths?.values.sorted() ?? []
                    try PostProcess.exportSheetPDF(sourcePath: v.previewPath, outputPath: dest.path, extraPaths: extras, title: characterTitle.isEmpty ? L.t("sheet.default_title") : characterTitle)
                }
                flashStatus(L.t("action.exported", dest.lastPathComponent))
            } catch {
                flashStatus(error.localizedDescription)
            }
        }
    }

    /// Exporte le dossier complet du Mode Production (fiche complète + PDF + vues séparées + palette.json).
    func exportProductionFolder() {
        guard let batch = currentBatch,
              let v = batch.variants.first(where: { $0.id == selectedVariantId }),
              let subViews = v.subViewPaths, !subViews.isEmpty else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = URL(fileURLWithPath: activeProject.exportFolderPath)
        if panel.runModal() == .OK, let baseDir = panel.url {
            let slug = characterTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "fiche_personnage" : characterTitle.lowercased().replacingOccurrences(of: " ", with: "_")
            let folder = baseDir.appendingPathComponent("\(slug)_\(batch.id)", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                try FileManager.default.copyItem(atPath: v.masterPath, toPath: folder.appendingPathComponent("fiche_complete.png").path)
                if let pdf = v.pdfPath, FileManager.default.fileExists(atPath: pdf) {
                    try FileManager.default.copyItem(atPath: pdf, toPath: folder.appendingPathComponent("fiche_personnage.pdf").path)
                }
                for (k, pth) in subViews where FileManager.default.fileExists(atPath: pth) {
                    try FileManager.default.copyItem(atPath: pth, toPath: folder.appendingPathComponent("\(k).png").path)
                }
                let palData = try JSONSerialization.data(withJSONObject: ["palette": v.paletteHex], options: [.prettyPrinted])
                try palData.write(to: folder.appendingPathComponent("palette.json"))
                flashStatus(L.t("action.exported", folder.lastPathComponent))
            } catch {
                flashStatus(error.localizedDescription)
            }
        }
    }

    func exportSelectedVariant(asSVG: Bool = false) {
        guard let batch = currentBatch,
              let v = batch.variants.first(where: { $0.id == selectedVariantId }),
              let mod = modules.first(where: { $0.id == batch.moduleId })?.applying(batch.schoolId, type: batch.assetType) else { return }

        let panel = NSSavePanel()
        panel.directoryURL = URL(fileURLWithPath: activeProject.exportFolderPath)
        let ext = asSVG ? "svg" : "png"
        panel.nameFieldStringValue = "\(mod.id)_\(batch.assetType.rawValue)_\(v.id.lowercased()).\(ext)"
        if panel.runModal() == .OK, let dest = panel.url {
            let ops = mod.manifest.filters.first(where: { $0.id == activeFilterId })?.operations ?? []
            let keepBackdrop = batch.assetType == .decor || (mod.supportsCharacterSheet && background != .chromaGreen)
            let bg = keepBackdrop ? OutputBackground.chromaGreen : background
            let fmt = asSVG ? "svg" : ((!keepBackdrop && bg == .chromaGreen) ? "png-chroma-green" : "png-rgba")
            let src = (!keepBackdrop && bg == .transparent) ? v.alphaPath : v.masterPath
            // Brouillon rapide non finalisé : on exporte à sa taille réelle au lieu de l'agrandir en flou.
            var outW = batch.width, outH = batch.height
            if v.isFastDraft == true, let rep = NSImageRep(contentsOfFile: v.masterPath) {
                outW = rep.pixelsWide; outH = rep.pixelsHigh
            }
            let (w, h) = (outW, outH)
            // Python + détourage peuvent prendre plusieurs secondes : hors du thread principal.
            Task.detached(priority: .userInitiated) {
                do {
                    try PostProcess.apply(
                        sourcePath: src,
                        outputPath: dest.path,
                        operations: ops,
                        width: w,
                        height: h,
                        background: bg,
                        format: fmt,
                        keepOpaqueBackdrop: keepBackdrop
                    )
                    await MainActor.run { AppState.shared.flashStatus(L.t("action.exported", dest.lastPathComponent)) }
                } catch {
                    await MainActor.run { AppState.shared.flashStatus(error.localizedDescription, isError: true) }
                }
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
                flashStatus(L.t("st.plugin_imported", loaded.name))
            } catch {
                flashStatus(error.localizedDescription)
            }
        }
    }

    func flashStatus(_ msg: String, isError: Bool = false) {
        statusBanner = msg
        statusIsError = isError
        if isError { AppLog.write("UI_ERROR: \(msg)") }
        let holdNs: UInt64 = isError ? 12_000_000_000 : 4_000_000_000
        Task {
            try? await Task.sleep(nanoseconds: holdNs)
            if statusBanner == msg {
                statusBanner = nil
                statusIsError = false
            }
        }
    }
}
