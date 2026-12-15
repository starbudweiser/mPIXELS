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
        // Icône de barre de menus en couleur (lavande #b8a9ff), sans carré de fond (isTemplate = false)
        it.button?.image = Self.lavenderMenuBarIcon()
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

    /// Silhouette en couleur lavande (#b8a9ff) sans carré de fond : grille de 4 blocs pixel stylisés.
    static func lavenderMenuBarIcon(size: CGFloat = 18) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            let lav = NSColor(hex: 0xB8A9FF)
            let lavSoft = NSColor(hex: 0xB8A9FF, alpha: 0.65)
            let s = rect.width / 18.0

            lav.setFill()
            NSBezierPath(roundedRect: NSRect(x: 1.5*s, y: 1.5*s, width: 5.5*s, height: 5.5*s), xRadius: 1.3*s, yRadius: 1.3*s).fill()
            NSBezierPath(roundedRect: NSRect(x: 8.5*s, y: 8.5*s, width: 8.0*s, height: 8.0*s), xRadius: 1.8*s, yRadius: 1.8*s).fill()

            lavSoft.setFill()
            NSBezierPath(roundedRect: NSRect(x: 8.5*s, y: 1.5*s, width: 5.5*s, height: 5.5*s), xRadius: 1.3*s, yRadius: 1.3*s).fill()
            NSBezierPath(roundedRect: NSRect(x: 1.5*s, y: 8.5*s, width: 5.5*s, height: 5.5*s), xRadius: 1.3*s, yRadius: 1.3*s).fill()
            return true
        }
        img.isTemplate = false
        return img
    }
}
