import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Images réduites gardées en mémoire, avec leur teinte dominante (elle colore l'interface).
@MainActor
enum Art {
    private static var tints: [String: Color] = [:]

    /// Passe par le cache borné (clé chemin + date de modification) : une image réécrite au même
    /// chemin (filtre, finalisation HD, pose refaite) est bien relue, et la mémoire reste plafonnée.
    static func image(_ path: String?) -> NSImage? {
        guard let path else { return nil }
        return ImageCache.shared.image(at: path, maxPixelSize: 1400)
    }

    static func tint(_ path: String?, fallback: Color) -> Color {
        guard let path else { return fallback }
        let mtime = ((try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let key = "\(path)|\(Int(mtime))"
        if let c = tints[key] { return c }
        guard let cg = image(path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return fallback }
        var px = [UInt8](repeating: 0, count: 32 * 32 * 4)
        let ok = px.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 128,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 32, height: 32))
            return true
        }
        guard ok else { return fallback }
        var bins = [Double](repeating: 0, count: 12)
        for i in stride(from: 0, to: px.count, by: 4) {
            let c = NSColor(deviceRed: CGFloat(px[i]) / 255, green: CGFloat(px[i + 1]) / 255, blue: CGFloat(px[i + 2]) / 255, alpha: 1)
            bins[min(11, Int(c.hueComponent * 12))] += Double(c.saturationComponent * c.brightnessComponent)
        }
        let best = bins.indices.max { bins[$0] < bins[$1] } ?? 0
        let color = Color(hue: (Double(best) + 0.5) / 12, saturation: 0.42, brightness: 0.93)
        tints[key] = color
        return color
    }
}

