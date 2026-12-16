import AppKit
import Combine
import SwiftUI

/// Zone d'attente interactive pendant la génération locale :
/// 1) Nuage « Particules 3D » lumineux en rotation (reprend l'image d'inspiration si fournie, sinon une sculpture 3D adaptée au type d'asset)
/// 2) Mini-jeu rétro « Casse-Pixels » (Pixel Breakout piloté à la souris/trackpad, couleurs pastel Flat Round, 0 % charge GPU)
/// 3) Vue « Progression » affichant chaque proposition dès qu'elle est prête + astuces de création.
struct WaitingArcadeView: View {
    @ObservedObject var state: AppState
    let p: ThemePalette

    @AppStorage("mpixels.wait.mode") private var mode: Int = 0 // 0 = Particules 3D, 1 = Casse-Pixels, 2 = Progression
    @State private var tipIndex: Int = Int.random(in: 0..<4)

    private var effectiveMode: Int {
        if CommandLine.arguments.contains("--waiting-preview-game") { return 1 }
        if CommandLine.arguments.contains("--waiting-preview-particles") { return 0 }
        return min(max(mode, 0), 2)
    }

    var body: some View {
        VStack(spacing: 12) {
            // Bandeau de progression live (toujours visible au-dessus)
            headerStrip

            if effectiveMode == 0 {
                ParticleSculptureCanvas(state: state, p: p, tipText: L.t("wait.tip.\((tipIndex % 4) + 1)"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if effectiveMode == 1 {
                PixelBreakerCanvas(state: state, p: p)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                liveProgressGrid
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Bandeau d'astuce discrète en pied (pour Casse-Pixels et Progression ; intégré en surimpression dans Particules 3D)
            if effectiveMode != 0 {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(p.accentText)
                    Text(L.t("wait.tip.\((tipIndex % 4) + 1)"))
                        .font(.system(size: 11.5))
                        .foregroundColor(p.textMuted)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(RoundedRectangle(cornerRadius: p.rControl, style: .continuous).fill(p.subCard))
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: p.rCard, style: .continuous)
                .fill(p.card)
                .overlay(RoundedRectangle(cornerRadius: p.rCard, style: .continuous).strokeBorder(p.sep, lineWidth: 0.5))
        )
        .onReceive(Timer.publish(every: 8.0, on: .main, in: .common).autoconnect()) { _ in
            tipIndex = (tipIndex + 1) % 4
        }
    }

    private var headerStrip: some View {
        let total = max(1, state.progressTotal)
        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        return HStack(spacing: 10) {
            if state.isGenerating {
                ProgressView().controlSize(.small)
                Text(L.t("gen.running", max(1, state.progressCurrent), total))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(p.text)
                    .lineLimit(1)
                TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                    let elapsed = max(0, Int(ctx.date.timeIntervalSince(state.generationStartedAt ?? ctx.date)))
                    Text(String(format: "%d:%02d", elapsed / 60, elapsed % 60))
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundColor(p.textMuted)
                }
            } else {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(p.ok)
                    Text(L.t("wait.slot.done"))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(p.text)
                }
            }

            // Pastilles d'avancement A / B / C / D
            HStack(spacing: 4) {
                ForEach(0..<min(total, 8), id: \.self) { i in
                    let id = letters[i]
                    let ready = state.partialVariants.contains(where: { $0.id == id }) || !state.isGenerating
                    let active = state.isGenerating && (i + 1 == state.progressCurrent) && !ready
                    HStack(spacing: 3) {
                        if ready {
                            Image(systemName: "checkmark").font(.system(size: 8.5, weight: .bold))
                        }
                        Text(id).font(.system(size: 10.5, weight: .bold))
                    }
                    .foregroundColor(ready ? p.okPillInk : (active ? p.onAccent : p.textMuted))
                    .padding(.horizontal, 7)
                    .frame(height: 20)
                    .background(Capsule().fill(ready ? p.okPillBg : (active ? p.accent : p.control)))
                }
            }

            Spacer(minLength: 6)

            // Bouton "Voir les propositions" dès que tout est fini (si l'utilisateur joue encore)
            if !state.isGenerating && state.waitingFinishedPending {
                Button {
                    state.waitingFinishedPending = false
                    state.waitingPlayTouched = false
                } label: {
                    Text(L.t("wait.ready_cta", state.currentBatch?.variants.count ?? total))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(p.onAccent)
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .background(Capsule().fill(p.accent))
                }
                .buttonStyle(.plain)
            }

            // Bascule Particules 3D / Casse-Pixels / Progression live
            HStack(spacing: 2) {
                modeTab(L.t("wait.mode.particles"), idx: 0)
                modeTab(L.t("wait.mode.game"), idx: 1)
                modeTab(L.t("wait.mode.live"), idx: 2)
            }
            .padding(3)
            .background(Capsule().fill(p.control))
            .fixedSize()
        }
    }

    private func modeTab(_ title: String, idx: Int) -> some View {
        let on = effectiveMode == idx
        return Button {
            mode = idx
        } label: {
            Text(title)
                .font(.system(size: 11, weight: on ? .semibold : .medium))
                .foregroundColor(on ? p.onAccent : p.textMuted)
                .padding(.horizontal, 9)
                .frame(height: 22)
                .background(Capsule().fill(on ? p.accent : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private var liveProgressGrid: some View {
        let total = max(1, state.progressTotal)
        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        let cols = total <= 4 ? 2 : 3
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: cols), spacing: 12) {
            ForEach(0..<min(total, 8), id: \.self) { idx in
                let id = letters[idx]
                let doneVariant = state.partialVariants.first(where: { $0.id == id })
                let isCurrent = state.isGenerating && (idx + 1 == state.progressCurrent) && doneVariant == nil
                ZStack {
                    RoundedRectangle(cornerRadius: p.rControl, style: .continuous)
                        .fill(p.mediaBg)
                    if let v = doneVariant, let img = ImageCache.shared.image(at: v.previewPath, maxPixelSize: 512) ?? ImageCache.shared.image(at: v.masterPath, maxPixelSize: 512) {
                        Image(nsImage: img)
                            .interpolation(.none)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .padding(10)
                    } else {
                        VStack(spacing: 8) {
                            if isCurrent {
                                ProgressView().controlSize(.regular)
                                Text(L.t("wait.slot.active"))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(p.accentText)
                            } else {
                                Image(systemName: "clock")
                                    .font(.system(size: 20))
                                    .foregroundColor(p.textMuted.opacity(0.6))
                                Text(L.t("wait.slot.queued"))
                                    .font(.system(size: 11.5))
                                    .foregroundColor(p.textMuted)
                            }
                        }
                    }

                    VStack {
                        HStack {
                            Text(L.t("board.proposal", id))
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .frame(height: 20)
                                .background(Capsule().fill(Color.black.opacity(0.72)))
                            Spacer()
                            if doneVariant != nil {
                                Text(L.t("wait.slot.done"))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(p.okPillInk)
                                    .padding(.horizontal, 8)
                                    .frame(height: 20)
                                    .background(Capsule().fill(p.okPillBg))
                            }
                        }
                        Spacer()
                    }
                    .padding(10)
                }
                .frame(minHeight: 190, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: p.rControl, style: .continuous))
            }
        }
    }
}

// MARK: - Mini-jeu Casse-Pixels (Breakout rétro pastel piloté à la souris)

private struct PixelBrick {
    var col: Int
    var row: Int
    var color: Color
    var alive: Bool = true
}

private struct PixelSpark {
    var x: Double
    var y: Double
    var vx: Double
    var vy: Double
    var life: Double
    var color: Color
}

private struct PixelBreakerCanvas: View {
    @ObservedObject var state: AppState
    let p: ThemePalette

    private let cols = 10
    private let rows = 5
    private let paddleW: Double = 0.17
    private let paddleH: Double = 0.026
    private let ballR: Double = 0.013

    @State private var bricks: [PixelBrick] = []
    @State private var sparks: [PixelSpark] = []
    @State private var paddleX: Double = 0.5
    @State private var ballX: Double = 0.5
    @State private var ballY: Double = 0.87
    @State private var vx: Double = 0.0
    @State private var vy: Double = 0.0
    @State private var launched: Bool = false
    @State private var score: Int = 0
    @State private var wave: Int = 1
    @State private var bestScore: Int = UserDefaults.standard.integer(forKey: "mpixels.arcade.best")

    private let timer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private var rowColors: [Color] {
        [
            Color(hex: 0xF79D9D), // Corail (Comics US)
            Color(hex: 0xF9CF87), // Pêche (Fiche Personnage)
            Color(hex: 0xE8A257), // Ambre (Pixel Art)
            Color(hex: 0x8EE6AD), // Menthe (Vecteur plat)
            Color(hex: 0x7DD3E8)  // Cyan (Ligne claire)
        ]
    }

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let h = max(1, geo.size.height)

            ZStack {
                RoundedRectangle(cornerRadius: max(6, p.rCard - 2), style: .continuous)
                    .fill(p.mediaBg)

                Canvas { ctx, size in
                    let sw = size.width
                    let sh = size.height

                    // Discrète grille pixel en fond
                    var gridPath = Path()
                    let gstep: CGFloat = 24
                    var gx: CGFloat = gstep
                    while gx < sw {
                        gridPath.move(to: CGPoint(x: gx, y: 0))
                        gridPath.addLine(to: CGPoint(x: gx, y: sh))
                        gx += gstep
                    }
                    var gy: CGFloat = gstep
                    while gy < sh {
                        gridPath.move(to: CGPoint(x: 0, y: gy))
                        gridPath.addLine(to: CGPoint(x: sw, y: gy))
                        gy += gstep
                    }
                    ctx.stroke(gridPath, with: .color(p.isDark ? Color.white.opacity(0.03) : Color.black.opacity(0.045)), lineWidth: 1)

                    // Briques pastel
                    let marginX = sw * 0.06
                    let topY = sh * 0.13
                    let areaW = sw - marginX * 2
                    let gap: CGFloat = 6
                    let bw = (areaW - gap * CGFloat(cols - 1)) / CGFloat(cols)
                    let bh = min(24, sh * 0.048)

                    for b in bricks where b.alive {
                        let rx = marginX + CGFloat(b.col) * (bw + gap)
                        let ry = topY + CGFloat(b.row) * (bh + gap)
                        let rect = CGRect(x: rx, y: ry, width: bw, height: bh)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(b.color))
                    }

                    // Particules pixel
                    for sp in sparks {
                        let sRect = CGRect(x: sp.x * sw - 3, y: sp.y * sh - 3, width: 6, height: 6)
                        ctx.fill(Path(roundedRect: sRect, cornerRadius: 1.5), with: .color(sp.color.opacity(max(0, sp.life))))
                    }

                    // Raquette ambre
                    let pw = sw * paddleW
                    let ph = max(11, sh * paddleH)
                    let px = paddleX * sw - pw / 2
                    let py = sh * 0.905
                    let padRect = CGRect(x: px, y: py, width: pw, height: ph)
                    ctx.fill(Path(roundedRect: padRect, cornerRadius: ph / 2), with: .color(p.accent))

                    // Balle pixel lumineuse
                    let br = max(6, min(sw, sh) * ballR)
                    let ballRect = CGRect(x: ballX * sw - br, y: ballY * sh - br, width: br * 2, height: br * 2)
                    ctx.fill(Path(roundedRect: ballRect, cornerRadius: 3), with: .color(p.isDark ? Color(hex: 0xF5F5F7) : Color(hex: 0x2B2619)))
                }

                // HUD minimal (Score / Vague / Record)
                VStack {
                    HStack(spacing: 10) {
                        hudPill(L.t("wait.score", score), highlight: true)
                        hudPill(L.t("wait.wave", wave), highlight: false)
                        Spacer()
                        hudPill(L.t("wait.best", bestScore), highlight: false)
                    }
                    .padding(12)
                    Spacer()
                    if !launched {
                        Text(L.t("wait.hint"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(p.text)
                            .padding(.horizontal, 14)
                            .frame(height: 30)
                            .background(Capsule().fill(p.control.opacity(0.92)))
                            .padding(.bottom, 58)
                    }
                }
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                if case .active(let loc) = phase {
                    let nx = Double(loc.x / w)
                    paddleX = min(max(nx, paddleW / 2 + 0.01), 1.0 - paddleW / 2 - 0.01)
                    if !launched { ballX = paddleX }
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { val in
                        let nx = Double(val.location.x / w)
                        paddleX = min(max(nx, paddleW / 2 + 0.01), 1.0 - paddleW / 2 - 0.01)
                        if !launched {
                            ballX = paddleX
                            launchBall()
                        }
                    }
            )
            .onTapGesture {
                if !launched { launchBall() }
            }
            .onAppear {
                if bricks.isEmpty { resetBricks() }
            }
            .onReceive(timer) { _ in
                stepPhysics(aspect: Double(w / h))
            }
        }
    }

    private func hudPill(_ text: String, highlight: Bool) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold).monospacedDigit())
            .foregroundColor(highlight ? p.onAccent : p.text)
            .padding(.horizontal, 10)
            .frame(height: 22)
            .background(Capsule().fill(highlight ? p.accent : p.control.opacity(0.9)))
    }

