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

// MARK: - Nuage de particules 3D lumineux (façon sculpture holographique)

private struct Particle3D {
    var x: Double      // [-1, 1]
    var y: Double      // [-1, 1]
    var z: Double      // [-1, 1]
    var phase: Double
    var radius: Double
    var brightness: Double
    var tint: Color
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
                // Fond studio sombre radial mettant en valeur les particules lumineuses (y compris en mode clair sable)
                RoundedRectangle(cornerRadius: max(6, p.rCard - 2), style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: p.isDark
                                ? [Color(hex: 0x20222A), Color(hex: 0x121318), Color(hex: 0x0A0A0D)]
                                : [Color(hex: 0x2D2922), Color(hex: 0x1D1A16), Color(hex: 0x14120F)],
                            center: .center,
                            startRadius: 20,
                            endRadius: max(geo.size.width, geo.size.height) * 0.72
                        )
                    )

                // Sous-vue isolée à 60 fps : ne redessine pas la barre de progression ni les textes à chaque frame
                ParticleFieldLayer(particles: particles, hoverNorm: hoverNorm, isHovering: isHovering)
                    .allowsHitTesting(false)

                // Surimpression basse : titre, barre lumineuse + étincelle ambre, moteur actif et astuce (rafraîchie à 2 Hz)
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    VStack(spacing: 10) {
                        Spacer()

                        Text(state.isFinalizingHD ? L.t("wait.finalizing_hd") : L.t("wait.generating"))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Color.white.opacity(0.94))

                        let prog = progressFraction
                        let barW = min(360.0, max(180.0, geo.size.width * 0.46))
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.16))
                                .frame(width: barW, height: 4)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.78), Color(hex: 0xF9CF87)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(12, barW * prog), height: 4)
                                .shadow(color: Color(hex: 0xF9CF87).opacity(0.55), radius: 5, x: 0, y: 0)

                            Image(systemName: "sparkle")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color(hex: 0xF9CF87))
                                .shadow(color: Color(hex: 0xE8A257).opacity(0.9), radius: 6, x: 0, y: 0)
                                .offset(x: max(4, barW * prog - 6))
                        }
                        .frame(width: barW, height: 18)

                        // Badge moteur actif
                        HStack(spacing: 6) {
                            Image(systemName: state.activeRunIsFast ? "bolt.fill" : "sparkles")
                                .font(.system(size: 10.5, weight: .bold))
                            Text(state.activeEngineBadge)
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundColor(Color(hex: 0xF9CF87))
                        .padding(.horizontal, 12)
                        .frame(height: 22)
                        .background(Capsule().fill(Color(hex: 0xE8A257).opacity(0.16)))

                        Text(tipText)
                            .font(.system(size: 11.5))
                            .foregroundColor(Color.white.opacity(0.54))
                            .lineLimit(1)
                            .padding(.horizontal, 24)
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
        if let path = sourceImagePath, let fromImg = Self.sampleImageCloud(path: path), fromImg.count > 250 {
            particles = fromImg
        } else {
            particles = Self.proceduralSculptureCloud(for: state.assetType)
        }
    }

    /// Transforme une image d'inspiration (ou l'aperçu en cours de finalisation HD) en nuage de particules 3D volumétrique.
    private static func sampleImageCloud(path: String) -> [Particle3D]? {
        guard let nsImg = NSImage(contentsOfFile: path),
              let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let side = 88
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

        var out: [Particle3D] = []
        out.reserveCapacity(1800)

        for row in 0..<side {
            for col in 0..<side {
                let idx = (row * side + col) * 4
                let a = Double(pixels[idx + 3]) / 255.0
                if a < 0.15 { continue }
                let r = Double(pixels[idx]) / 255.0
                let g = Double(pixels[idx + 1]) / 255.0
                let b = Double(pixels[idx + 2]) / 255.0
                let lum = 0.299 * r + 0.587 * g + 0.114 * b

                let nx = (Double(col) / Double(side - 1)) * 2.0 - 1.0
                let ny = (Double(row) / Double(side - 1)) * 2.0 - 1.0
                let radial = hypot(nx, ny)
                // Écarte les bords uniformes blancs/noirs pour isoler le sujet
                if radial > 0.96 && (lum > 0.92 || lum < 0.08) { continue }

                // Probabilité d'échantillonnage pondérée vers les détails
                let keepProb = 0.22 + 0.20 * abs(lum - 0.5)
                if Double.random(in: 0...1) > keepProb { continue }

                let shellZ = sqrt(max(0.0, 1.0 - min(1.0, radial * radial))) * 0.42
                let reliefZ = (lum - 0.45) * 0.35
                let sign = Bool.random() ? 1.0 : -1.0
                let z = sign * (shellZ * 0.65 + Double.random(in: -0.08...0.08)) + reliefZ

                // Mélange couleur réelle + éclat poussière d'étoile argent/ambre
                let mixW = 0.42
                let cr = min(1.0, r * (1.0 - mixW) + mixW * 0.95)
                let cgCol = min(1.0, g * (1.0 - mixW) + mixW * 0.93)
                let cb = min(1.0, b * (1.0 - mixW) + mixW * 0.90)

                out.append(Particle3D(
                    x: nx * 0.85,
                    y: ny * 0.85,
                    z: z,
                    phase: Double.random(in: 0...(Double.pi * 2)),
                    radius: Double.random(in: 1.0...2.0),
                    brightness: 0.45 + 0.55 * max(lum, 0.35),
                    tint: Color(red: cr, green: cgCol, blue: cb)
                ))
            }
        }
        return out.count > 1750 ? Array(out.shuffled().prefix(1750)) : out
    }

    /// Sculpture 3D procédurale en nuage de points (couronne/buste façon référence, héros, relique ou pics).
    private static func proceduralSculptureCloud(for assetType: AssetType) -> [Particle3D] {
        var pts: [Particle3D] = []
        let count = 1650
        pts.reserveCapacity(count)

        let silver = Color(red: 0.91, green: 0.92, blue: 0.95)
        let warmDust = Color(hex: 0xF9CF87)
        let cyanDust = Color(hex: 0x7DD3E8)

        for i in 0..<count {
            let u = Double.random(in: 0...1)
            let v = Double.random(in: 0...1)
            let theta = u * Double.pi * 2.0
            let isAccent = (i % 13 == 0)
            let tint = isAccent ? (i % 26 == 0 ? warmDust : cyanDust) : silver

            var x = 0.0, y = 0.0, z = 0.0
            var bright = Double.random(in: 0.45...1.0)

            switch assetType {
            case .portrait:
                if i < 1180 {
                    // Visage / masque sculpté ovoïde
                    let phi = acos(2.0 * v - 1.0)
                    let jawPinch = 1.0 - 0.24 * max(0.0, cos(phi))
                    let rx = 0.54 * sin(phi) * jawPinch
                    let ry = 0.68 * cos(phi)
                    let rz = 0.48 * sin(phi) * jawPinch
                    let jitter = Double.random(in: 0.90...1.08)
                    x = rx * cos(theta) * jitter
                    y = ry * jitter + 0.14
                    z = rz * sin(theta) * jitter
                } else {
                    // 5 pointes de couronne lumineuses qui montent vers le haut
                    let spireIdx = i % 5
                    let spireAngles: [Double] = [-0.62, -0.30, 0.0, 0.30, 0.62]
                    let spireHeights: [Double] = [0.56, 0.44, 0.72, 0.44, 0.56]
                    let a = spireAngles[spireIdx]
                    let hFrac = pow(v, 0.75)
                    let taper = (1.0 - hFrac) * 0.12
                    x = sin(a) * 0.52 + Double.random(in: -taper...taper)
                    y = -0.34 - hFrac * spireHeights[spireIdx]
                    z = cos(a) * 0.36 - 0.16 + Double.random(in: -taper...taper)
                    bright = 0.55 + 0.45 * (1.0 - hFrac * 0.5)
                }

            case .sprite:
                if i < 380 {
                    // Tête
                    let phi = acos(2.0 * v - 1.0)
                    let r = 0.22 * Double.random(in: 0.90...1.08)
                    x = r * sin(phi) * cos(theta)
                    y = -0.62 + r * cos(phi)
                    z = r * sin(phi) * sin(theta)
                } else if i < 1250 {
                    // Torse + cape dynamique
                    let tY = v * 1.15 - 0.38
                    let flare = tY < 0 ? (0.42 - abs(tY + 0.15) * 0.45) : (0.34 + tY * 0.28)
                    let r = max(0.12, flare) * Double.random(in: 0.84...1.08)
                    x = r * cos(theta)
                    y = tY
                    z = r * 0.65 * sin(theta)
                } else {
                    // Anneau d'aura gravitationnelle
                    let r = 0.68 + Double.random(in: -0.06...0.06)
                    x = r * cos(theta)
                    y = 0.52 + Double.random(in: -0.05...0.05) + sin(theta * 2) * 0.08
                    z = r * sin(theta)
                }

            case .object:
                if i < 1250 {
                    // Cristal / gemme octaédrique facetté
                    let h = v * 2.0 - 1.0
                    let env = max(0.02, 1.0 - abs(h))
                    let facet = 0.85 + 0.15 * abs(cos(theta * 3.0))
                    let r = env * 0.64 * facet * Double.random(in: 0.88...1.06)
                    x = r * cos(theta)
                    y = h * 0.84
                    z = r * sin(theta)
                } else {
                    // Anneau orbital incliné
                    let r = 0.86 + Double.random(in: -0.05...0.05)
                    let ax = r * cos(theta)
                    let az = r * sin(theta)
                    x = ax
                    y = ax * 0.34 + Double.random(in: -0.03...0.03)
                    z = az
                }

            case .decor:
                // Chaîne de pics et citadelle flottante
                let gx = (u * 2.0 - 1.0) * 1.05
                let gz = (v * 2.0 - 1.0) * 0.72
                let peak1 = exp(-((gx + 0.32) * (gx + 0.32) + (gz - 0.05) * (gz - 0.05)) * 7.5) * 0.88
                let peak2 = exp(-((gx - 0.36) * (gx - 0.36) + (gz + 0.10) * (gz + 0.10)) * 9.0) * 0.70
                let peak3 = exp(-(gx * gx + (gz + 0.22) * (gz + 0.22)) * 12.0) * 0.55
                let elev = peak1 + peak2 + peak3 + Double.random(in: -0.03...0.03)
                x = gx
                y = 0.44 - elev
                z = gz
            }

            pts.append(Particle3D(
                x: x, y: y, z: z,
                phase: Double.random(in: 0...(Double.pi * 2)),
                radius: Double.random(in: 0.95...1.95),
                brightness: bright,
                tint: tint
            ))
        }
        return pts
    }
}

