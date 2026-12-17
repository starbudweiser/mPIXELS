import SwiftUI
import AppKit

/// Grandes formes de guingois emboîtées les unes dans les autres, façon décor de jeu d'aventure dessiné.
struct WobblyRings: View {
    let tint: Color
    let dark: Bool
    var still = false

    var body: some View {
        let hue = Double(NSColor(tint).usingColorSpace(.deviceRGB)?.hueComponent ?? 0.45)
        TimelineView(.animation(minimumInterval: 1.0 / 15, paused: still)) { tl in
            let t = still ? 0 : tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let base = Color(hue: hue, saturation: dark ? 0.46 : 0.20, brightness: dark ? 0.17 : 0.84)
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
                let center = CGPoint(x: size.width / 2, y: size.height * 0.42)
                let reach = hypot(size.width, size.height) * 0.62
                for ring in 0..<6 {
                    let r = reach * (1 - Double(ring) * 0.15)
                    // Deux anneaux voisins tournent en sens contraire, très lentement
                    let turn = Double(ring) * 0.37 + t * 0.012 * (ring.isMultiple(of: 2) ? 1 : -1)
                    let points: [CGPoint] = (0..<6).map { k in
                        let seed = Double(ring * 7 + k * 3)
                        let a = turn + Double(k) / 6 * 2 * .pi + sin(seed) * 0.16
                        let d = r * (1 + sin(seed * 2.3 + t * 0.21) * 0.09)
                        return CGPoint(x: center.x + cos(a) * d * 1.12, y: center.y + sin(a) * d * 0.86)
                    }
                    var path = Path()
                    func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
                    path.move(to: mid(points[5], points[0]))
                    for k in 0..<6 {
                        // Coins arrondis mais marqués : la forme reste un hexagone mou
                        let p = points[k], next = mid(p, points[(k + 1) % 6])
                        path.addLine(to: mid(mid(points[(k + 5) % 6], p), p))
                        path.addQuadCurve(to: mid(p, next), control: p)
                        path.addLine(to: next)
                    }
                    path.closeSubpath()
                    let light = dark ? 0.19 + Double(ring) * 0.028 : 0.86 + Double(ring) * 0.022
                    ctx.fill(path, with: .color(Color(hue: hue, saturation: dark ? 0.44 : 0.17, brightness: min(light, 0.97))))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Écran de lancement : trois personnages dessinés par l'appli jaillissent, puis le nom tombe lettre à lettre.
struct SplashView: View {
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var arrived = false
    @State private var lettered = false

    private func hero(_ name: String) -> NSImage? {
        NSImage(contentsOf: Paths.resourcesDir.appendingPathComponent("splash/\(name).png"))
    }

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                WobblyRings(tint: Color(hue: 0.45, saturation: 0.5, brightness: 0.6), dark: true, still: reduceMotion)
                ZStack {
                    figure("gauche", height: h * 0.50, x: -h * 0.30, tilt: -5, delay: 0.15)
                    figure("droite", height: h * 0.47, x: h * 0.30, tilt: 6, delay: 0.30)
                    figure("centre", height: h * 0.57, x: 0, tilt: 0, delay: 0.0)
                }
                .position(x: geo.size.width / 2, y: h * 0.42)
                title(size: min(104, h * 0.13)).position(x: geo.size.width / 2, y: h * 0.84)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: done)
        .ignoresSafeArea()
        .onAppear {
            arrived = true
            lettered = true
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 1.2 : 3.0)) { done() }
        }
        .accessibilityLabel("mPIXELS")
    }

    @ViewBuilder private func figure(_ name: String, height: CGFloat, x: CGFloat, tilt: Double, delay: Double) -> some View {
        if let img = hero(name) {
            Image(nsImage: img).resizable().scaledToFit().frame(height: height)
                .shadow(color: .black.opacity(0.4), radius: 18, y: 14)
                .rotationEffect(.degrees(arrived ? tilt : tilt * 4), anchor: .bottom)
                .scaleEffect(x: arrived ? 1 : 0.6, y: arrived ? 1 : 1.35, anchor: .bottom)
                .offset(x: x, y: arrived || reduceMotion ? 0 : height * 1.6)
                .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.58).delay(delay), value: arrived)
        }
    }

    /// Lettrage de guingois : chaque lettre a sa taille, sa pente et son contour épais.
    private func title(size: CGFloat) -> some View {
        let letters: [(String, Double, CGFloat, CGFloat)] = [
            ("m", -9, 1.12, 6), ("P", 5, 1.22, -4), ("I", -4, 1.0, 3), ("X", 8, 1.14, -6), ("E", -6, 0.98, 5), ("L", 4, 1.08, -2), ("S", -10, 1.18, 4)
        ]
        let ink = Color(hex: 0x14231C)
        return HStack(spacing: size * 0.02) {
            ForEach(Array(letters.enumerated()), id: \.offset) { i, l in
                let face = Text(l.0).font(.custom("Futura-CondensedExtraBold", size: size * l.2))
                ZStack {
                    ForEach(0..<12, id: \.self) { k in
                        let a = Double(k) / 12 * 2 * .pi
                        face.foregroundColor(ink).offset(x: cos(a) * size * 0.055, y: sin(a) * size * 0.055)
                    }
                    face.foregroundStyle(i == 0
                        ? LinearGradient(colors: [Color(hex: 0xFFC247), Color(hex: 0xF08A0B)], startPoint: .top, endPoint: .bottom)
                        : LinearGradient(colors: [Color(hex: 0xD9F76A), Color(hex: 0x7FBF2A)], startPoint: .top, endPoint: .bottom))
                }
                .shadow(color: .black.opacity(0.35), radius: 0, x: 0, y: size * 0.09)
                .rotationEffect(.degrees(l.1))
                .offset(y: lettered || reduceMotion ? l.3 : -size * 7)
                .animation(reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.55).delay(0.55 + Double(i) * 0.08), value: lettered)
            }
        }
        .accessibilityHidden(true)
    }
}