    private func resetBricks() {
        var list: [PixelBrick] = []
        for r in 0..<rows {
            let col = rowColors[r % rowColors.count]
            for c in 0..<cols {
                list.append(PixelBrick(col: c, row: r, color: col, alive: true))
            }
        }
        bricks = list
    }

    private func launchBall() {
        launched = true
        state.waitingPlayTouched = true
        let speed = 0.0082 + Double(min(wave - 1, 5)) * 0.0007
        let angle = Double.random(in: -0.55...0.55)
        vx = sin(angle) * speed
        vy = -cos(angle) * speed
    }

    private func stepPhysics(aspect: Double) {
        // Mise à jour particules
        if !sparks.isEmpty {
            for i in sparks.indices {
                sparks[i].x += sparks[i].vx
                sparks[i].y += sparks[i].vy
                sparks[i].vy += 0.00035
                sparks[i].life -= 0.035
            }
            sparks.removeAll { $0.life <= 0 }
        }

        guard launched else {
            ballX = paddleX
            ballY = 0.878
            return
        }

        ballX += vx / max(0.8, aspect * 0.72)
        ballY += vy

        // Rebonds murs gauche/droite/haut
        if ballX <= 0.015 { ballX = 0.015; vx = abs(vx) }
        if ballX >= 0.985 { ballX = 0.985; vx = -abs(vx) }
        if ballY <= 0.025 { ballY = 0.025; vy = abs(vy) }

        // Rebond raquette
        let padTop = 0.892
        if vy > 0 && ballY >= padTop && ballY <= 0.935 {
            if abs(ballX - paddleX) <= paddleW * 0.56 {
                ballY = padTop
                let offset = (ballX - paddleX) / (paddleW * 0.5)
                let speed = hypot(vx, vy)
                let maxAngle = 1.05
                let a = max(-maxAngle, min(maxAngle, offset * maxAngle))
                vx = sin(a) * speed
                vy = -abs(cos(a) * speed)
            }
        }

        // Balle perdue -> repos sur la raquette (sans punir, c'est une détente d'attente)
        if ballY > 1.02 {
            launched = false
            score = max(0, score - 20)
            ballX = paddleX
            ballY = 0.878
            return
        }

        // Collisions briques
        let marginX = 0.06
        let topY = 0.13
        let areaW = 1.0 - marginX * 2
        let gapX = 0.008
        let gapY = 0.012
        let bw = (areaW - gapX * Double(cols - 1)) / Double(cols)
        let bh = 0.048

        for i in bricks.indices where bricks[i].alive {
            let rx = marginX + Double(bricks[i].col) * (bw + gapX)
            let ry = topY + Double(bricks[i].row) * (bh + gapY)
            if ballX >= rx - 0.012 && ballX <= rx + bw + 0.012 &&
               ballY >= ry - 0.015 && ballY <= ry + bh + 0.015 {
                bricks[i].alive = false
                let cx = rx + bw / 2
                let cy = ry + bh / 2
                if abs(ballX - cx) / bw > abs(ballY - cy) / bh {
                    vx = -vx
                } else {
                    vy = -vy
                }
                score += 10 * wave
                if score > bestScore {
                    bestScore = score
                    UserDefaults.standard.set(bestScore, forKey: "mpixels.arcade.best")
                }
                for _ in 0..<7 {
                    sparks.append(PixelSpark(
                        x: cx, y: cy,
                        vx: Double.random(in: -0.006...0.006),
                        vy: Double.random(in: -0.009...0.002),
                        life: 1.0,
                        color: bricks[i].color
                    ))
                }
                break
            }
        }

        // Vague suivante si toutes les briques sont cassées
        if !bricks.contains(where: { $0.alive }) {
            wave += 1
            launched = false
            resetBricks()
        }
    }
}

