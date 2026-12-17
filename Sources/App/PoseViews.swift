import SwiftUI
import AppKit

/// Feuille « Planche de poses » : choix des poses, dessin par lots, refaire un lot raté.
struct PoseSheetView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @Environment(\.dismiss) private var dismiss

    @State private var selection = Set(PoseSheet.poses.prefix(8).map(\.id))
    @State private var results: [String: URL] = [:]
    @State private var working: Set<String> = []
    @State private var traits: String?
    @State private var round = 0
    @State private var error: String?

    private var variant: VariantRecord? {
        state.currentBatch?.variants.first { $0.id == state.selectedVariantId }
    }
    private var chosen: [PoseSheet.Pose] { PoseSheet.poses.filter { selection.contains($0.id) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.t("pose.title")).font(.system(size: 15, weight: .semibold)).foregroundColor(p.text)
            Text(L.t("pose.hint")).font(.system(size: 11.5)).foregroundColor(p.text.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(PoseSheet.poses) { pose in cell(pose) }
                }
            }
            if let error {
                Text(error).font(.system(size: 11)).foregroundColor(.red).lineLimit(3).textSelection(.enabled)
            }
            HStack(spacing: 8) {
                if !working.isEmpty {
                    ProgressView().controlSize(.small)
                    Text(L.t("pose.working", working.count)).font(.system(size: 11.5)).foregroundColor(p.text)
                }
                Spacer()
                Pill(title: L.t("pose.reveal"), on: false, p: p, enabled: !results.isEmpty) {
                    NSWorkspace.shared.activateFileViewerSelecting(Array(results.values))
                }
                Pill(title: L.t("lib.close"), on: false, p: p) { dismiss() }
                Pill(title: L.t("pose.draw", chosen.count), on: true, p: p, enabled: working.isEmpty && !chosen.isEmpty) {
                    draw(PoseSheet.lots(chosen))
                }
            }
        }
        .padding(16)
        .frame(width: 760, height: 620)
        .background(p.card)
        .onAppear(perform: load)
    }

    private func cell(_ pose: PoseSheet.Pose) -> some View {
        let on = selection.contains(pose.id)
        return VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.control)
                if working.contains(pose.id) {
                    ProgressView().controlSize(.small)
                } else if let url = results[pose.id], let img = ImageCache.shared.image(at: url.path, maxPixelSize: 360) {
                    Image(nsImage: img).resizable().scaledToFit().padding(6)
                        .id("\(pose.id)-\(round)")
                } else {
                    Image(systemName: "figure.stand").font(.system(size: 30)).foregroundColor(p.text.opacity(0.25))
                }
            }
            .frame(height: 150)
            HStack(spacing: 6) {
                Toggle(L.t("pose.\(pose.id)"), isOn: Binding(
                    get: { on },
                    set: { if $0 { selection.insert(pose.id) } else { selection.remove(pose.id) } }))
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11.5))
                Spacer(minLength: 0)
                if results[pose.id] != nil {
                    Button {
                        // Le lot d'origine est redessiné en entier : c'est ce qui garde le personnage
                        if let lot = PoseSheet.lots(chosen).first(where: { $0.contains(pose) }) { draw([lot]) }
                    } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.plain)
                    .help(L.t("pose.redo"))
                    .accessibilityLabel(L.t("pose.redo"))
                    .disabled(!working.isEmpty)
                }
            }
            .foregroundColor(p.text)
        }
    }

    private func load() {
        guard let v = variant else { return }
        let dir = PoseSheet.folder(for: v.masterPath)
        for pose in PoseSheet.poses {
            let url = dir.appendingPathComponent("\(pose.id).png")
            if FileManager.default.fileExists(atPath: url.path) { results[pose.id] = url }
        }
    }

    private func draw(_ lots: [[PoseSheet.Pose]]) {
        guard let v = variant, let batch = state.currentBatch else { return }
        let school = SchoolCatalog.school(batch.schoolId, in: state.baseModule)
        let style = [school?.clause, school?.figure].compactMap { $0 }.joined(separator: ", ")
        let reference = v.masterPath
        let dir = PoseSheet.folder(for: reference)
        let known = traits
        let seed = v.seed + round
        round += 1
        error = nil
        working = Set(lots.flatMap { $0 }.map(\.id))
        Task.detached(priority: .userInitiated) {
            var described = known ?? ""
            if known == nil, StyleLab.isAvailable(.local) {
                described = (try? StyleLab.describeSubject(image: reference, assetType: .sprite)) ?? ""
            }
            let text = described
            await MainActor.run { traits = text }
            for lot in lots {
                do {
                    let files = try PoseSheet.draw(lot, reference: reference, style: style, traits: text, seed: seed, into: dir)
                    await MainActor.run {
                        for f in files { results[f.deletingPathExtension().lastPathComponent] = f }
                        round += 1
                        working.subtract(lot.map(\.id))
                    }
                } catch {
                    await MainActor.run {
                        self.error = error.localizedDescription
                        working.subtract(lot.map(\.id))
                    }
                }
            }
        }
    }
}
