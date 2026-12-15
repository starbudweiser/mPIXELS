import Foundation

public enum PostProcess {
    public static func apply(
        sourcePath: String,
        outputPath: String,
        operations: [FilterOperation],
        width: Int = 0,
        height: Int = 0,
        background: OutputBackground = .transparent,
        format: String = "png-rgba"
    ) throws {
        guard let py = HostAuditor.which("python3") else {
            throw NSError(domain: "mPIXELS", code: 20, userInfo: [NSLocalizedDescriptionKey: "python3 introuvable sur ce Mac"])
        }
        let opsArray = operations.map { $0.toJSONObject() }
        let opsData = try JSONSerialization.data(withJSONObject: opsArray)
        let opsStr = String(data: opsData, encoding: .utf8) ?? "[]"

        let p = Process()
        p.executableURL = URL(fileURLWithPath: py)
        p.arguments = [
            Paths.workerScript.path,
            "process",
            "--in", sourcePath,
            "--out", outputPath,
            "--ops", opsStr,
            "--width", String(width),
            "--height", String(height),
            "--bg", background.rawValue,
            "--format", format
        ]
        let errPipe = Pipe()
        p.standardOutput = Pipe()
        p.standardError = errPipe
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw NSError(domain: "mPIXELS", code: 21, userInfo: [NSLocalizedDescriptionKey: "Post-traitement échoué : \(errText)"])
        }
    }

    public static func extractPalette(sourcePath: String, count: Int = 8) -> [String] {
        guard let py = HostAuditor.which("python3") else { return [] }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: py)
        p.arguments = [Paths.workerScript.path, "palette", "--in", sourcePath, "--count", String(count)]
        let outPipe = Pipe()
        p.standardOutput = outPipe
        p.standardError = Pipe()
        do {
            try p.run(); p.waitUntilExit()
            let data = outPipe.fileHandleForReading.readDataToEndOfFile()
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let pal = obj["palette"] as? [String] {
                return pal
            }
        } catch {}
        return []
    }
}