// MARK: - Nuage de micro-particules 3D holographique (brume fine à densité de Fresnel, 6 passes groupées à 60 fps)

private struct Particle3D {
    var x: Float      // [-1, 1]
    var y: Float      // [-1, 1]
    var z: Float      // [-1, 1]
    var nx: Float     // Normale de surface pour l'effet Fresnel (bord lumineux, cœur vaporeux)
    var ny: Float
    var nz: Float
    var phase: Float
    var size: Float   // Micro-grain ultra-fin : 0.75 à 1.55 px
    var weight: Float // Luminosité intrinsèque
}

private struct ParticleSculptureCanvas: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    let tipText: String

    @State private var particles: [Particle3D] = ParticleSculptureCanvas.proceduralSculptureCloud(for: .portrait)
    @State private var loadedKey: String = ""
    @State private var hoverNorm: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var isHovering: Bool = false

    private var sourceImagePath: String? {
        if let fin = state.finalizingSourcePath, FileManager.default.fileExists(atPath: fin) {
            return fin
        }
        return state.allActiveReferences.first?.path
    }

    private var progressFraction: Double {
        let total = max(1, state.progressTotal)
        if !state.isGenerating { return 1.0 }
        let readyCount = Double(state.partialVariants.count)
        let started = state.generationStartedAt ?? Date()
        let elapsed = max(0, Date().timeIntervalSince(started))
        let estPerItem = state.activeRunIsFast ? 3.5 : 18.0
        let inFlight = min(0.88, (elapsed.truncatingRemainder(dividingBy: estPerItem)) / estPerItem)
        return min(0.97, max(0.06, (readyCount + inFlight) / Double(total)))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Fond studio obsidienne à vignettage subtil (façon scan holographique 3D)
                RoundedRectangle(cornerRadius: max(6, p.rCard - 2), style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: p.isDark
                                ? [Color(hex: 0x1C1E22), Color(hex: 0x111215), Color(hex: 0x09090B)]
                                : [Color(hex: 0x262420), Color(hex: 0x171614), Color(hex: 0x0E0D0C)],
                            center: .center,
                            startRadius: 12,
                            endRadius: max(geo.size.width, geo.size.height) * 0.68
                        )
                    )

                // Sous-vue isolée à 60 fps : 6 appels Path groupés (< 3 % CPU pour ~8 500 grains fins)
                ParticleFieldLayer(particles: particles, hoverNorm: hoverNorm, isHovering: isHovering)
                    .allowsHitTesting(false)

                // Surimpression basse : titre, barre fine lumineuse + étincelle dorée, moteur actif et astuce (2 Hz)
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    VStack(spacing: 10) {
                        Spacer()

                        Text(state.isFinalizingHD ? L.t("wait.finalizing_hd") : L.t("wait.generating"))
                            .font(.system(size: 15.5, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.86))

                        let prog = progressFraction
                        let barW = min(350.0, max(180.0, geo.size.width * 0.44))
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                                .frame(width: barW, height: 3.5)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.65), Color.white.opacity(0.95)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(10, barW * prog), height: 3.5)
                                .shadow(color: Color.white.opacity(0.35), radius: 4, x: 0, y: 0)

                            Image(systemName: "sparkle")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color(hex: 0xF9CF87))
                                .shadow(color: Color(hex: 0xE8A257).opacity(0.95), radius: 6, x: 0, y: 0)
                                .offset(x: max(2, barW * prog - 6))
                        }
                        .frame(width: barW, height: 18)

                        // Badge moteur actif discret en or ambré
                        HStack(spacing: 5) {
                            Image(systemName: state.activeRunIsFast ? "bolt.fill" : "sparkles")
                                .font(.system(size: 10, weight: .bold))
                            Text(state.activeEngineBadge)
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundColor(Color(hex: 0xD9B166))

                        Text(tipText)
                            .font(.system(size: 11))
                            .foregroundColor(Color.white.opacity(0.42))
                            .lineLimit(1)
                            .padding(.horizontal, 28)
                    }
                    .padding(.bottom, 22)
                }
                .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: max(6, p.rCard - 2), style: .continuous))
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let loc):
                    isHovering = true
                    hoverNorm = CGPoint(
                        x: max(0, min(1, loc.x / max(1, geo.size.width))),
                        y: max(0, min(1, loc.y / max(1, geo.size.height)))
                    )
                case .ended:
                    isHovering = false
                }
            }
            .onAppear { rebuildCloudIfNeeded() }
            .onChange(of: state.assetType) { _, _ in rebuildCloudIfNeeded() }
            .onChange(of: state.finalizingSourcePath) { _, _ in rebuildCloudIfNeeded() }
            .onChange(of: state.sessionReferences.count) { _, _ in rebuildCloudIfNeeded() }
        }
    }

    private func rebuildCloudIfNeeded() {
        let key = "\(sourceImagePath ?? "none")|\(state.assetType.rawValue)"
        guard key != loadedKey || particles.isEmpty else { return }
        loadedKey = key
        if let path = sourceImagePath, let fromImg = Self.sampleImageCloud(path: path), fromImg.count > 800 {
            particles = fromImg
        } else {
            particles = Self.proceduralSculptureCloud(for: state.assetType)
        }
    }

    /// Convertit une image d'inspiration en scan LiDAR 3D dense (~7 500 micro-grains pondérés par détection de contours Sobel).
    private static func sampleImageCloud(path: String) -> [Particle3D]? {
        guard let nsImg = ImageCache.shared.image(at: path, maxPixelSize: 256),
              let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let side = 136
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &pixels,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .medium
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        // Carte de luminance + détection du fond uniforme depuis les coins
        var lumMap = [Float](repeating: 0, count: side * side)
        var alphaMap = [Float](repeating: 0, count: side * side)
        for i in 0..<(side * side) {
            let p = i * 4
            alphaMap[i] = Float(pixels[p + 3]) / 255.0
            lumMap[i] = (0.299 * Float(pixels[p]) + 0.587 * Float(pixels[p + 1]) + 0.114 * Float(pixels[p + 2])) / 255.0
        }
        let bgLum = (lumMap[0] + lumMap[side - 1] + lumMap[(side - 1) * side] + lumMap[side * side - 1]) * 0.25

        var out: [Particle3D] = []
        out.reserveCapacity(7600)

        for row in 1..<(side - 1) {
            for col in 1..<(side - 1) {
                let idx = row * side + col
                if alphaMap[idx] < 0.15 { continue }
                let lum = lumMap[idx]
                let bgDiff = abs(lum - bgLum)

                // Gradient de contours Sobel pour faire ressortir lunettes, cheveux, traits du visage
                let gx = lumMap[idx + 1] - lumMap[idx - 1]
                let gy = lumMap[idx + side] - lumMap[idx - side]
                let edge = min(1.0, hypot(gx, gy) * 3.8)

                let nx = (Float(col) / Float(side - 1)) * 2.0 - 1.0
                let ny = (Float(row) / Float(side - 1)) * 2.0 - 1.0
                let rad = hypot(nx, ny)
                if bgDiff < 0.05 && edge < 0.08 { continue }
                if rad > 0.98 && bgDiff < 0.12 { continue }

                let keepProb: Float = 0.24 + edge * 0.68 + bgDiff * 0.18
                if Float.random(in: 0...1) > keepProb { continue }

                let shellZ = sqrt(max(0.0, 1.0 - min(1.0, rad * rad))) * 0.44
                let reliefZ = (lum - 0.45) * 0.22 + edge * 0.12
                let sideSign: Float = Bool.random() ? 1.0 : -1.0
                let z = sideSign * (shellZ * 0.72 + Float.random(in: -0.05...0.05)) + reliefZ

                let invLen = 1.0 / max(0.001, sqrt(nx * nx + ny * ny + z * z))
                out.append(Particle3D(
                    x: nx * 0.86 + Float.random(in: -0.008...0.008),
                    y: ny * 0.86 + Float.random(in: -0.008...0.008),
                    z: z,
                    nx: nx * invLen,
                    ny: ny * invLen,
                    nz: z * invLen,
                    phase: Float.random(in: 0...(Float.pi * 2)),
                    size: Float.random(in: 0.80...1.35) + edge * 0.25,
                    weight: min(1.0, 0.35 + edge * 0.65 + bgDiff * 0.25)
                ))
            }
        }
        return out.count > 7800 ? Array(out.shuffled().prefix(7800)) : out
    }

    /// Sculpture 3D volumétrique dense (~8 600 micro-grains argentés) avec coque Fresnel + brume flottante périphérique.
    private static func proceduralSculptureCloud(for assetType: AssetType) -> [Particle3D] {
        var pts: [Particle3D] = []
        let total = 10200
        pts.reserveCapacity(total)

        func addPoint(x: Float, y: Float, z: Float, nx: Float, ny: Float, nz: Float, weight: Float, misty: Bool = false) {
            let len = max(0.001, sqrt(nx * nx + ny * ny + nz * nz))
            pts.append(Particle3D(
                x: x, y: y, z: z,
                nx: nx / len, ny: ny / len, nz: nz / len,
                phase: Float.random(in: 0...(Float.pi * 2)),
                size: misty ? Float.random(in: 0.65...1.05) : Float.random(in: 0.75...1.38),
                weight: weight
            ))
        }

        switch assetType {
        case .portrait:
            // Heaume / masque couronné gothique à 5 pointes élancées + barbe vaporeuse en pointe (hommage fidèle à la référence)
            for i in 0..<total {
                let u = Float.random(in: 0...1)
                let v = Float.random(in: 0...1)
                let theta = u * Float.pi * 2.0

                if i < 5400 {
                    // Crâne + pommettes sculptées + mâchoire effilée en V
                    let phi = acos(2.0 * v - 1.0)
                    let sinP = sin(phi), cosP = cos(phi)
                    // Sculpture anatomique : front large, joues légèrement creusées, menton pointu
                    let cheekRidge: Float = 1.0 + 0.10 * exp(-pow((cosP - 0.12) * 4.5, 2))
                    let jawTaper: Float = cosP > 0.15 ? max(0.18, 1.0 - pow((cosP - 0.15) / 0.92, 1.45) * 0.78) : 1.0
                    let templePinch: Float = cosP < -0.25 ? (1.0 - abs(cosP + 0.25) * 0.16) : 1.0
                    let profile = cheekRidge * jawTaper * templePinch

                    // Couche de coque + légère épaisseur vaporeuse
                    let shell: Float = i < 4200 ? Float.random(in: 0.95...1.04) : Float.random(in: 0.76...1.12)
                    let rx = 0.56 * sinP * profile * shell
                    let ry = 0.72 * cosP * shell
                    let rz = 0.48 * sinP * profile * shell

                    let x = rx * cos(theta)
                    let y = ry + 0.14
                    let z = rz * sin(theta)
                    addPoint(x: x, y: y, z: z, nx: sinP * cos(theta), ny: cosP * 0.6, nz: sinP * sin(theta), weight: i < 4200 ? Float.random(in: 0.50...1.0) : Float.random(in: 0.22...0.55), misty: i >= 4200)
                } else if i < 7700 {
                    // 5 pointes de couronne acérées et denses qui jaillissent vers le haut
                    let spireIdx = i % 5
                    let angles: [Float] = [-0.72, -0.35, 0.0, 0.35, 0.72]
                    let heights: [Float] = [0.64, 0.50, 0.86, 0.50, 0.64]
                    let baseR: [Float] = [0.135, 0.115, 0.155, 0.115, 0.135]

                    let a = angles[spireIdx]
                    let hFrac = pow(v, 0.72) // Plus dense à la base, s'effile en poussière fine au sommet
                    let taper = pow(1.0 - hFrac, 1.15) * baseR[spireIdx]
                    let ang = u * Float.pi * 2.0
                    let ring = sqrt(Float.random(in: 0.45...1.0))

                    let bx = sin(a) * (0.50 + hFrac * 0.06)
                    let bz = cos(a) * 0.36 - 0.10
                    let x = bx + cos(ang) * taper * ring
                    let y = -0.30 - hFrac * heights[spireIdx]
                    let z = bz + sin(ang) * taper * 0.85 * ring
                    addPoint(x: x, y: y, z: z, nx: cos(ang), ny: -0.25, nz: sin(ang), weight: (1.0 - hFrac * 0.55) * Float.random(in: 0.55...1.0))
                } else {
                    // Brume périphérique qui s'évapore autour du bas du menton et des pointes
                    let phi = acos(2.0 * v - 1.0)
                    let spread = Float.random(in: 0.92...1.26)
                    let x = 0.54 * sin(phi) * cos(theta) * spread
                    let y = 0.78 * cos(phi) * spread + 0.06
                    let z = 0.48 * sin(phi) * sin(theta) * spread
                    addPoint(x: x, y: y, z: z, nx: sin(phi) * cos(theta), ny: cos(phi), nz: sin(phi) * sin(theta), weight: Float.random(in: 0.14...0.38), misty: true)
                }
            }

        case .sprite:
            // Silhouette héroïque drapée en brume dense
            for i in 0..<total {
                let u = Float.random(in: 0...1)
                let v = Float.random(in: 0...1)
                let theta = u * Float.pi * 2.0
                if i < 1900 {
                    let phi = acos(2.0 * v - 1.0)
                    let r: Float = 0.21 * Float.random(in: 0.92...1.06)
                    let x = r * sin(phi) * cos(theta), y = -0.66 + r * cos(phi), z = r * sin(phi) * sin(theta)
                    addPoint(x: x, y: y, z: z, nx: sin(phi) * cos(theta), ny: cos(phi), nz: sin(phi) * sin(theta), weight: Float.random(in: 0.55...1.0))
                } else if i < 7200 {
                    let tY = v * 1.32 - 0.44
                    let flare: Float = tY < -0.10 ? (0.44 - abs(tY + 0.22) * 0.55) : (0.30 + (tY + 0.10) * 0.36)
                    let r = max(0.10, flare) * Float.random(in: 0.88...1.06)
                    let x = r * cos(theta), z = r * 0.62 * sin(theta)
                    addPoint(x: x, y: tY, z: z, nx: cos(theta), ny: 0.1, nz: sin(theta), weight: Float.random(in: 0.45...0.95))
                } else {
                    let r = 0.72 + Float.random(in: -0.12...0.14)
                    addPoint(x: r * cos(theta), y: 0.62 + Float.random(in: -0.10...0.10), z: r * sin(theta), nx: cos(theta), ny: 0.3, nz: sin(theta), weight: Float.random(in: 0.18...0.45), misty: true)
                }
            }

        case .object:
            // Cristal / relique octaédrique facettée + poussière orbitale
            for i in 0..<total {
                let u = Float.random(in: 0...1)
                let v = Float.random(in: 0...1)
                let theta = u * Float.pi * 2.0
                if i < 6600 {
                    let h = v * 2.0 - 1.0
                    let env = max(0.015, 1.0 - abs(h))
                    let facet: Float = 0.84 + 0.16 * abs(cos(theta * 3.0))
                    let r = env * 0.66 * facet * Float.random(in: 0.94...1.04)
                    addPoint(x: r * cos(theta), y: h * 0.88, z: r * sin(theta), nx: cos(theta), ny: h > 0 ? 0.5 : -0.5, nz: sin(theta), weight: Float.random(in: 0.48...1.0))
                } else {
                    let r = 0.88 + Float.random(in: -0.09...0.10)
                    let ax = r * cos(theta), az = r * sin(theta)
                    addPoint(x: ax, y: ax * 0.32 + Float.random(in: -0.04...0.04), z: az, nx: cos(theta), ny: 0.2, nz: sin(theta), weight: Float.random(in: 0.22...0.58), misty: true)
                }
            }

        case .decor:
            // Relief de crêtes montagneuses & citadelle en brume dense
            for _ in 0..<total {
                let gx = (Float.random(in: 0...1) * 2.0 - 1.0) * 1.08
                let gz = (Float.random(in: 0...1) * 2.0 - 1.0) * 0.78
                let p1 = exp(-((gx + 0.34) * (gx + 0.34) + (gz - 0.04) * (gz - 0.04)) * 7.0) * 0.94
                let p2 = exp(-((gx - 0.36) * (gx - 0.36) + (gz + 0.10) * (gz + 0.10)) * 8.5) * 0.76
                let p3 = exp(-(gx * gx + (gz + 0.20) * (gz + 0.20)) * 12.0) * 0.62
                let elev = p1 + p2 + p3 + Float.random(in: -0.025...0.025)
                addPoint(x: gx, y: 0.46 - elev, z: gz, nx: -gx * 0.8, ny: 0.55, nz: -gz * 0.8, weight: min(1.0, 0.28 + elev * 0.85))
            }
        }
        return pts
    }
}

