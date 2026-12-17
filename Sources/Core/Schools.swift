import Foundation

/// École graphique d'un module (fichier `prompts/schools.json`).
public struct ArtSchool: Codable, Identifiable, Hashable {
    public var id: String
    public var family: [String: String]
    public var name: [String: String]
    public var desc: [String: String]
    public var refs: String
    public var years: String
    public var clause: String
    /// Dessin des personnages : ajouté pour un portrait ou un personnage seulement.
    public var figure: String? = nil
    /// Dessin des lieux : placé en tête de prompt pour un décor.
    public var scene: String? = nil
    /// Dessin des objets (silhouette, construction) : placé en tête de prompt pour un objet.
    public var object: String? = nil
    public var grid: [Int]?
    public var colors: Int?
    /// Pas encore validé à l'essai : gardé dans le fichier, pas proposé.
    public var hidden: Bool? = nil

    public var localizedName: String { Self.pick(name) }
    public var localizedFamily: String { Self.pick(family) }
    public var localizedDesc: String { Self.pick(desc) }

    private static func pick(_ t: [String: String]) -> String {
        t[L.currentCode] ?? t["en"] ?? t["fr"] ?? ""
    }
}

public enum SchoolCatalog {
    private static var cache: [String: [ArtSchool]] = [:]

    public static func schools(for module: LoadedRenderModule) -> [ArtSchool] {
        all(module).filter { $0.hidden != true }
    }

    private static func all(_ module: LoadedRenderModule) -> [ArtSchool] {
        let url = module.directory.appendingPathComponent("prompts/schools.json")
        if let c = cache[url.path] { return c }
        let list = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([ArtSchool].self, from: $0) } ?? []
        cache[url.path] = list
        return list
    }

    public static func school(_ id: String?, in module: LoadedRenderModule) -> ArtSchool? {
        guard let id else { return nil }
        return all(module).first { $0.id == id }
    }

    public static func thumbnailPath(for module: LoadedRenderModule, school: ArtSchool, type: AssetType? = nil) -> String {
        let folder = module.directory.appendingPathComponent("prompts/schools")
        let suffix = type == .object ? "-objet" : type == .decor ? "-decor" : ""
        let typed = folder.appendingPathComponent("\(school.id)\(suffix).jpg").path
        return FileManager.default.fileExists(atPath: typed) ? typed : folder.appendingPathComponent("\(school.id).jpg").path
    }
}

extension LoadedRenderModule {
    /// Module dont le style (et, en pixel art, la grille d'époque) est celui de l'école choisie.
    public func applying(_ schoolId: String?, type: AssetType? = nil) -> LoadedRenderModule {
        guard let school = SchoolCatalog.school(schoolId, in: self) else { return self }
        var copy = self
        let wantsFigure = supportsCharacterSheet || type == .portrait || type == .sprite
        let place = type == .decor ? school.scene ?? "" : type == .object ? school.object ?? "" : ""
        let style = [place, school.clause, wantsFigure ? school.figure ?? "" : ""].filter { !$0.isEmpty }.joined(separator: ", ")
        copy.promptTemplate = supportsCharacterSheet
            ? "\(promptTemplate) Art technique: \(style)."
            : "\(style). {asset_context} {background_clause} Subject: {prompt}"
        if let grid = school.grid, let width = grid.first, width > 0 {
            var ops: [[String: Any]] = [["type": "pixelate", "targetLongEdge": width]]
            if let n = school.colors, n > 1, n <= 256 { ops.append(["type": "quantize", "colors": n, "dither": "none"]) }
            let spec: [String: Any] = ["id": "era", "labelKey": "filter.era", "operations": ops]
            if let data = try? JSONSerialization.data(withJSONObject: spec),
               let filter = try? JSONDecoder().decode(ModuleFilterSpec.self, from: data) {
                copy.manifest.filters.insert(filter, at: 0)
            }
        }
        return copy
    }
}
