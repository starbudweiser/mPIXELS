import AppKit

/// Fenêtre « À propos » conforme au modèle Socle/swift/AboutWindow.swift.
@MainActor
enum AboutWindow {
    private static var window: NSWindow?
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300
    private static let supportURL = URL(string: "https://github.com/sponsors/starbudweiser")!

    private final class SupportOpener: NSObject {
        @MainActor @objc func openSupport() { NSWorkspace.shared.open(AboutWindow.supportURL) }
    }
    private static let opener = SupportOpener()

    static func show() {
        window?.close()
        let w = makeWindow()
        window = w
        centerWindow(w)
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private static func centerWindow(_ w: NSWindow) {
        if NSApp.activationPolicy() == .regular,
           let host = NSApp.windows.first(where: { $0 !== w && $0.isVisible && $0.canBecomeMain }) {
            let f = host.frame
            w.setFrameOrigin(NSPoint(x: f.midX - w.frame.width / 2, y: f.midY - w.frame.height / 2))
            return
        }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens[0]
        let v = screen.visibleFrame
        w.setFrameOrigin(NSPoint(x: v.midX - w.frame.width / 2, y: v.midY - w.frame.height / 2))
    }

    private static func isDarkTheme() -> Bool {
        switch AppState.shared.themeMode {
        case .dark: return true
        case .light: return false
        case .auto: return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        }
    }

    private static func attributedBrand(_ text: String, font: NSFont, color: NSColor, brandColor: NSColor) -> NSAttributedString {
        let p = NSMutableParagraphStyle()
        p.alignment = .center
        let attr = NSMutableAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .paragraphStyle: p])
        let ns = text as NSString
        var search = NSRange(location: 0, length: ns.length)
        while true {
            let r = ns.range(of: "mPIXELS", options: [], range: search)
            if r.location == NSNotFound { break }
            attr.addAttribute(.foregroundColor, value: brandColor, range: NSRange(location: r.location, length: 1))
            let next = r.location + r.length
            if next >= ns.length { break }
            search = NSRange(location: next, length: ns.length - next)
        }
        return attr
    }

    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false, dark: Bool) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        let txtColor = secondary
            ? (dark ? NSColor(hex: 0x98989F) : NSColor(hex: 0x5C533D))
            : (dark ? NSColor(hex: 0xF5F5F7) : NSColor(hex: 0x2B2619))
        let brandColor = dark ? NSColor(hex: 0xE8A257) : NSColor(hex: 0xB8681C)
        field.attributedStringValue = attributedBrand(text, font: font, color: txtColor, brandColor: brandColor)
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    private static func makeWindow() -> NSWindow {
        let dark = isDarkTheme()
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = info["CFBundleVersion"] as? String ?? "1"

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 84).isActive = true

        let supportColor = dark ? NSColor(hex: 0xF5F5F7) : NSColor(hex: 0x2B2619)
        let supportBtn = NSButton(title: "", target: opener, action: #selector(SupportOpener.openSupport))
        supportBtn.isBordered = false
        supportBtn.attributedTitle = NSAttributedString(
            string: "♥ " + L.t("about.support"),
            attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: supportColor,
                .underlineStyle: NSUnderlineStyle.single.rawValue
            ]
        )

        let views: [NSView] = [
            icon,
            label("mPIXELS", size: 17, bold: true, dark: dark),
            label(L.t("about.version", version, build), secondary: true, dark: dark),
            label(L.t("about.tagline"), dark: dark),
            label(L.t("about.authors"), bold: true, dark: dark),
            label(L.t("about.license"), dark: dark),
            label(L.t("about.disclaimer"), secondary: true, dark: dark),
            label(L.t("about.credit"), secondary: true, dark: dark),
            supportBtn
        ]

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1])
        stack.setCustomSpacing(18, after: views[2])
        stack.edgeInsets = NSEdgeInsets(top: 44, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let bg = NSView()
        bg.wantsLayer = true
        bg.layer?.backgroundColor = (dark ? NSColor(hex: 0x131316) : NSColor(hex: 0xECE3D0)).cgColor
        bg.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: bg.topAnchor),
            stack.bottomAnchor.constraint(equalTo: bg.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: bg.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: bg.trailingAnchor)
        ])

        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        w.title = L.t("about.menu")
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.isReleasedWhenClosed = false
        w.appearance = dark ? NSAppearance(named: .darkAqua) : NSAppearance(named: .aqua)
        w.backgroundColor = dark ? NSColor(hex: 0x131316) : NSColor(hex: 0xECE3D0)
        w.contentView = bg
        bg.layoutSubtreeIfNeeded()
        w.setContentSize(bg.fittingSize)
        return w
    }
}
