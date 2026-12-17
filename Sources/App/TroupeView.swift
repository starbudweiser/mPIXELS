import SwiftUI
import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Poses du personnage en cours : le dessin continue même si l'on change d'écran.
@MainActor
final class TroupeModel: ObservableObject {
    static let shared = TroupeModel()

    @Published var reference: String?
    @Published var poses: [String: URL] = [:]
    @Published var board: [String] = []
    @Published var working = false
    @Published var error: String?
    private var round = 0

    func load(_ path: String?) {
        guard path != reference else { return }
        reference = path
        board = []
        error = nil
        poses = [:]
        guard let path else { return }
        let dir = PoseSheet.folder(for: path)
        for pose in PoseSheet.poses {
            let url = dir.appendingPathComponent("\(pose.id).png")
            if FileManager.default.fileExists(atPath: url.path) { poses[pose.id] = url }
        }
    }

    func draw(style: String) {
        guard let path = reference, !working else { return }
        let dir = PoseSheet.folder(for: path)
        let seed = 5 + round
        round += 1
        working = true
        error = nil
        Task.detached(priority: .userInitiated) {
            let traits = StyleLab.isAvailable(.local) ? ((try? StyleLab.describeSubject(image: path, assetType: .sprite)) ?? "") : ""
            for lot in PoseSheet.lots(Array(PoseSheet.poses.prefix(8))) {
                do {
                    let files = try PoseSheet.draw(lot, reference: path, style: style, traits: traits, seed: seed, into: dir)
                    await MainActor.run {
                        let m = TroupeModel.shared
                        guard m.reference == path else { return }
                        for f in files { m.poses[f.deletingPathExtension().lastPathComponent] = f }
                    }
                } catch {
                    await MainActor.run {
                        // Erreur d'un ancien personnage : ne pas l'afficher sur le nouveau.
                        if TroupeModel.shared.reference == path { TroupeModel.shared.error = error.localizedDescription }
                    }
                }
            }
            await MainActor.run { TroupeModel.shared.working = false }
        }
    }

    /// Assemble la planche (une rangée de cases égales) et son découpage JSON, lisible par les moteurs de jeu.
    func export(to url: URL) throws {
        let images: [(String, CGImage)] = board.compactMap { id in
            guard let file = poses[id], let src = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
            return (id, img)
        }
        let fail = NSError(domain: "mPIXELS", code: 61, userInfo: [NSLocalizedDescriptionKey: "Export de la planche impossible."])
        guard let cellW = images.map({ $0.1.width }).max(), let cellH = images.map({ $0.1.height }).max(),
              let ctx = CGContext(data: nil, width: cellW * images.count, height: cellH, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw fail }
        var frames: [[String: Any]] = []
        for (i, (id, img)) in images.enumerated() {
            // Pieds alignés en bas de case, personnage centré : même point d'ancrage pour toutes les poses
            ctx.draw(img, in: CGRect(x: i * cellW + (cellW - img.width) / 2, y: 0, width: img.width, height: img.height))
            frames.append(["name": id, "x": i * cellW, "y": 0, "w": cellW, "h": cellH])
        }
        guard let out = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { throw fail }
        CGImageDestinationAddImage(dest, out, nil)
        guard CGImageDestinationFinalize(dest) else { throw fail }
        let meta: [String: Any] = ["image": url.lastPathComponent, "cell": ["w": cellW, "h": cellH], "frames": frames]
        try JSONSerialization.data(withJSONObject: meta, options: [.prettyPrinted, .sortedKeys])
            .write(to: url.deletingPathExtension().appendingPathExtension("json"))
    }
}

