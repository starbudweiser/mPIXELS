import SwiftUI

struct SchoolChoice: Hashable {
    var moduleId: String
    var schoolId: String
}

/// Pastille de choix commune aux écrans des écoles.
struct Pill: View {
    let title: String
    let on: Bool
    let p: ThemePalette
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: on ? .semibold : .medium))
                .foregroundColor(on ? p.onAccent : p.text)
                .lineLimit(1)
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(on ? p.accent : p.control))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }
}

struct SchoolThumb: View {
    let module: LoadedRenderModule
    let school: ArtSchool
    let p: ThemePalette

    var body: some View {
        ZStack {
            p.mediaBg
            if let img = ImageCache.shared.image(at: SchoolCatalog.thumbnailPath(for: module, school: school), maxPixelSize: 384) {
                Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
            } else {
                Image(systemName: module.manifest.symbol).font(.system(size: 22)).foregroundColor(p.textMuted.opacity(0.5))
            }
        }
        .clipped()
    }
}

/// Mur des styles : toutes les écoles, filtrées par module puis par famille.
struct SchoolWall: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @Binding var selected: SchoolChoice?
    var columns = 6
    var onOpen: (SchoolChoice) -> Void = { _ in }

    @State private var moduleFilter = ""
    @State private var family = ""

    private var entries: [(module: LoadedRenderModule, school: ArtSchool)] {
        state.modules
            .filter { moduleFilter.isEmpty || $0.id == moduleFilter }
            .flatMap { m in SchoolCatalog.schools(for: m).map { (m, $0) } }
            .filter { family.isEmpty || $0.1.localizedFamily == family }
    }

    private var families: [String] {
        guard let m = state.modules.first(where: { $0.id == moduleFilter }) else { return [] }
        var seen: [String] = []
        for s in SchoolCatalog.schools(for: m) where !seen.contains(s.localizedFamily) { seen.append(s.localizedFamily) }
        return seen
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Pill(title: L.t("lib.all"), on: moduleFilter.isEmpty, p: p) { moduleFilter = ""; family = "" }
                    ForEach(state.modules.filter { !SchoolCatalog.schools(for: $0).isEmpty }) { m in
                        Pill(title: m.shortName, on: moduleFilter == m.id, p: p) { moduleFilter = m.id; family = "" }
                    }
                }
            }
            if !families.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Pill(title: L.t("school.all_families"), on: family.isEmpty, p: p) { family = "" }
                        ForEach(families, id: \.self) { f in
                            Pill(title: f, on: family == f, p: p) { family = f }
                        }
                    }
                }
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
                    ForEach(entries, id: \.school.id) { e in tile(e.module, e.school) }
                }
            }
        }
    }

    private func tile(_ module: LoadedRenderModule, _ school: ArtSchool) -> some View {
        let choice = SchoolChoice(moduleId: module.id, schoolId: school.id)
        let on = selected == choice
        return VStack(spacing: 0) {
            SchoolThumb(module: module, school: school, p: p)
                .aspectRatio(1, contentMode: .fit)
            Text(school.localizedName)
                .font(.system(size: 11, weight: on ? .semibold : .regular))
                .foregroundColor(on ? p.onAccent : p.text)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 5)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity)
                .background(on ? p.accent : p.control)
        }
        .clipShape(RoundedRectangle(cornerRadius: p.rControl, style: .continuous))
        .contentShape(Rectangle())
        .help("\(school.localizedDesc)\n\(school.refs) · \(school.years)")
        .onTapGesture(count: 2) { selected = choice; onOpen(choice) }
        .onTapGesture { selected = choice }
    }
}

/// Fiche de l'école sélectionnée.
struct SchoolCaption: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    let choice: SchoolChoice?

    var body: some View {
        if let choice, let m = state.modules.first(where: { $0.id == choice.moduleId }),
           let s = SchoolCatalog.school(choice.schoolId, in: m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.localizedName).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
                Text(s.localizedDesc).font(.system(size: 11.5)).foregroundColor(p.textMuted).lineLimit(1)
                Text("\(s.refs) · \(s.years)").font(.system(size: 11)).foregroundColor(p.textMuted).lineLimit(1)
            }
        } else {
            Text(L.t("school.hint")).font(.system(size: 11.5)).foregroundColor(p.textMuted)
        }
    }
}

struct SchoolPickerSheet: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @Environment(\.dismiss) private var dismiss
    @State private var selected: SchoolChoice?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L.t("school.title")).font(.system(size: 15, weight: .semibold)).foregroundColor(p.text)
            SchoolWall(state: state, p: p, selected: $selected) { apply($0) }
            HStack(spacing: 8) {
                SchoolCaption(state: state, p: p, choice: selected)
                Spacer()
                Pill(title: L.t("school.none"), on: false, p: p) { state.setSchool(nil); dismiss() }
                Pill(title: L.t("lib.close"), on: false, p: p) { dismiss() }
                Pill(title: L.t("school.use"), on: true, p: p, enabled: selected != nil) {
                    if let c = selected { apply(c) }
                }
            }
            .frame(minHeight: 50)
        }
        .padding(16)
        .frame(width: 900, height: 650)
        .background(p.card)
    }

    private func apply(_ c: SchoolChoice) {
        state.choose(c)
        dismiss()
    }
}

/// Bouton « École » de la colonne de l'atelier.
struct SchoolButton: View {
    @ObservedObject var state: AppState
    let p: ThemePalette

    var body: some View {
        let school = state.activeSchool
        Button {
            state.showSchoolPicker = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "paintpalette").font(.system(size: 11))
                Text(L.t("school.label", school?.localizedName ?? L.t("school.base")))
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold))
            }
            .foregroundColor(school == nil ? p.text : p.onAccent)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(school == nil ? p.control : p.accent))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
