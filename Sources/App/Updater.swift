import Foundation
import SwiftUI

/// Mise à jour automatique GitHub Releases + vérification signature Developer ID (modèle mBACKUP).
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    enum State: Equatable {
        case idle, checking, upToDate
        case available(version: String)
        case downloading
        case failed(String)
    }

    static let repo = "starbudweiser/mPIXELS"
    static let teamID = "35KLMK53PN"
    private let interval: TimeInterval = 24 * 3600

    @Published private(set) var state: State = .idle
    private var assetURL: URL?
    private var checking = false

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
    }
    var autoUpdate: Bool {
        get { ProjectStore.shared.config.autoUpdate }
        set {
            ProjectStore.shared.config.autoUpdate = newValue
            ProjectStore.shared.saveConfig()
            objectWillChange.send()
        }
    }

    func tick(busy: Bool) {
        guard !Paths.isDev else { return }
        let last = UserDefaults.standard.object(forKey: "updateLastCheck") as? Date ?? .distantPast
        if (state == .idle || state == .upToDate), Date().timeIntervalSince(last) > interval, autoUpdate {
            Task { await check() }
        }
        if autoUpdate, !busy, case .available = state {
            Task { await install() }
        }
    }

    func check() async {
        guard !checking, state != .downloading else { return }
        checking = true
        state = .checking
        defer { checking = false }
        do {
            var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.timeoutInterval = 20
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard (resp as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                throw UpdateError.noRelease
            }
            UserDefaults.standard.set(Date(), forKey: "updateLastCheck")
            let clean = tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            guard isNewer(clean, than: currentVersion) else { state = .upToDate; return }
            let assets = json["assets"] as? [[String: Any]] ?? []
            guard let zip = assets.first(where: { ($0["name"] as? String)?.hasSuffix(".zip") == true }),
                  let s = zip["browser_download_url"] as? String,
                  let url = URL(string: s) else {
                throw UpdateError.noRelease
            }
            assetURL = url
            state = .available(version: clean)
            // Mise à jour automatique : on installe dès que la version est connue, si rien ne tourne.
            if autoUpdate, !AppState.shared.isGenerating {
                Task { await install() }
            }
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func install() async {
        guard case .available(let v) = state, let url = assetURL else { return }
        guard !AppState.shared.isGenerating else { return }
        state = .downloading
        do {
            let work = FileManager.default.temporaryDirectory.appendingPathComponent("mPIXELS-update-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let (tmp, resp) = try await URLSession.shared.download(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.download }
            let zip = work.appendingPathComponent("update.zip")
            try FileManager.default.moveItem(at: tmp, to: zip)
            let out = work.appendingPathComponent("out")
            try await run("/usr/bin/ditto", ["-x", "-k", zip.path, out.path])
            let app = out.appendingPathComponent("mPIXELS.app")
            try await verify(app)
            guard !AppState.shared.isGenerating else { state = .available(version: v); return }
            try swapAndRelaunch(new: app, work: work)
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    private func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").compactMap { Int($0) }
        let pb = b.split(separator: ".").compactMap { Int($0) }
        for i in 0..<max(pa.count, pb.count) {
            let va = i < pa.count ? pa[i] : 0
            let vb = i < pb.count ? pb[i] : 0
            if va != vb { return va > vb }
        }
        return false
    }

    private func verify(_ app: URL) async throws {
        // Exigence formelle : chaîne Apple + certificat Developer ID de notre équipe (pas une simple recherche de texte).
        let requirement = "=anchor apple generic and certificate leaf[subject.OU] = \"\(Self.teamID)\""
        do {
            _ = try await run("/usr/bin/codesign", ["--verify", "--deep", "--strict", "-R", requirement, app.path])
            // Gatekeeper : l'archive doit être notarisée.
            _ = try await run("/usr/sbin/spctl", ["-a", "-t", "exec", app.path])
        } catch {
            throw UpdateError.badSignature
        }
        guard let plist = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              plist["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              let v = plist["CFBundleShortVersionString"] as? String,
              isNewer(v, than: currentVersion) else { throw UpdateError.badVersion }
    }

    private func swapAndRelaunch(new: URL, work: URL) throws {
        let target = Bundle.main.bundlePath
        let script = work.appendingPathComponent("swap.sh")
        func q(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
        // Échange sans perte : la nouvelle version est copiée à côté, l'ancienne n'est retirée
        // qu'une fois la nouvelle en place ; en cas d'échec, l'ancienne est remise.
        let body = """
        #!/bin/sh
        while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.3; done
        T=\(q(target)); N=\(q(new.path)); W=\(q(work.path))
        rm -rf "$T.new" "$T.old"
        if /usr/bin/ditto "$N" "$T.new" && mv "$T" "$T.old" && mv "$T.new" "$T"; then
          rm -rf "$T.old"
        else
          [ -d "$T.old" ] && [ ! -d "$T" ] && mv "$T.old" "$T"
          rm -rf "$T.new"
        fi
        /usr/bin/open -g "$T"
        rm -rf "$W"
        """
        try body.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = [script.path]
        try p.run()
        NSApp.terminate(nil)
    }

    @discardableResult
    private func run(_ path: String, _ args: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: path)
                p.arguments = args
                let out = Pipe()
                let err = Pipe()
                p.standardOutput = out
                p.standardError = err
                do {
                    try p.run(); p.waitUntilExit()
                    let s = (String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "")
                        + (String(data: err.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "")
                    if p.terminationStatus == 0 { cont.resume(returning: s) }
                    else { cont.resume(throwing: NSError(domain: "Updater", code: Int(p.terminationStatus), userInfo: [NSLocalizedDescriptionKey: s])) }
                } catch {
                    cont.resume(throwing: error)
                }
            }
        }
    }

    enum UpdateError: LocalizedError {
        case noRelease, download, badSignature, badVersion
        var errorDescription: String? {
            switch self {
            case .noRelease: return L.t("upd.err.none")
            case .download: return L.t("upd.err.download")
            case .badSignature: return L.t("upd.err.signature")
            case .badVersion: return L.t("upd.err.version")
            }
        }
    }
}
