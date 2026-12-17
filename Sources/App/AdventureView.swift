import AppKit
import SwiftUI

/// Seconde présentation, au choix : le mur des styles pour explorer, la phrase à cliquer pour composer.
struct AdventureView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @State private var tab = CommandLine.arguments.contains("--compose") ? 1 : 0
    @State private var selected: SchoolChoice?
    @State private var freeText = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Pill(title: L.t("av.wall"), on: tab == 0, p: p) { tab = 0 }
                Pill(title: L.t("av.compose"), on: tab == 1, p: p) { tab = 1 }
                Spacer()
                ForEach(AssetType.allCases) { t in
                    Pill(title: state.activeModule.assetTypeTitle(t), on: state.assetType == t, p: p) {
                        state.assetType = t
                        state.syncCustomDimensions()
                    }
                }
            }
            if tab == 0 { wall } else { composer }
        }
        .padding(14)
        .onAppear {
            if let s = state.activeSchool { selected = SchoolChoice(moduleId: state.activeModuleId, schoolId: s.id) }
        }
    }

    // MARK: - Mur des styles

    private var wall: some View {
        VStack(spacing: 10) {
            SchoolWall(state: state, p: p, selected: $selected, columns: 7) { c in
                state.choose(c)
                tab = 1
            }
            HStack(spacing: 12) {
                inventory
                Divider().frame(height: 50)
                SchoolCaption(state: state, p: p, choice: selected)
                Spacer()
                Pill(title: L.t("av.use_style"), on: false, p: p, enabled: selected != nil) {
                    if let c = selected { state.choose(c); tab = 1 }
                }
                Pill(title: L.t("av.create_now"), on: true, p: p, enabled: selected != nil && !state.isGenerating) {
                    guard let c = selected else { return }
                    state.choose(c)
                    if state.promptText.isEmpty && state.allActiveReferences.isEmpty,
                       let idea = PromptLibrary.ideas(for: state.activeModule, type: state.assetType).filter({ !$0.needsPhoto }).randomElement() {
                        state.use(idea)
                    }
                    tab = 1
                    state.triggerGenerate()
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: p.rCard).fill(p.card))
        }
    }

    // MARK: - Composer

    private var composer: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                stage
                shelf
            }
            sentence
            HStack(spacing: 10) {
                verbs
                inventory
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: p.rCard).fill(p.card))
            }
            .frame(height: 92)
            if let banner = state.statusBanner {
                Text(banner).font(.system(size: 12)).foregroundColor(p.accentText).lineLimit(1)
            }
        }
    }

    private var variant: VariantRecord? {
        state.currentBatch?.variants.first { $0.id == state.selectedVariantId } ?? state.currentBatch?.variants.first
    }

    private var stage: some View {
        ZStack(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: p.rCard).fill(p.mediaBg)
            if state.isGenerating {
                WaitingArcadeView(state: state, p: p)
            } else if let v = variant, let img = ImageCache.shared.image(at: v.previewPath, maxPixelSize: 1024) {
                Image(nsImage: img).interpolation(.none).resizable().aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .id("\(v.id)-\(state.previewTick)-\(state.activeFilterId)")
                HStack(spacing: 6) {
                    ForEach(state.currentBatch?.variants ?? []) { other in
                        if let small = ImageCache.shared.image(at: other.previewPath, maxPixelSize: 160) {
                            Image(nsImage: small).resizable().aspectRatio(contentMode: .fit)
                                .frame(width: 64, height: 64)
                                .padding(3)
                                .background(RoundedRectangle(cornerRadius: p.rSmall).fill(other.id == state.selectedVariantId ? p.accent : p.control))
                                .onTapGesture { state.selectedVariantId = other.id }
                        }
                    }
                }
                .padding(10)
            } else {
                Text(L.t("av.stage_empty"))
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundColor(p.textMuted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: p.rCard))
    }

    private var shelf: some View {
        let module = state.baseModule
        return VStack(alignment: .leading, spacing: 6) {
            Text(L.t("av.shelf")).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
            Menu(module.name) {
                ForEach(state.modules) { m in Button(m.name) { state.selectModule(m.id) } }
            }
            ScrollView {
                LazyVStack(spacing: 4) {
                    cartridge(nil, module: module)
                    ForEach(SchoolCatalog.schools(for: module)) { s in cartridge(s, module: module) }
                }
            }
        }
        .padding(10)
        .frame(width: 250)
        .background(RoundedRectangle(cornerRadius: p.rCard).fill(p.card))
    }

    private func cartridge(_ school: ArtSchool?, module: LoadedRenderModule) -> some View {
        let on = state.activeSchool?.id == school?.id
        return Button {
            state.setSchool(school?.id)
        } label: {
            HStack(spacing: 8) {
                if let school {
                    SchoolThumb(module: module, school: school, p: p)
                        .frame(width: 34, height: 34)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                } else {
                    Image(systemName: module.manifest.symbol).frame(width: 34, height: 34)
                }
                Text(school?.localizedName ?? L.t("school.base"))
                    .font(.system(size: 11.5, weight: on ? .semibold : .regular))
                    .lineLimit(2)
                Spacer(minLength: 0)
            }
            .foregroundColor(on ? p.onAccent : p.text)
            .padding(5)
            .background(RoundedRectangle(cornerRadius: p.rSmall).fill(on ? p.accent : p.control.opacity(0.5)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(school?.localizedDesc ?? module.summary)
    }

    private var sentence: some View {
        let ideas = PromptLibrary.ideas(for: state.activeModule, type: state.assetType)
        let idea = ideas.first { $0.localizedPrompt == state.promptText }
        let ideaTitle = idea?.localizedTitle ?? (state.promptText.isEmpty ? L.t("av.blank_idea") : L.t("av.my_text"))
        return VStack(spacing: 8) {
            HStack(spacing: 8) {
                word(L.t("av.i_want"))
                blank(state.activeModule.assetTypeTitle(state.assetType)) {
                    ForEach(AssetType.allCases) { t in
                        Button(state.activeModule.assetTypeTitle(t)) { state.assetType = t; state.syncCustomDimensions() }
                    }
                }
                word(":")
                blank(ideaTitle) {
                    Button(L.t("av.write_own")) { freeText = true }
                    Button(L.t("lib.random")) { if let i = ideas.randomElement() { state.use(i) } }
                    Divider()
                    ForEach(ideas) { i in Button(i.localizedTitle) { state.use(i) } }
                }
            }
            HStack(spacing: 8) {
                word(L.t("av.in_style"))
                blank(state.activeSchool?.localizedName ?? L.t("school.base")) {
                    Button(L.t("school.base")) { state.setSchool(nil) }
                    Button(L.t("av.wall")) { tab = 0 }
                    Divider()
                    ForEach(SchoolCatalog.schools(for: state.baseModule)) { s in
                        Button(s.localizedName) { state.setSchool(s.id) }
                    }
                }
                word(L.t("av.from"))
                blank(state.allActiveReferences.isEmpty ? L.t("av.no_image") : L.t("av.my_image")) {
                    Button(L.t("av.add_image")) { pickImages() }
                    Button(L.t("av.no_image")) { state.sessionReferences = [] }
                }
            }
            if freeText {
                TextField(L.t("step2.placeholder"), text: $state.promptText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: p.rField).fill(p.fieldBg))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: p.rCard).fill(p.card))
    }

    private func word(_ t: String) -> some View {
        Text(t).font(.system(size: 16, design: .monospaced)).foregroundColor(p.text).lineLimit(1)
    }

    private func blank<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        Menu(content: content) {
            Text(title)
                .font(.system(size: 16, weight: .medium, design: .monospaced))
                .foregroundColor(p.accentText)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: p.rSmall).fill(p.control))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    private var verbs: some View {
        let has = variant != nil && !state.isGenerating
        let draft = variant?.isFastDraft == true
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                verb(L.t("av.create"), on: true, enabled: !state.isGenerating && (!state.promptText.isEmpty || !state.allActiveReferences.isEmpty)) { state.triggerGenerate() }
                verb(L.t("av.vary"), enabled: has) { state.triggerGenerate(likeVariant: variant) }
                verb(L.t("av.finalize"), enabled: has && draft) { state.finalizeSelectedVariantHD() }
            }
            HStack(spacing: 6) {
                LikeAssetButton(state: state, p: p, verbStyle: true)
                verb(L.t("av.learn"), enabled: true) { state.screen = .lab }
                verb(L.t("av.export"), enabled: has && !draft) { state.exportSelectedVariant() }
            }
        }
    }

    private func verb(_ title: String, on: Bool = false, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: on ? .semibold : .medium, design: .monospaced))
                .foregroundColor(on ? p.onAccent : p.text)
                .lineLimit(1)
                .frame(width: 120, height: 32)
                .background(RoundedRectangle(cornerRadius: p.rControl).fill(on ? p.accent : p.control))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }

    private var inventory: some View {
        HStack(spacing: 6) {
            Text(L.t("av.inventory")).font(.system(size: 11.5)).foregroundColor(p.textMuted)
            ForEach(state.allActiveReferences.prefix(5)) { ref in
                if let img = ImageCache.shared.image(at: ref.path, maxPixelSize: 128) {
                    Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                        .frame(width: 52, height: 52)
                        .clipShape(RoundedRectangle(cornerRadius: p.rSmall))
                        .overlay(alignment: .topTrailing) {
                            Button { state.removeReference(ref) } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.white).shadow(radius: 2)
                            }
                            .buttonStyle(.plain)
                        }
                }
            }
            Button { pickImages() } label: {
                Image(systemName: "plus").foregroundColor(p.textMuted)
                    .frame(width: 52, height: 52)
                    .background(RoundedRectangle(cornerRadius: p.rSmall).fill(p.control))
            }
            .buttonStyle(.plain)
            .help(L.t("av.add_image"))
            .accessibilityLabel(L.t("av.add_image"))
        }
    }

    private func pickImages() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .webP, .tiff]
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK { state.addReferenceFiles(panel.urls, pinToBible: false) }
    }
}
