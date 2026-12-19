import AppKit
import SwiftUI

enum AppThemeMode: String, CaseIterable, Identifiable {
    case dark, light, auto
    var id: String { rawValue }
    var label: String {
        switch self {
        case .dark: return L.t("prefs.theme.dark")
        case .light: return L.t("prefs.theme.light")
        case .auto: return L.t("prefs.theme.auto")
        }
    }
    var nsAppearance: NSAppearance? {
        switch self {
        case .dark: return NSAppearance(named: .darkAqua)
        case .light: return NSAppearance(named: .aqua)
        case .auto: return nil
        }
    }
}

struct ThemePalette {
    let isDark: Bool
    let radius: CGFloat // Défaut : 8 (Flat Round Doux)

    var rWindow: CGFloat { radius + 6 }
    var rCard: CGFloat { radius + 2 }
    var rControl: CGFloat { radius }
    var rSmall: CGFloat { max(4, radius * 0.75) }
    var rField: CGFloat { max(4, radius * 0.85) }

    var bg: Color { isDark ? Color(hex: 0x131316) : Color(hex: 0xECE3D0) }
    var bgNS: NSColor { isDark ? NSColor(hex: 0x131316) : NSColor(hex: 0xECE3D0) }
    var sideCard: Color { isDark ? Color(hex: 0x232327) : Color(hex: 0xF7F1E3) }
    var card: Color { isDark ? Color(hex: 0x1C1C1F) : Color(hex: 0xF7F1E3) }
    var cardHover: Color { isDark ? Color(hex: 0x26262B) : Color(hex: 0xEFE6D1) }
    var cardSelected: Color { isDark ? Color(hex: 0x2C2C31) : Color(hex: 0xE1D6BD) }
    var subCard: Color { isDark ? Color(hex: 0x1C1C1F) : Color(hex: 0xEFE7D3) }
    var control: Color { isDark ? Color(hex: 0x2C2C31) : Color(hex: 0xE1D6BD) }
    var controlHover: Color { isDark ? Color(hex: 0x38383E) : Color(hex: 0xD6C8A8) }
    var fieldBg: Color { isDark ? Color(hex: 0x161619) : Color(hex: 0xE6DCC4) }
    var mediaBg: Color { isDark ? Color(hex: 0x0C0C0E) : Color(hex: 0xE0D6BE) }
    var sep: Color { isDark ? Color.white.opacity(0.09) : Color(hex: 0x2B2619).opacity(0.13) }
    var borderStrong: Color { isDark ? Color.white.opacity(0.18) : Color(hex: 0x2B2619).opacity(0.26) }

    var text: Color { isDark ? Color(hex: 0xF5F5F7) : Color(hex: 0x2B2619) }
    var textMuted: Color { isDark ? Color(hex: 0x98989F) : Color(hex: 0x5C533D) }

    // Accent ambre validé (#e8a257 sombre / #d98c3c clair sable)
    var accent: Color { isDark ? Color(hex: 0xE8A257) : Color(hex: 0xD98C3C) }
    var onAccent: Color { Color(hex: 0x1C1308) }
    var accentText: Color { isDark ? Color(hex: 0xE8A257) : Color(hex: 0x9C5814) }
    var brandM: Color { isDark ? Color(hex: 0xE8A257) : Color(hex: 0xB8681C) }

    var ok: Color { isDark ? Color(hex: 0x8EE6AD) : Color(hex: 0x276038) }
    var okPillBg: Color { Color(hex: 0x8EE6AD) }
    var okPillInk: Color { Color(hex: 0x0E331C) }
    var warnPillBg: Color { Color(hex: 0xF9CF87) }
    var warnPillInk: Color { Color(hex: 0x422804) }

    func assetTypeColors(_ t: AssetType) -> (Color, Color) {
        switch t {
        case .decor:
            return (isDark ? Color(hex: 0x7DD3E8) : Color(hex: 0x63BED6), Color(hex: 0x092C36))
        case .sprite:
            return (isDark ? Color(hex: 0x8EE6AD) : Color(hex: 0x72CF94), Color(hex: 0x0E331C))
        case .object:
            return (isDark ? Color(hex: 0xE2A8F8) : Color(hex: 0xCC8CE8), Color(hex: 0x381147))
        case .portrait:
            return (isDark ? Color(hex: 0xB8A9FF) : Color(hex: 0x9F8EF2), isDark ? Color(hex: 0x20164D) : Color(hex: 0x1B1245))
        }
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }

    init(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var val: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&val)
        self.init(hex: UInt32(val & 0xFFFFFF))
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}

/// Règle Socle « Nom de l'appli » : la lettre minuscule "m" de mPIXELS prend la couleur ambre partout dans l'UI.
struct BrandTitleView: View {
    let palette: ThemePalette
    var size: CGFloat = 14

    /// Le logo dessiné (jamais la version en cubes), réduit à l'avance pour rester lisse à petite taille.
    private static let logo = NSImage(contentsOf: Paths.resourcesDir.appendingPathComponent("splash/logo-barre.png"))
        ?? NSImage(contentsOf: Paths.resourcesDir.appendingPathComponent("splash/logo.png"))

    var body: some View {
        if let logo = Self.logo {
            Image(nsImage: logo).resizable().interpolation(.high).scaledToFit()
                .frame(height: size * 2.2)
                .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
                .accessibilityLabel("mPIXELS")
        } else {
            HStack(spacing: 0) {
                Text("m").foregroundColor(palette.brandM)
                Text("PIXELS").foregroundColor(palette.text)
            }
            .font(.system(size: size, weight: .bold))
            .tracking(0.3)
        }
    }
}
