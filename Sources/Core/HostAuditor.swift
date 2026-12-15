import Foundation

public enum HostAuditor {
    public static func runAudit() -> HostAuditReport {
        let chip = sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
        let ramGB = Int(round(Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0))
        let freeDiskGB = freeSpaceGB(at: URL(fileURLWithPath: NSHomeDirectory()))

        let flux = which("flux-image")
        let calculLourd = which("calcul-lourd")
        let py = which("python3")
        let ffmpeg = which("ffmpeg")
        let hasPil = py.map { checkPythonPackages($0) } ?? false

        let cached = scanHuggingFaceCache()
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let hasClaude = FileManager.default.fileExists(atPath: home.appendingPathComponent(".claude").path)
        let hasAgy = FileManager.default.fileExists(atPath: home.appendingPathComponent(".gemini").path)

        let claudeConfigured = checkMCPConfigured(at: home.appendingPathComponent(".claude.json"))
            || checkMCPConfigured(at: home.appendingPathComponent(".claude/settings.json"))
        let agyConfigured = checkMCPConfigured(at: home.appendingPathComponent(".gemini/antigravity/mcp_config.json"))

        let cliPath = ["/usr/local/bin/mpixels-cli", "/opt/homebrew/bin/mpixels-cli", home.appendingPathComponent(".local/bin/mpixels-cli").path]
            .first { FileManager.default.isExecutableFile(atPath: $0) }

        let installedLocal = (try? FileManager.default.contentsOfDirectory(atPath: Paths.localModelsDir.path))?
            .filter { !$0.hasPrefix(".") } ?? []

        let configuredCloud = CloudProvider.allCases.filter { Keychain.hasKey(for: $0) }.map { $0.rawValue }

        return HostAuditReport(
            chipName: chip,
            ramGB: ramGB,
            freeDiskGB: freeDiskGB,
            hasMetal: true,
            fluxImagePath: flux,
            calculLourdPath: calculLourd,
            python3Path: py,
            hasPillowAndNumpy: hasPil,
            ffmpegPath: ffmpeg,
            cachedModels: cached,
            hasClaudeCode: hasClaude,
            hasAntigravity: hasAgy,
            claudeMCPConfigured: claudeConfigured,
            antigravityMCPConfigured: agyConfigured,
            cliInstalledPath: cliPath,
            installedLocalModels: installedLocal,
            configuredCloudProviders: configuredCloud
        )
    }

    public static func mcpConfigSnippet() -> String {
        let bin = Paths.cliBinaryURL.path
        return """
        {
          "mcpServers": {
            "mpixels": {
              "command": "\(bin)",
              "args": ["mcp"]
            }
          }
        }
        """
    }

    /// Installe le lien symbolique mpixels-cli dans ~/.local/bin (sans sudo).
    public static func installCLISymlink() throws -> String {
        let localBin = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".local/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: localBin, withIntermediateDirectories: true)
        let link = localBin.appendingPathComponent("mpixels-cli")
        if FileManager.default.fileExists(atPath: link.path) {
            try FileManager.default.removeItem(at: link)
        }
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: Paths.cliBinaryURL)
        return link.path
    }

    /// Enregistre le serveur MCP mPIXELS dans la configuration de l'agent cible (Claude Code ou Antigravity).
    public static func registerMCP(for target: String) throws -> String {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let configURL: URL
        if target == "claude" {
            configURL = home.appendingPathComponent(".claude.json")
        } else {
            let dir = home.appendingPathComponent(".gemini/antigravity", isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            configURL = dir.appendingPathComponent("mcp_config.json")
        }

        var root: [String: Any] = [:]
        if let data = try? Data(contentsOf: configURL),
           let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            root = existing
        }
        var servers = root["mcpServers"] as? [String: Any] ?? [:]
        servers["mpixels"] = [
            "command": Paths.cliBinaryURL.path,
            "args": ["mcp"]
        ]
        root["mcpServers"] = servers
        let out = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        try out.write(to: configURL, options: .atomic)
        return configURL.path
    }

    public static func which(_ name: String) -> String? {
        let home = NSHomeDirectory()
        let dirs = [
            "\(home)/.local/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin"
        ]
        for d in dirs {
            let p = "\(d)/\(name)"
            if FileManager.default.isExecutableFile(atPath: p) { return p }
        }
        return nil
    }

    private static func sysctlString(_ name: String) -> String? {
        var size: size_t = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    private static func freeSpaceGB(at url: URL) -> Int {
        if let vals = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let bytes = vals.volumeAvailableCapacityForImportantUsage, bytes > 0 {
            return Int(bytes / 1_073_741_824)
        }
        if let attrs = try? FileManager.default.attributesOfFileSystem(forPath: "/"),
           let num = attrs[.systemFreeSize] as? NSNumber {
            return Int(num.int64Value / 1_073_741_824)
        }
        return 0
    }

    private static func checkPythonPackages(_ py: String) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: py)
        p.arguments = ["-c", "import PIL, numpy"]
        p.standardOutput = Pipe()
        p.standardError = Pipe()
        do {
            try p.run(); p.waitUntilExit()
            return p.terminationStatus == 0
        } catch {
            return false
        }
    }

    private static func scanHuggingFaceCache() -> [String] {
        let cacheDir = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".cache/huggingface/hub")
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: cacheDir.path) else { return [] }
        return items
            .filter { $0.hasPrefix("models--") }
            .map { $0.replacingOccurrences(of: "models--", with: "").replacingOccurrences(of: "--", with: "/") }
            .filter { s in
                let low = s.lowercased()
                return low.contains("flux") || low.contains("pixel") || low.contains("sdxl") || low.contains("birefnet") || low.contains("fibo")
            }
            .sorted()
    }

    private static func checkMCPConfigured(at url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let servers = json["mcpServers"] as? [String: Any] else { return false }
        return servers["mpixels"] != nil
    }
}