/// Calque isolé à 60 fps pour les particules 3D (évite de réévaluer les textes/barres SwiftUI à chaque frame).
private struct ParticleFieldLayer: View {
    let particles: [Particle3D]
    let hoverNorm: CGPoint
    let isHovering: Bool

    @State private var animTime: Double = 0.35
    private let animTimer = Timer.publish(every: 1.0 / 60.0, on: .main, in: .common).autoconnect()

    var body: some View {
        Canvas { gc, size in
            let t = animTime
            let cx = size.width * 0.5
            let cy = size.height * 0.46
            let scaleBase = min(size.width, size.height) * 0.36

            let mouseYaw = isHovering ? (Double(hoverNorm.x) - 0.5) * 0.65 : 0.0
            let mousePitch = isHovering ? (Double(hoverNorm.y) - 0.5) * 0.42 : 0.0
            let yaw = t * 0.36 + mouseYaw
            let pitch = sin(t * 0.28) * 0.12 + mousePitch

            let cosY = cos(yaw), sinY = sin(yaw)
            let cosX = cos(pitch), sinX = sin(pitch)

            for pt in particles {
                let breathe = 1.0 + 0.028 * sin(t * 1.45 + pt.phase)
                let driftY = 0.016 * sin(t * 0.9 + pt.phase * 1.7)
                let driftX = 0.012 * cos(t * 1.1 + pt.phase * 1.3)

                let px = pt.x * breathe + driftX
                let py = pt.y * breathe + driftY
                let pz = pt.z * breathe

                let rx = px * cosY - pz * sinY
                let rz1 = px * sinY + pz * cosY
                let ry = py * cosX - rz1 * sinX
                let rz = py * sinX + rz1 * cosX

                let persp = 2.55 / max(0.8, 2.55 - rz)
                let sx = cx + CGFloat(rx * persp) * scaleBase
                let sy = cy + CGFloat(ry * persp) * scaleBase

                let depthNorm = max(0.0, min(1.0, (rz + 1.15) / 2.3))
                let twinkle = 0.75 + 0.25 * sin(t * 2.8 + pt.phase * 3.1)
                let alpha = min(1.0, (0.20 + 0.80 * depthNorm) * pt.brightness * twinkle)
                let r = CGFloat(pt.radius * (0.72 + 0.72 * depthNorm) * persp)

                if r > 0.5 && alpha > 0.05 {
                    if depthNorm > 0.65 && pt.brightness > 0.76 {
                        let hr = r * 2.3
                        let hRect = CGRect(x: sx - hr, y: sy - hr, width: hr * 2, height: hr * 2)
                        gc.fill(Path(ellipseIn: hRect), with: .color(pt.tint.opacity(alpha * 0.22)))
                    }
                    let rect = CGRect(x: sx - r, y: sy - r, width: r * 2, height: r * 2)
                    gc.fill(Path(ellipseIn: rect), with: .color(pt.tint.opacity(alpha)))
                }
            }
        }
        .onReceive(animTimer) { _ in
            animTime += 1.0 / 60.0
        }
    }
}
