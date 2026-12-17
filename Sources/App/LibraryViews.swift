import SwiftUI

extension AppState {
    /// Remplit la consigne avec une idée de la bibliothèque (elle reste modifiable).
    func use(_ idea: PromptIdea) {
        promptText = idea.localizedPrompt
        if idea.needsPhoto && allActiveReferences.isEmpty {
            flashStatus(L.t("lib.add_photo"))
        }
    }
}

/// Liste courte dans la colonne, suivie de l'accès à la galerie.
struct PromptIdeaList: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @AppStorage("showPromptIdeas") private var open = true
    @State private var offset = 0

    var body: some View {
        let all = PromptLibrary.ideas(for: state.activeModule, type: state.assetType)
        // Avec une image fournie, on propose d'abord les idées qui s'en servent
        let wanted = all.filter { $0.needsPhoto != state.allActiveReferences.isEmpty }
        let pool = wanted.isEmpty ? all : wanted
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Button {
                    open.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: open ? "chevron.down" : "chevron.right").font(.system(size: 9, weight: .bold))
                        Text(L.t("lib.ideas")).font(.system(size: 11.5, weight: .semibold)).lineLimit(1)
                    }
                    .foregroundColor(p.textMuted)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                chip(L.t("lib.random"), accent: false) {
                    if let idea = pool.randomElement() { state.use(idea) }
                }
                chip(L.t("lib.gallery"), accent: true) { state.showPromptGallery = true }
            }
            if open && !pool.isEmpty {
                ForEach(0..<min(3, pool.count), id: \.self) { i in
                    let idea = pool[(offset + i) % pool.count]
                    let on = state.promptText == idea.localizedPrompt
                    Button {
                        state.use(idea)
                    } label: {
                        Text(idea.localizedTitle)
                            .font(.system(size: 11.5, weight: on ? .semibold : .regular))
                            .foregroundColor(on ? p.onAccent : p.text)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(RoundedRectangle(cornerRadius: p.rSmall).fill(on ? p.accent : p.fieldBg))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(idea.localizedDesc)
                }
                if pool.count > 3 {
                    Button {
                        offset = (offset + 3) % pool.count
                    } label: {
                        Text(L.t("lib.more")).font(.system(size: 11)).foregroundColor(p.accentText)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func chip(_ title: String, accent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(accent ? p.onAccent : p.textMuted)
                .lineLimit(1)
                .padding(.horizontal, 9)
                .frame(height: 22)
                .background(Capsule().fill(accent ? p.accent : p.control))
        }
        .buttonStyle(.plain)
    }
}

/// Galerie de vignettes : style, type d'asset, avec ou sans image.
struct PromptGallerySheet: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @Environment(\.dismiss) private var dismiss
    @State private var moduleId = ""
    @State private var type: AssetType = .portrait
    @State private var filter = 0
    @State private var picked: PromptIdea?

    private var module: LoadedRenderModule {
        state.modules.first { $0.id == moduleId } ?? state.activeModule
    }

    var body: some View {
        let ideas = PromptLibrary.ideas(for: module, type: type).filter {
            filter == 0 || $0.needsPhoto == (filter == 1)
        }
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("lib.title")).font(.system(size: 15, weight: .semibold)).foregroundColor(p.text)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(state.modules) { m in
                        pill(m.shortName, on: m.id == module.id) { moduleId = m.id; picked = nil }
                    }
                }
            }
            HStack(spacing: 6) {
                ForEach(AssetType.allCases) { t in
                    pill(module.assetTypeTitle(t), on: t == type, wide: true) { type = t; picked = nil }
                }
            }
            HStack(spacing: 6) {
                pill(L.t("lib.all"), on: filter == 0) { filter = 0 }
                pill(L.t("lib.with_photo"), on: filter == 1) { filter = 1 }
                pill(L.t("lib.without_photo"), on: filter == 2) { filter = 2 }
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(ideas) { idea in card(idea) }
                }
                .padding(.vertical, 4)
            }
            HStack(spacing: 8) {
                Text(picked?.localizedPrompt ?? L.t("lib.hint"))
                    .font(.system(size: 11.5))
                    .foregroundColor(p.textMuted)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                pill(L.t("lib.close"), on: false) { dismiss() }
                pill(L.t("lib.use"), on: true) {
                    if let idea = picked { apply(idea) }
                }
                .disabled(picked == nil)
                .opacity(picked == nil ? 0.45 : 1)
            }
            .frame(minHeight: 44)
        }
        .padding(16)
        .frame(width: 820, height: 620)
        .background(p.card)
        .onAppear {
            moduleId = state.activeModuleId
            type = state.assetType
        }
    }

    private func apply(_ idea: PromptIdea) {
        if module.id != state.activeModuleId { state.selectModule(module.id) }
        state.assetType = type
        state.syncCustomDimensions()
        state.use(idea)
        state.screen = .studio
        dismiss()
    }

    private func card(_ idea: PromptIdea) -> some View {
        let on = picked?.id == idea.id
        return VStack(alignment: .leading, spacing: 4) {
            ZStack {
                p.mediaBg
                if let img = ImageCache.shared.image(at: PromptLibrary.thumbnailPath(for: module, idea: idea), maxPixelSize: 384) {
                    Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: module.manifest.symbol).font(.system(size: 26)).foregroundColor(p.textMuted.opacity(0.5))
                }
            }
            .frame(height: 140)
            .frame(maxWidth: .infinity)
            .clipped()
            Text(idea.localizedTitle).font(.system(size: 12, weight: .semibold)).foregroundColor(on ? p.onAccent : p.text).lineLimit(1).padding(.horizontal, 9)
            Text(idea.localizedDesc).font(.system(size: 11)).foregroundColor(on ? p.onAccent : p.textMuted).lineLimit(2, reservesSpace: true).padding(.horizontal, 9).padding(.bottom, 8)
        }
        .background(on ? p.accent : p.control)
        .clipShape(RoundedRectangle(cornerRadius: p.rControl, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { apply(idea) }
        .onTapGesture { picked = idea }
    }

    private func pill(_ title: String, on: Bool, wide: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: on ? .semibold : .medium))
                .foregroundColor(on ? p.onAccent : p.text)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(maxWidth: wide ? .infinity : nil)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(on ? p.accent : p.control))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// « Imiter une de mes créations » : choix par l'image.
