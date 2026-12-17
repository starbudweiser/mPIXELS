import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Écran 2 : Audit du Mac, Modèles locaux, Cloud & Agents MCP/CLI

struct AuditView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @State private var feedback: String? = nil

    var body: some View {
        VStack(spacing: 16) {
            // En-tête d'accueil
            HStack(spacing: 18) {
                let appIconImg: NSImage = {
                    if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
                       let img = ImageCache.shared.image(at: url.path, maxPixelSize: 256) {
                        return img
                    }
                    return NSApp.applicationIconImage
                }()
                Image(nsImage: appIconImg)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 62, height: 62)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("audit.title"))
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(p.text)
                    Text(L.t("audit.sub"))
                        .font(.system(size: 12.5))
                        .foregroundColor(p.textMuted)
                }
                Spacer()
                Button {
                    state.refreshAudit()
                } label: {
                    Text(L.t("audit.relaunch"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(p.text)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                }
                .buttonStyle(.plain)
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                    .fill(p.card)
                    .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
            )

            // 4 cartes matériel
            HStack(spacing: 12) {
                hwCard(L.t("audit.hw.chip"), value: state.auditReport.chipName, note: L.t("audit.hw.metal"))
                hwCard(L.t("audit.hw.ram"), value: "\(state.auditReport.ramGB) Go", note: L.t("audit.hw.ram_ok"))
                hwCard(L.t("audit.hw.disk"), value: "\(state.auditReport.freeDiskGB) Go", note: L.t("audit.hw.disk_ok"))
                hwCard(
                    L.t("audit.hw.queue"),
                    value: state.auditReport.calculLourdPath != nil ? "calcul-lourd" : "Interne",
                    note: state.auditReport.calculLourdPath != nil ? L.t("audit.hw.queue_ok") : L.t("audit.hw.queue_none")
                )
            }

            // 2 panneaux : Moteurs (Local / Cloud) & Agents (MCP / CLI)
            HStack(spacing: 14) {
                // Panneau gauche : Moteurs
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L.t("audit.sec.engines")).font(.system(size: 14, weight: .bold)).foregroundColor(p.text)
                        Spacer()
                        pillTag(state.execMode == .local ? L.t("bar.ready.local") : (state.execMode == .cloud ? L.t("bar.ready.cloud") : L.t("bar.ready.agent")), ok: true)
                    }

                    auditRow(
                        title: "flux-image (Local MLX)",
                        badge: state.auditReport.fluxImagePath != nil ? L.t("audit.detected") : L.t("audit.missing"),
                        badgeOK: state.auditReport.fluxImagePath != nil,
                        sub: state.auditReport.fluxImagePath ?? "Téléchargez un modèle local dans Réglages > Moteurs",
                        actionTitle: state.execMode == .local ? L.t("audit.active") : L.t("audit.use"),
                        primary: state.execMode == .local
                    ) {
                        state.execMode = .local
                        state.persistConfig()
                    }

                    auditRow(
                        title: "Python 3 + Pillow + NumPy",
                        badge: state.auditReport.hasPillowAndNumpy ? L.t("audit.detected") : L.t("audit.missing"),
                        badgeOK: state.auditReport.hasPillowAndNumpy,
                        sub: "Filtres temps réel des \(state.modules.count) plugins, détourage alpha, despill et export SVG",
                        actionTitle: state.auditReport.hasPillowAndNumpy ? L.t("audit.active") : L.t("audit.missing"),
                        primary: false
                    ) {}

                    auditRow(
                        title: "Modèles en cache (\(state.auditReport.cachedModels.count))",
                        badge: state.auditReport.cachedModels.isEmpty ? "Catalogue local" : "\(state.auditReport.cachedModels.count) trouvés",
                        badgeOK: !state.auditReport.cachedModels.isEmpty,
                        sub: state.auditReport.cachedModels.isEmpty ? "Sélection de modèles téléchargeables directement depuis Réglages" : state.auditReport.cachedModels.prefix(3).joined(separator: " · "),
                        actionTitle: L.t("audit.configure"),
                        primary: false
                    ) {
                        state.showSettingsSheet = true
                    }

                    auditRow(
                        title: "Services Cloud (Gemini · OpenAI · Fal)",
                        badge: state.auditReport.configuredCloudProviders.isEmpty ? "Optionnel" : "\(state.auditReport.configuredCloudProviders.count) prêt(s)",
                        badgeOK: !state.auditReport.configuredCloudProviders.isEmpty,
                        sub: "Clés chiffrées dans le Trousseau macOS, coût estimé avant chaque lot",
                        actionTitle: state.execMode == .cloud ? L.t("audit.active") : L.t("audit.configure"),
                        primary: state.execMode == .cloud
                    ) {
                        state.showSettingsSheet = true
                    }

                    Spacer(minLength: 0)
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                        .fill(p.card)
                        .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
                )

                // Panneau droit : Agents MCP & CLI
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L.t("audit.sec.agents")).font(.system(size: 14, weight: .bold)).foregroundColor(p.text)
                        Spacer()
                        let n = (state.auditReport.hasClaudeCode ? 1 : 0) + (state.auditReport.hasAntigravity ? 1 : 0)
                        pillTag("\(n) détecté(s)", ok: n > 0)
                    }

                    auditRow(
                        title: "Claude Code",
                        badge: state.auditReport.claudeMCPConfigured ? L.t("audit.connected") : (state.auditReport.hasClaudeCode ? L.t("audit.detected") : L.t("audit.missing")),
                        badgeOK: state.auditReport.hasClaudeCode || state.auditReport.claudeMCPConfigured,
                        sub: "~/.claude.json — exposition MCP directe des \(state.modules.count) plugins",
                        actionTitle: state.auditReport.claudeMCPConfigured ? L.t("audit.connected") : L.t("audit.connect_mcp"),
                        primary: !state.auditReport.claudeMCPConfigured && state.auditReport.hasClaudeCode
                    ) {
                        if let path = try? HostAuditor.registerMCP(for: "claude") {
                            feedback = "MCP enregistré dans \(path)"
                            state.refreshAudit()
                        }
                    }

                    auditRow(
                        title: "Antigravity",
                        badge: state.auditReport.antigravityMCPConfigured ? L.t("audit.connected") : (state.auditReport.hasAntigravity ? L.t("audit.detected") : L.t("audit.missing")),
                        badgeOK: state.auditReport.hasAntigravity || state.auditReport.antigravityMCPConfigured,
                        sub: "~/.gemini/antigravity/mcp_config.json — synchro historique live",
                        actionTitle: state.auditReport.antigravityMCPConfigured ? L.t("audit.connected") : L.t("audit.connect_mcp"),
                        primary: !state.auditReport.antigravityMCPConfigured && state.auditReport.hasAntigravity
                    ) {
                        if let path = try? HostAuditor.registerMCP(for: "antigravity") {
                            feedback = "MCP enregistré dans \(path)"
                            state.refreshAudit()
                        }
                    }

                    auditRow(
                        title: "Ligne de commande mpixels-cli",
                        badge: state.auditReport.cliInstalledPath != nil ? L.t("audit.active") : "Prêt",
                        badgeOK: true,
                        sub: state.auditReport.cliInstalledPath ?? "Installer dans ~/.local/bin/mpixels-cli",
                        actionTitle: L.t("audit.install_cli"),
                        primary: false
                    ) {
                        if let link = try? HostAuditor.installCLISymlink() {
                            feedback = "CLI installé : \(link)"
                            state.refreshAudit()
                        }
                    }

                    HStack(spacing: 8) {
                        Text("mpixels-cli generate --module pixel-art-90s --size 1024 --variants 4")
                            .font(.system(size: 11).monospaced())
                            .foregroundColor(p.accentText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer()
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(HostAuditor.mcpConfigSnippet(), forType: .string)
                            feedback = L.t("audit.copied")
                        } label: {
                            Text(L.t("audit.copy"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(p.text)
                                .padding(.horizontal, 10)
                                .frame(height: 24)
                                .background(Capsule().fill(p.control))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.fieldBg))

                    Spacer(minLength: 0)
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                        .fill(p.card)
                        .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
                )
            }

            // Pied
            HStack {
                Text(feedback ?? L.t("audit.footer"))
                    .font(.system(size: 12))
                    .foregroundColor(feedback != nil ? p.ok : p.textMuted)
                Spacer()
                Button {
                    state.completeAudit()
                } label: {
                    Text(L.t("audit.start"))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.onAccent)
                        .padding(.horizontal, 20)
                        .frame(height: 36)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 2)
        .padding(.horizontal, 22)
        .padding(.bottom, 18)
    }

    private func hwCard(_ label: String, value: String, note: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(p.textMuted)
            Text(value)
                .font(.system(size: 14.5, weight: .bold).monospacedDigit())
                .foregroundColor(p.text)
                .lineLimit(1)
            Text(note)
                .font(.system(size: 11))
                .foregroundColor(p.ok)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(p.sideCard)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
    }

    private func auditRow(title: String, badge: String, badgeOK: Bool, sub: String, actionTitle: String, primary: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                    pillTag(badge, ok: badgeOK)
                }
                Text(sub).font(.system(size: 11)).foregroundColor(p.textMuted).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 6)
            Button(action: action) {
                Text(actionTitle)
                    .font(.system(size: 11.5, weight: primary ? .semibold : .medium))
                    .foregroundColor(primary ? p.onAccent : p.text)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Capsule().fill(primary ? p.accent : p.control))
            }
            .buttonStyle(.plain)
        }
        .padding(11)
        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.sideCard))
    }

    private func pillTag(_ text: String, ok: Bool) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(ok ? p.okPillInk : p.textMuted)
            .padding(.horizontal, 8)
            .frame(height: 19)
            .background(Capsule().fill(ok ? p.okPillBg : p.control))
    }
}

