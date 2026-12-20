import Foundation
import os

/// Lance les processus externes sans risque d'interblocage : stdout est jeté (ou lu en continu par
/// l'appelant), stderr part dans un fichier temporaire, stdin est fermé. Chaque processus en cours
/// est enregistré pour pouvoir être arrêté (Annuler, ⌘Q).
public enum ProcRunner {
    private static let running = OSAllocatedUnfairLock(initialState: [ObjectIdentifier: Process]())

    public static func register(_ p: Process) { running.withLock { $0[ObjectIdentifier(p)] = p } }
    public static func unregister(_ p: Process) { running.withLock { $0[ObjectIdentifier(p)] = nil } }

    /// Arrête tous les processus lancés par mPIXELS (et libère ainsi le verrou calcul-lourd).
    public static func terminateAll() {
        let all = running.withLock { Array($0.values) }
        for p in all where p.isRunning { p.terminate() }
    }

    public static var hasRunning: Bool { running.withLock { !$0.isEmpty } }

    /// Prépare stderr vers un fichier temporaire ; renvoie l'URL à relire après la sortie.
    public static func redirectStderr(_ p: Process) -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("mpixels-err-\(UUID().uuidString).log")
        FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        p.standardError = (try? FileHandle(forWritingTo: url)) ?? FileHandle.nullDevice
        return url
    }

    /// Lit puis efface le fichier d'erreurs (on garde la fin, la plus utile).
    public static func consumeStderr(_ url: URL, limit: Int = 4000) -> String {
        defer { try? FileManager.default.removeItem(at: url) }
        guard let d = try? Data(contentsOf: url) else { return "" }
        let s = String(decoding: d, as: UTF8.self)
        return s.count > limit ? String(s.suffix(limit)) : s
    }

    /// Exécute jusqu'à la fin. stdout est jeté. Renvoie (code de sortie, fin de stderr).
    /// Lève CancellationError si la tâche courante a été annulée pendant l'exécution.
    @discardableResult
    public static func run(_ p: Process) throws -> (status: Int32, stderr: String) {
        // Sortie non redirigée par l'appelant : on la jette (sinon, en CLI, elle se mêle au JSON de la commande).
        if p.standardOutput == nil || (p.standardOutput as? FileHandle) === FileHandle.standardOutput {
            p.standardOutput = FileHandle.nullDevice
        }
        p.standardInput = FileHandle.nullDevice
        let errURL = redirectStderr(p)
        try Task.checkCancellation()
        try p.run()
        register(p)
        defer { unregister(p) }
        p.waitUntilExit()
        let err = consumeStderr(errURL)
        if p.terminationReason == .uncaughtSignal, Task.isCancelled { throw CancellationError() }
        return (p.terminationStatus, err)
    }
}
