import SwiftUI
import AppKit

/// Grandes formes de guingois emboîtées les unes dans les autres, façon décor de jeu d'aventure dessiné.
struct WobblyRings: View {
    let tint: Color
    let dark: Bool
    var still = false
    var speed = 1.0

    var body: some View {
        let hue = Double(NSColor(tint).usingColorSpace(.deviceRGB)?.hueComponent ?? 0.45)
        TimelineView(.animation(minimumInterval: speed > 1 ? 1.0 / 30 : 1.0 / 15, paused: still)) { tl in
            let t = still ? 0 : tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let base = Color(hue: hue, saturation: dark ? 0.46 : 0.20, brightness: dark ? 0.17 : 0.84)
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(base))
                let center = CGPoint(x: size.width / 2, y: size.height * 0.42)
                let reach = hypot(size.width, size.height) * 0.62
                for ring in 0..<6 {
                    let r = reach * (1 - Double(ring) * 0.15)
                    // Deux anneaux voisins tournent en sens contraire, très lentement
                    let turn = Double(ring) * 0.37 + t * 0.012 * speed * (ring.isMultiple(of: 2) ? 1 : -1)
                    let points: [CGPoint] = (0..<6).map { k in
                        let seed = Double(ring * 7 + k * 3)
                        let a = turn + Double(k) / 6 * 2 * .pi + sin(seed) * 0.16
                        let d = r * (1 + sin(seed * 2.3 + t * 0.21 * speed) * 0.09)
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

/// Écran de lancement : la troupe de l'appli, coincée à la taille dans un cartable, veut en sortir d'un coup.
/// Le nom tombe sur le cartable tel qu'il est dessiné, puis se découpe en cubes de pixels. Le fond tourne.
struct SplashView: View {
    let done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var logoSmooth: NSImage?
    @State private var logoCubes: NSImage?
    // Chargée une seule fois (la vue est recréée à chaque rafraîchissement de la fenêtre).
    private static let troupeImage = NSImage(contentsOf: Paths.resourcesDir.appendingPathComponent("splash/troupe.png"))
    private var troupe: NSImage? { Self.troupeImage }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                WobblyRings(tint: Color(hue: 0.45, saturation: 0.5, brightness: 0.6), dark: true, still: reduceMotion, speed: 16)
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { tl in
                    let el = reduceMotion ? 10 : tl.date.timeIntervalSince(start)
                    if let fg = troupe {
                        let fh = min(h * 0.80, w * 0.9 * fg.size.height / fg.size.width)
                        let fw = fh * fg.size.width / fg.size.height
                        let top = (h - fh) / 2 - h * 0.02
                        let p = min(max(el / 0.85, 0), 1)
                        let rise = 1 + 2.0 * pow(p - 1, 3) + 1.0 * pow(p - 1, 2)      // monte, dépasse un peu, retombe
                        let shove = p < 1 ? 0 : sin(el * 6.5) * 0.008                   // ça se bouscule dans le sac
                        ZStack {
                            Image(nsImage: fg).resizable().interpolation(.high).frame(width: fw, height: fh)
                                .scaleEffect(x: 1 - shove, y: 1 + shove, anchor: .bottom)
                                .rotationEffect(.degrees(p < 1 ? 0 : sin(el * 2.1) * 0.7), anchor: .bottom)
                                .shadow(color: .black.opacity(0.45), radius: 26, y: 14)
                                .scaleEffect(0.55 + 0.45 * rise, anchor: .bottom)
                                .position(x: w / 2, y: top + fh / 2 + (1 - rise) * h * 0.5)
                                .opacity(p > 0 ? 1 : 0)
                            if logoSmooth != nil {
                                let q = min(max((el - 1.0) / 0.7, 0), 1)
                                let drop = 1 + 2.4 * pow(q - 1, 3) + 1.4 * pow(q - 1, 2)
                                logoView(el: el).frame(width: fw * 0.68)
                                    .position(x: w / 2 + fw * 0.02, y: top + fh * 0.82 - (1 - drop) * h)
                                    .opacity(q > 0 ? 1 : 0)
                            }
                        }
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: done)
        .ignoresSafeArea()
        .onAppear {
            start = Date()
            bakeLogo()
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 1.2 : 5.2)) { done() }
        }
        .accessibilityLabel("mPIXELS")
    }

    /// Le nom tel qu'il est dessiné bascule vers sa version en cubes, case par case,
    /// en une vague de gauche à droite ; chaque case qui bascule saute un peu.
    private static let grid = (cols: 34, rows: 10)
    private static let jitter: [Double] = (0..<(34 * 10)).map { i in
        let x = sin(Double(i) * 12.9898) * 43758.5453
        return x - x.rounded(.down)
    }

    @ViewBuilder private func logoView(el: Double) -> some View {
        if let smooth = logoSmooth {
            let t = reduceMotion ? 10 : el - 2.3          // début de la bascule
            let switched: (Int, Int) -> Double = { c, r in
                let d = Double(c) / Double(Self.grid.cols) * 0.9 + Self.jitter[r * Self.grid.cols + c] * 0.35
                return min(max((t - d) / 0.12, 0), 1)
            }
            ZStack {
                Image(nsImage: smooth).resizable().interpolation(.high).scaledToFit()
                    .mask(Canvas { ctx, size in
                        let cw = size.width / CGFloat(Self.grid.cols), ch = size.height / CGFloat(Self.grid.rows)
                        for r in 0..<Self.grid.rows { for c in 0..<Self.grid.cols where switched(c, r) < 1 {
                            ctx.fill(Path(CGRect(x: CGFloat(c) * cw - 0.5, y: CGFloat(r) * ch - 0.5, width: cw + 1, height: ch + 1)), with: .color(.black))
                        } }
                    })
                if let cubes = logoCubes {
                    Image(nsImage: cubes).resizable().interpolation(.high).scaledToFit()
                        .mask(Canvas { ctx, size in
                            let cw = size.width / CGFloat(Self.grid.cols), ch = size.height / CGFloat(Self.grid.rows)
                            for r in 0..<Self.grid.rows { for c in 0..<Self.grid.cols {
                                let k = switched(c, r)
                                guard k > 0 else { continue }
                                let pop = 1 + sin(k * .pi) * 0.35        // la case gonfle en basculant
                                let w = cw * pop, h = ch * pop
                                ctx.fill(Path(CGRect(x: CGFloat(c) * cw + (cw - w) / 2, y: CGFloat(r) * ch + (ch - h) / 2, width: w + 0.5, height: h + 0.5)), with: .color(.black))
                            } }
                        })
                }
            }
        }
    }

    private func bakeLogo() {
        let dir = Paths.resourcesDir.appendingPathComponent("splash")
        logoSmooth = NSImage(contentsOf: dir.appendingPathComponent("logo.png"))
        logoCubes = NSImage(contentsOf: dir.appendingPathComponent("logo-cubes.png"))
    }



}
