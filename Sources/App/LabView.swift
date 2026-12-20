import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class LabModel: ObservableObject {
    static let shared = LabModel()
    @Published var subject: String?
    @Published var examples: [String] = []
    @Published var style = ""
    @Published var name = ""
    @Published var result: String?
    @Published var busy: String?
    @Published var message = ""

    init() {
        // Arguments de capture : --lab-subject, --lab-example, --lab-result, --lab-style, --lab-name
        let a = CommandLine.arguments
        func value(_ key: String) -> String? {
            a.firstIndex(of: key).flatMap { $0 + 1 < a.count ? a[$0 + 1] : nil }
        }
        subject = value("--lab-subject")
        examples = value("--lab-example").map { [$0] } ?? []
        result = value("--lab-result")
        style = value("--lab-style") ?? ""
        name = value("--lab-name") ?? ""
    }

    func read(_ reader: StyleLab.Reader) {
        let images = examples
        work("lab.reading", { try StyleLab.readStyle(images: images, reader: reader) }) { self.style = $0 }
    }

    func tryIt() {
        let style = style, subject = subject
        work("lab.trying", { try StyleLab.tryStyle(style, subject: subject) }) { self.result = $0 }
    }

    private func work(_ label: String, _ job: @escaping @Sendable () throws -> String, done: @escaping (String) -> Void) {
        busy = label
        message = ""
        Task.detached {
            let outcome = Result { try job() }
            await MainActor.run {
                switch outcome {
                case .success(let s): done(s)
                case .failure(let e):
                    self.message = e.localizedDescription
                    AppLog.write("LAB_ERROR: \(e.localizedDescription)")
                }
                self.busy = nil
            }
        }
    }
}

struct LabView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @ObservedObject private var lab = LabModel.shared
    @AppStorage("labReader") private var readerRaw = StyleLab.Reader.local.rawValue

    private var reader: StyleLab.Reader { StyleLab.Reader(rawValue: readerRaw) ?? .local }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L.t("lab.title")).font(.system(size: 16, weight: .semibold)).foregroundColor(p.text)
            Text(L.t("lab.help")).font(.system(size: 12)).foregroundColor(p.textMuted)
            HStack(alignment: .top, spacing: 12) {
                zone(L.t("lab.subject"), paths: lab.subject.map { [$0] } ?? [], placeholder: L.t("lab.subject.empty")) { urls in
                    lab.subject = urls.first?.path
                    lab.result = nil
                } clear: { lab.subject = nil }
                zone(L.t("lab.examples"), paths: lab.examples, placeholder: L.t("lab.examples.empty")) { urls in
                    let all = lab.examples + urls.map(\.path).filter { !lab.examples.contains($0) }
                    lab.examples = Array(all.prefix(StyleLab.maxExamples))
                    lab.message = all.count > StyleLab.maxExamples ? L.t("lab.examples.max") : ""
                } clear: { lab.examples = [] }
                zone(L.t("lab.result"), paths: lab.result.map { [$0] } ?? [], placeholder: L.t("lab.result.empty"), add: nil, clear: nil)
            }
            .frame(minHeight: 200, maxHeight: .infinity)

            HStack(spacing: 8) {
                Text(L.t("lab.reader")).font(.system(size: 12)).foregroundColor(p.textMuted)
                ForEach(StyleLab.Reader.allCases) { r in
                    button(L.t("lab.reader.\(r.rawValue)"), on: reader == r, enabled: StyleLab.isAvailable(r)) { readerRaw = r.rawValue }
                }
                Spacer()
                button(L.t("lab.read"), on: false, enabled: !lab.examples.isEmpty && StyleLab.isAvailable(reader)) { lab.read(reader) }
            }
            Text(L.t("lab.style")).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text)
            TextEditor(text: $lab.style)
                .font(.system(size: 12.5))
                .foregroundColor(p.text)
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(height: 74)
                .background(RoundedRectangle(cornerRadius: p.rField).fill(p.fieldBg))

            HStack(spacing: 8) {
                if let busy = lab.busy {
                    ProgressView().controlSize(.small)
                    Text(L.t(busy)).font(.system(size: 12)).foregroundColor(p.accentText)
                } else {
                    Text(lab.message).font(.system(size: 12)).foregroundColor(p.textMuted).lineLimit(2)
                }
                Spacer()
                TextField(L.t("lab.name"), text: $lab.name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .foregroundColor(p.text)
                    .padding(.horizontal, 10)
                    .frame(width: 190, height: 28)
                    .background(RoundedRectangle(cornerRadius: p.rSmall).fill(p.fieldBg))
                button(L.t("lab.try"), on: false, enabled: !lab.style.isEmpty) { lab.tryIt() }
                button(L.t("lab.save"), on: true, enabled: !lab.style.isEmpty && !lab.name.trimmingCharacters(in: .whitespaces).isEmpty) { save() }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).fill(p.card))
        .padding(14)
    }

    private func save() {
        do {
            let id = try StyleLab.saveModule(name: lab.name.trimmingCharacters(in: .whitespaces), style: lab.style, examples: lab.examples)
            state.modules = ModuleRegistry.shared.modules
            state.selectModule(id)
            state.flashStatus(L.t("lab.saved", lab.name))
            state.screen = .studio
        } catch {
            lab.message = error.localizedDescription
        }
    }

    private func pick(multiple: Bool, _ done: ([URL]) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = multiple
        if panel.runModal() == .OK { done(panel.urls) }
    }

    private func zone(_ title: String, paths: [String], placeholder: String, add: (([URL]) -> Void)?, clear: (() -> Void)?) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundColor(p.text).lineLimit(1)
                Spacer()
                if let clear, !paths.isEmpty {
                    Button(action: clear) { Image(systemName: "xmark.circle.fill").foregroundColor(p.textMuted) }.buttonStyle(.plain)
                        .accessibilityLabel(L.t("ui.remove"))
                        .help(L.t("ui.remove"))
                }
            }
            .frame(height: 18)
            ZStack {
                RoundedRectangle(cornerRadius: p.rControl).fill(p.mediaBg)
                if paths.isEmpty {
                    Text(placeholder).font(.system(size: 12)).foregroundColor(p.textMuted).multilineTextAlignment(.center).padding(12)
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: paths.count > 4 ? 3 : (paths.count > 1 ? 2 : 1))) {
                        ForEach(paths, id: \.self) { path in
                            if let img = ImageCache.shared.image(at: path, maxPixelSize: 768) {
                                Image(nsImage: img).resizable().aspectRatio(contentMode: .fit)
                                    .frame(maxHeight: paths.count > 6 ? 60 : (paths.count > 2 ? 110 : 240))
                            }
                        }
                    }
                    .padding(8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                if let add { pick(multiple: title == L.t("lab.examples"), add) }
            }
            .dropDestination(for: URL.self) { urls, _ in
                guard let add else { return false }
                let images = urls.filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .image) == true }
                guard !images.isEmpty else { return false }
                add(images)
                return true
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: p.rControl).fill(p.subCard))
    }

    private func button(_ title: String, on: Bool, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: on ? .semibold : .medium))
                .foregroundColor(on ? p.onAccent : p.text)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: p.rControl).fill(on ? p.accent : p.control))
        }
        .buttonStyle(.plain)
        .disabled(!enabled || lab.busy != nil)
        .opacity(!enabled || lab.busy != nil ? 0.45 : 1)
    }
}