/// Arche : demi-cercle en haut, coins arrondis en bas.
struct ArchShape: Shape {
    func path(in r: CGRect) -> Path {
        let top = r.width / 2, foot: CGFloat = 34
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + top))
        p.addArc(center: CGPoint(x: r.midX, y: r.minY + top), radius: top, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - foot))
        p.addQuadCurve(to: CGPoint(x: r.maxX - foot, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + foot, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - foot), control: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Bascule dessinée : une pastille qui glisse sous le choix.
struct SlidingSwitch: View {
    let titles: [String]
    let index: Int
    let tint: Color
    let p: ThemePalette
    var width: CGFloat = 104
    let pick: (Int) -> Void

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(tint).frame(width: width, height: 24)
                .offset(x: CGFloat(index) * width)
                .animation(.spring(response: 0.42, dampingFraction: 0.7), value: index)
            HStack(spacing: 0) {
                ForEach(titles.indices, id: \.self) { i in
                    Button { pick(i) } label: {
                        Text(titles[i]).font(.system(size: 12, weight: .bold))
                            .foregroundColor(i == index ? Color(hex: 0x17130F) : p.text)
                            .frame(width: width, height: 24).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 24)
        .padding(3)
        .background(Capsule().fill(p.card))
    }
}

/// Poussières de lumière, lentes et discrètes (aucun clignotement).
struct Motes: View {
    let tint: Color
    let still: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: still)) { tl in
            Canvas { ctx, size in
                guard size.height > 1 else { return }
                let t = tl.date.timeIntervalSinceReferenceDate
                for i in 0..<34 {
                    let seed = Double(i)
                    let x = (seed * 0.6180339).truncatingRemainder(dividingBy: 1) * size.width + sin(t * 0.12 + seed) * 18
                    let rise = (t * (4 + seed.truncatingRemainder(dividingBy: 5)) + seed * 71).truncatingRemainder(dividingBy: size.height)
                    let d = 1.5 + seed.truncatingRemainder(dividingBy: 3)
                    let fade = sin(.pi * rise / size.height)
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: size.height - rise, width: d, height: d)), with: .color(tint.opacity(0.30 * fade)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Gerbe d'étincelles quand la forge est relâchée.
private struct Sparks: View {
    let start: Date?
    let tint: Color

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { tl in
            Canvas { ctx, size in
                guard let start else { return }
                let t = tl.date.timeIntervalSince(start)
                guard t >= 0, t < 0.9 else { return }
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                for i in 0..<26 {
                    let a = Double(i) / 26 * 2 * .pi + Double(i % 3) * 0.13
                    let r = 74 + (1 - pow(1 - t / 0.9, 3)) * (46 + Double(i % 5) * 13)
                    let d = 5 * (1 - t / 0.9) + 1
                    let pt = CGRect(x: c.x + cos(a) * r - d / 2, y: c.y + sin(a) * r - d / 2, width: d, height: d)
                    ctx.fill(Path(ellipseIn: pt), with: .color(tint.opacity(1 - t / 0.9)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Molette et pavé tactile au-dessus de la roue.
private struct ScrollCatcher: NSViewRepresentable {
    let onScroll: (CGFloat) -> Void
    let onEnd: () -> Void

    final class V: NSView {
        var onScroll: ((CGFloat) -> Void)?
        var onEnd: (() -> Void)?
        private var monitor: Any?
        private var pending: DispatchWorkItem?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
                guard let self, e.window === self.window, self.bounds.contains(self.convert(e.locationInWindow, from: nil)) else { return e }
                let d = abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY) ? e.scrollingDeltaX : e.scrollingDeltaY
                self.onScroll?(d * (e.hasPreciseScrollingDeltas ? 1 : 12))
                self.pending?.cancel()
                let work = DispatchWorkItem { [weak self] in self?.onEnd?() }
                self.pending = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
                return nil
            }
        }
    }

    func makeNSView(context: Context) -> V { let v = V(); v.onScroll = onScroll; v.onEnd = onEnd; return v }
    func updateNSView(_ v: V, context: Context) { v.onScroll = onScroll; v.onEnd = onEnd }
}

// MARK: - Interface « Leisure »

struct LeisureView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @State private var tab = CommandLine.arguments.contains("--troupe") ? 1 : 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            SlidingSwitch(titles: [L.t("lei.prism"), L.t("lei.troupe")], index: tab, tint: tint, p: p) { tab = $0 }
                .padding(.top, 8)
            if tab == 0 {
                PrismView(state: state, p: p)
            } else {
                TroupeView(state: state, p: p)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Un seul fond pour les deux écrans, bascule comprise
        .background(WobblyRings(tint: tint, dark: p.isDark, still: reduceMotion))
        .clipped()
    }

    private var tint: Color {
        Art.tint(state.activeSchool.map { SchoolCatalog.thumbnailPath(for: state.baseModule, school: $0, type: state.assetType) }, fallback: p.accent)
    }
}

struct PrismView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pos: Double = 0
    @State private var dragStart: Double?
    @State private var cut: CGFloat = 0.18
    @State private var holdStart: Date?
    @State private var burst: Date?
    @State private var sweep: CGFloat = -1
    @State private var hover: CGPoint = .zero
    @FocusState private var wheelFocus: Bool

    private var schools: [ArtSchool] { SchoolCatalog.schools(for: state.baseModule) }
    private var index: Int { min(max(Int(pos.rounded()), 0), max(schools.count - 1, 0)) }
    private var school: ArtSchool? { schools.indices.contains(index) ? schools[index] : nil }
    private func thumb(_ s: ArtSchool) -> String { SchoolCatalog.thumbnailPath(for: state.baseModule, school: s, type: state.assetType) }
    private var tint: Color { Art.tint(school.map(thumb), fallback: p.accent) }
    private var source: String? { state.leisureSource(state.assetType) }

    /// Dernier résultat obtenu avec ce style et ce sujet.
    private var result: VariantRecord? {
        guard let b = state.currentBatch, b.moduleId == state.activeModuleId, b.schoolId == school?.id, b.assetType == state.assetType else { return nil }
        return b.variants.first { $0.id == state.selectedVariantId } ?? b.variants.first
    }

    var body: some View {
        GeometryReader { geo in
            let archH = max(240, geo.size.height * 0.54)
            let archW = min(archH * 0.82, geo.size.width * 0.44)
            ZStack(alignment: .top) {
                Motes(tint: tint, still: reduceMotion)

                VStack(spacing: 0) {
                    HStack(alignment: .center, spacing: 34) {
                        pebbles.frame(width: 150)
                        arch(width: archW, height: archH)
                        forge.frame(width: 190)
                    }
                    .padding(.top, 6)
                    title
                    wheel(width: geo.size.width).padding(.top, 14)
                }
            }
            .overlay(alignment: .topTrailing) { tray.padding(.top, 6).padding(.trailing, 18) }
        }
        .onAppear(perform: syncWheel)
        .onChange(of: state.activeModuleId) { syncWheel() }
        .onChange(of: index) {
            if let s = school, state.schoolByModule[state.activeModuleId] != s.id { state.setSchool(s.id) }
            guard !reduceMotion else { return }
            sweep = -1
            withAnimation(.easeOut(duration: 0.75)) { sweep = 1.4 }
        }
    }

    private func syncWheel() {
        pos = Double(schools.firstIndex { $0.id == state.schoolByModule[state.activeModuleId] } ?? 0)
        if let s = school, state.schoolByModule[state.activeModuleId] != s.id { state.setSchool(s.id) }
    }

    private func go(_ i: Int) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) { pos = Double(min(max(i, 0), max(schools.count - 1, 0))) }
    }

    // MARK: Galets de sujet

    private var pebbles: some View {
        VStack(spacing: 16) {
            ForEach([AssetType.portrait, .object, .decor], id: \.self) { type in
                let on = state.assetType == type
                Button { state.assetType = type; cut = 0.18 } label: {
                    ZStack(alignment: .bottom) {
                        if let img = Art.image(state.leisureSource(type)) {
                            Image(nsImage: img).resizable().scaledToFill().frame(width: 80, height: 80).clipShape(Circle())
                        } else {
                            Circle().fill(p.control).frame(width: 80, height: 80)
                                .overlay(Image(systemName: type == .portrait ? "person.fill" : type == .object ? "shippingbox.fill" : "mountain.2.fill")
                                    .font(.system(size: 24)).foregroundColor(p.text.opacity(0.84)).offset(y: -6))
                        }
                        Text(L.t("lei.sub.\(type.rawValue)")).font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(.white).padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Capsule().fill(Color.black.opacity(0.62))).padding(.bottom, 5)
                    }
                    .padding(on ? 6 : 0)
                    .background(Circle().fill(on ? tint : .clear))
                    .scaleEffect(on ? 1.08 : 1)
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: on)
                }
                .buttonStyle(.plain)
            }
            Button(action: pickSource) {
                Image(systemName: source == nil ? "plus" : "arrow.triangle.2.circlepath")
                    .font(.system(size: 18, weight: .semibold)).foregroundColor(p.text.opacity(0.84))
                    .frame(width: 50, height: 50).background(Circle().fill(p.card))
            }
            .buttonStyle(.plain).help(L.t("lei.add"))
            if source != nil {
                Button(L.t("lei.remove")) { state.setLeisureSource(nil, for: state.assetType) }
                    .buttonStyle(.plain).font(.system(size: 11)).foregroundColor(p.text.opacity(0.84))
            }
        }
    }

    private func pickSource() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url { use(url) }
    }

    private func use(_ url: URL) {
        state.setLeisureSource(url.path, for: state.assetType)
        cut = 0.5
    }

    // MARK: Arche

    private func arch(width: CGFloat, height: CGFloat) -> some View {
        let after = result?.previewPath ?? school.map(thumb)
        return ZStack(alignment: .leading) {
            p.card
            if let img = Art.image(after) {
                Image(nsImage: img).resizable().scaledToFill().frame(width: width, height: height).clipped()
                    .id(after).transition(.opacity)
            }
            // La lame : à gauche l'image d'origine, à droite le style
            if let img = Art.image(source) {
                Image(nsImage: img).resizable().scaledToFill().frame(width: width, height: height).clipped()
                    .mask(alignment: .leading) { Rectangle().frame(width: width * cut) }
                if cut > 0.012 {
                    Rectangle().fill(Color.white).frame(width: 2.5).shadow(color: tint, radius: 9).offset(x: width * cut - 1)
                }
                Capsule().fill(Color.white).frame(width: 46, height: 26)
                    .overlay(Text("‹ ›").font(.system(size: 13, weight: .bold)).foregroundColor(.black))
                    .offset(x: min(max(width * cut - 23, 6), width - 52), y: height / 2 - 34)
            }
            // Reflet qui balaie l'arche à chaque changement de style
            LinearGradient(colors: [.clear, .white.opacity(0.28), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: width * 0.45).rotationEffect(.degrees(18)).scaleEffect(y: 1.4)
                .offset(x: width * sweep).allowsHitTesting(false)
            if state.isGenerating {
                Color.black.opacity(0.45)
                VStack(spacing: 10) {
                    ProgressView().controlSize(.large)
                    Text("\(state.progressCurrent)/\(state.progressTotal)").font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                }
                .frame(width: width)
            }
        }
        .frame(width: width, height: height)
        .clipShape(ArchShape())
        .overlay(
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion)) { tl in
                let a = (tl.date.timeIntervalSinceReferenceDate * 14).truncatingRemainder(dividingBy: 360)
                ArchShape().stroke(AngularGradient(colors: [tint, .white.opacity(0.7), Color(hex: 0x8FD8FF), Color(hex: 0xC9A8FF), tint],
                                                   center: .center, angle: .degrees(a)), lineWidth: 2.2).opacity(0.75)
            }
            .allowsHitTesting(false)
        )
        .shadow(color: tint.opacity(0.35), radius: 34, y: 16)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(hover.x) * 4), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : Double(-hover.y) * 3), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
        .contentShape(ArchShape())
        .onContinuousHover { phase in
            withAnimation(.easeOut(duration: 0.35)) {
                if case .active(let pt) = phase { hover = CGPoint(x: pt.x / width - 0.5, y: pt.y / height - 0.5) } else { hover = .zero }
            }
        }
        .gesture(DragGesture(minimumDistance: 0).onChanged { cut = min(max($0.location.x / width, 0), 1) })
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            _ = providers.first?.loadObject(ofClass: URL.self) { url, _ in
                // Seules les images sont acceptées (un PDF ou un dossier laisserait un sujet vide).
                if let url, UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true {
                    Task { @MainActor in use(url) }
                }
            }
            return true
        }
        .animation(.easeInOut(duration: 0.25), value: after)
    }

    // MARK: Titre, module et description

    private var title: some View {
        VStack(spacing: 3) {
            Text(school?.localizedName ?? "—").font(.custom("Futura-Bold", size: 24)).foregroundColor(p.text).lineLimit(1)
            Text(school.map { "\($0.localizedFamily) · \($0.years) · \(L.t("lei.count", index + 1, schools.count))" } ?? "")
                .font(.system(size: 11.5)).foregroundColor(p.text.opacity(0.84)).lineLimit(1)
            HStack(spacing: 8) {
                Menu {
                    ForEach(state.modules) { m in
                        if !SchoolCatalog.schools(for: m).isEmpty { Button(m.name) { state.selectModule(m.id) } }
                    }
                } label: {
                    Text(state.baseModule.name).font(.system(size: 11.5, weight: .bold)).foregroundColor(p.text)
                        .padding(.horizontal, 12).frame(height: 28).background(Capsule().fill(p.control))
                }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
                TextField(L.t("lei.describe"), text: $state.promptText)
                    .textFieldStyle(.plain).font(.system(size: 12))
                    .padding(.horizontal, 14).frame(width: 340, height: 28)
                    .background(Capsule().fill(p.card))
            }
            .padding(.top, 4)
        }
        .padding(.top, 8)
    }

    // MARK: Roue des styles

    private func wheel(width: CGFloat) -> some View {
        let radius = max(width * 0.62, 620)
        let step = min(0.19, 150 / radius + 0.02)
        return GeometryReader { geo in
            let size = min(104, max(62, geo.size.height * 0.52))
            ZStack {
                ForEach(Array(schools.enumerated()), id: \.element.id) { i, s in
                    let d = Double(i) - pos
                    if abs(d) * Double(step) < 1.1 {
                        let a = d * Double(step)
                        let near = max(0, 1 - abs(d))
                        let on = i == index
                        Button { wheelFocus = true; go(i) } label: {
                            Group {
                                if let img = Art.image(thumb(s)) { Image(nsImage: img).resizable().scaledToFill() } else { p.control }
                            }
                            .frame(width: size, height: size)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            .padding(on ? 5 : 0)
                            .background(RoundedRectangle(cornerRadius: 30, style: .continuous).fill(on ? tint : .clear))
                        }
                        .buttonStyle(.plain)
                        .help(s.localizedName)
                        .scaleEffect(1 + near * 0.24)
                        .rotationEffect(.radians(a * 0.45))
                        .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                        .position(x: geo.size.width / 2 + CGFloat(sin(a)) * radius + CGFloat(max(-1, min(1, d))) * 22,
                                  y: size * 0.68 + 10 + CGFloat(1 - cos(a)) * radius * 0.55)
                        .zIndex(100 - abs(d))
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 6)
                .onChanged { g in
                    if dragStart == nil { dragStart = pos }
                    pos = min(max((dragStart ?? 0) - Double(g.translation.width) / 110, 0), Double(max(schools.count - 1, 0)))
                }
                .onEnded { _ in dragStart = nil; go(index) })
            .background(ScrollCatcher(onScroll: { delta in
                pos = min(max(pos - Double(delta) / 90, 0), Double(max(schools.count - 1, 0)))
            }, onEnd: { go(index) }))
        }
        .focusable()
        .focusEffectDisabled()
        .focused($wheelFocus)
        .onKeyPress(.leftArrow) { go(index - 1); return .handled }
        .onKeyPress(.rightArrow) { go(index + 1); return .handled }
        .clipped()
    }

    // MARK: Forge

    private static func count(_ held: TimeInterval) -> Int {
        held >= 1.5 ? 4 : held > 0.9 ? 3 : held > 0.45 ? 2 : 1
    }

    private var forge: some View {
        VStack(spacing: 14) {
            TimelineView(.animation(paused: holdStart == nil)) { tl in
                let held = holdStart.map { max(0, tl.date.timeIntervalSince($0)) }
                let n = held.map { Self.count($0) } ?? 0
                VStack(spacing: 14) {
                    ZStack {
                        Circle().fill(p.control)
                        Circle().trim(from: 0, to: CGFloat(min(1, (held ?? 0) / 1.5)))
                            .stroke(tint, style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90)).padding(5)
                        Circle().fill(RadialGradient(colors: [tint.opacity(0.22), .clear], center: .top, startRadius: 0, endRadius: 140))
                            .background(Circle().fill(p.card)).padding(11)
                        VStack(spacing: 2) {
                            Text(L.t(state.isGenerating ? "lei.forging" : "lei.forge")).font(.custom("Futura-Bold", size: 20)).foregroundColor(p.text)
                            Text(L.t("lei.hold")).font(.system(size: 11)).foregroundColor(p.text.opacity(0.84))
                        }
                    }
                    .frame(width: 144, height: 144)
                    .scaleEffect(held == nil ? 1 : 0.93)
                    .overlay(Sparks(start: burst, tint: tint).frame(width: 300, height: 300))
                    HStack(spacing: 9) {
                        ForEach(1...4, id: \.self) { i in
                            Circle().fill(i <= n ? tint : p.control).frame(width: 11, height: 11)
                                .scaleEffect(i <= n ? 1.35 : 1)
                                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: n)
                        }
                    }
                    Text(n > 0 ? L.t("lei.release", n) : L.t("lei.hint"))
                        .font(.system(size: 11.5)).foregroundColor(p.text.opacity(0.84))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in if holdStart == nil && !state.isGenerating { holdStart = Date() } }
                .onEnded { _ in
                    guard let start = holdStart else { return }
                    holdStart = nil
                    burst = Date()
                    state.leisureForge(count: Self.count(Date().timeIntervalSince(start)))
                })
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(L.t("lei.forge"))
            .accessibilityAction { state.leisureForge(count: 1) }

            if let batch = state.currentBatch, result != nil, batch.variants.count > 1 {
                HStack(spacing: 6) {
                    ForEach(batch.variants) { v in
                        Button { state.selectedVariantId = v.id } label: {
                            if let img = Art.image(v.previewPath) {
                                Image(nsImage: img).resizable().scaledToFill().frame(width: 34, height: 34).clipShape(RoundedRectangle(cornerRadius: 10))
                                    .padding(3).background(RoundedRectangle(cornerRadius: 13).fill(v.id == state.selectedVariantId ? tint : .clear))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: Plateau des créations

    private var tray: some View {
        let recent = Array(state.batches.prefix(5))
        return ZStack(alignment: .trailing) {
            ForEach(Array(recent.enumerated().reversed()), id: \.element.id) { i, b in
                if let v = b.variants.first, let img = Art.image(v.previewPath) {
                    Button { state.openInLeisure(b) } label: {
                        Image(nsImage: img).resizable().scaledToFill().frame(width: 40, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 11))
                            .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
                    }
                    .buttonStyle(.plain).help(b.prompt)
                    .rotationEffect(.degrees(Double((i % 3) - 1) * 8))
                    .offset(x: CGFloat(-i) * 15)
                    .transition(.asymmetric(insertion: .scale(scale: 2.4).combined(with: .opacity), removal: .opacity))
                }
            }
        }
        .frame(width: 112, height: 52, alignment: .trailing)
        .animation(.spring(response: 0.5, dampingFraction: 0.65), value: recent.map(\.id))
    }
}
