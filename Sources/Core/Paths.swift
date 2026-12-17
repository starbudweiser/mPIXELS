import Foundation

public enum Paths {
    public static var isDev: Bool {
        if ProcessInfo.processInfo.environment["MPIXELS_DEV"] == "1" { return true }
        return Bundle.main.bundleIdentifier?.hasSuffix(".dev") == true
    }

    public static var appFolderName: String {
        isDev ? "mPIXELS Dev" : "mPIXELS"
    }

    public static var dataRoot: URL {
        if let custom = ProcessInfo.processInfo.environment["MPIXELS_DATA_DIR"], !custom.isEmpty {
            let u = URL(fileURLWithPath: custom, isDirectory: true)
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
            return u
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent(appFolderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    public static var configURL: URL { dataRoot.appendingPathComponent("config.json") }
    public static var projectsDir: URL {
        let d = dataRoot.appendingPathComponent("projects", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    public static var userModulesDir: URL {
        let d = dataRoot.appendingPathComponent("Modules", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    public static var localModelsDir: URL {
        let d = dataRoot.appendingPathComponent("Models", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// Dossier partagé entre mPIXELS et mPIXELS Dev pour ne jamais télécharger un modèle IA en double.
    public static var sharedAppSupportModelsDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let d = base.appendingPathComponent("mPIXELS/Models", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// Environnement Python isolé pour mflux (Z-Image-Turbo MLX 4-bit), partagé Dev/Prod.
    public static var mfluxRuntimeDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let d = base.appendingPathComponent("mPIXELS/Runtime/mflux-venv", isDirectory: true)
        return d
    }

    /// Dossier Resources (fonctionne dans le .app bundle ET en lancement CLI depuis le dossier projet).
    public static var resourcesDir: URL {
        if let res = Bundle.main.resourceURL,
           FileManager.default.fileExists(atPath: res.appendingPathComponent("Modules").path) {
            return res
        }
        // Exécution CLI dans Contents/MacOS/mpixels-cli -> ../Resources
        let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().deletingLastPathComponent()
        let bundleRes = exeDir.deletingLastPathComponent().appendingPathComponent("Resources", isDirectory: true)
        if FileManager.default.fileExists(atPath: bundleRes.appendingPathComponent("Modules").path) {
            return bundleRes
        }
        // Fallback développement local
        let cwdRes = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Resources", isDirectory: true)
        return cwdRes
    }

    public static var bundledModulesDir: URL { resourcesDir.appendingPathComponent("Modules", isDirectory: true) }
    public static var langDir: URL { resourcesDir.appendingPathComponent("Lang", isDirectory: true) }
    public static var workerScript: URL { resourcesDir.appendingPathComponent("worker/pixel_worker.py") }
    public static var fastBatchWorkerScript: URL { resourcesDir.appendingPathComponent("worker/fast_batch_worker.py") }
    public static var fiboBatchWorkerScript: URL { resourcesDir.appendingPathComponent("worker/fibo_batch_worker.py") }
    public static var fluxBatchWorkerScript: URL { resourcesDir.appendingPathComponent("worker/flux_batch_worker.py") }

    public static var cliBinaryURL: URL {
        let exeDir = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath().deletingLastPathComponent()
        return exeDir.appendingPathComponent("mpixels-cli")
    }

    public static var logFileURL: URL {
        let base = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("Logs/mPIXELS", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(isDev ? "mpixels-dev.log" : "mpixels.log")
    }
}

/// Journal léger persistant dans ~/Library/Logs/mPIXELS/mpixels.log (rotation automatique > 2 Mo).
public enum AppLog {
    private static let queue = DispatchQueue(label: "fr.stephan.mpixels.log")

    public static func write(_ message: String) {
        let ts = Date().ISO8601Format()
        let line = "[\(ts)] \(message)\n"
        queue.async {
            let url = Paths.logFileURL
            if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
               let sz = attrs[.size] as? Int64, sz > 2_000_000 {
                try? FileManager.default.removeItem(at: url)
            }
            if !FileManager.default.fileExists(atPath: url.path) {
                try? line.write(to: url, atomically: true, encoding: .utf8)
            } else if let fh = try? FileHandle(forWritingTo: url) {
                defer { try? fh.close() }
                _ = try? fh.seekToEnd()
                if let data = line.data(using: .utf8) {
                    try? fh.write(contentsOf: data)
                }
            }
        }
    }
}
