import AppKit
import Combine
import SwiftUI
import Vision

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
        if CommandLine.arguments.contains("--waiting-preview-live") { return 2 }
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
        .task {
            // Tâche liée à la vue (et non recréée à chaque rafraîchissement) : l'astuce change bien toutes les 8 s.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                tipIndex = (tipIndex + 1) % 4
            }
        }
    }

    private var headerStrip: some View {
        let total = max(1, state.progressTotal)
        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        return HStack(spacing: 10) {
            if state.isGenerating {
                ProgressView().controlSize(.small)
                Text(state.isFinalizingHD ? L.t("wait.finalizing_hd") : L.t("gen.running", max(1, state.progressCurrent), total))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(p.text)
                    .lineLimit(1)
                TimelineView(.periodic(from: .now, by: 1.0)) { ctx in
                    let elapsed = max(0, Int(ctx.date.timeIntervalSince(state.generationStartedAt ?? ctx.date)))
                    Text(String(format: "%d:%02d", elapsed / 60, elapsed % 60))
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundColor(p.textMuted)
                }
                Button(L.t("gen.cancel")) { state.cancelGeneration() }
                    .controlSize(.small)
                    .help(L.t("gen.cancel.help"))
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

            // Pastilles d'avancement : "B · HD" lors d'une finalisation HD, sinon A / B / C / D
            if state.isFinalizingHD {
                let done = !state.isGenerating
                HStack(spacing: 4) {
                    Image(systemName: done ? "checkmark" : "sparkles").font(.system(size: 9, weight: .bold))
                    Text("\(state.selectedVariantId) · HD").font(.system(size: 10.5, weight: .bold))
                }
                .foregroundColor(done ? p.okPillInk : p.onAccent)
                .padding(.horizontal, 8)
                .frame(height: 20)
                .background(Capsule().fill(done ? p.okPillBg : p.accent))
            } else {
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
        let total = max(1, min(state.progressTotal, 8))
        let letters = ["A", "B", "C", "D", "E", "F", "G", "H"]
        let cols = total == 1 ? 1 : (total <= 4 ? 2 : 3)
        let rows = max(1, Int(ceil(Double(total) / Double(cols))))

        return GeometryReader { geo in
            let spacing: CGFloat = 12
            let cardH = max(160, (geo.size.height - CGFloat(rows - 1) * spacing) / CGFloat(rows))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing), count: cols), spacing: spacing) {
                ForEach(0..<total, id: \.self) { idx in
                    let id = state.isFinalizingHD ? state.selectedVariantId : letters[idx]
                    let doneVariant = state.partialVariants.first(where: { $0.id == id })
                    let isCurrent = state.isGenerating && (idx + 1 == state.progressCurrent) && doneVariant == nil
                    let hdSourceImg: NSImage? = (state.isFinalizingHD && doneVariant == nil)
                        ? state.finalizingSourcePath.flatMap { ImageCache.shared.image(at: $0, maxPixelSize: 512) }
                        : nil

                    ZStack {
                        RoundedRectangle(cornerRadius: p.rControl, style: .continuous)
                            .fill(p.mediaBg)

                        if let v = doneVariant, let img = ImageCache.shared.image(at: v.previewPath, maxPixelSize: 512) ?? ImageCache.shared.image(at: v.masterPath, maxPixelSize: 512) {
                            Image(nsImage: img)
                                .interpolation(.none)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .padding(12)
                        } else {
                            // Lors d'une finalisation HD, affiche l'aperçu source en filigrane doux sous l'indicateur
                            if let src = hdSourceImg {
                                Image(nsImage: src)
                                    .interpolation(.high)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .padding(20)
                                    .opacity(0.32)
                                    .blur(radius: 2)
                            }

                            VStack(spacing: 10) {
                                if isCurrent {
                                    ProgressView().controlSize(.regular)
                                    Text(state.isFinalizingHD ? L.t("wait.finalizing_hd") : L.t("wait.slot.active"))
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(p.accentText)
                                    if state.isFinalizingHD {
                                        Text("\(state.customWidth) × \(state.customHeight) px · \(L.t("fast.badge.hd"))")
                                            .font(.system(size: 11.5).monospacedDigit())
                                            .foregroundColor(p.textMuted)
                                    }
                                } else {
                                    Image(systemName: "clock")
                                        .font(.system(size: 20))
                                        .foregroundColor(p.textMuted.opacity(0.6))
                                    Text(L.t("wait.slot.queued"))
                                        .font(.system(size: 11.5))
                                        .foregroundColor(p.textMuted)
                                }
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: p.rControl, style: .continuous)
                                    .fill(hdSourceImg != nil ? Color.black.opacity(0.55) : Color.clear)
                            )
                        }

                        VStack {
                            HStack {
                                Text(state.isFinalizingHD ? "\(L.t("board.proposal", id)) · HD" : L.t("board.proposal", id))
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 9)
                                    .frame(height: 22)
                                    .background(Capsule().fill(Color.black.opacity(0.72)))
                                Spacer()
                                if doneVariant != nil {
                                    Text(L.t("wait.slot.done"))
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(p.okPillInk)
                                        .padding(.horizontal, 8)
                                        .frame(height: 22)
                                        .background(Capsule().fill(p.okPillBg))
                                } else if state.isFinalizingHD {
                                    Text("\(state.customWidth) × \(state.customHeight) px")
                                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                                        .foregroundColor(p.onAccent)
                                        .padding(.horizontal, 8)
                                        .frame(height: 22)
                                        .background(Capsule().fill(p.accent))
                                }
                            }
                            Spacer()
                        }
                        .padding(12)
                    }
                    .frame(maxWidth: .infinity, minHeight: cardH, maxHeight: cardH)
                    .clipShape(RoundedRectangle(cornerRadius: p.rControl, style: .continuous))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
            .task(id: Int(w / max(h, 1) * 100)) {
                // Boucle de jeu liée à la vue : s'arrête quand l'écran d'attente disparaît,
                // et ralentit au repos (balle posée, plus d'étincelles).
                let aspect = Double(w / max(h, 1))
                while !Task.isCancelled {
                    let idle = !launched && sparks.isEmpty
                    try? await Task.sleep(nanoseconds: idle ? 100_000_000 : 16_666_667)
                    stepPhysics(aspect: aspect)
                }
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

// MARK: - Hologramme 3D dynamique (sujet de référence détouré par Vision, logo local, ou sculpture par défaut)

private struct Particle3D {
    var x: Float        // [-1, 1]
    var y: Float        // [-1, 1]
    var z: Float        // [-1, 1]
    var nx: Float       // Normale 3D pour effet Fresnel (bords holographiques brillants)
    var ny: Float
    var nz: Float
    var phase: Float
    var size: Float     // Micro-grain fin : 0.8 à 1.5 px
    var weight: Float   // Luminosité intrinsèque
    var isAccent: Bool  // Points lumineux spéciaux
}

private struct ParticleSculptureCanvas: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    let tipText: String

    @State private var particles: [Particle3D] = []
    @State private var isSubjectCloud: Bool = false
    @State private var isLogoCloud: Bool = false
    @State private var loadedKey: String = ""
    @State private var hoverNorm: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var isHovering: Bool = false
    @State private var appearDate: Date = Date()

    /// Image locale facultative affichée en hologramme sans référence (jamais embarquée dans l'appli).
    nonisolated private static var defaultLogoPath: String? {
        let path = Paths.dataRoot.appendingPathComponent("holo_default.png").path
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }

    private var sourceImagePath: String? {
        if let cliRefIdx = CommandLine.arguments.firstIndex(of: "--waiting-ref"),
           cliRefIdx + 1 < CommandLine.arguments.count {
            let pth = CommandLine.arguments[cliRefIdx + 1]
            if FileManager.default.fileExists(atPath: pth) { return pth }
        }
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
        let estPerItem = state.activeRunIsFast ? 4.5 : 18.0
        let inFlight = min(0.88, (elapsed.truncatingRemainder(dividingBy: estPerItem)) / estPerItem)
        return min(0.97, max(0.06, (readyCount + inFlight) / Double(total)))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // Baie holographique sombre à halo cyan profond
                RoundedRectangle(cornerRadius: max(6, p.rCard - 2), style: .continuous)
                    .fill(
                        RadialGradient(
                            colors: p.isDark
                                ? [Color(hex: 0x0E1D28), Color(hex: 0x0A1118), Color(hex: 0x07090D)]
                                : [Color(hex: 0x13222D), Color(hex: 0x0D151C), Color(hex: 0x090C10)],
                            center: UnitPoint(x: 0.5, y: 0.46),
                            startRadius: 16,
                            endRadius: max(geo.size.width, geo.size.height) * 0.68
                        )
                    )

                // Sous-vue isolée à 60 fps : nuage holographique + lignes de scan + faisceau projecteur
                ParticleFieldLayer(
                    particles: particles,
                    isSubjectMode: isSubjectCloud,
                    isLogoMode: isLogoCloud,
                    hoverNorm: hoverNorm,
                    isHovering: isHovering,
                    appearDate: appearDate
                )
                .allowsHitTesting(false)

                // Étiquette holographique discrète en haut à gauche
                VStack {
                    HStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color(hex: 0x7DD3E8))
                                .frame(width: 6, height: 6)
                                .shadow(color: Color(hex: 0x7DD3E8), radius: 4)
                            Text(isSubjectCloud ? "HOLO-SCAN · \(L.t("wait.holo.subject"))" : "HOLO-SCAN")
                                .font(.system(size: 10, weight: .semibold).monospaced())
                                .foregroundColor(Color(hex: 0xA8E8FF).opacity(0.82))
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 22)
                        .background(Capsule().fill(Color(hex: 0x7DD3E8).opacity(0.10)))

                        Spacer()

                    }
                    .padding(12)
                    Spacer()
                }

                // Surimpression basse : titre, barre holographique lumineuse, moteur actif et astuce (2 Hz)
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    VStack(spacing: 9) {
                        Spacer()

                        Text(state.isFinalizingHD ? L.t("wait.finalizing_hd") : L.t("wait.generating"))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(Color(hex: 0xE8F8FF).opacity(0.90))

                        let prog = progressFraction
                        let barW = min(350.0, max(180.0, geo.size.width * 0.44))
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color(hex: 0x7DD3E8).opacity(0.16))
                                .frame(width: barW, height: 3.5)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: 0x7DD3E8), Color(hex: 0xE8FAFF)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(10, barW * prog), height: 3.5)
                                .shadow(color: Color(hex: 0x7DD3E8).opacity(0.65), radius: 5, x: 0, y: 0)

                            Image(systemName: "sparkle")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Color(hex: 0xF9CF87))
                                .shadow(color: Color(hex: 0xE8A257).opacity(0.95), radius: 6, x: 0, y: 0)
                                .offset(x: max(2, barW * prog - 6))
                        }
                        .frame(width: barW, height: 18)

                        HStack(spacing: 5) {
                            Image(systemName: state.activeRunIsFast ? "bolt.fill" : "sparkles")
                                .font(.system(size: 10, weight: .bold))
                            Text(state.activeEngineBadge)
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundColor(Color(hex: 0xF9CF87))

                        Text(tipText)
                            .font(.system(size: 11))
                            .foregroundColor(Color(hex: 0xB8DCEB).opacity(0.48))
                            .lineLimit(1)
                            .padding(.horizontal, 28)
                    }
                    .padding(.bottom, 20)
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
            .onAppear {
                rebuildCloudIfNeeded()
            }
            .onChange(of: state.assetType) { _, _ in rebuildCloudIfNeeded() }
            .onChange(of: state.finalizingSourcePath) { _, _ in rebuildCloudIfNeeded() }
            .onChange(of: state.sessionReferences.count) { _, _ in rebuildCloudIfNeeded() }
        }
    }

    private func rebuildCloudIfNeeded() {
        let key = "\(sourceImagePath ?? Self.defaultLogoPath ?? "none")|\(state.assetType.rawValue)"
        guard key != loadedKey || particles.isEmpty else { return }
        loadedKey = key
        appearDate = Date()
        let source = sourceImagePath
        let type = state.assetType
        if particles.isEmpty { particles = Self.proceduralSculptureCloud(for: type) }
        // Masque Vision + échantillonnage : hors du thread principal (sinon l'écran d'attente gèle à son apparition).
        Task.detached(priority: .userInitiated) {
            var cloud: [Particle3D] = []
            var subject = false, logo = false
            if let path = source, let sampled = Self.sampleSubjectHoloCloud(path: path), sampled.count > 600 {
                cloud = sampled; subject = true
            } else if let path = Self.defaultLogoPath, let sampled = Self.sampleLogoCloud(path: path), sampled.count > 600 {
                cloud = sampled; logo = true
            } else {
                cloud = Self.proceduralSculptureCloud(for: type)
            }
            let result = cloud, isSubject = subject, isLogo = logo
            await MainActor.run {
                guard loadedKey == key else { return }
                particles = result
                isSubjectCloud = isSubject
                isLogoCloud = isLogo
                appearDate = Date()
            }
        }
    }

    /// Logo plat : remplissage régulier des parties opaques, les vides (lettres, ajours) restent nets.
    nonisolated private static func sampleLogoCloud(path: String) -> [Particle3D]? {
        guard let nsImg = ImageCache.shared.image(at: path, maxPixelSize: 600),
              let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let side = 300
        var rgba = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(
            data: &rgba, width: side, height: side,
            bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        var out: [Particle3D] = []
        for r in 0..<side {
            for c in 0..<side {
                let i = (r * side + c) * 4
                if rgba[i + 3] < 170 { continue }
                let lum = Float(rgba[i]) / Float(rgba[i + 3])
                out.append(Particle3D(
                    x: (Float(c) / Float(side - 1)) * 1.92 - 0.96,
                    y: (Float(r) / Float(side - 1)) * 1.92 - 0.96,
                    z: Float.random(in: -0.012...0.012),
                    nx: 0, ny: 0, nz: 1,
                    phase: Float.random(in: 0...(Float.pi * 2)),
                    size: Float.random(in: 1.15...1.35),
                    weight: min(1.0, 0.45 + lum * 0.75),
                    isAccent: false
                ))
            }
        }
        return out.count > 20000 ? Array(out.shuffled().prefix(20000)) : out
    }

    // MARK: - Scan holographique 3D du sujet de l'image de référence (détourage Apple Vision Neural Engine + relief Sobel)

    nonisolated private static func sampleSubjectHoloCloud(path: String) -> [Particle3D]? {
        guard let nsImg = ImageCache.shared.image(at: path, maxPixelSize: 512),
              let cg = nsImg.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }

        let side = 160
        var rgba = [UInt8](repeating: 0, count: side * side * 4)
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: &rgba, width: side, height: side,
            bitsPerComponent: 8, bytesPerRow: side * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        // 1. Masque de premier plan exact via Apple Vision (détoure le sujet sur n'importe quel fond)
        var fgMask = computeVisionForegroundMask(cgImage: cg, side: side)

        // Calcul luminance & alpha
        var lumMap = [Float](repeating: 0, count: side * side)
        var alphaMap = [Float](repeating: 0, count: side * side)
        for i in 0..<(side * side) {
            let p = i * 4
            alphaMap[i] = Float(rgba[p + 3]) / 255.0
            lumMap[i] = (0.299 * Float(rgba[p]) + 0.587 * Float(rgba[p + 1]) + 0.114 * Float(rgba[p + 2])) / 255.0
        }

        // Si l'image a déjà une transparence native (ex. PNG détouré), on l'utilise directement
        let transparentRatio = alphaMap.reduce(0) { $0 + ($1 < 0.2 ? 1 : 0) }
        if transparentRatio > (side * side) / 10 {
            fgMask = alphaMap
        } else if fgMask == nil {
            // Repli robuste si Vision indisponible : comparaison couleur médiane des bords
            let cornerRGB: [(Float, Float, Float)] = [0, side - 1, (side - 1) * side, side * side - 1].map { idx in
                (Float(rgba[idx * 4]) / 255.0, Float(rgba[idx * 4 + 1]) / 255.0, Float(rgba[idx * 4 + 2]) / 255.0)
            }
            let bgR = cornerRGB.map(\.0).reduce(0, +) / 4.0
            let bgG = cornerRGB.map(\.1).reduce(0, +) / 4.0
            let bgB = cornerRGB.map(\.2).reduce(0, +) / 4.0
            var m = [Float](repeating: 0, count: side * side)
            for i in 0..<(side * side) {
                let dr = Float(rgba[i * 4]) / 255.0 - bgR
                let dg = Float(rgba[i * 4 + 1]) / 255.0 - bgG
                let db = Float(rgba[i * 4 + 2]) / 255.0 - bgB
                let dist = sqrt(dr * dr + dg * dg + db * db)
                m[i] = dist > 0.11 ? 1.0 : 0.0
            }
            fgMask = m
        }

        guard let mask = fgMask else { return nil }

        // Boîte englobante du sujet pour le recentrer et le mettre à l'échelle idéalement
        var minX = side, maxX = 0, minY = side, maxY = 0
        for r in 0..<side {
            for c in 0..<side where mask[r * side + c] > 0.35 {
                if c < minX { minX = c }; if c > maxX { maxX = c }
                if r < minY { minY = r }; if r > maxY { maxY = r }
            }
        }
        guard maxX > minX + 10, maxY > minY + 10 else { return nil }
        let span = Float(max(maxX - minX, maxY - minY))
        let midX = Float(minX + maxX) * 0.5
        let midY = Float(minY + maxY) * 0.5

        // Distance approximative au bord du masque (pour un volume 3D bombé qui épouse exactement la silhouette)
        var edgeDist = [Float](repeating: 0, count: side * side)
        for r in 1..<(side - 1) {
            for c in 1..<(side - 1) {
                let idx = r * side + c
                if mask[idx] <= 0.35 { continue }
                let mUp = mask[(r - 1) * side + c]
                let mDn = mask[(r + 1) * side + c]
                let mLt = mask[r * side + (c - 1)]
                let mRt = mask[r * side + (c + 1)]
                let isBoundary = (mUp < 0.35 || mDn < 0.35 || mLt < 0.35 || mRt < 0.35)
                edgeDist[idx] = isBoundary ? 0.05 : 1.0
            }
        }
        // Lissage 4 passes pour obtenir un profil de profondeur bombé organique
        for _ in 0..<5 {
            var next = edgeDist
            for r in 1..<(side - 1) {
                for c in 1..<(side - 1) {
                    let idx = r * side + c
                    if mask[idx] <= 0.35 { next[idx] = 0; continue }
                    let avg = (edgeDist[idx - 1] + edgeDist[idx + 1] + edgeDist[idx - side] + edgeDist[idx + side]) * 0.25
                    next[idx] = min(edgeDist[idx], avg + 0.14)
                }
            }
            edgeDist = next
        }

        var out: [Particle3D] = []
        out.reserveCapacity(11000)

        // Passe 1 : points prioritaires (contour du sujet + traits du visage/objet : lunettes, yeux, cheveux, plis)
        var interiorCandidates: [Particle3D] = []
        interiorCandidates.reserveCapacity(9000)

        for r in 1..<(side - 1) {
            for c in 1..<(side - 1) {
                let idx = r * side + c
                let m = mask[idx]
                if m < 0.35 { continue }

                let lum = lumMap[idx]
                // Filtre Sobel 3x3 pour capter finement lunettes, yeux, sourcils, barbe, col
                let tl = lumMap[idx - side - 1], tc = lumMap[idx - side], tr = lumMap[idx - side + 1]
                let ml = lumMap[idx - 1],                                 mr = lumMap[idx + 1]
                let bl = lumMap[idx + side - 1], bc = lumMap[idx + side], br = lumMap[idx + side + 1]
                let gx = (tr + 2 * mr + br) - (tl + 2 * ml + bl)
                let gy = (bl + 2 * bc + br) - (tl + 2 * tc + tr)
                let edge = min(1.0, hypot(gx, gy) * 1.85)

                let mgx = mask[idx + 1] - mask[idx - 1]
                let mgy = mask[idx + side] - mask[idx - side]
                let silhouetteEdge = min(1.0, hypot(mgx, mgy) * 1.9)

                let isScanSlice = (r % 6 == 0) && (c % 2 == 0)
                let isFeature = edge > 0.24 || silhouetteEdge > 0.25

                let nx = (Float(c) - midX) / (span * 0.52)
                let ny = (Float(r) - midY) / (span * 0.52)
                let dome = sqrt(max(0.0, min(1.0, edgeDist[idx]))) * 0.30
                // Relief 3D : traits marqués légèrement en saillie + modelé par luminance
                let relief = (lum - 0.50) * 0.08 + edge * 0.075
                let z = dome + relief + Float.random(in: -0.006...0.006)

                if isFeature {
                    // Contour ou détail fort : brillant, net, prioritaire
                    let strength = max(edge, silhouetteEdge)
                    let snx = silhouetteEdge > 0.25 ? -mgx : -gx * 0.6
                    let sny = silhouetteEdge > 0.25 ? -mgy : -gy * 0.6
                    let snz: Float = 0.32
                    let invL = 1.0 / max(0.001, sqrt(snx * snx + sny * sny + snz * snz))

                    // Double grain sur les traits très forts (lunettes, yeux, silhouette)
                    let reps = strength > 0.62 ? 2 : 1
                    for _ in 0..<reps {
                        let jitter: Float = reps > 1 ? Float.random(in: -0.004...0.004) : 0
                        out.append(Particle3D(
                            x: nx + jitter,
                            y: ny + jitter,
                            z: z,
                            nx: snx * invL,
                            ny: sny * invL,
                            nz: snz * invL,
                            phase: Float.random(in: 0...(Float.pi * 2)),
                            size: 1.05 + strength * 0.55,
                            weight: min(1.0, 0.72 + strength * 0.38),
                            isAccent: false
                        ))
                    }
                } else {
                    // Volume intérieur doux (brume holographique + tranches de scan horizontales)
                    let prob: Float = isScanSlice ? 0.55 : (0.14 + (1.0 - lum) * 0.16)
                    if Float.random(in: 0...1) > prob { continue }
                    let snx = nx * 0.45
                    let sny = ny * 0.45
                    let snz: Float = 0.82
                    let invL = 1.0 / max(0.001, sqrt(snx * snx + sny * sny + snz * snz))
                    interiorCandidates.append(Particle3D(
                        x: nx,
                        y: ny,
                        z: z,
                        nx: snx * invL,
                        ny: sny * invL,
                        nz: snz * invL,
                        phase: Float.random(in: 0...(Float.pi * 2)),
                        size: isScanSlice ? 1.05 : Float.random(in: 0.85...1.25),
                        weight: isScanSlice ? 0.54 : min(0.58, 0.26 + (1.0 - lum) * 0.28),
                        isAccent: false
                    ))
                }
            }
        }
        // Priorité absolue aux traits/contours, complétés par le volume intérieur jusqu'à 10 500 grains
        let maxTotal = 10500
        if out.count > 7500 {
            out = Array(out.shuffled().prefix(7500))
        }
        let room = max(0, maxTotal - out.count)
        if interiorCandidates.count > room {
            out.append(contentsOf: interiorCandidates.shuffled().prefix(room))
        } else {
            out.append(contentsOf: interiorCandidates)
        }
        return out
    }

    /// Détourage instantané du sujet via Apple Vision Neural Engine (macOS 14+), lecture directe du CVPixelBuffer float32.
    private static func computeVisionForegroundMask(cgImage: CGImage, side: Int) -> [Float]? {
        guard #available(macOS 14.0, *) else { return nil }
        let req = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([req])
            guard let obs = req.results?.first, !obs.allInstances.isEmpty else { return nil }
            let pixelBuf = try obs.generateScaledMaskForImage(forInstances: obs.allInstances, from: handler)
            CVPixelBufferLockBaseAddress(pixelBuf, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(pixelBuf, .readOnly) }

            let bw = CVPixelBufferGetWidth(pixelBuf)
            let bh = CVPixelBufferGetHeight(pixelBuf)
            guard bw > 0, bh > 0, let base = CVPixelBufferGetBaseAddress(pixelBuf) else { return nil }
            let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuf)
            let fmt = CVPixelBufferGetPixelFormatType(pixelBuf)

            var out = [Float](repeating: 0, count: side * side)
            if fmt == kCVPixelFormatType_OneComponent32Float {
                let floatsPerRow = bytesPerRow / MemoryLayout<Float>.stride
                let ptr = base.assumingMemoryBound(to: Float.self)
                for r in 0..<side {
                    let sr = min(bh - 1, (r * bh) / side)
                    let rowBase = sr * floatsPerRow
                    for c in 0..<side {
                        let sc = min(bw - 1, (c * bw) / side)
                        out[r * side + c] = ptr[rowBase + sc]
                    }
                }
            } else {
                let ptr = base.assumingMemoryBound(to: UInt8.self)
                for r in 0..<side {
                    let sr = min(bh - 1, (r * bh) / side)
                    let rowBase = sr * bytesPerRow
                    for c in 0..<side {
                        let sc = min(bw - 1, (c * bw) / side)
                        out[r * side + c] = Float(ptr[rowBase + sc]) / 255.0
                    }
                }
            }
            return out
        } catch {
            return nil
        }
    }

    /// Sculpture 3D volumétrique dense (~8 600 micro-grains argentés) avec coque Fresnel + brume flottante périphérique.
    nonisolated private static func proceduralSculptureCloud(for assetType: AssetType) -> [Particle3D] {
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
                weight: weight,
                isAccent: false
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

/// Calque holographique 3D isolé à 60 fps : 6 passes d'opacité cyan-argent + balayage scanner + grille projecteur (< 3 % CPU).
private struct ParticleFieldLayer: View {
    let particles: [Particle3D]
    let isSubjectMode: Bool
    let isLogoMode: Bool
    let hoverNorm: CGPoint
    let isHovering: Bool
    let appearDate: Date

    @State private var startDate = Date()

    private static let bucketAlphas: [Double] = [0.14, 0.26, 0.42, 0.60, 0.80, 0.96]

    var body: some View {
        // TimelineView(.animation) se met en pause quand la fenêtre est masquée ou réduite, contrairement à un Timer.
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { tl in
        Canvas { gc, size in
            let t = Float(0.45 + tl.date.timeIntervalSince(startDate))
            let cx = Float(size.width * 0.5)
            let cy = Float(size.height * (isLogoMode ? 0.39 : isSubjectMode ? 0.45 : 0.44))
            let scaleBase = Float(min(size.width, size.height) * (isLogoMode ? 0.37 : isSubjectMode ? 0.39 : 0.44))

            // Vacillement global réaliste du projecteur holographique (harmoniques douces + micro-baisses fugaces)
            let flickerWave: Float = 0.94 + 0.05 * sin(t * 7.3) + 0.03 * sin(t * 17.9 + 1.1) + 0.02 * cos(t * 29.4)
            let microDipTrigger = sin(t * 1.37) * sin(t * 4.83)
            let holoFlicker: Float = max(0.76, min(1.06, flickerWave - (microDipTrigger > 0.90 ? 0.14 : 0.0)))

            // 1. Discrets anneaux de projecteur holographique sous le modèle (pulsent avec le projecteur)
            let baseY = size.height * 0.80
            for ringIdx in 0..<3 {
                let rw = size.width * (0.22 + CGFloat(ringIdx) * 0.09)
                let rh = rw * 0.19
                let rect = CGRect(x: size.width * 0.5 - rw * 0.5, y: baseY - rh * 0.5, width: rw, height: rh)
                gc.stroke(
                    Path(ellipseIn: rect),
                    with: .color(Color(hex: 0x7DD3E8).opacity((0.11 - Double(ringIdx) * 0.03) * Double(holoFlicker))),
                    lineWidth: 0.9
                )
            }

            // 2. Scanlines holographiques ultra-fines en arrière-plan
            var scanPath = Path()
            var syLine: CGFloat = 6
            while syLine < size.height {
                scanPath.move(to: CGPoint(x: 0, y: syLine))
                scanPath.addLine(to: CGPoint(x: size.width, y: syLine))
                syLine += 5
            }
            gc.stroke(scanPath, with: .color(Color(hex: 0x7DD3E8).opacity(0.025 * Double(holoFlicker))), lineWidth: 0.6)

            // 3. Rotation 3D :
            // - Sujet référence : balancement ±26° pour garder le visage lisible tout en montrant le relief 3D
            // - Logo / sculpture : orbite 360° cinématique inclinée (angle trois-quarts dynamique)
            let mouseYaw: Float = isHovering ? (Float(hoverNorm.x) - 0.5) * 0.85 : 0.0
            let mousePitch: Float = isHovering ? (Float(hoverNorm.y) - 0.5) * 0.48 : 0.0
            let spin = (t - 0.45) * 0.7
            let yaw: Float = isLogoMode
                ? (spin - 0.85 * sin(spin) + mouseYaw)
                : isSubjectMode
                ? (sin(t * 0.65) * 0.44 + mouseYaw)
                : (t * 0.42 + 0.55 + mouseYaw)
            let pitch: Float = isLogoMode
                ? (sin(t * 0.42) * 0.07 + mousePitch)
                : isSubjectMode
                ? (sin(t * 0.42) * 0.10 + mousePitch)
                : (0.28 + sin(t * 0.32) * 0.09 + mousePitch)

            let cosY = cos(yaw), sinY = sin(yaw)
            let cosX = cos(pitch), sinX = sin(pitch)

            // Phase de matérialisation douce à l'apparition (0.9 s)
            let age = Float(max(0.0, Date().timeIntervalSince(appearDate)))
            let materialize = min(1.0, age / 0.85)
            let scatter = pow(1.0 - materialize, 2.0) * 0.45

            // Onde de balayage holographique verticale + bande d'interférence fugace
            let scanWaveY: Float = -1.15 + ((t * 0.58).truncatingRemainder(dividingBy: 2.30))
            let glitchCycle = (t * 0.28).truncatingRemainder(dividingBy: 1.0)
            let glitchActive = glitchCycle > 0.88
            let glitchBandY: Float = sin(t * 1.9) * 0.72
            let glitchShift: Float = glitchActive ? sin(t * 62.0) * 0.022 : 0.0
            let breathe: Float = 1.0 + 0.012 * sin(t * 1.45)

            var cyanBuckets = [Path](repeating: Path(), count: 6)
            var accentPath = Path()

            for pt in particles {
                // Évolution organique des grains dans le nuage (courants 3D fluides + léger tourbillon interne)
                let flowPhase = t * 1.35 + pt.phase
                let curlX = 0.016 * cos(flowPhase + pt.y * 3.6) + 0.007 * sin(t * 2.4 + pt.z * 5.0 + pt.phase)
                let curlY = 0.018 * sin(flowPhase * 0.88 + pt.x * 3.4) + 0.006 * cos(t * 2.1 + pt.y * 4.5)
                let curlZ = 0.014 * sin(flowPhase * 0.75 + pt.x * 2.8 - pt.y * 2.8)

                // Quelques particules ionisées (~6 %) s'élèvent doucement puis se re-matérialisent
                var wispY: Float = 0.0
                var wispFade: Float = 1.0
                if pt.phase > 5.90 {
                    let cyc = (t * 0.42 + pt.phase * 1.7).truncatingRemainder(dividingBy: 1.0)
                    wispY = -cyc * 0.14
                    wispFade = sin(cyc * Float.pi)
                }

                let drift: Float = isLogoMode ? 0.08 : 1.0 // le logo reste net
                let px = pt.x * breathe + curlX * drift + cos(pt.phase * 3.1) * scatter
                let py = pt.y * breathe + (curlY + wispY) * drift + sin(pt.phase * 2.7) * scatter
                let pz = pt.z * breathe + curlZ * drift + sin(pt.phase * 4.3) * scatter

                var rx = px * cosY - pz * sinY
                let rz1 = px * sinY + pz * cosY
                let ry = py * cosX - rz1 * sinX
                let rz = py * sinX + rz1 * cosX

                // Micro-interférence horizontale dans la bande de glitch holographique
                if glitchActive && abs(ry - glitchBandY) < 0.075 {
                    rx += glitchShift
                }

                let rnz1 = pt.nx * sinY + pt.nz * cosY
                let rnz = pt.ny * sinX + rnz1 * cosX
                let fresnel = pow(max(0.0, 1.0 - abs(rnz)), 1.05)

                let persp = 2.75 / max(0.85, 2.75 - rz)
                let sx = CGFloat(cx + rx * persp * scaleBase)
                let sy = CGFloat(cy + ry * persp * scaleBase)

                // Surbrillance quand le faisceau scanner traverse le grain
                let scanDist = abs(ry - scanWaveY)
                let scanBoost: Float = scanDist < 0.14 ? (1.0 - scanDist / 0.14) * 0.55 : 0.0

                // Scintillement individuel multi-fréquences + vacillement global du projecteur
                let depthNorm = max(0.0, min(1.0, (rz + 1.15) * 0.44))
                let s1 = sin(t * 4.6 + pt.phase * 3.1)
                let s2 = sin(t * 9.8 + pt.phase * 7.3 + pt.x * 5.0)
                let sparkle: Float = (s1 * s2 > 0.78) ? 0.24 : 0.0
                let twinkle: Float = max(0.32, (0.72 + 0.22 * s1 + 0.12 * s2 + sparkle) * holoFlicker * wispFade)

                let baseF = isLogoMode ? 0.92 : isSubjectMode ? (0.64 + 0.36 * fresnel) : (0.28 + 0.72 * fresnel)
                let depthMod = isLogoMode ? 1.0 : isSubjectMode ? (0.58 + 0.42 * depthNorm) : (0.40 + 0.60 * depthNorm)
                let intensity = min(1.0, pt.weight * baseF * depthMod * twinkle + scanBoost)

                if intensity < 0.06 { continue }
                let depthScale: Float = 0.85 + 0.40 * depthNorm
                let boostScale: Float = 1.0 + scanBoost * 0.35 + sparkle * 0.35
                let d = CGFloat(pt.size * depthScale * boostScale)
                let rect = CGRect(x: sx - d * 0.5, y: sy - d * 0.5, width: d, height: d)

                if pt.isAccent && depthNorm > 0.32 {
                    accentPath.addRect(rect)
                } else {
                    let bIdx = min(5, max(0, Int(intensity * 6.0)))
                    cyanBuckets[bIdx].addRect(rect)
                }
            }

            let holoCyan = Color(red: 0.72, green: 0.93, blue: 1.0)
            let holoCore = Color(red: 0.92, green: 0.98, blue: 1.0)
            for i in 0..<6 {
                let col = i >= 4 ? holoCore : holoCyan
                gc.fill(cyanBuckets[i], with: .color(col.opacity(Self.bucketAlphas[i] * Double(holoFlicker))))
            }
            gc.fill(accentPath, with: .color(Color(hex: 0xF9CF87).opacity(0.90 * Double(holoFlicker))))
        }
        }
    }
}
