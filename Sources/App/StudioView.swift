import AppKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Barre supérieure 52 px, centrée sur les boutons de fenêtre (barre unifiée) (une seule ligne avec boutons de fenêtre)

struct TopBarView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette

    var body: some View {
        HStack(spacing: 10) {
            // Départ après les 3 boutons de fenêtre macOS (règle Socle)
            Spacer().frame(width: 72)

            BrandTitleView(palette: p, size: 14)

            if state.screen != .studio {
                HStack(spacing: 6) {
                    Button {
                        state.screen = .studio
                    } label: {
                        Text(L.t("bar.back_studio"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(p.textMuted)
                            .padding(.horizontal, 12)
                            .frame(height: 26)
                            .background(Capsule().fill(p.control))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, 6)
            }

            Spacer(minLength: 8)

            ModeSwitch(state: state, p: p)

            HStack(spacing: 6) {
              if state.uiMode == .expert {
                // Accès au Catalogue des modules
                Button {
                    state.screen = (state.screen == .catalog) ? .studio : .catalog
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.grid.2x2").font(.system(size: 11, weight: .medium))
                        Text(L.t("bar.modules")).font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(state.screen == .catalog ? p.onAccent : p.text)
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(Capsule().fill(state.screen == .catalog ? p.accent : p.control))
                }
                .buttonStyle(.plain)

                // Sélecteur de projet
                Menu {
                    ForEach(state.projects) { proj in
                        Button(proj.name) { state.selectProject(proj.id) }
                    }
                    Divider()
                    Button(L.t("hist.title")) { state.screen = .history }
                } label: {
                    HStack(spacing: 5) {
                        Text(state.activeProject.name)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                        Image(systemName: "chevron.down").font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundColor(p.text)
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(Capsule().fill(p.control))
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()

                // Historique & Bible
                Pill(title: L.t(state.adventureMode ? "av.classic" : "av.adventure"), on: state.adventureMode, p: p) {
                    state.adventureMode.toggle()
                    state.screen = .studio
                }

                Button {
                    state.screen = (state.screen == .history) ? .studio : .history
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "clock").font(.system(size: 11, weight: .medium))
                        Text(L.t("bar.history")).font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(state.screen == .history ? p.onAccent : p.text)
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(Capsule().fill(state.screen == .history ? p.accent : p.control))
                }
                .buttonStyle(.plain)

                // État moteur / Audit Mac
                Button {
                    state.refreshAudit()
                    state.screen = (state.screen == .audit) ? .studio : .audit
                } label: {
                    HStack(spacing: 6) {
                        Circle().fill(p.ok).frame(width: 7, height: 7)
                        Text(readyLabel).font(.system(size: 12, weight: .medium)).lineLimit(1)
                        Image(systemName: "chevron.down").font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundColor(state.screen == .audit ? p.onAccent : p.text)
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(Capsule().fill(state.screen == .audit ? p.accent : p.control))
                }
                .buttonStyle(.plain)

              }

                // Réglages (icône vectorielle 2 curseurs)
                Button {
                    state.showSettingsSheet = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(p.text)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(p.control))
                }
                .buttonStyle(.plain)
                .help(L.t("bar.settings"))
                .accessibilityLabel(L.t("bar.settings"))
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(p.bg)
    }

    private var readyLabel: String {
        switch state.execMode {
        case .local: return L.t("bar.ready.local")
        case .cloud: return L.t("bar.ready.cloud")
        case .agent: return L.t("bar.ready.agent")
        }
    }
}

// MARK: - Écran 1 : Atelier principal

struct StudioView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @State private var newRecipeName: String = ""
    @State private var showSaveRecipeAlert: Bool = false
    @State private var isDroppingRef: Bool = CommandLine.arguments.contains("--drop-preview")
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero

    var body: some View {
        HStack(spacing: 14) {
            leftSidebar
                .frame(width: 340)
            rightWorkspace
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.top, 2)
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
        .alert(L.t("adv.save_recipe"), isPresented: $showSaveRecipeAlert) {
            TextField(L.t("ui.recipe_name"), text: $newRecipeName)
            Button("OK") {
                state.saveCurrentAsPreset(name: newRecipeName)
                newRecipeName = ""
            }
            Button(L.t("cloud.confirm.cancel"), role: .cancel) {}
        }
    }

    // MARK: Colonne gauche — Sélecteur déroulant Bleu ardoise du module actif + 4 étapes guidées
    private var leftSidebar: some View {
        let slateBg = Color(hex: 0x3a4b66)
        let slateInk = Color(hex: 0xf5f5f7)
        return VStack(alignment: .leading, spacing: 13) {
            // Sélecteur déroulant Bleu ardoise du module actif (identifiable au premier coup d'œil)
            Menu {
                ForEach(state.modules) { mod in
                    Button {
                        state.selectModule(mod.id)
                    } label: {
                        if state.activeModuleId == mod.id {
                            Label("\(mod.name) ✓", systemImage: mod.manifest.symbol)
                        } else {
                            Label(mod.name, systemImage: mod.manifest.symbol)
                        }
                    }
                }
                Divider()
                Button {
                    state.screen = .lab
                } label: {
                    Label(L.t("lab.menu"), systemImage: "flask")
                }
                Button {
                    state.screen = .catalog
                } label: {
                    Label(L.t("mod.picker.catalog"), systemImage: "square.grid.2x2")
                }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: state.activeModule.manifest.symbol)
                        .font(.system(size: 14, weight: .semibold))
                    Text(state.activeModule.name)
                        .font(.system(size: 13.5, weight: .bold))
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(slateInk.opacity(0.9))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.black.opacity(0.18)))
                }
                .foregroundColor(slateInk)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 38)
                .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(slateBg))
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)

            SchoolButton(state: state, p: p)

            // Les étapes défilent quand la fenêtre est basse : la barre du haut et « Créer » restent visibles
            ScrollView(showsIndicators: false) {
              VStack(alignment: .leading, spacing: 13) {
                // Étape 1 : Quoi créer ? + Recette
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        stepBadge(1)
                        Text(L.t("step1.title"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(p.text)
                            .lineLimit(1)
                        Spacer()
                        Menu {
                            Button(L.t("step1.recipe.none")) { state.activeRecipeName = nil }
                            if !state.activeProject.presets.isEmpty {
                                Divider()
                                ForEach(state.activeProject.presets) { pr in
                                    Button(pr.name) { state.applyPreset(pr) }
                                }
                            }
                            Divider()
                            Button(L.t("adv.save_recipe")) { showSaveRecipeAlert = true }
                        } label: {
                            HStack(spacing: 4) {
                                Text("\(L.t("step1.recipe")) : \(state.activeRecipeName ?? L.t("step1.recipe.none"))")
                                    .font(.system(size: 11, weight: .medium))
                                    .lineLimit(1)
                                Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .semibold))
                            }
                            .foregroundColor(p.textMuted)
                            .padding(.horizontal, 9)
                            .frame(height: 22)
                            .background(Capsule().fill(p.control))
                        }
                        .menuStyle(.button)
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                        .fixedSize()
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(AssetType.allCases) { t in
                            let isOn = state.assetType == t
                            let (fill, ink) = p.assetTypeColors(t)
                            Button {
                                state.assetType = t
                                state.syncCustomDimensions()
                            } label: {
                                Text(state.activeModule.assetTypeTitle(t))
                                    .font(.system(size: 12, weight: isOn ? .semibold : .medium))
                                    .lineLimit(1)
                                    .foregroundColor(isOn ? ink : p.text)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 32)
                                    .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(isOn ? fill : p.control))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Contrôles dédiés Fiche Personnage : Mode Rapide/Production + Style de rendu (ou rendu d'un autre module)
                    if state.activeModule.supportsCharacterSheet {
                        VStack(spacing: 6) {
                            HStack(spacing: 2) {
                                ForEach(CharacterSheetMode.allCases) { m in
                                    let on = state.sheetMode == m
                                    Button {
                                        state.sheetMode = m
                                    } label: {
                                        Text(m.title)
                                            .font(.system(size: 11.5, weight: on ? .semibold : .medium))
                                            .lineLimit(1)
                                            .foregroundColor(on ? p.onAccent : p.textMuted)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 24)
                                            .background(Capsule().fill(on ? p.accent : Color.clear))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(3)
                            .background(Capsule().fill(p.control))

                            Menu {
                                ForEach(CharacterSheetStyle.allCases) { st in
                                    Button {
                                        state.sheetStyle = st
                                        state.styleOverlayModuleId = nil
                                    } label: {
                                        let on = state.styleOverlayModuleId == nil && state.sheetStyle == st
                                        Text(on ? "\(st.title) ✓" : st.title)
                                    }
                                }
                                Divider()
                                Section(L.t("sheet.render_module_sec")) {
                                    ForEach(state.modules.filter { $0.id != state.activeModuleId }) { other in
                                        Button {
                                            state.styleOverlayModuleId = other.id
                                        } label: {
                                            let on = state.styleOverlayModuleId == other.id
                                            Text(on ? "\(other.name) ✓" : other.name)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Text("\(L.t("sheet.render_label")) :")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(state.styleOverlayModuleId != nil ? p.onAccent.opacity(0.8) : p.textMuted)
                                    Text(activeSheetRenderTitle)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .lineLimit(1)
                                    Spacer()
                                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                                }
                                .foregroundColor(state.styleOverlayModuleId != nil ? p.onAccent : p.text)
                                .padding(.horizontal, 11)
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(state.styleOverlayModuleId != nil ? p.accent : p.control))
                            }
                            .menuStyle(.button)
                            .buttonStyle(.plain)
                            .menuIndicator(.hidden)
                        }
                    }
                }

                // Étape 2 : Décrivez votre idée (prend naturellement la hauteur dispo, zéro vide inutile)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        stepBadge(2)
                        Text(L.t("step2.title"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(p.text)
                            .lineLimit(1)
                        Spacer()
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                state.promptExpanded.toggle()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: state.promptExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(state.promptExpanded ? L.t("step2.collapse") : L.t("step2.expand"))
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundColor(state.promptExpanded ? p.onAccent : p.textMuted)
                            .padding(.horizontal, 9)
                            .frame(height: 22)
                            .background(Capsule().fill(state.promptExpanded ? p.accent : p.control))
                        }
                        .buttonStyle(.plain)
                    }

                    ZStack(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: p.rField, style: .continuous)
                            .fill(p.fieldBg)
                        TextEditor(text: $state.promptText)
                            .font(.system(size: 12.5))
                            .foregroundColor(p.text)
                            .scrollContentBackground(.hidden)
                            .padding(8)
                        if state.promptText.isEmpty {
                            Text(L.t("step2.placeholder"))
                                .font(.system(size: 12.5))
                                .foregroundColor(p.textMuted.opacity(0.75))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 10)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(minHeight: state.promptExpanded ? 190 : 84, maxHeight: state.promptExpanded ? 240 : .infinity)
                    .onDrop(of: [.fileURL, .image], isTargeted: $isDroppingRef) { providers in
                        ReferenceDropHelper.handleDrop(providers: providers, state: state, pinToBible: false)
                    }

                    // 3 raccourcis d'instructions contextuels (adaptés au type d'image + au module actif, ajout/retrait au clic sans écraser)
                    HStack(spacing: 6) {
                        ForEach(contextualPromptShortcuts, id: \.title) { sc in
                            instructionChip(sc.title, fragment: sc.fragment)
                        }
                    }

                    PromptIdeaList(state: state, p: p)
                }
                .frame(maxHeight: .infinity)

                // Étape 3 : Images d'inspiration
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        stepBadge(3)
                        Text(L.t("step3.title"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(p.text)
                            .lineLimit(1)
                        Spacer()
                        LikeAssetButton(state: state, p: p)
                    }

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(state.allActiveReferences.prefix(7)) { ref in
                            referenceTile(ref)
                        }
                        Button {
                            pickReferences(pinToBible: false)
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: "plus").font(.system(size: 14, weight: .medium))
                                Text(L.t("step3.add")).font(.system(size: 10.5))
                            }
                            .foregroundColor(p.textMuted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 68)
                            .background(
                                RoundedRectangle(cornerRadius: p.rControl, style: .continuous)
                                    .strokeBorder(p.borderStrong, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Étape 4 : Format de sortie (Transparent / Fond vert OU 4/3 / 16/9 + 512 / 1024 / 2048)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        stepBadge(4)
                        Text(L.t("step4.title"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(p.text)
                        Spacer()
                        Text("\(state.customWidth) × \(state.customHeight) px")
                            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                            .foregroundColor(p.textMuted)
                    }

                    if state.assetType == .decor || state.activeModule.supportsCharacterSheet {
                        HStack(spacing: 8) {
                            ForEach(DecorRatio.allCases) { r in
                                let isOn = state.decorRatio == r
                                Button {
                                    state.decorRatio = r
                                    state.syncCustomDimensions()
                                } label: {
                                    Text(r.title)
                                        .font(.system(size: 12, weight: isOn ? .semibold : .medium))
                                        .foregroundColor(isOn ? p.onAccent : p.text)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 30)
                                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(isOn ? p.accent : p.control))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    } else {
                        HStack(spacing: 8) {
                            ForEach(OutputBackground.allCases) { bg in
                                let isOn = state.background == bg
                                Button {
                                    state.background = bg
                                    state.applyLiveFilter(state.activeFilterId)
                                } label: {
                                    Text(bg.title)
                                        .font(.system(size: 12, weight: isOn ? .semibold : .medium))
                                        .foregroundColor(isOn ? p.onAccent : p.text)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 30)
                                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(isOn ? p.accent : p.control))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        ForEach([512, 1024, 2048], id: \.self) { res in
                            let isOn = state.baseResolution == res
                            Button {
                                state.baseResolution = res
                                state.syncCustomDimensions()
                            } label: {
                                Text("\(res)")
                                    .font(.system(size: 12, weight: isOn ? .semibold : .medium).monospacedDigit())
                                    .foregroundColor(isOn ? p.onAccent : p.text)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 30)
                                    .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(isOn ? p.accent : p.control))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Options avancées repliées par défaut
                VStack(alignment: .leading, spacing: 8) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { state.showAdvanced.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: state.showAdvanced ? "chevron.down" : "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                            Text("\(L.t("adv.toggle")) (\(state.activeModule.shortName))")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(p.textMuted)
                    }
                    .buttonStyle(.plain)

                    if state.showAdvanced {
                        VStack(spacing: 8) {
                            HStack(spacing: 6) {
                                Text(L.t("adv.custom_size")).font(.system(size: 11.5)).foregroundColor(p.textMuted)
                                Spacer()
                                TextField("L", text: $state.customWidth)
                                    .onChange(of: state.customWidth, initial: true) { _, value in
                                        if let n = Int(value), n > GenerationEngine.maxOutputEdge { state.customWidth = String(GenerationEngine.maxOutputEdge) }
                                    }
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                    .foregroundColor(p.accentText)
                                    .multilineTextAlignment(.center)
                                    .frame(width: 58, height: 26)
                                    .background(RoundedRectangle(cornerRadius: p.rSmall).fill(p.fieldBg))
                                Text("×").font(.system(size: 11)).foregroundColor(p.textMuted)
                                TextField("H", text: $state.customHeight)
                                    .onChange(of: state.customHeight, initial: true) { _, value in
                                        if let n = Int(value), n > GenerationEngine.maxOutputEdge { state.customHeight = String(GenerationEngine.maxOutputEdge) }
                                    }
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                    .foregroundColor(p.accentText)
                                    .multilineTextAlignment(.center)
                                    .frame(width: 58, height: 26)
                                    .background(RoundedRectangle(cornerRadius: p.rSmall).fill(p.fieldBg))
                            }
                            if state.activeModule.supportsCharacterSheet {
                                HStack {
                                    Text(L.t("sheet.char_name")).font(.system(size: 11.5)).foregroundColor(p.textMuted)
                                    Spacer()
                                    TextField("Elena Vance", text: $state.characterTitle)
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(p.text)
                                        .padding(.horizontal, 8)
                                        .frame(width: 145, height: 26)
                                        .background(RoundedRectangle(cornerRadius: p.rSmall).fill(p.fieldBg))
                                }
                            }
                            HStack {
                                Text(L.t("adv.seed")).font(.system(size: 11.5)).foregroundColor(p.textMuted)
                                Spacer()
                                TextField("Auto", text: $state.baseSeed)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                    .foregroundColor(p.text)
                                    .multilineTextAlignment(.center)
                                    .frame(width: 88, height: 26)
                                    .background(RoundedRectangle(cornerRadius: p.rSmall).fill(p.fieldBg))
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.subCard))
                    }
                }
              }
            }

            // Bouton principal Créer
            VStack(spacing: 7) {
                HStack(spacing: 8) {
                    if !(state.activeModule.supportsCharacterSheet && state.sheetMode == .production) {
                        Menu {
                            ForEach([2, 4, 6, 8], id: \.self) { n in
                                Button(L.t("gen.choices", n)) { state.variantCount = n }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Text(L.t("gen.choices", state.variantCount))
                                    .font(.system(size: 12.5, weight: .semibold))
                                Image(systemName: "chevron.down").font(.system(size: 9.5, weight: .semibold))
                            }
                            .foregroundColor(p.text)
                            .padding(.horizontal, 12)
                            .frame(height: 38)
                            .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                        }
                        .menuStyle(.button)
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .disabled(state.isGenerating)
                        .opacity(state.isGenerating ? 0.5 : 1)
                    }

                    let canGenerate = !state.isGenerating && (!state.promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !state.allActiveReferences.isEmpty)
                    Button {
                        state.triggerGenerate()
                    } label: {
                        HStack(spacing: 8) {
                            if state.isGenerating {
                                ProgressView().controlSize(.small)
                                Text(state.isFinalizingHD ? L.t("wait.finalizing_hd") : L.t("gen.running", max(1, state.progressCurrent), max(1, state.progressTotal)))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            } else if state.activeModule.supportsCharacterSheet && state.sheetMode == .production {
                                Text(L.t("sheet.gen_prod"))
                            } else {
                                Text(L.t("gen.button", state.variantCount))
                            }
                        }
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(p.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.accent))
                    }
                    .buttonStyle(.plain)
                    .disabled(!canGenerate)
                    .opacity(!canGenerate ? 0.55 : 1)
                }

                Text(footerEngineCaption)
                    .font(.system(size: 11.5))
                    .foregroundColor(p.textMuted)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
            }
        }
        // Effet MAiLS : pendant un dépôt, le contenu s'efface fortement derrière l'invitation
        .opacity(isDroppingRef ? 0.18 : 1)
        .animation(.easeOut(duration: 0.15), value: isDroppingRef)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(p.sideCard)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
        .overlay {
            if isDroppingRef {
                ReferenceDropOverlay(label: L.t("step3.drop"), symbol: "photo.badge.plus", p: p)
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: $isDroppingRef) { providers in
            ReferenceDropHelper.handleDrop(providers: providers, state: state, pinToBible: false)
        }
    }

    // MARK: Colonne droite — Filtres live + Planche 2x2 + Export
    private var rightWorkspace: some View {
        VStack(spacing: 14) {
            // Barre supérieure des filtres du plugin actif
            HStack(spacing: 7) {
                Text(L.t("board.retro"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(p.textMuted)
                    .lineLimit(1)
                    .fixedSize()

                HStack(spacing: 2) {
                    ForEach(state.activeModule.manifest.filters) { f in
                        let isOn = state.activeFilterId == f.id
                        Button {
                            state.applyLiveFilter(f.id)
                        } label: {
                            Text(state.activeModule.filterLabel(f))
                                .font(.system(size: 11.5, weight: isOn ? .semibold : .medium))
                                .foregroundColor(isOn ? p.onAccent : p.textMuted)
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 9)
                                .frame(height: 24)
                                .background(Capsule().fill(isOn ? p.accent : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Capsule().fill(p.control))
                .fixedSize()

                Spacer(minLength: 4)

                // Bascule Vue grille / Vue unique
                HStack(spacing: 2) {
                    Button {
                        state.singleViewMode = false
                    } label: {
                        Image(systemName: "square.grid.2x2")
                            .font(.system(size: 11.5, weight: !state.singleViewMode ? .semibold : .medium))
                            .foregroundColor(!state.singleViewMode ? p.onAccent : p.textMuted)
                            .frame(width: 26, height: 24)
                            .background(Capsule().fill(!state.singleViewMode ? p.accent : Color.clear))
                    }
                    .buttonStyle(.plain)
                    .help(L.t("board.view.grid"))
                    .accessibilityLabel(L.t("board.view.grid"))

                    Button {
                        state.singleViewMode = true
                    } label: {
                        Image(systemName: "square")
                            .font(.system(size: 11.5, weight: state.singleViewMode ? .semibold : .medium))
                            .foregroundColor(state.singleViewMode ? p.onAccent : p.textMuted)
                            .frame(width: 26, height: 24)
                            .background(Capsule().fill(state.singleViewMode ? p.accent : Color.clear))
                    }
                    .buttonStyle(.plain)
                    .help(L.t("board.view.single"))
                    .accessibilityLabel(L.t("board.view.single"))
                }
                .padding(3)
                .background(Capsule().fill(p.control))
                .fixedSize()

                // Aperçu sur décor du projet
                Button {
                    state.showOnDecor.toggle()
                    if state.background == .chromaGreen {
                        state.applyLiveFilter(state.activeFilterId)
                    }
                } label: {
                    Text(L.t("board.on_decor"))
                        .font(.system(size: 11.5, weight: state.showOnDecor ? .semibold : .medium))
                        .foregroundColor(state.showOnDecor ? p.onAccent : p.text)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(Capsule().fill(state.showOnDecor ? p.accent : p.control))
                }
                .buttonStyle(.plain)

                // Grille (pixel ou isométrique 2:1 selon le plugin)
                Button {
                    state.showGrid.toggle()
                } label: {
                    Text(L.t("board.grid"))
                        .font(.system(size: 11.5, weight: state.showGrid ? .semibold : .medium))
                        .foregroundColor(state.showGrid ? p.onAccent : p.text)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(Capsule().fill(state.showGrid ? p.accent : p.control))
                }
                .buttonStyle(.plain)

                // Zoom
                HStack(spacing: 2) {
                    ForEach([1, 2, 4], id: \.self) { z in
                        let isOn = state.zoomFactor == z
                        Button {
                            state.zoomFactor = z
                            if z == 1 { panOffset = .zero; lastPanOffset = .zero }
                        } label: {
                            Text(z == 1 ? L.t("board.fit") : "×\(z)")
                                .font(.system(size: 11.5, weight: isOn ? .semibold : .medium).monospacedDigit())
                                .foregroundColor(isOn ? p.onAccent : p.textMuted)
                                .lineLimit(1)
                                .fixedSize()
                                .padding(.horizontal, 8)
                                .frame(height: 24)
                                .background(Capsule().fill(isOn ? p.accent : Color.clear))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Capsule().fill(p.control))
                .fixedSize()
            }
            .padding(.horizontal, 12)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                    .fill(p.card)
                    .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
            )
            .disabled(state.isGenerating)
            .opacity(state.isGenerating ? 0.52 : 1)

            // Planche de propositions (Attente Particules 3D / Casse-Pixels / Progression, ou Grille 2x2 / Vue unique)
            if state.isGenerating || state.waitingFinishedPending || CommandLine.arguments.contains("--waiting-preview") || CommandLine.arguments.contains("--waiting-preview-particles") || CommandLine.arguments.contains("--waiting-preview-game") || CommandLine.arguments.contains("--waiting-preview-live") {
                WaitingArcadeView(state: state, p: p)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let batch = state.currentBatch, !batch.variants.isEmpty {
                if state.singleViewMode || batch.variants.count == 1 {
                    let selected = batch.variants.first(where: { $0.id == state.selectedVariantId }) ?? batch.variants[0]
                    singleVariantView(selected, batch: batch)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    let cols = batch.variants.count <= 2 ? 2 : (batch.variants.count <= 4 ? 2 : 3)
                    let rows = max(1, Int(ceil(Double(batch.variants.count) / Double(cols))))
                    GeometryReader { geo in
                        let cardH = max(140, (geo.size.height - CGFloat(rows - 1) * 14) / CGFloat(rows))
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: cols), spacing: 14) {
                            ForEach(batch.variants) { variant in
                                variantCard(variant, batch: batch)
                                    .frame(height: cardH)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                emptyBoardView
            }

            // Barre d'action inférieure pour la proposition choisie
            bottomActionBar
        }
    }

    private func variantCard(_ variant: VariantRecord, batch: BatchRecord) -> some View {
        let isSel = state.selectedVariantId == variant.id
        return VStack(spacing: 8) {
            ZStack {
                if state.showOnDecor && batch.assetType != .decor {
                    LinearGradient(
                        colors: [Color(hex: 0x233D5E), Color(hex: 0x5F4759), Color(hex: 0xC97A49), Color(hex: 0x3E5A34)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                } else if state.background == .chromaGreen && batch.assetType != .decor {
                    Color(hex: 0x22B562)
                } else {
                    CheckerboardView(isDark: p.isDark)
                }

                if let nsImg = ImageCache.shared.image(at: variant.previewPath, maxPixelSize: 768) ?? ImageCache.shared.image(at: variant.masterPath, maxPixelSize: 768) {
                    Image(nsImage: nsImg)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(CGFloat(state.zoomFactor))
                        .padding(10)
                        .id("\(variant.id)-\(state.previewTick)-\(state.activeFilterId)-\(state.background.rawValue)-\(state.showOnDecor)")
                }

                if state.showGrid {
                    OverlayGridView(style: state.activeModule.manifest.previewOverlay, isDark: p.isDark)
                }

                // Pastille nom + badge Choisie
                VStack {
                    HStack {
                        Text(L.t("board.proposal", variant.id))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .frame(height: 20)
                            .background(Capsule().fill(Color.black.opacity(0.72)))
                        Spacer()
                        if isSel {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                                Text(L.t("board.chosen")).font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundColor(p.okPillInk)
                            .padding(.horizontal, 9)
                            .frame(height: 20)
                            .background(Capsule().fill(p.okPillBg))
                        }
                    }
                    Spacer()
                }
                .padding(10)
            }
            .clipShape(RoundedRectangle(cornerRadius: max(4, p.rCard - 3), style: .continuous))
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Text("#\(String(variant.seed))")
                    .font(.system(size: 11.5, weight: .medium).monospaced())
                    .foregroundColor(p.textMuted)
                Spacer()
                if variant.isFastDraft == true {
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.fill").font(.system(size: 9, weight: .bold))
                        Text(L.t("fast.draft_badge")).font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundColor(Color(hex: 0x092C36))
                    .padding(.horizontal, 7)
                    .frame(height: 18)
                    .background(Capsule().fill(Color(hex: 0x7DD3E8)))
                } else {
                    Text(activeFilterLabel)
                        .font(.system(size: 11.5))
                        .foregroundColor(p.textMuted)
                }
            }
            .padding(.horizontal, 4)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(isSel ? p.cardSelected : p.card)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            selectVariant(variant.id)
            state.singleViewMode = true
        }
        .onTapGesture {
            selectVariant(variant.id)
        }
    }

    private func selectVariant(_ id: String) {
        state.selectedVariantId = id
        if var b = state.currentBatch {
            b.selectedVariantId = id
            state.currentBatch = b
            try? ProjectStore.shared.saveBatch(b, projectId: state.activeProjectId)
        }
    }

    private func singleVariantView(_ variant: VariantRecord, batch: BatchRecord) -> some View {
        let currentIdx = batch.variants.firstIndex(where: { $0.id == variant.id }) ?? 0
        return VStack(spacing: 10) {
            ZStack {
                if state.showOnDecor && batch.assetType != .decor {
                    LinearGradient(
                        colors: [Color(hex: 0x233D5E), Color(hex: 0x5F4759), Color(hex: 0xC97A49), Color(hex: 0x3E5A34)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                } else if state.background == .chromaGreen && batch.assetType != .decor {
                    Color(hex: 0x22B562)
                } else {
                    CheckerboardView(isDark: p.isDark)
                }

                if let nsImg = ImageCache.shared.image(at: variant.previewPath, maxPixelSize: 1400) ?? ImageCache.shared.image(at: variant.masterPath, maxPixelSize: 1400) {
                    Image(nsImage: nsImg)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .scaleEffect(CGFloat(state.zoomFactor))
                        .offset(state.zoomFactor > 1 ? panOffset : .zero)
                        .padding(14)
                        .id("single-\(variant.id)-\(state.previewTick)-\(state.activeFilterId)-\(state.background.rawValue)-\(state.showOnDecor)")
                }

                if state.showGrid {
                    OverlayGridView(style: state.activeModule.manifest.previewOverlay, isDark: p.isDark)
                }

                // En-tête : Proposition + Choisie
                VStack {
                    HStack {
                        Text(L.t("board.proposal", variant.id))
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .frame(height: 22)
                            .background(Capsule().fill(Color.black.opacity(0.72)))
                        Spacer()
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark").font(.system(size: 10, weight: .bold))
                            Text(L.t("board.chosen")).font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(p.okPillInk)
                        .padding(.horizontal, 10)
                        .frame(height: 22)
                        .background(Capsule().fill(p.okPillBg))
                    }
                    Spacer()
                }
                .padding(12)

                // Flèches précédent / suivant si plusieurs propositions
                if batch.variants.count > 1 {
                    HStack {
                        Button {
                            let prev = (currentIdx - 1 + batch.variants.count) % batch.variants.count
                            selectVariant(batch.variants[prev].id)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color.black.opacity(0.58)))
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            let next = (currentIdx + 1) % batch.variants.count
                            selectVariant(batch.variants[next].id)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Color.black.opacity(0.58)))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: max(4, p.rCard - 3), style: .continuous))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 3)
                    .onChanged { val in
                        guard state.zoomFactor > 1 else { return }
                        panOffset = CGSize(
                            width: lastPanOffset.width + val.translation.width,
                            height: lastPanOffset.height + val.translation.height
                        )
                    }
                    .onEnded { _ in
                        lastPanOffset = panOffset
                    }
            )
            .onTapGesture(count: 2) {
                if state.zoomFactor > 1 {
                    state.zoomFactor = 1
                    panOffset = .zero
                    lastPanOffset = .zero
                } else if batch.variants.count > 1 {
                    state.singleViewMode = false
                }
            }

            // Bande de sélection rapide A / B / C / D + métadonnées
            HStack(spacing: 10) {
                if batch.variants.count > 1 {
                    HStack(spacing: 5) {
                        ForEach(batch.variants) { v in
                            let on = v.id == variant.id
                            Button {
                                selectVariant(v.id)
                            } label: {
                                HStack(spacing: 5) {
                                    if let thumb = ImageCache.shared.image(at: v.previewPath, maxPixelSize: 96) ?? ImageCache.shared.image(at: v.masterPath, maxPixelSize: 96) {
                                        Image(nsImage: thumb)
                                            .interpolation(.none)
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                            .frame(width: 22, height: 22)
                                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                    }
                                    Text(v.id)
                                        .font(.system(size: 11.5, weight: on ? .bold : .medium))
                                }
                                .foregroundColor(on ? p.onAccent : p.text)
                                .padding(.leading, 4)
                                .padding(.trailing, 9)
                                .frame(height: 28)
                                .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(on ? p.accent : p.control))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Spacer()
                Text("#\(String(variant.seed))")
                    .font(.system(size: 11.5, weight: .medium).monospaced())
                    .foregroundColor(p.textMuted)
                Text("·")
                    .foregroundColor(p.textMuted)
                if variant.isFastDraft == true {
                    HStack(spacing: 4) {
                        Image(systemName: "bolt.fill").font(.system(size: 9, weight: .bold))
                        Text(L.t("fast.draft_badge")).font(.system(size: 10.5, weight: .semibold))
                    }
                    .foregroundColor(Color(hex: 0x092C36))
                    .padding(.horizontal, 8)
                    .frame(height: 20)
                    .background(Capsule().fill(Color(hex: 0x7DD3E8)))
                } else {
                    Text(activeFilterLabel)
                        .font(.system(size: 11.5))
                        .foregroundColor(p.textMuted)
                }
            }
            .padding(.horizontal, 4)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(p.card)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
    }

    private var emptyBoardView: some View {
        VStack(spacing: 12) {
            Image(systemName: state.activeModule.manifest.symbol)
                .font(.system(size: 36, weight: .regular))
                .foregroundColor(p.accent)
            Text(L.t("board.empty.title"))
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(p.text)
            Text(L.t("board.empty.sub"))
                .font(.system(size: 13))
                .foregroundColor(p.textMuted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(p.card)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
    }

    private var bottomActionBar: some View {
        let actionsDisabled = state.currentBatch == nil || state.isGenerating
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                if state.isGenerating {
                    Text(state.isFinalizingHD ? L.t("wait.finalizing_hd") : L.t("gen.running", max(1, state.progressCurrent), max(1, state.progressTotal)))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.accentText)
                        .lineLimit(1)
                } else if let banner = state.statusBanner {
                    Text(banner)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(state.statusIsError ? (p.isDark ? Color(hex: 0xF79D9D) : Color(hex: 0xA62A2A)) : p.ok)
                        .lineLimit(1)
                        .help(banner)
                } else if state.currentBatch != nil {
                    Text(L.t("action.chosen", state.selectedVariantId))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.text)
                        .lineLimit(1)
                } else {
                    Text(state.activeModule.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(p.text)
                        .lineLimit(1)
                }
                let shortBg = state.assetType == .decor ? state.decorRatio.rawValue : (state.background == .transparent ? "PNG" : "Chroma")
                Text("\(state.customWidth) × \(state.customHeight) px · \(activeFilterLabel) · \(shortBg)")
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundColor(p.textMuted)
                    .lineLimit(1)
            }
            .layoutPriority(1)

            if !state.isGenerating,
               let batch = state.currentBatch,
               let v = batch.variants.first(where: { $0.id == state.selectedVariantId }),
               v.isFastDraft != true {
                HStack(spacing: 3) {
                    ForEach(v.paletteHex.prefix(8), id: \.self) { hex in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color(hexString: hex))
                            .frame(width: 12, height: 12)
                    }
                }
            }

            Spacer(minLength: 6)

            // Passerelle inter-modules : décliner ici dans un autre style OU envoyer vers un autre module
            Menu {
                if state.activeModule.supportsCharacterSheet {
                    Section(L.t("sheet.decline.section")) {
                        ForEach(state.modules.filter { $0.id != state.activeModuleId }) { mod in
                            Button(mod.name) { state.declineSheetInModuleStyle(mod.id) }
                        }
                    }
                    Divider()
                    Section(L.t("sheet.send.section")) {
                        ForEach(state.modules.filter { $0.id != state.activeModuleId }) { mod in
                            Button(mod.name) { state.sendSelectedToModule(mod.id) }
                        }
                    }
                } else {
                    ForEach(state.modules.filter { $0.id != state.activeModuleId }) { mod in
                        Button(mod.name) { state.sendSelectedToModule(mod.id) }
                    }
                }
            } label: {
                Text(L.t("action.send_other"))
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                    .foregroundColor(p.text)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(actionsDisabled)
            .opacity(actionsDisabled ? 0.42 : 1)

            if let kind = state.currentBatch?.assetType, kind == .portrait || kind == .sprite {
                Button {
                    state.showPoseSheet = true
                } label: {
                    Text(L.t("pose.button"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                        .foregroundColor(p.text)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(actionsDisabled)
                .opacity(actionsDisabled ? 0.42 : 1)
            }

            if state.activeModule.supportsCharacterSheet {
                Button {
                    state.pinSelectedToBible()
                } label: {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(p.text)
                        .frame(width: 32, height: 32)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                }
                .buttonStyle(.plain)
                .help(L.t("sheet.pin_bible"))
                .accessibilityLabel(L.t("sheet.pin_bible"))
                .disabled(actionsDisabled)
                .opacity(actionsDisabled ? 0.42 : 1)
            }

            if !state.activeModule.supportsCharacterSheet || state.sheetMode == .fast {
                Button {
                    if let b = state.currentBatch,
                       let v = b.variants.first(where: { $0.id == state.selectedVariantId }) {
                        state.triggerGenerate(likeVariant: v)
                    }
                } label: {
                    Text(L.t("action.more_like", state.variantCount))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                        .foregroundColor(p.text)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(actionsDisabled)
                .opacity(actionsDisabled ? 0.42 : 1)
            }

            if state.activeModule.supportsPDF {
                if let b = state.currentBatch,
                   let v = b.variants.first(where: { $0.id == state.selectedVariantId }),
                   let subs = v.subViewPaths, !subs.isEmpty {
                    Button {
                        state.exportProductionFolder()
                    } label: {
                        Text(L.t("action.export_folder"))
                            .font(.system(size: 11.5, weight: .medium))
                            .lineLimit(1)
                            .foregroundColor(p.text)
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .disabled(actionsDisabled)
                    .opacity(actionsDisabled ? 0.42 : 1)
                }

                Button {
                    state.exportSelectedAsPDF()
                } label: {
                    Text(L.t("action.export_pdf"))
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                        .foregroundColor(p.text)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(actionsDisabled)
                .opacity(actionsDisabled ? 0.42 : 1)
            }

            if state.activeModule.supportsSVG {
                Button {
                    state.exportSelectedVariant(asSVG: true)
                } label: {
                    Text(L.t("action.export_svg"))
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .foregroundColor(p.onAccent)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(actionsDisabled)
                .opacity(actionsDisabled ? 0.42 : 1)
            }

            if let b = state.currentBatch,
               let v = b.variants.first(where: { $0.id == state.selectedVariantId }),
               v.isFastDraft == true {
                Button {
                    state.finalizeSelectedVariantHD()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles").font(.system(size: 11.5, weight: .bold))
                        Text(L.t("fast.finalize_hd"))
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundColor(p.onAccent)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.accent))
                }
                .buttonStyle(.plain)
                .fixedSize()
                .disabled(state.isGenerating)
                .opacity(state.isGenerating ? 0.42 : 1)
            }

            let selectedIsDraft = state.currentBatch?.variants.first(where: { $0.id == state.selectedVariantId })?.isFastDraft == true
            Button {
                state.exportSelectedVariant(asSVG: false)
            } label: {
                Text(L.t("action.export_png"))
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .foregroundColor((state.activeModule.supportsSVG || selectedIsDraft) ? p.text : p.onAccent)
                    .padding(.horizontal, 16)
                    .frame(height: 34)
                    .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill((state.activeModule.supportsSVG || selectedIsDraft) ? p.control : p.accent))
            }
            .buttonStyle(.plain)
            .fixedSize()
            .disabled(actionsDisabled)
            .opacity(actionsDisabled ? 0.42 : 1)
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(p.card)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
    }

    // MARK: Helpers
    private func stepBadge(_ n: Int) -> some View {
        Text("\(n)")
            .font(.system(size: 11, weight: .bold).monospacedDigit())
            .foregroundColor(p.accentText)
            .frame(width: 20, height: 20)
            .background(Circle().fill(p.control))
    }

    private var contextualPromptShortcuts: [(title: String, fragment: String)] {
        if state.activeModule.supportsCharacterSheet {
            return [
                (L.t("chip.sheet.1"), L.t("chip.sheet.1.val")),
                (L.t("chip.sheet.2"), L.t("chip.sheet.2.val")),
                (L.t("chip.sheet.3"), L.t("chip.sheet.3.val"))
            ]
        }
        let k = state.assetType.rawValue
        let modKey = "chip.mod.\(state.activeModule.id)"
        let thirdTitle = L.t(modKey) == modKey ? L.t("chip.mod.pixel-art-90s") : L.t(modKey)
        let thirdVal = L.t("\(modKey).val") == "\(modKey).val" ? L.t("chip.mod.pixel-art-90s.val") : L.t("\(modKey).val")
        return [
            (L.t("chip.\(k).1"), L.t("chip.\(k).1.val")),
            (L.t("chip.\(k).2"), L.t("chip.\(k).2.val")),
            (thirdTitle, thirdVal)
        ]
    }

    private func instructionChip(_ title: String, fragment: String) -> some View {
        let isActive = state.promptText.localizedCaseInsensitiveContains(fragment)
        return Button {
            togglePromptFragment(fragment)
        } label: {
            Text(isActive ? "✓ \(title)" : "+ \(title)")
                .font(.system(size: 11, weight: isActive ? .semibold : .medium))
                .foregroundColor(isActive ? p.onAccent : p.textMuted)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 24)
                .background(Capsule().fill(isActive ? p.accent : p.subCard))
        }
        .buttonStyle(.plain)
        .help(fragment)
    }

    private func togglePromptFragment(_ fragment: String) {
        let trimmed = state.promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = trimmed.range(of: fragment, options: .caseInsensitive) {
            var updated = trimmed
            updated.removeSubrange(range)
            // Nettoie les virgules/espaces résiduels
            let cleaned = updated
                .replacingOccurrences(of: " ,", with: ",")
                .replacingOccurrences(of: ",,", with: ",")
                .trimmingCharacters(in: CharacterSet(charactersIn: ",; \n\t"))
            state.promptText = cleaned
        } else if trimmed.isEmpty {
            state.promptText = fragment.prefix(1).uppercased() + fragment.dropFirst()
        } else {
            let sep = trimmed.hasSuffix(",") || trimmed.hasSuffix(".") ? " " : ", "
            state.promptText = trimmed + sep + fragment
        }
    }

    private func referenceTile(_ ref: ReferenceImage) -> some View {
        VStack(spacing: 3) {
            ZStack(alignment: .topTrailing) {
                if let img = ImageCache.shared.image(at: ref.path, maxPixelSize: 160) {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 46)
                        .clipped()
                } else {
                    p.mediaBg.frame(height: 46)
                }
                if ref.isPinnedToBible {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 8.5))
                        .foregroundColor(p.accent)
                        .padding(3)
                        .background(Circle().fill(Color.black.opacity(0.75)))
                        .padding(3)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: max(3, p.rControl - 2), style: .continuous))
            Text(ref.label)
                .font(.system(size: 10))
                .foregroundColor(p.textMuted)
                .lineLimit(1)
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control))
        .contextMenu {
            Button(L.t("ui.remove")) { state.removeReference(ref) }
        }
    }

    private func pickReferences(pinToBible: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .webP, .tiff]
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK {
            state.addReferenceFiles(panel.urls, pinToBible: pinToBible)
        }
    }

    private var activeSheetRenderTitle: String {
        if let oid = state.styleOverlayModuleId,
           let m = state.modules.first(where: { $0.id == oid }) {
            return m.shortName
        }
        return state.sheetStyle.title
    }

    private var activeFilterLabel: String {
        if let f = state.activeModule.manifest.filters.first(where: { $0.id == state.activeFilterId }) {
            return state.activeModule.filterLabel(f)
        }
        return "Master HD"
    }

    private var footerEngineCaption: String {
        switch state.execMode {
        case .local:
            if state.hasFastDraftEngine && state.fastMultiVariant && state.variantCount > 1 && !(state.activeModule.supportsCharacterSheet && state.sheetMode == .production) {
                return L.t("gen.sub.local_fast")
            }
            return L.t("gen.sub.local")
        case .cloud:
            let cost = Double(state.variantCount) * state.cloudProvider.estimatedUnitCostEUR
            return L.t("gen.sub.cloud", cost)
        case .agent:
            return L.t("gen.sub.agent")
        }
    }
}

// MARK: - Damier transparence & grilles superposables

struct CheckerboardView: View {
    let isDark: Bool
    var body: some View {
        Canvas { ctx, size in
            let cell: CGFloat = 10
            let c1 = isDark ? Color(hex: 0x0E0E11) : Color(hex: 0xE0D6BE)
            let c2 = isDark ? Color(hex: 0x17171C) : Color(hex: 0xD4C8AD)
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(c1))
            let cols = Int(ceil(size.width / cell))
            let rows = Int(ceil(size.height / cell))
            for y in 0..<rows {
                for x in 0..<cols where (x + y) % 2 == 0 {
                    ctx.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)), with: .color(c2))
                }
            }
        }
    }
}

struct OverlayGridView: View {
    let style: String
    let isDark: Bool
    var body: some View {
        Canvas { ctx, size in
            var path = Path()
            if style == "iso-grid" {
                let step: CGFloat = 28
                var y: CGFloat = -size.width
                while y < size.height + size.width {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y + size.width * 0.5))
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y - size.width * 0.5))
                    y += step
                }
            } else if style == "proportions" {
                // Repères de proportions (tête, épaules, taille, hanches, genoux, sol) + 4 colonnes turnaround
                for frac in [0.08, 0.22, 0.38, 0.52, 0.72, 0.92] as [CGFloat] {
                    let y = size.height * frac
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }
                for col in [0.25, 0.50, 0.75] as [CGFloat] {
                    let x = size.width * col
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                }
            } else if style == "pixel-grid" {
                let step: CGFloat = 16
                var x: CGFloat = 0
                while x < size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y < size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
            } else {
                // Règle des tiers + axe central pour Comics, Ligne claire, Peinture matte
                for f in [1.0 / 3.0, 2.0 / 3.0] as [CGFloat] {
                    path.move(to: CGPoint(x: size.width * f, y: 0))
                    path.addLine(to: CGPoint(x: size.width * f, y: size.height))
                    path.move(to: CGPoint(x: 0, y: size.height * f))
                    path.addLine(to: CGPoint(x: size.width, y: size.height * f))
                }
                let cx = size.width * 0.5
                let cy = size.height * 0.5
                path.move(to: CGPoint(x: cx - 10, y: cy))
                path.addLine(to: CGPoint(x: cx + 10, y: cy))
                path.move(to: CGPoint(x: cx, y: cy - 10))
                path.addLine(to: CGPoint(x: cx, y: cy + 10))
            }
            let strokeColor = isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.22)
            ctx.stroke(path, with: .color(strokeColor), lineWidth: 0.85)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Glisser-déposer d'images de référence (effet visuel MAiLS)

struct ReferenceDropOverlay: View {
    let label: String
    let symbol: String
    let p: ThemePalette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
        shape
            .strokeBorder(p.accent, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
            .overlay {
                Label(label, systemImage: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(p.text)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(
                        RoundedRectangle(cornerRadius: p.rControl, style: .continuous)
                            .fill(p.control)
                    )
            }
            .allowsHitTesting(false)
    }
}

enum ReferenceDropHelper {
    private static let allowedExtensions: Set<String> = [
        "png", "jpg", "jpeg", "webp", "tiff", "tif", "heic", "heif", "gif", "bmp"
    ]

    static func handleDrop(providers: [NSItemProvider], state: AppState, pinToBible: Bool) -> Bool {
        var acceptedAny = false
        let group = DispatchGroup()
        let lock = NSLock()
        var collected: [URL] = []

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                acceptedAny = true
                group.enter()
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    defer { group.leave() }
                    var resolved: URL?
                    if let u = item as? URL {
                        resolved = u
                    } else if let ns = item as? NSURL {
                        resolved = ns as URL
                    } else if let data = item as? Data {
                        resolved = URL(dataRepresentation: data, relativeTo: nil)
                    }
                    guard let url = resolved, url.isFileURL else { return }
                    let ext = url.pathExtension.lowercased()
                    guard allowedExtensions.contains(ext) else { return }
                    lock.lock(); collected.append(url); lock.unlock()
                }
            } else if provider.canLoadObject(ofClass: NSImage.self) {
                acceptedAny = true
                group.enter()
                _ = provider.loadObject(ofClass: NSImage.self) { obj, _ in
                    defer { group.leave() }
                    guard let img = obj as? NSImage,
                          let tiff = img.tiffRepresentation,
                          let rep = NSBitmapImageRep(data: tiff),
                          let png = rep.representation(using: .png, properties: [:]) else { return }
                    let tmp = FileManager.default.temporaryDirectory
                        .appendingPathComponent("drop_\(Int(Date().timeIntervalSince1970))_\(UUID().uuidString.prefix(6)).png")
                    if (try? png.write(to: tmp)) != nil {
                        lock.lock(); collected.append(tmp); lock.unlock()
                    }
                }
            }
        }

        if acceptedAny {
            group.notify(queue: .main) {
                guard !collected.isEmpty else { return }
                Task { @MainActor in
                    state.addReferenceFiles(collected, pinToBible: pinToBible)
                    state.flashStatus(pinToBible ? L.t("sheet.pinned_bible") : L.t("step3.drop.added", collected.count))
                }
            }
        }
        return acceptedAny
    }
}