/// Écran « Troupe » : le personnage au centre, ses poses en orbite, la planche en bas.
struct TroupeView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @ObservedObject private var model = TroupeModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var angle: Double = 0
    @State private var dragStart: Double?

    private var character: String? {
        if let b = state.currentBatch, b.assetType == .portrait || b.assetType == .sprite,
           let v = b.variants.first(where: { $0.id == state.selectedVariantId }) ?? b.variants.first {
            return v.masterPath
        }
        return state.leisureSource(.portrait)
    }
    private var ready: [PoseSheet.Pose] { PoseSheet.poses.filter { model.poses[$0.id] != nil } }
    private var front: PoseSheet.Pose? {
        guard !ready.isEmpty else { return nil }
        let step = 2 * Double.pi / Double(ready.count)
        let i = Int((-angle / step).rounded()) % ready.count
        return ready[(i + ready.count) % ready.count]
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Motes(tint: p.accent, still: reduceMotion)
                Ellipse().fill(RadialGradient(colors: [p.accent.opacity(0.22), p.card.opacity(0.7), .clear], center: .center, startRadius: 0, endRadius: geo.size.width * 0.3))
                    .frame(width: geo.size.width * 0.6, height: geo.size.height * 0.36)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.56)
                stage(geo.size)
                VStack {
                    HStack(alignment: .top) {
                        preview
                        Spacer()
                    }
                    Spacer()
                    dock
                }
                .padding(18)
            }
        }
        .onAppear { model.load(character) }
        .onChange(of: character) { model.load(character) }
    }

    private func stage(_ size: CGSize) -> some View {
        let rx = min(size.width * 0.34, size.height * 0.62)
        let ry = min(size.height * 0.13, 100)
        return ZStack {
            ForEach(Array(ready.enumerated()), id: \.element.id) { i, pose in
                let a = angle + Double(i) * 2 * .pi / Double(ready.count)
                let z = cos(a)
                if z < 0.93, let img = Art.image(model.poses[pose.id]?.path) {
                    Button { turn(to: i) } label: {
                        Image(nsImage: img).resizable().scaledToFit().frame(width: 120, height: 170)
                    }
                    .buttonStyle(.plain).help(L.t("pose.\(pose.id)"))
                    .scaleEffect(0.5 + (z + 1) * 0.2)
                    .opacity(0.35 + (z + 1) * 0.3)
                    .shadow(color: .black.opacity(0.4), radius: 9, y: 9)
                    .position(x: size.width / 2 + CGFloat(sin(a)) * rx, y: size.height * 0.52 + CGFloat(z) * ry)
                    .zIndex(z)
                }
            }
            // Le personnage de premier plan
            VStack(spacing: 8) {
                if let pose = front, let img = Art.image(model.poses[pose.id]?.path) {
                    Button { model.board.append(pose.id) } label: {
                        Image(nsImage: img).resizable().scaledToFit().frame(height: size.height * 0.48)
                    }
                    .buttonStyle(.plain).help(L.t("lei.board.add"))
                    .id(pose.id).transition(.scale(scale: 0.92).combined(with: .opacity))
                    Text(L.t("pose.\(pose.id)")).font(.custom("Futura-Bold", size: 17)).foregroundColor(p.text)
                } else if let img = Art.image(character) {
                    Image(nsImage: img).resizable().scaledToFit().frame(height: size.height * 0.42)
                        .clipShape(RoundedRectangle(cornerRadius: 26))
                }
            }
            .shadow(color: .black.opacity(0.45), radius: 22, y: 18)
            .position(x: size.width / 2, y: size.height * 0.34)
            .zIndex(2)
            if ready.isEmpty { empty.position(x: size.width / 2, y: size.height * 0.64).zIndex(3) }
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 8)
            .onChanged { g in
                if dragStart == nil { dragStart = angle }
                angle = (dragStart ?? 0) + Double(g.translation.width) / 260
            }
            .onEnded { _ in
                dragStart = nil
                guard !ready.isEmpty else { return }
                let step = 2 * Double.pi / Double(ready.count)
                withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { angle = (angle / step).rounded() * step }
            })
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: front?.id)
    }

    private func turn(to i: Int) {
        let step = 2 * Double.pi / Double(ready.count)
        let base = -Double(i) * step
        withAnimation(.spring(response: 0.6, dampingFraction: 0.78)) {
            angle = base + ((angle - base) / (2 * .pi)).rounded() * 2 * .pi
        }
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Text(L.t(character == nil ? "lei.troupe.none" : "lei.troupe.empty"))
                .font(.system(size: 12.5)).foregroundColor(p.text.opacity(0.84)).multilineTextAlignment(.center).frame(maxWidth: 360)
            if character != nil { drawButton }
        }
    }

    private var drawButton: some View {
        Button {
            let school = state.activeSchool
            model.draw(style: [school?.clause, school?.figure].compactMap { $0 }.joined(separator: ", "))
        } label: {
            HStack(spacing: 8) {
                if model.working { ProgressView().controlSize(.small) }
                Text(L.t(model.working ? "lei.troupe.drawing" : ready.isEmpty ? "lei.troupe.draw" : "pose.redo"))
                    .font(.system(size: 12.5, weight: .bold))
            }
            .foregroundColor(Color(hex: 0x17130F))
            .padding(.horizontal, 18).frame(height: 36)
            .background(Capsule().fill(p.accent))
        }
        .buttonStyle(.plain).disabled(model.working)
    }

    @ViewBuilder private var preview: some View {
        let cycle = ["walk", "run"].compactMap { model.poses[$0]?.path }
        if cycle.count == 2 {
            VStack(spacing: 4) {
                TimelineView(.periodic(from: .now, by: 0.38)) { tl in
                    let k = Int(tl.date.timeIntervalSinceReferenceDate / 0.38) % 2
                    if let img = Art.image(cycle[reduceMotion ? 0 : k]) {
                        Image(nsImage: img).resizable().scaledToFit().frame(width: 110, height: 130)
                    }
                }
                Text(L.t("lei.preview")).font(.system(size: 11)).foregroundColor(p.text.opacity(0.84))
            }
            .padding(10)
            .background(UnevenRoundedRectangle(topLeadingRadius: 65, bottomLeadingRadius: 24, bottomTrailingRadius: 24, topTrailingRadius: 65).fill(p.card))
        }
    }

    private var dock: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let error = model.error {
                Text(error).font(.system(size: 11)).foregroundColor(.red).lineLimit(2).textSelection(.enabled)
            }
            HStack(alignment: .bottom, spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        if model.board.isEmpty {
                            Text(L.t("lei.board.hint")).font(.system(size: 12)).foregroundColor(p.text.opacity(0.84)).padding(.leading, 8)
                        }
                        ForEach(Array(model.board.enumerated()), id: \.offset) { i, id in
                            if let img = Art.image(model.poses[id]?.path) {
                                Button { model.board.remove(at: i) } label: {
                                    Image(nsImage: img).resizable().scaledToFit().frame(width: 62, height: 80)
                                        .padding(4).background(RoundedRectangle(cornerRadius: 16).fill(p.control))
                                }
                                .buttonStyle(.plain).help(L.t("lei.board.remove"))
                                .transition(.move(edge: .top).combined(with: .scale))
                            }
                        }
                    }
                    .padding(10)
                    .animation(.spring(response: 0.4, dampingFraction: 0.65), value: model.board)
                }
                .frame(height: 108)
                .background(RoundedRectangle(cornerRadius: 26).fill(p.card))
                if !ready.isEmpty { drawButton }
                port("square.and.arrow.up", L.t("lei.export"), enabled: !model.board.isEmpty, action: export)
                port("folder", L.t("lei.reveal"), enabled: !ready.isEmpty) {
                    NSWorkspace.shared.activateFileViewerSelecting(Array(model.poses.values))
                }
            }
        }
    }

    private func port(_ icon: String, _ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundColor(p.accent)
                Text(label).font(.system(size: 11.5, weight: .bold)).foregroundColor(p.text).multilineTextAlignment(.center)
            }
            .frame(width: 96, height: 108)
            .background(UnevenRoundedRectangle(topLeadingRadius: 48, bottomLeadingRadius: 24, bottomTrailingRadius: 24, topTrailingRadius: 48).fill(p.control))
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain).disabled(!enabled)
    }

    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "planche.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try model.export(to: url)
            state.flashStatus(L.t("lei.exported"))
        } catch {
            state.flashStatus(error.localizedDescription, isError: true)
        }
    }
}