struct LikeAssetButton: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    var verbStyle = false
    @State private var open = false

    var body: some View {
        let linked = state.likeAssetPath != nil
        Button {
            open = true
        } label: {
            Text(L.t(linked ? "like.linked" : (verbStyle ? "av.imitate" : "like.button")))
                .font(.system(size: verbStyle ? 13 : 11, weight: .medium, design: verbStyle ? .monospaced : .default))
                .foregroundColor(linked ? p.onAccent : (verbStyle ? p.text : p.textMuted))
                .lineLimit(1)
                .padding(.horizontal, verbStyle ? 0 : 9)
                .frame(width: verbStyle ? 120 : nil, height: verbStyle ? 32 : 22)
                .background(RoundedRectangle(cornerRadius: verbStyle ? p.rControl : 11).fill(linked ? p.accent : p.control))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $open, arrowEdge: .trailing) { chooser }
    }

    private var creations: [(batch: BatchRecord, path: String, preview: String)] {
        state.batches.prefix(12).compactMap { b in
            guard let v = b.variants.first(where: { $0.id == b.selectedVariantId }) ?? b.variants.first else { return nil }
            return (b, v.masterPath, v.previewPath)
        }
    }

    private var chooser: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L.t("like.title")).font(.system(size: 13, weight: .semibold))
            Text(L.t(creations.isEmpty ? "like.empty" : "like.help"))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !creations.isEmpty {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(96), spacing: 8), count: 4), spacing: 8) {
                        ForEach(creations, id: \.path) { c in
                            let on = state.likeAssetPath == c.path
                            Button {
                                state.likeAssetPath = c.path
                                open = false
                            } label: {
                                VStack(spacing: 3) {
                                    if let img = ImageCache.shared.image(at: c.preview, maxPixelSize: 192) ?? ImageCache.shared.image(at: c.path, maxPixelSize: 192) {
                                        Image(nsImage: img).resizable().aspectRatio(contentMode: .fit).frame(width: 88, height: 88)
                                    } else {
                                        Image(systemName: "photo").frame(width: 88, height: 88)
                                    }
                                    Text(c.batch.assetType.title).font(.system(size: 10.5)).lineLimit(1)
                                }
                                .padding(4)
                                .background(RoundedRectangle(cornerRadius: p.rSmall).fill(on ? p.accent.opacity(0.45) : p.control))
                                .help(c.batch.prompt)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 260)
            }
            if state.likeAssetPath != nil {
                Button(L.t("like.none")) {
                    state.likeAssetPath = nil
                    open = false
                }
            }
        }
        .padding(14)
        .frame(width: 436)
    }
}