// MARK: - Écran 3 : Historique & Bible du projet

struct HistoryBibleView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @State private var filterTab: String = "all"
    @State private var showNewProjectAlert = false
    @State private var newProjectName = ""
    @State private var isDroppingBible = false

    private var filteredBatches: [BatchRecord] {
        switch filterTab {
        case "mcp": return state.batches.filter { $0.source == "mcp" || $0.source == "cli" }
        default: return state.batches
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            // Colonne Bible du projet
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L.t("hist.bible")).font(.system(size: 14, weight: .bold)).foregroundColor(p.text)
                    Spacer()
                    Button { showNewProjectAlert = true } label: {
                        Text(L.t("hist.new_project"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(p.text)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(Capsule().fill(p.control))
                    }
                    .buttonStyle(.plain)
                }

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.t("hist.export_dir")).font(.system(size: 12, weight: .semibold)).foregroundColor(p.text)
                        Text(state.activeProject.exportFolderPath).font(.system(size: 11)).foregroundColor(p.textMuted).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Button {
                        let panel = NSOpenPanel()
                        panel.canChooseFiles = false
                        panel.canChooseDirectories = true
                        if panel.runModal() == .OK, let u = panel.url {
                            var proj = state.activeProject
                            proj.exportFolderPath = u.path
                            try? ProjectStore.shared.saveProject(proj)
                            state.reloadFromDisk()
                        }
                    } label: {
                        Text(L.t("hist.choose"))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(p.text)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(Capsule().fill(p.control))
                    }
                    .buttonStyle(.plain)
                }
                .padding(11)
                .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.sideCard))

                Text(L.t("hist.pinned")).font(.system(size: 12, weight: .semibold)).foregroundColor(p.text)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(state.activeProject.bibleReferences.prefix(7)) { ref in
                        VStack(spacing: 3) {
                            if let img = ImageCache.shared.image(at: ref.path, maxPixelSize: 160) {
                                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill).frame(height: 46).clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: max(3, p.rControl - 2)))
                            }
                            Text(ref.label).font(.system(size: 10)).foregroundColor(p.textMuted).lineLimit(1)
                        }
                        .padding(4)
                        .background(RoundedRectangle(cornerRadius: p.rControl).fill(p.control))
                        .contextMenu {
                            Button(L.t("ui.remove")) { state.removeReference(ref) }
                        }
                    }
                    Button {
                        let panel = NSOpenPanel()
                        panel.allowedContentTypes = [.png, .jpeg, .webP]
                        panel.allowsMultipleSelection = true
                        if panel.runModal() == .OK {
                            state.addReferenceFiles(panel.urls, pinToBible: true)
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: "plus").font(.system(size: 14))
                            Text(L.t("hist.pin")).font(.system(size: 10.5))
                        }
                        .foregroundColor(p.textMuted)
                        .frame(maxWidth: .infinity).frame(height: 68)
                        .background(RoundedRectangle(cornerRadius: p.rControl).strokeBorder(p.borderStrong, style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                    }
                    .buttonStyle(.plain)
                }

                Text(L.t("hist.recipes")).font(.system(size: 12, weight: .semibold)).foregroundColor(p.text)
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(state.activeProject.presets) { preset in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                                    Text("\(preset.resolution) · \(preset.assetType.title) · \(preset.filterId)")
                                        .font(.system(size: 11)).foregroundColor(p.textMuted)
                                }
                                Spacer()
                                Button {
                                    state.applyPreset(preset)
                                } label: {
                                    Text(L.t("hist.load"))
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundColor(p.onAccent)
                                        .padding(.horizontal, 11)
                                        .frame(height: 26)
                                        .background(Capsule().fill(p.accent))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: p.rControl).fill(p.sideCard))
                        }
                    }
                }
            }
            .opacity(isDroppingBible ? 0.18 : 1)
            .animation(.easeOut(duration: 0.15), value: isDroppingBible)
            .padding(16)
            .frame(width: 340)
            .background(
                RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                    .fill(p.card)
                    .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
            )
            .overlay {
                if isDroppingBible {
                    ReferenceDropOverlay(label: L.t("hist.drop_bible"), symbol: "pin.fill", p: p)
                }
            }
            .onDrop(of: [.fileURL, .image], isTargeted: $isDroppingBible) { providers in
                ReferenceDropHelper.handleDrop(providers: providers, state: state, pinToBible: true)
            }

            // Colonne Historique des lots
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(L.t("hist.lots")).font(.system(size: 14, weight: .bold)).foregroundColor(p.text)
                    Spacer()
                    HStack(spacing: 2) {
                        segBtn(L.t("hist.filter.all"), id: "all")
                        segBtn(L.t("hist.filter.mcp"), id: "mcp")
                    }
                    .padding(3)
                    .background(Capsule().fill(p.control))
                }

                if filteredBatches.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "photo.on.rectangle.angled").font(.system(size: 30)).foregroundColor(p.textMuted)
                        Text(L.t("hist.open_hint")).font(.system(size: 12.5)).foregroundColor(p.textMuted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                            ForEach(filteredBatches) { batch in
                                batchCard(batch)
                            }
                        }
                    }
                }

                Text(L.t("hist.open_hint")).font(.system(size: 11.5)).foregroundColor(p.textMuted)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                    .fill(p.card)
                    .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
            )
        }
        .padding(.top, 2)
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
        .alert(L.t("hist.new_project"), isPresented: $showNewProjectAlert) {
            TextField(L.t("ui.project_name"), text: $newProjectName)
            Button("OK") {
                if !newProjectName.trimmingCharacters(in: .whitespaces).isEmpty {
                    _ = try? ProjectStore.shared.createProject(name: newProjectName, exportPath: state.activeProject.exportFolderPath)
                    state.reloadFromDisk()
                    newProjectName = ""
                }
            }
            Button(L.t("cloud.confirm.cancel"), role: .cancel) {}
        }
    }

    private func segBtn(_ title: String, id: String) -> some View {
        let on = filterTab == id
        return Button { filterTab = id } label: {
            Text(title)
                .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                .foregroundColor(on ? p.onAccent : p.textMuted)
                .padding(.horizontal, 11).frame(height: 24)
                .background(Capsule().fill(on ? p.accent : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private func batchCard(_ batch: BatchRecord) -> some View {
        let chosen = batch.variants.first(where: { $0.id == batch.selectedVariantId }) ?? batch.variants.first
        return VStack(alignment: .leading, spacing: 8) {
            ZStack {
                CheckerboardView(isDark: p.isDark)
                if let path = chosen?.previewPath, let img = ImageCache.shared.image(at: path, maxPixelSize: 320) {
                    Image(nsImage: img).interpolation(.none).resizable().aspectRatio(contentMode: .fit).padding(6)
                }
            }
            .overlay(alignment: .topLeading) {
                if batch.source == "mcp" || batch.source == "cli" {
                    Text(batch.source.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(hex: 0x20164D))
                        .padding(.horizontal, 7).frame(height: 18)
                        .background(Capsule().fill(Color(hex: 0xB8A9FF)))
                        .padding(7)
                }
            }
            .frame(height: 132)
            .clipShape(RoundedRectangle(cornerRadius: max(4, p.rCard - 3)))

            Text(batch.prompt.isEmpty ? batch.id : batch.prompt)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(p.text)
                .lineLimit(1)
            HStack {
                Text("\(batch.width)×\(batch.height)").font(.system(size: 11).monospacedDigit()).foregroundColor(p.textMuted)
                Spacer()
                Text("\(batch.variants.count) var.").font(.system(size: 11)).foregroundColor(p.textMuted)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(p.sideCard)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
        .onTapGesture { state.openBatch(batch) }
    }
}

// MARK: - Écran 4 : Catalogue des 6 plugins (.mpixelsmod)

struct CatalogView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @State private var copiedFeedback: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L.t("cat.head")).font(.system(size: 17, weight: .bold)).foregroundColor(p.text)
                    Text(copiedFeedback ?? L.t("cat.sub"))
                        .font(.system(size: 12.5))
                        .foregroundColor(copiedFeedback != nil ? p.ok : p.textMuted)
                }
                Spacer()
                Button {
                    let kitURL = Paths.resourcesDir.appendingPathComponent("KIT_PROMPTING_PLUGIN.md")
                    let content = (try? String(contentsOf: kitURL, encoding: .utf8)) ?? ""
                    if !content.isEmpty {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(content, forType: .string)
                        copiedFeedback = L.t("cat.prompt_kit.copied")
                        Task {
                            try? await Task.sleep(nanoseconds: 3_500_000_000)
                            copiedFeedback = nil
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.doc").font(.system(size: 11, weight: .medium))
                        Text(L.t("cat.prompt_kit")).font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(p.text)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                }
                .buttonStyle(.plain)

                Button {
                    state.importPluginPanel()
                } label: {
                    Text(L.t("cat.import"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(p.text)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14) {
                ForEach(state.modules) { mod in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: p.rControl, style: .continuous)
                                .fill(Color(hexString: mod.manifest.colorHex))
                                .frame(width: 40, height: 40)
                                .overlay(
                                    Image(systemName: mod.manifest.symbol)
                                        .font(.system(size: 17, weight: .semibold))
                                        .foregroundColor(Color(hexString: mod.manifest.inkHex))
                                )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mod.name).font(.system(size: 13.5, weight: .bold)).foregroundColor(p.text).lineLimit(1)
                                Text("v\(mod.manifest.version) · \(mod.id)").font(.system(size: 11)).foregroundColor(p.textMuted)
                            }
                        }

                        Text(mod.summary)
                            .font(.system(size: 12))
                            .foregroundColor(p.textMuted)
                            .lineLimit(3)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        HStack(spacing: 6) {
                            ForEach(mod.manifest.filters.prefix(3)) { f in
                                Text(mod.filterLabel(f))
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundColor(p.textMuted)
                                    .padding(.horizontal, 8)
                                    .frame(height: 20)
                                    .background(Capsule().fill(p.control))
                            }
                        }

                        Spacer(minLength: 4)

                        HStack {
                            Text(L.t("cat.installed"))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(p.ok)
                            Spacer()
                            Button {
                                state.selectModule(mod.id)
                                state.screen = .studio
                            } label: {
                                Text(L.t("cat.open"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(p.onAccent)
                                    .padding(.horizontal, 14)
                                    .frame(height: 28)
                                    .background(Capsule().fill(p.accent))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .frame(minHeight: 196)
                    .background(
                        RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                            .fill(p.card)
                            .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
                    )
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
        .padding(.horizontal, 22)
        .padding(.bottom, 18)
    }
}

// MARK: - Écran 5 : Réglages (Feuille Flat Round opaque aux couleurs de l'appli)

struct SettingsSheetView: View {
    @ObservedObject var state: AppState
    @ObservedObject var updater = Updater.shared
    let p: ThemePalette
    @Environment(\.dismiss) private var dismiss

    @State private var tab: Int = CommandLine.arguments.contains("--settings-engines") ? 1 : 0
    @State private var iconMode: IconMode = IconMode.current
    @State private var langPref: String = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
    @AppStorage("allowFibo") private var allowFibo = true
    @State private var geminiKey: String = ""
    @State private var openaiKey: String = ""
    @State private var falKey: String = ""
    @State private var savedBanner: String? = nil
    @State private var bannerIsError: Bool = false
    @State private var downloadingModelId: String? = nil
    @State private var downloadProgress: Double = 0.0
    @State private var downloadTask: Task<Void, Never>? = nil
    @State private var pendingUninstall: ManagedLocalModelRecord? = nil

    var body: some View {
        VStack(spacing: 0) {
            // Barre d'onglets
            HStack(spacing: 6) {
                tabButton(L.t("prefs.tab.general"), idx: 0)
                tabButton(L.t("prefs.tab.engines"), idx: 1)
                tabButton(L.t("prefs.tab.mcp"), idx: 2)
                tabButton(L.t("prefs.tab.updates"), idx: 3)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(p.text)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(p.control))
                }
                .accessibilityLabel(L.t("ui.close"))
                .help(L.t("ui.close"))
                .keyboardShortcut(.cancelAction)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .overlay(Divider().opacity(0.3), alignment: .bottom)

            ScrollView {
                VStack(spacing: 14) {
                    if tab == 0 { generalTab }
                    else if tab == 1 { enginesTab }
                    else if tab == 2 { mcpTab }
                    else { updatesTab }
                }
                .padding(20)
            }

            // Pied de feuille dédié pour retours, erreurs et progression de téléchargement (jamais coupé)
            if downloadingModelId != nil || savedBanner != nil {
                VStack(alignment: .leading, spacing: 6) {
                    if downloadingModelId != nil {
                        HStack(spacing: 10) {
                            ProgressView(value: downloadProgress, total: 1.0)
                                .tint(p.accent)
                            Button {
                                downloadTask?.cancel()
                                downloadTask = nil
                                downloadingModelId = nil
                                downloadProgress = 0
                                bannerIsError = false
                                savedBanner = L.t("cloud.confirm.cancel")
                            } label: {
                                Text(L.t("cloud.confirm.cancel"))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(p.text)
                                    .padding(.horizontal, 10)
                                    .frame(height: 24)
                                    .background(Capsule().fill(p.control))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if let b = savedBanner {
                        Text(b)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(bannerIsError ? (p.isDark ? Color(hex: 0xF79D9D) : Color(hex: 0xA62A2A)) : p.ok)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .background(p.sideCard)
                .overlay(Divider().opacity(0.3), alignment: .top)
            }
        }
        .frame(width: 700, height: 560)
        .background(p.bg)
        .onAppear { state.refreshAudit() }
        .alert(
            L.t("models.uninstall.confirm_title", pendingUninstall?.name ?? ""),
            isPresented: Binding(
                get: { pendingUninstall != nil },
                set: { if !$0 { pendingUninstall = nil } }
            )
        ) {
            Button(L.t("models.uninstall.cta"), role: .destructive) {
                if let rec = pendingUninstall {
                    do {
                        try state.uninstallManagedModel(rec)
                        bannerIsError = false
                        savedBanner = L.t("models.uninstall.done", rec.name)
                    } catch {
                        bannerIsError = true
                        savedBanner = error.localizedDescription
                    }
                }
                pendingUninstall = nil
            }
            Button(L.t("cloud.confirm.cancel"), role: .cancel) {
                pendingUninstall = nil
            }
        } message: {
            if let rec = pendingUninstall {
                let shortPath = rec.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
                let sz = state.modelSizes[rec.path] ?? "…"
                Text(L.t("models.uninstall.confirm_msg", shortPath, sz))
            }
        }
    }

    private func tabButton(_ title: String, idx: Int) -> some View {
        let on = tab == idx
        return Button { tab = idx } label: {
            Text(title)
                .font(.system(size: 12, weight: on ? .semibold : .medium))
                .foregroundColor(on ? p.onAccent : p.textMuted)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Capsule().fill(on ? p.accent : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private var generalTab: some View {
        VStack(spacing: 12) {
            settingGroup {
                VStack(alignment: .leading, spacing: 10) {
                    Text(L.t("ui.title")).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                    HStack(spacing: 12) {
                        ForEach(UIMode.allCases, id: \.self) { InterfaceCard(mode: $0, state: state, p: p) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            }
            settingGroup {
                settingRow(L.t("prefs.theme"), sub: L.t("prefs.theme.sub")) {
                    HStack(spacing: 2) {
                        ForEach(AppThemeMode.allCases) { m in
                            let on = state.themeMode == m
                            Button {
                                state.themeMode = m
                                state.persistConfig()
                            } label: {
                                Text(m.label)
                                    .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                                    .foregroundColor(on ? p.onAccent : p.textMuted)
                                    .padding(.horizontal, 10).frame(height: 24)
                                    .background(Capsule().fill(on ? p.accent : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(p.control))
                }

                Divider().opacity(0.25)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("prefs.radius")).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                            Text(L.t("prefs.radius.sub")).font(.system(size: 11)).foregroundColor(p.textMuted)
                        }
                        Spacer()
                        HStack(spacing: 2) {
                            ForEach([0, 8, 16, 24], id: \.self) { v in
                                let on = Int(state.cornerRadius.rounded()) == v
                                Button {
                                    state.cornerRadius = Double(v)
                                    state.persistConfig()
                                } label: {
                                    Text(L.t("prefs.radius.\(v)"))
                                        .font(.system(size: 11, weight: on ? .semibold : .medium))
                                        .foregroundColor(on ? p.onAccent : p.textMuted)
                                        .padding(.horizontal, 9).frame(height: 24)
                                        .background(Capsule().fill(on ? p.accent : Color.clear))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(Capsule().fill(p.control))
                    }
                    HStack(spacing: 10) {
                        Slider(value: $state.cornerRadius, in: 0...24, step: 1) { _ in state.persistConfig() }
                            .tint(p.accent)
                        Text("\(Int(state.cornerRadius)) px")
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundColor(p.accentText)
                            .frame(width: 38, alignment: .trailing)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            settingGroup {
                settingRow(L.t("prefs.presence"), sub: L.t("prefs.presence.sub")) {
                    HStack(spacing: 2) {
                        ForEach(IconMode.allCases) { m in
                            let on = iconMode == m
                            Button {
                                iconMode = m
                                IconMode.current = m
                                Presence.shared.apply()
                            } label: {
                                Text(m.label)
                                    .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                                    .foregroundColor(on ? p.onAccent : p.textMuted)
                                    .padding(.horizontal, 9).frame(height: 24)
                                    .background(Capsule().fill(on ? p.accent : Color.clear))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(3)
                    .background(Capsule().fill(p.control))
                }

                Divider().opacity(0.25)

                settingRow(L.t("prefs.lang"), sub: L.t("prefs.lang.sub")) {
                    Picker("", selection: $langPref) {
                        Text(L.t("prefs.lang.system")).tag("system")
                        Text("Français").tag("fr")
                        Text("English").tag("en")
                        Text("Español").tag("es")
                        Text("Italiano").tag("it")
                    }
                    .labelsHidden()
                    .frame(width: 140)
                    .onChange(of: langPref) { _, val in
                        UserDefaults.standard.set(val, forKey: "appLanguage")
                        L.reload()
                        state.languageVersion += 1
                    }
                }
            }
        }
    }

    private var enginesTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            settingGroup {
                settingRow(L.t("lic.fibo"), sub: L.t("lic.fibo.sub")) {
                    Toggle("", isOn: $allowFibo)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(p.accent)
                }
                Divider().opacity(0.25)
                settingRow(L.t("lic.title"), sub: L.t("lic.body")) { EmptyView() }
            }
            // Sélecteur de mode avec explication contextuelle immédiate
            settingGroup {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L.t("eng.mode.title"))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(p.text)
                            Text(modeDescription(state.execMode))
                                .font(.system(size: 11))
                                .foregroundColor(p.textMuted)
                        }
                        Spacer()
                        HStack(spacing: 2) {
                            ForEach(ExecMode.allCases) { m in
                                let on = state.execMode == m
                                Button {
                                    state.execMode = m
                                    state.persistConfig()
                                } label: {
                                    Text(modeLabel(m))
                                        .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                                        .foregroundColor(on ? p.onAccent : p.textMuted)
                                        .padding(.horizontal, 11).frame(height: 24)
                                        .background(Capsule().fill(on ? p.accent : Color.clear))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(3)
                        .background(Capsule().fill(p.control))
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }

            // Contenu 100 % spécifique au mode choisi
            switch state.execMode {
            case .local:
                localEnginesSection
            case .cloud:
                cloudEnginesSection
            case .agent:
                agentEnginesSection
            }
        }
    }

    private func modeLabel(_ m: ExecMode) -> String {
        switch m {
        case .local: return L.t("eng.mode.local")
        case .cloud: return L.t("eng.mode.cloud")
        case .agent: return L.t("eng.mode.agent")
        }
    }

    private func modeDescription(_ m: ExecMode) -> String {
        switch m {
        case .local: return L.t("eng.desc.local")
        case .cloud: return L.t("eng.desc.cloud")
        case .agent: return L.t("eng.desc.agent")
        }
    }

    private var localEnginesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 1. Outil local détecté (flux-image + calcul-lourd)
            settingGroup {
                settingRow(
                    L.t("eng.local.tools"),
                    sub: state.auditReport.fluxImagePath ?? "Aucun outil local détecté — utilisez le catalogue ci-dessous"
                ) {
                    let ok = state.auditReport.fluxImagePath != nil
                    Text(ok ? L.t("audit.detected") : L.t("audit.missing"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(ok ? p.okPillInk : p.warnPillInk)
                        .padding(.horizontal, 9).frame(height: 22)
                        .background(Capsule().fill(ok ? p.okPillBg : p.warnPillBg))
                }

                if !state.auditReport.cachedModels.isEmpty {
                    Divider().opacity(0.25)
                    settingRow(
                        L.t("eng.local.cached"),
                        sub: state.auditReport.cachedModels.joined(separator: " · ")
                    ) {
                        Text("\(state.auditReport.cachedModels.count) \(L.t("eng.local.incache").lowercased())")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(p.okPillInk)
                            .padding(.horizontal, 9).frame(height: 22)
                            .background(Capsule().fill(p.okPillBg))
                    }
                }

                Divider().opacity(0.25)
                settingRow(
                    L.t("fast.pref.title"),
                    sub: state.hasFastDraftEngine ? L.t("fast.pref.sub_ready") : L.t("fast.pref.sub_missing")
                ) {
                    Toggle("", isOn: $state.fastMultiVariant)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .onChange(of: state.fastMultiVariant) { _, _ in state.persistConfig() }
                }
            }

            // 2. Dossier d'installation intelligent (aligné sur les modèles existants détectés, sinon Application Support)
            let shortInstallRoot = state.auditReport.resolvedModelsInstallRoot.replacingOccurrences(of: NSHomeDirectory(), with: "~")
            let rootSource = state.auditReport.modelsRootSource
            let sourcePillTitle: String = {
                switch rootSource {
                case "detected": return L.t("models.root.badge.detected")
                case "custom": return L.t("models.root.badge.custom")
                default: return L.t("models.root.badge.default")
                }
            }()
            let sourceExplain: String = {
                switch rootSource {
                case "detected": return L.t("models.root.explain.detected", shortInstallRoot)
                case "custom": return L.t("models.root.explain.custom", shortInstallRoot)
                default: return L.t("models.root.explain.default", shortInstallRoot)
                }
            }()

            settingGroup {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(L.t("models.root.title"))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(p.text)
                                Text(sourcePillTitle)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(rootSource == "detected" ? p.okPillInk : (rootSource == "custom" ? Color(hex: 0x092C36) : p.textMuted))
                                    .padding(.horizontal, 7)
                                    .frame(height: 18)
                                    .background(Capsule().fill(rootSource == "detected" ? p.okPillBg : (rootSource == "custom" ? Color(hex: 0x7DD3E8) : p.control)))
                            }
                            Text(shortInstallRoot)
                                .font(.system(size: 11.5, weight: .medium).monospaced())
                                .foregroundColor(p.accentText)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Button {
                            let url = URL(fileURLWithPath: state.auditReport.resolvedModelsInstallRoot, isDirectory: true)
                            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                            NSWorkspace.shared.open(url)
                        } label: {
                            Text(L.t("models.root.open"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(p.text)
                                .padding(.horizontal, 9).frame(height: 24)
                                .background(Capsule().fill(p.control))
                        }
                        .buttonStyle(.plain)

                        Button {
                            let panel = NSOpenPanel()
                            panel.canChooseFiles = false
                            panel.canChooseDirectories = true
                            panel.canCreateDirectories = true
                            panel.directoryURL = URL(fileURLWithPath: state.auditReport.resolvedModelsInstallRoot, isDirectory: true)
                            if panel.runModal() == .OK, let u = panel.url {
                                state.setCustomModelsDir(u.path)
                            }
                        } label: {
                            Text(L.t("models.root.change"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(p.text)
                                .padding(.horizontal, 9).frame(height: 24)
                                .background(Capsule().fill(p.control))
                        }
                        .buttonStyle(.plain)

                        if rootSource == "custom" {
                            Button {
                                state.setCustomModelsDir(nil)
                            } label: {
                                Text(L.t("models.root.reset"))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(p.accentText)
                                    .padding(.horizontal, 9).frame(height: 24)
                                    .background(Capsule().fill(p.control))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(sourceExplain)
                        .font(.system(size: 11))
                        .foregroundColor(p.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
            }

            // 3. Modèles installés par mPIXELS (désinstallables en 1 clic pour libérer de l'espace disque)
            settingGroup {
                if state.managedModels.isEmpty {
                    settingRow(
                        L.t("models.managed.title"),
                        sub: L.t("models.managed.empty")
                    ) {
                        Text("0")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundColor(p.textMuted)
                            .padding(.horizontal, 9).frame(height: 22)
                            .background(Capsule().fill(p.control))
                    }
                } else {
                    ForEach(state.managedModels) { rec in
                        let shortPath = rec.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
                        let diskSize = state.modelSizes[rec.path] ?? "…"
                        let complete = rec.isComplete ?? true
                        let curated = GenerationEngine.curatedLocalModels.first(where: { $0.id == rec.id })
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text("\(rec.name) · \(diskSize)")
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundColor(p.text)
                                        .lineLimit(1)
                                    Text(complete ? L.t("models.status.complete") : L.t("models.status.incomplete"))
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(complete ? p.okPillInk : Color(hex: 0x422804))
                                        .padding(.horizontal, 7)
                                        .frame(height: 18)
                                        .background(Capsule().fill(complete ? p.okPillBg : Color(hex: 0xF9CF87)))
                                }
                                Text(shortPath)
                                    .font(.system(size: 11).monospaced())
                                    .foregroundColor(p.textMuted)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer(minLength: 8)
                            HStack(spacing: 6) {
                                if !complete, let model = curated {
                                    Button {
                                        startLocalModelDownload(model)
                                    } label: {
                                        Text(downloadingModelId == model.id ? L.t("eng.local.downloading") : L.t("models.resume"))
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(p.onAccent)
                                            .padding(.horizontal, 10).frame(height: 24)
                                            .background(Capsule().fill(p.accent))
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(downloadingModelId != nil)
                                }

                                Button {
                                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: rec.path)])
                                } label: {
                                    Image(systemName: "folder")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(p.text)
                                        .frame(width: 26, height: 24)
                                        .background(Capsule().fill(p.control))
                                }
                                .buttonStyle(.plain)
                                .help(L.t("models.root.open"))
                                .accessibilityLabel(L.t("models.root.open"))

                                Button {
                                    pendingUninstall = rec
                                } label: {
                                    Text(L.t("models.uninstall.cta"))
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(Color(hex: 0x4A1010))
                                        .padding(.horizontal, 10).frame(height: 24)
                                        .background(Capsule().fill(Color(hex: 0xF79D9D)))
                                }
                                .buttonStyle(.plain)
                                .disabled(downloadingModelId == rec.id)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        if rec.id != state.managedModels.last?.id {
                            Divider().opacity(0.25)
                        }
                    }
                }
            }

            // 4. Modèles complémentaires indispensables manquants (uniquement si une capacité locale manque sur ce Mac)
            let missingModels = GenerationEngine.visibleCuratedModels(for: state.auditReport)
            settingGroup {
                if missingModels.isEmpty {
                    let reusedSummary: String = {
                        var parts: [String] = []
                        if state.auditReport.fastDraftModelPath != nil { parts.append("Z-Image Turbo") }
                        if state.auditReport.fluxImagePath != nil { parts.append("FLUX") }
                        if state.auditReport.fiboImagePath != nil { parts.append("FIBO") }
                        if let bp = state.auditReport.birefnetModelPath {
                            parts.append("BiRefNet (\(bp.replacingOccurrences(of: NSHomeDirectory(), with: "~")))")
                        }
                        return parts.isEmpty ? L.t("eng.local.complete.sub") : "\(L.t("eng.local.complete.sub")) · \(parts.joined(separator: " · "))"
                    }()
                    settingRow(L.t("eng.local.complete.title"), sub: reusedSummary) {
                        Text(L.t("eng.local.complete"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(p.okPillInk)
                            .padding(.horizontal, 10).frame(height: 24)
                            .background(Capsule().fill(p.okPillBg))
                    }
                } else {
                    ForEach(missingModels) { model in
                        let isDownloading = downloadingModelId == model.id
                        let targetDir = GenerationEngine.destinationURL(for: model, installRoot: state.auditReport.resolvedModelsInstallRoot)
                            .path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
                        settingRow(
                            "\(model.name) · \(model.sizeLabel)",
                            sub: "\(model.summary) (\(model.ramLabel))\n\(L.t("models.dest_line", targetDir))"
                        ) {
                            Button {
                                startLocalModelDownload(model)
                            } label: {
                                Text(isDownloading ? L.t("eng.local.downloading") : L.t("audit.download"))
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(p.onAccent)
                                    .padding(.horizontal, 11).frame(height: 26)
                                    .background(Capsule().fill(p.accent))
                            }
                            .buttonStyle(.plain)
                            .disabled(downloadingModelId != nil)
                        }
                        if model.id != missingModels.last?.id {
                            Divider().opacity(0.25)
                        }
                    }
                }
            }
        }
    }

    private var cloudEnginesSection: some View {
        settingGroup {
            ForEach(CloudProvider.allCases) { prov in
                let hasKey = Keychain.hasKey(for: prov)
                let isSelected = state.cloudProvider == prov
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(prov.displayName).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                            Text(L.t("eng.cloud.cost", prov.estimatedUnitCostEUR))
                                .font(.system(size: 11))
                                .foregroundColor(p.textMuted)
                        }
                        Spacer()
                        if hasKey {
                            Text(L.t("prefs.cloud.saved"))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(p.okPillInk)
                                .padding(.horizontal, 8).frame(height: 20)
                                .background(Capsule().fill(p.okPillBg))
                            Button {
                                Keychain.delete(key: "cloud.\(prov.rawValue)")
                                state.refreshAudit()
                                savedBanner = "\(prov.displayName) : clé retirée"
                            } label: {
                                Text(L.t("eng.cloud.delete"))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(p.textMuted)
                                    .padding(.horizontal, 8).frame(height: 24)
                                    .background(Capsule().fill(p.control))
                            }
                            .buttonStyle(.plain)
                        }
                        Button {
                            state.cloudProvider = prov
                            state.persistConfig()
                        } label: {
                            Text(isSelected ? L.t("audit.active") : L.t("audit.use"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(isSelected ? p.onAccent : p.text)
                                .padding(.horizontal, 10).frame(height: 24)
                                .background(Capsule().fill(isSelected ? p.accent : p.control))
                        }
                        .buttonStyle(.plain)
                    }
                    HStack(spacing: 8) {
                        SecureField(L.t("prefs.cloud.key"), text: bindingFor(prov))
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .padding(.horizontal, 10).frame(height: 28)
                            .background(RoundedRectangle(cornerRadius: p.rField).fill(p.fieldBg))
                        Button {
                            let val = bindingFor(prov).wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !val.isEmpty, Keychain.save(key: "cloud.\(prov.rawValue)", value: val) {
                                bindingFor(prov).wrappedValue = ""
                                savedBanner = "\(prov.displayName) : \(L.t("prefs.cloud.saved"))"
                                state.refreshAudit()
                            }
                        } label: {
                            Text(L.t("prefs.cloud.save"))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(p.text)
                                .padding(.horizontal, 12).frame(height: 28)
                                .background(RoundedRectangle(cornerRadius: p.rControl).fill(p.control))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                if prov != CloudProvider.allCases.last { Divider().opacity(0.25) }
            }
        }
    }

    private var agentEnginesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            settingGroup {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(L.t("eng.agent.cmd")).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                        Spacer()
                        Button {
                            state.externalCLICommand = "flux-image \"{prompt}\" -s {width}x{height} --seed {seed} -o {out}"
                            state.persistConfig()
                        } label: {
                            Text(L.t("eng.agent.preset_flux"))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(p.text)
                                .padding(.horizontal, 10).frame(height: 24)
                                .background(Capsule().fill(p.control))
                        }
                        .buttonStyle(.plain)
                    }
                    TextField("flux-image \"{prompt}\" -s {width}x{height} --seed {seed} -o {out}", text: $state.externalCLICommand)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5).monospaced())
                        .padding(.horizontal, 10).frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: p.rField).fill(p.fieldBg))
                        .onChange(of: state.externalCLICommand) { _, _ in state.persistConfig() }
                    Text(L.t("eng.agent.vars"))
                        .font(.system(size: 11))
                        .foregroundColor(p.textMuted)
                }
                .padding(14)
            }

            settingGroup {
                settingRow("Claude Code", sub: "~/.claude.json") {
                    Button {
                        if let path = try? HostAuditor.registerMCP(for: "claude") {
                            savedBanner = "MCP enregistré : \(path)"
                            state.refreshAudit()
                        }
                    } label: {
                        Text(state.auditReport.claudeMCPConfigured ? L.t("audit.connected") : L.t("audit.connect_mcp"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(state.auditReport.claudeMCPConfigured ? p.okPillInk : p.onAccent)
                            .padding(.horizontal, 11).frame(height: 26)
                            .background(Capsule().fill(state.auditReport.claudeMCPConfigured ? p.okPillBg : p.accent))
                    }
                    .buttonStyle(.plain)
                }
                Divider().opacity(0.25)
                settingRow("Antigravity", sub: "~/.gemini/antigravity/mcp_config.json") {
                    Button {
                        if let path = try? HostAuditor.registerMCP(for: "antigravity") {
                            savedBanner = "MCP enregistré : \(path)"
                            state.refreshAudit()
                        }
                    } label: {
                        Text(state.auditReport.antigravityMCPConfigured ? L.t("audit.connected") : L.t("audit.connect_mcp"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(state.auditReport.antigravityMCPConfigured ? p.okPillInk : p.onAccent)
                            .padding(.horizontal, 11).frame(height: 26)
                            .background(Capsule().fill(state.auditReport.antigravityMCPConfigured ? p.okPillBg : p.accent))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func startLocalModelDownload(_ model: GenerationEngine.CuratedLocalModel) {
        downloadTask?.cancel()
        downloadingModelId = model.id
        downloadProgress = 0.02
        bannerIsError = false
        savedBanner = "\(L.t("eng.local.downloading")) \(model.name)"

        let installRoot = state.auditReport.resolvedModelsInstallRoot
        downloadTask = Task {
            do {
                try await GenerationEngine.downloadLocalModel(model, installRoot: installRoot) { pct, status in
                    Task { @MainActor in
                        downloadProgress = pct
                        bannerIsError = false
                        savedBanner = status
                    }
                }
                await MainActor.run {
                    downloadingModelId = nil
                    downloadProgress = 1.0
                    bannerIsError = false
                    state.refreshAudit()
                    savedBanner = "\(model.name) — \(L.t("eng.local.installed"))"
                }
            } catch is CancellationError {
                await MainActor.run {
                    downloadingModelId = nil
                    downloadProgress = 0
                    bannerIsError = false
                    state.refreshAudit()
                }
            } catch {
                await MainActor.run {
                    downloadingModelId = nil
                    downloadProgress = 0
                    bannerIsError = true
                    state.refreshAudit()
                    savedBanner = error.localizedDescription
                }
            }
        }
    }

    private var mcpTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            settingGroup {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Configuration JSON du serveur MCP (stdio)")
                        .font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                    Text(HostAuditor.mcpConfigSnippet())
                        .font(.system(size: 11).monospaced())
                        .foregroundColor(p.accentText)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: p.rField).fill(p.fieldBg))
                    HStack(spacing: 8) {
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(HostAuditor.mcpConfigSnippet(), forType: .string)
                            savedBanner = L.t("audit.copied")
                        } label: {
                            Text(L.t("audit.copy"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(p.onAccent)
                                .padding(.horizontal, 14).frame(height: 28)
                                .background(Capsule().fill(p.accent))
                        }
                        .buttonStyle(.plain)

                        Button {
                            _ = try? HostAuditor.installCLISymlink()
                            state.refreshAudit()
                            savedBanner = "mpixels-cli installé"
                        } label: {
                            Text(L.t("audit.install_cli"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(p.text)
                                .padding(.horizontal, 14).frame(height: 28)
                                .background(Capsule().fill(p.control))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
            }
        }
    }

    private var updatesTab: some View {
        VStack(spacing: 12) {
            settingGroup {
                settingRow(L.t("upd.auto"), sub: L.t("upd.auto.sub")) {
                    Toggle("", isOn: Binding(
                        get: { updater.autoUpdate },
                        set: { updater.autoUpdate = $0 }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(p.accent)
                }
                Divider().opacity(0.25)
                settingRow(updateStatusText, sub: "GitHub : \(Updater.repo)") {
                    if case .available(let v) = updater.state {
                        Button { Task { await updater.install() } } label: {
                            Text(L.t("upd.install", v))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(p.onAccent)
                                .padding(.horizontal, 14).frame(height: 28)
                                .background(Capsule().fill(p.accent))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button { Task { await updater.check() } } label: {
                            Text(L.t("upd.check"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(p.text)
                                .padding(.horizontal, 14).frame(height: 28)
                                .background(Capsule().fill(p.control))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var updateStatusText: String {
        switch updater.state {
        case .idle: return L.t("upd.idle", updater.currentVersion)
        case .checking: return L.t("upd.checking")
        case .upToDate: return L.t("upd.uptodate")
        case .available(let v): return L.t("upd.available", v)
        case .downloading: return L.t("upd.downloading")
        case .failed(let e): return e
        }
    }

    private func bindingFor(_ prov: CloudProvider) -> Binding<String> {
        switch prov {
        case .gemini: return $geminiKey
        case .openai: return $openaiKey
        case .fal: return $falKey
        }
    }

    private func settingGroup<C: View>(@ViewBuilder content: () -> C) -> some View {
        VStack(spacing: 0) { content() }
            .background(
                RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                    .fill(p.card)
                    .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
            )
    }

    private func settingRow<C: View>(_ title: String, sub: String, @ViewBuilder trailing: () -> C) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                Text(sub).font(.system(size: 11)).foregroundColor(p.textMuted)
            }
            Spacer()
            trailing()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}
