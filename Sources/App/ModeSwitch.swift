import SwiftUI

extension AnyTransition {
    /// Ouverture en iris depuis la bascule, en haut à droite.
    static var iris: AnyTransition {
        .modifier(active: IrisClip(progress: 0), identity: IrisClip(progress: 1))
    }
}

private struct IrisClip: ViewModifier, Animatable {
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.mask {
            GeometryReader { g in
                let r = hypot(g.size.width, g.size.height) * progress
                Circle().frame(width: r * 2, height: r * 2).position(x: g.size.width * 0.82, y: 0)
            }
        }
    }
}

/// Bascule Leisure / Expert : une bille qui roule d'un bord à l'autre et passe du prisme aux curseurs.
struct ModeSwitch: View {
    @ObservedObject var state: AppState
    let p: ThemePalette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var leisure: Bool { state.uiMode == .leisure }

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.68)) {
                state.uiMode = leisure ? .expert : .leisure
                state.screen = .studio
            }
        } label: {
            ZStack(alignment: leisure ? .leading : .trailing) {
                Capsule().fill(p.control)
                HStack(spacing: 0) {
                    if !leisure { label("Leisure") }
                    Spacer(minLength: 0)
                    if leisure { label(L.t("ui.expert")) }
                }
                .padding(.horizontal, 11)
                HStack(spacing: 5) {
                    Image(systemName: leisure ? "triangle.fill" : "slider.horizontal.3")
                        .font(.system(size: 10, weight: .bold))
                        .rotationEffect(.degrees(leisure ? 0 : 360))
                    Text(leisure ? "Leisure" : L.t("ui.expert")).font(.system(size: 11.5, weight: .bold))
                }
                .foregroundColor(Color(hex: 0x17130F))
                .frame(width: 84, height: 22)
                .background(Capsule().fill(leisure
                    ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xF2C48D), Color(hex: 0xE5B7F0), Color(hex: 0xA9DCF5)], startPoint: .leading, endPoint: .trailing))
                    : AnyShapeStyle(p.accent)))
                .padding(2)
            }
            .frame(width: 156, height: 26)
        }
        .buttonStyle(.plain)
        .help(L.t("ui.title"))
        .accessibilityLabel(L.t("ui.title"))
        .accessibilityValue(leisure ? "Leisure" : L.t("ui.expert"))
    }

    private func label(_ t: String) -> some View {
        Text(t).font(.system(size: 11.5, weight: .medium)).foregroundColor(p.textMuted).lineLimit(1)
    }
}

/// Carte de choix d'interface dans les réglages, avec son croquis.
struct InterfaceCard: View {
    let mode: UIMode
    @ObservedObject var state: AppState
    let p: ThemePalette

    var body: some View {
        let on = state.uiMode == mode
        Button {
            withAnimation(.easeInOut(duration: 0.4)) { state.uiMode = mode; state.screen = .studio }
        } label: {
            VStack(spacing: 6) {
                sketch.frame(width: 130, height: 74).background(RoundedRectangle(cornerRadius: 10).fill(p.bg))
                Text(mode == .leisure ? "Leisure" : L.t("ui.expert")).font(.system(size: 12, weight: .bold))
                Text(L.t(mode == .leisure ? "ui.leisure.sub" : "ui.expert.sub")).font(.system(size: 10.5))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundColor(on ? p.onAccent : p.text)
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .top)
            .background(RoundedRectangle(cornerRadius: p.rCard).fill(on ? p.accent : p.control))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var sketch: some View {
        if mode == .leisure {
            VStack(spacing: 5) {
                UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 5, bottomTrailingRadius: 5, topTrailingRadius: 18)
                    .fill(p.textMuted.opacity(0.8)).frame(width: 36, height: 42)
                HStack(spacing: 4) {
                    ForEach(0..<5) { i in
                        RoundedRectangle(cornerRadius: 4).fill(p.textMuted.opacity(i == 2 ? 0.9 : 0.4))
                            .frame(width: 13, height: 13).offset(y: CGFloat(abs(i - 2)) * 2)
                    }
                }
            }
        } else {
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 3).fill(p.textMuted.opacity(0.4)).frame(width: 30)
                VStack(spacing: 4) {
                    ForEach(0..<2) { _ in
                        HStack(spacing: 4) { ForEach(0..<2) { _ in RoundedRectangle(cornerRadius: 3).fill(p.textMuted.opacity(0.8)) } }
                    }
                }
                RoundedRectangle(cornerRadius: 3).fill(p.textMuted.opacity(0.4)).frame(width: 22)
            }
            .padding(8)
        }
    }
}
