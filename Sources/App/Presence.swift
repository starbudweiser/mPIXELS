import AppKit
import SwiftUI

enum IconMode: String, CaseIterable, Identifiable {
    case menubar, dock, both
    var id: String { rawValue }
    var label: String { L.t("settings.icon.\(rawValue)") }
    var showsDock: Bool { self != .menubar }
    var showsMenuBar: Bool { self != .dock }

    static let key = "iconMode"
    static var current: IconMode {
        get { IconMode(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .both }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }
}

@MainActor
final class Presence: NSObject {
    static let shared = Presence()

    var openMain: (() -> Void)?
    var openSettings: (() -> Void)?
    var openAudit: (() -> Void)?
    private var item: NSStatusItem?

    var mode: IconMode { IconMode.current }

    func apply() {
        let m = mode
        let wanted: NSApplication.ActivationPolicy = m.showsDock ? .regular : .accessory
        if NSApp.activationPolicy() != wanted { NSApp.setActivationPolicy(wanted) }
        if m.showsMenuBar { installItem() } else { removeItem() }
    }

    private func installItem() {
        if item == nil {
            item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        }
        guard let it = item else { return }
        // Icône de barre de menus en couleur (corail #e07a7a), sans carré de fond (isTemplate = false)
        it.button?.image = Self.coralMenuBarIcon()
        it.button?.imagePosition = .imageOnly
        it.button?.toolTip = "mPIXELS"
        // Règle Socle : ne jamais assigner statusItem.menu
        it.menu = nil
        it.button?.target = self
        it.button?.action = #selector(statusClicked)
        it.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func removeItem() {
        if let it = item {
            NSStatusBar.system.removeStatusItem(it)
            item = nil
        }
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        // Règle Socle : pas de lettre colorée dans les menus déroulants
        let open = NSMenuItem(title: L.t("menubar.open"), action: #selector(doOpen), keyEquivalent: "")
        let audit = NSMenuItem(title: L.t("menubar.audit"), action: #selector(doAudit), keyEquivalent: "")
        let settings = NSMenuItem(title: L.t("menubar.settings"), action: #selector(doSettings), keyEquivalent: ",")
        let about = NSMenuItem(title: L.t("about.menu"), action: #selector(doAbout), keyEquivalent: "")
        let quit = NSMenuItem(title: L.t("menubar.quit"), action: #selector(doQuit), keyEquivalent: "q")
        [open, audit, settings, about, quit].forEach { $0.target = self }

        menu.addItem(open)
        menu.addItem(audit)
        menu.addItem(settings)
        menu.addItem(.separator())

        let presenceItem = NSMenuItem(title: L.t("settings.icon"), action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for m in IconMode.allCases {
            let mi = NSMenuItem(title: m.label, action: #selector(chooseMode(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = m.rawValue
            mi.state = (m == mode) ? .on : .off
            sub.addItem(mi)
        }
        presenceItem.submenu = sub
        menu.addItem(presenceItem)
        menu.addItem(.separator())
        menu.addItem(about)
        menu.addItem(quit)
        return menu
    }

    @objc private func statusClicked() {
        guard let it = item else { return }
        let ev = NSApp.currentEvent
        let wantsMenu = ev?.type == .rightMouseUp || ev?.modifierFlags.contains(.control) == true
        if wantsMenu {
            socleShow(it, menu: makeMenu())
        } else {
            openMain?()
        }
    }

    /// Positionne le menu sur l'écran de l'icône (règle Socle multi-écrans).
    private func socleShow(_ statusItem: NSStatusItem, menu: NSMenu) {
        guard let button = statusItem.button else { return }
        let mouse = NSEvent.mouseLocation
        if let w = button.window {
            let r = w.convertToScreen(button.convert(button.bounds, to: nil))
            // Protection macOS multi-écran si la fenêtre statusItem est restée sur un autre écran
            if abs(r.midX - mouse.x) > 1000 {
                menu.popUp(positioning: nil, at: NSPoint(x: mouse.x, y: mouse.y - 4), in: nil)
                return
            }
            var x = r.minX
            if let sc = w.screen ?? NSScreen.screens.first(where: { $0.frame.intersects(r) }) {
                x = min(max(x, sc.frame.minX), sc.frame.maxX - menu.size.width - 4)
            }
            menu.popUp(positioning: nil, at: NSPoint(x: x, y: r.minY - 4), in: nil)
        } else {
            menu.popUp(positioning: nil, at: NSPoint(x: mouse.x, y: mouse.y - 4), in: nil)
        }
    }

    @objc private func chooseMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let m = IconMode(rawValue: raw) else { return }
        IconMode.current = m
        apply()
        if m == .dock { openMain?() }
    }

    @objc private func doOpen() { openMain?() }
    @objc private func doAudit() { openAudit?() }
    @objc private func doSettings() { openSettings?() }
    @objc private func doAbout() { AboutWindow.show() }
    @objc private func doQuit() { NSApp.terminate(nil) }

    /// Silhouette en couleur corail (#e07a7a) sans carré de fond : motif Grille & Éclat IA (#3).
    static func coralMenuBarIcon(size: CGFloat = 18) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            let coral = NSColor(hex: 0xE07A7A)
            let coral75 = NSColor(hex: 0xE07A7A, alpha: 0.75)
            let coral50 = NSColor(hex: 0xE07A7A, alpha: 0.52)
            let s = rect.width / 100.0

            coral.setFill()
            NSBezierPath(roundedRect: NSRect(x: 10*s, y: 12*s, width: 24*s, height: 24*s), xRadius: 6*s, yRadius: 6*s).fill()
            NSBezierPath(roundedRect: NSRect(x: 72*s, y: 12*s, width: 16*s, height: 16*s), xRadius: 4.5*s, yRadius: 4.5*s).fill()

            coral75.setFill()
            NSBezierPath(roundedRect: NSRect(x: 39*s, y: 12*s, width: 24*s, height: 24*s), xRadius: 6*s, yRadius: 6*s).fill()
            NSBezierPath(roundedRect: NSRect(x: 10*s, y: 41*s, width: 24*s, height: 24*s), xRadius: 6*s, yRadius: 6*s).fill()

            coral50.setFill()
            NSBezierPath(roundedRect: NSRect(x: 10*s, y: 70*s, width: 18*s, height: 18*s), xRadius: 4.5*s, yRadius: 4.5*s).fill()

            // Étincelle 4 branches
            coral.setFill()
            let star = NSBezierPath()
            star.move(to: NSPoint(x: 68*s, y: 36*s))
            star.curve(to: NSPoint(x: 92*s, y: 60*s), controlPoint1: NSPoint(x: 70*s, y: 52*s), controlPoint2: NSPoint(x: 76*s, y: 58*s))
            star.curve(to: NSPoint(x: 68*s, y: 84*s), controlPoint1: NSPoint(x: 76*s, y: 62*s), controlPoint2: NSPoint(x: 70*s, y: 68*s))
            star.curve(to: NSPoint(x: 44*s, y: 60*s), controlPoint1: NSPoint(x: 66*s, y: 68*s), controlPoint2: NSPoint(x: 60*s, y: 62*s))
            star.curve(to: NSPoint(x: 68*s, y: 36*s), controlPoint1: NSPoint(x: 60*s, y: 58*s), controlPoint2: NSPoint(x: 66*s, y: 52*s))
            star.close()
            star.fill()
            return true
        }
        img.isTemplate = false
        return img
    }
}
