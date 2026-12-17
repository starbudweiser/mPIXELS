import Foundation

public final class ProjectStore {
    public static let shared = ProjectStore()
    public static let syncNotification = Notification.Name("fr.stephan.mpixels.storeDidChange")

    public var config: AppConfig
    public private(set) var projects: [ProjectRecord] = []

    public init() {
        if let data = try? Data(contentsOf: Paths.configURL),
           let cfg = try? JSONDecoder().decode(AppConfig.self, from: data) {
            self.config = cfg
        } else {
            self.config = AppConfig()
        }
        reloadProjects()
    }

    public func saveConfig() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(config) {
            try? data.write(to: Paths.configURL, options: .atomic)
        }
    }

    public func reloadProjects() {
        var list: [ProjectRecord] = []
        if let items = try? FileManager.default.contentsOfDirectory(
            at: Paths.projectsDir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) {
            for dir in items {
                let u = dir.appendingPathComponent("project.json")
                if let d = try? Data(contentsOf: u),
                   let p = try? JSONDecoder().decode(ProjectRecord.self, from: d) {
                    list.append(p)
                }
            }
        }
        if list.isEmpty {
            let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first?.path ?? NSHomeDirectory()
            let def = ProjectRecord(
                id: "default",
                name: "Mon projet",
                exportFolderPath: desktop,
                decorPreviewPath: nil,
                bibleReferences: [],
                presets: [
                    RecipePreset(id: "portrait-hd", name: "Portrait HD", moduleId: "pixel-art-90s", assetType: .portrait, resolution: 1024, decorRatio: .r169, background: .transparent, filterId: "hd"),
                    RecipePreset(id: "decor-vga", name: "Décor VGA 16/9", moduleId: "pixel-art-90s", assetType: .decor, resolution: 1024, decorRatio: .r169, background: .chromaGreen, filterId: "vga"),
                    RecipePreset(id: "comics-hd", name: "Comics US HD", moduleId: "comics-moderne", assetType: .portrait, resolution: 1024, decorRatio: .r169, background: .transparent, filterId: "hd")
                ]
            )
            try? saveProject(def)
            list = [def]
        }
        projects = list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        if !projects.contains(where: { $0.id == config.activeProjectId }) {
            config.activeProjectId = projects[0].id
            saveConfig()
        }
    }

    public var activeProject: ProjectRecord {
        projects.first { $0.id == config.activeProjectId } ?? projects[0]
    }

    static func safePathComponent(_ raw: String, fallback: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let s = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return s.isEmpty ? fallback : s
    }

    public func projectDirectory(id: String) -> URL {
        let safeId = Self.safePathComponent(id, fallback: "default")
        let d = Paths.projectsDir.appendingPathComponent(safeId, isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    public func saveProject(_ project: ProjectRecord) throws {
        let dir = projectDirectory(id: project.id)
        let u = dir.appendingPathComponent("project.json")
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(project).write(to: u, options: .atomic)
        if let idx = projects.firstIndex(where: { $0.id == project.id }) {
            projects[idx] = project
        } else {
            projects.append(project)
        }
        notifyChange()
    }

    public func createProject(name: String, exportPath: String) throws -> ProjectRecord {
        let cleanId = name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let id = cleanId.isEmpty ? "proj-\(Int(Date().timeIntervalSince1970))" : "\(cleanId)-\(Int.random(in: 10...99))"
        let proj = ProjectRecord(id: id, name: name, exportFolderPath: exportPath, decorPreviewPath: nil, bibleReferences: [], presets: [])
        try saveProject(proj)
        config.activeProjectId = proj.id
        saveConfig()
        return proj
    }

    public func loadBatches(for projectId: String) -> [BatchRecord] {
        let batchesDir = projectDirectory(id: projectId).appendingPathComponent("batches", isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: batchesDir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        var out: [BatchRecord] = []
        for dir in items {
            let meta = dir.appendingPathComponent("meta.json")
            if let d = try? Data(contentsOf: meta),
               let b = try? dec.decode(BatchRecord.self, from: d) {
                out.append(b)
            }
        }
        return out.sorted { $0.createdAt > $1.createdAt }
    }

    public func saveBatch(_ batch: BatchRecord, projectId: String) throws {
        let safeBatchId = Self.safePathComponent(batch.id, fallback: "lot_\(Int(Date().timeIntervalSince1970))")
        let dir = projectDirectory(id: projectId).appendingPathComponent("batches/\(safeBatchId)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try enc.encode(batch).write(to: dir.appendingPathComponent("meta.json"), options: .atomic)
        notifyChange()
    }

    public func notifyChange() {
        DistributedNotificationCenter.default().postNotificationName(
            Self.syncNotification, object: Paths.appFolderName,
            userInfo: ["pid": Int(ProcessInfo.processInfo.processIdentifier)], deliverImmediately: false)
    }
}
