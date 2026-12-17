import AppKit
import SwiftUI

struct RootContentView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let p = state.palette(colorScheme: colorScheme)
        VStack(spacing: 0) {
            TopBarView(state: state, p: p)
            Group {
                switch state.screen {
                case .studio:
                    if state.uiMode == .leisure {
                        LeisureView(state: state, p: p)
                            .transition(.asymmetric(insertion: .iris, removal: .opacity))
                    } else if state.adventureMode {
                        AdventureView(state: state, p: p)
                    } else {
                        StudioView(state: state, p: p)
                    }
                case .audit:
                    AuditView(state: state, p: p)
                case .history:
                    HistoryBibleView(state: state, p: p)
                case .lab:
                    LabView(state: state, p: p)
                case .catalog:
                    CatalogView(state: state, p: p)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.55), value: state.uiMode)
        }
        .overlay {
            if state.showSplash {
                SplashView { withAnimation(.easeInOut(duration: 0.55)) { state.showSplash = false } }
                    .transition(.asymmetric(insertion: .identity, removal: .scale(scale: 1.15).combined(with: .opacity)))
            }
        }
        .id(state.languageVersion)
        .background(p.bg)
        .ignoresSafeArea(.container, edges: .top)
        .sheet(isPresented: $state.showSchoolPicker) {
            SchoolPickerSheet(state: state, p: p)
        }
        .sheet(isPresented: $state.showPoseSheet) {
            PoseSheetView(state: state, p: p)
        }
        .sheet(isPresented: $state.showPromptGallery) {
            PromptGallerySheet(state: state, p: p)
        }
        .sheet(isPresented: $state.showSettingsSheet) {
            SettingsSheetView(state: state, p: p)
        }
        .alert(L.t("lic.title"), isPresented: $state.showLicenceNotice) {
            Button(L.t("lic.ok")) { UserDefaults.standard.set(true, forKey: "licenceRead") }
        } message: {
            Text(L.t("lic.body"))
        }
        .alert(L.t("cloud.confirm.title"), isPresented: $state.pendingCloudConfirm) {
            Button(L.t("cloud.confirm.ok")) { state.confirmCloudAndGenerate() }
            Button(L.t("cloud.confirm.cancel"), role: .cancel) { state.cancelCloudConfirm() }
        } message: {
            let cost = Double(state.variantCount) * state.cloudProvider.estimatedUnitCostEUR
            Text(L.t("cloud.confirm.msg", state.variantCount, state.cloudProvider.displayName, cost))
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var mainWindow: NSWindow?
    private let silentLaunch = CommandLine.arguments.contains("--silent")

    func applicationDidFinishLaunching(_ notification: Notification) {
        parseTestArguments()
        setupMenuBar()
        Presence.shared.openMain = { [weak self] in self?.showMainWindow(activate: true) }
        Presence.shared.openAudit = { [weak self] in
            AppState.shared.refreshAudit()
            AppState.shared.screen = .audit
            self?.showMainWindow(activate: true)
        }
        Presence.shared.openSettings = { [weak self] in
            self?.showMainWindow(activate: true)
            AppState.shared.showSettingsSheet = true
        }
        Presence.shared.apply()

        buildMainWindow()
        AppState.shared.applyWindowAppearance()

        if silentLaunch {
            mainWindow?.orderBack(nil)
        } else {
            showMainWindow(activate: true)
        }

        // Capture automatique de contrôle visuel (--capture /chemin.png), sans prendre le focus
        if let idx = CommandLine.arguments.firstIndex(of: "--capture"), idx + 1 < CommandLine.arguments.count {
            let outPath = CommandLine.arguments[idx + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + (Double(ProcessInfo.processInfo.environment["MPX_CAPTURE_DELAY"] ?? "") ?? (CommandLine.arguments.contains("--splash") ? 2.4 : 0.9))) { [weak self] in
                self?.captureWindow(to: outPath)
                exit(0)
            }
        } else {
            Updater.shared.tick(busy: false)
            // L'appli reste souvent ouverte plusieurs jours (barre de menus) : on revérifie chaque heure.
            Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
                Task { @MainActor in Updater.shared.tick(busy: AppState.shared.isGenerating) }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Aucun moteur orphelin ne doit garder la mémoire ni le verrou calcul-lourd après ⌘Q.
        ProcRunner.terminateAll()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Avec la barre de menus active, fermer la fenêtre garde l'appli en arrière-plan
        !Presence.shared.mode.showsMenuBar
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { showMainWindow(activate: true) }
        return true
    }

    private func parseTestArguments() {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--theme"), i + 1 < args.count {
            if let m = AppThemeMode(rawValue: args[i + 1]) {
                AppState.shared.themeMode = m
            }
        }
        if let i = args.firstIndex(of: "--screen"), i + 1 < args.count {
            if let s = MainScreen(rawValue: args[i + 1]) {
                AppState.shared.screen = s
            }
        }
        if let i = args.firstIndex(of: "--ui"), i + 1 < args.count, let m = UIMode(rawValue: args[i + 1]) {
            AppState.shared.uiMode = m
        }
        if let i = args.firstIndex(of: "--module"), i + 1 < args.count {
            AppState.shared.selectModule(args[i + 1])
        }
        if args.contains("--settings-engines") || args.contains("--settings") {
            AppState.shared.showSettingsSheet = true
        }
        if args.contains("--waiting-preview") || args.contains("--waiting-preview-particles") || args.contains("--waiting-preview-game") || args.contains("--waiting-preview-live") {
            AppState.shared.isGenerating = true
            let finalizing = args.contains("--waiting-finalizing")
            AppState.shared.isFinalizingHD = finalizing
            AppState.shared.activeRunIsFast = !finalizing
            AppState.shared.progressCurrent = finalizing ? 1 : 2
            AppState.shared.progressTotal = finalizing ? 1 : 4
            if finalizing, let refIdx = args.firstIndex(of: "--waiting-ref"), refIdx + 1 < args.count {
                AppState.shared.finalizingSourcePath = args[refIdx + 1]
                AppState.shared.selectedVariantId = "B"
            }
            AppState.shared.generationStartedAt = Date().addingTimeInterval(-9)
        }
    }

    private func buildMainWindow() {
        let size = NSSize(width: 1220, height: 772)
        let w = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        w.title = Paths.isDev ? "mPIXELS Dev" : "mPIXELS"
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.isMovableByWindowBackground = true
        w.minSize = NSSize(width: 1080, height: 680)
        w.delegate = self
        w.isReleasedWhenClosed = false

        // NSToolbar unifiée vide pour aligner proprement les boutons de fenêtre sur la rangée 44 px
        let tb = NSToolbar(identifier: "mPIXELSToolbar")
        w.toolbar = tb
        w.toolbarStyle = .unified

        let hosting = NSHostingView(rootView: RootContentView(state: AppState.shared))
        w.contentView = hosting
        centerOnPointerScreen(w)
        mainWindow = w
    }

    private func showMainWindow(activate: Bool) {
        if mainWindow == nil { buildMainWindow() }
        if activate {
            mainWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            mainWindow?.orderBack(nil)
        }
    }

    /// Règle Socle « Lancement centré, sans exception » : centrage sur l'écran du pointeur.
    private func centerOnPointerScreen(_ w: NSWindow) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens[0]
        let vf = screen.visibleFrame
        let x = vf.midX - w.frame.width / 2
        let y = vf.midY - w.frame.height / 2
        w.setFrameOrigin(NSPoint(x: x, y: y))
    }

    private func setupMenuBar() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        // Pas de lettre colorée dans les menus déroulants (règle Socle)
        appMenu.addItem(withTitle: L.t("about.menu"), action: #selector(openAbout), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L.t("menubar.settings"), action: #selector(openPrefs), keyEquivalent: ",")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L.t("menubar.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        // Menu Édition standard pour Copier/Coller/Tout sélectionner dans les TextEditor
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: L.t("edit.menu"))
        editMenu.addItem(withTitle: L.t("edit.undo"), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = editMenu.addItem(withTitle: L.t("edit.redo"), action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: L.t("edit.cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: L.t("edit.copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L.t("edit.paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L.t("edit.select_all"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func openAbout() { AboutWindow.show() }
    @objc private func openPrefs() { AppState.shared.showSettingsSheet = true }

    /// Capture la fenêtre réelle y compris les boutons de fenêtre (`contentView.superview`).
    private func captureWindow(to path: String) {
        // Une feuille ouverte (galerie, réglages) est capturée à la place, puis fermée pour pouvoir quitter
        let sheet = mainWindow?.attachedSheet
        defer { if let sheet { mainWindow?.endSheet(sheet) } }
        guard let rootView = (sheet ?? mainWindow)?.contentView?.superview else { return }
        rootView.layoutSubtreeIfNeeded()
        // Toujours en double résolution, pour les documents PDF
        let size = rootView.bounds.size
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = size
        rootView.cacheDisplay(in: rootView.bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path), options: .atomic)
        }
    }
}

@main
enum mPIXELSApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