/// Calque isolé à 60 fps : regroupe ~8 600 micro-grains en 6 Path d'opacité pour un rendu brumeux ultra-fluide (< 3 % CPU).
private struct ParticleFieldLayer: View {
    let particles: [Particle3D]
    let hoverNorm: CGPoint
    let isHovering: Bool

    @State private var animTime: Float = 0.25
    private let animTimer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    private static let bucketAlphas: [Double] = [0.16, 0.28, 0.44, 0.62, 0.80, 0.96]

    var body: some View {
        Canvas { gc, size in
            let t = animTime
            let cx = Float(size.width * 0.5)
            let cy = Float(size.height * 0.47)
            let scaleBase = Float(min(size.width, size.height) * 0.41)

            let mouseYaw: Float = isHovering ? (Float(hoverNorm.x) - 0.5) * 0.70 : 0.0
            let mousePitch: Float = isHovering ? (Float(hoverNorm.y) - 0.5) * 0.42 : 0.0
            let yaw = t * 0.26 + mouseYaw
            let pitch = sin(t * 0.22) * 0.08 + mousePitch

            let cosY = cos(yaw), sinY = sin(yaw)
            let cosX = cos(pitch), sinX = sin(pitch)

            var buckets = [Path](repeating: Path(), count: 6)

            for pt in particles {
                // Ondulation organique très fine (champ de dérive fluide)
                let wave = sin(t * 1.15 + pt.phase)
                let driftX = 0.011 * cos(t * 0.85 + pt.y * 3.1 + pt.phase)
                let driftY = 0.014 * sin(t * 0.75 + pt.x * 2.9 + pt.phase)
                let breathe: Float = 1.0 + 0.016 * wave

                let px = pt.x * breathe + driftX
                let py = pt.y * breathe + driftY
                let pz = pt.z * breathe

                // Rotation 3D position
                let rx = px * cosY - pz * sinY
                let rz1 = px * sinY + pz * cosY
                let ry = py * cosX - rz1 * sinX
                let rz = py * sinX + rz1 * cosX

                // Rotation 3D normale pour effet Fresnel (bords brillants, intérieur vaporeux)
                let rnz1 = pt.nx * sinY + pt.nz * cosY
                let rnz = pt.ny * sinX + rnz1 * cosX
                let fresnel = pow(max(0.0, 1.0 - abs(rnz)), 1.12)

                let persp = 2.65 / max(0.85, 2.65 - rz)
                let sx = CGFloat(cx + rx * persp * scaleBase)
                let sy = CGFloat(cy + ry * persp * scaleBase)

                let depthNorm = max(0.0, min(1.0, (rz + 1.15) * 0.44))
                let twinkle: Float = 0.78 + 0.22 * sin(t * 2.4 + pt.phase * 2.3)
                let intensity = pt.weight * (0.28 + 0.72 * fresnel) * (0.36 + 0.64 * depthNorm) * twinkle

                if intensity < 0.05 { continue }
                let bIdx = min(5, max(0, Int(intensity * 6.5)))
                let d = CGFloat(pt.size * (0.85 + 0.42 * depthNorm))
                buckets[bIdx].addRect(CGRect(x: sx - d * 0.5, y: sy - d * 0.5, width: d, height: d))
            }

            let mistColor = Color(red: 0.90, green: 0.92, blue: 0.95)
            for i in 0..<6 {
                gc.fill(buckets[i], with: .color(mistColor.opacity(Self.bucketAlphas[i])))
            }
        }
        .onReceive(animTimer) { _ in
            animTime += 1.0 / 60.0
        }
    }
}
