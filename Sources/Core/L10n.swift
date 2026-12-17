import Foundation

public enum L {
    public static let supported = ["fr", "en", "es", "it"]
    // Lu depuis les vues et depuis les tâches de génération : accès protégé par un verrou.
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: [String: String]] = [:]
    nonisolated(unsafe) private static var moduleCache: [String: [String: String]] = [:]

    public static var currentCode: String {
        let pref = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
        if supported.contains(pref) { return pref }
        for lang in Locale.preferredLanguages {
            let prefix = String(lang.prefix(2)).lowercased()
            if supported.contains(prefix) { return prefix }
        }
        return "en"
    }

    public static func reload() {
        lock.lock(); defer { lock.unlock() }
        cache.removeAll()
        moduleCache.removeAll()
    }

    private static func table(for code: String) -> [String: String] {
        lock.lock(); defer { lock.unlock() }
        if let t = cache[code] { return t }
        let url = Paths.langDir.appendingPathComponent("\(code).json")
        guard let data = try? Data(contentsOf: url),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        cache[code] = dict
        return dict
    }

    public static func t(_ key: String) -> String {
        let code = currentCode
        if let val = table(for: code)[key] { return val }
        if let en = table(for: "en")[key] { return en }
        if let fr = table(for: "fr")[key] { return fr }
        return key
    }

    public static func t(_ key: String, _ args: CVarArg...) -> String {
        let fmt = t(key)
        return String(format: fmt, locale: Locale(identifier: currentCode), arguments: args)
    }

    public static func moduleText(moduleDir: URL, key: String) -> String {
        let code = currentCode
        for c in [code, "en", "fr"] {
            if let val = moduleTable(moduleDir, c)[key] { return val }
        }
        return key
    }

    /// Table de traduction d'un module, lue une seule fois (moduleText est appelé dans chaque body).
    private static func moduleTable(_ dir: URL, _ code: String) -> [String: String] {
        let k = dir.path + "#" + code
        lock.lock(); defer { lock.unlock() }
        if let t = moduleCache[k] { return t }
        let u = dir.appendingPathComponent("lang/\(code).json")
        let dict = (try? Data(contentsOf: u)).flatMap { try? JSONDecoder().decode([String: String].self, from: $0) } ?? [:]
        moduleCache[k] = dict
        return dict
    }
}
