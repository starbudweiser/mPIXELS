import Foundation

/// Idée de prompt prête à l'emploi (fichier `prompts/library.json` d'un module).
public struct PromptIdea: Codable, Identifiable, Hashable {
    public var id: String
    public var ref: String
    public var title: [String: String]
    public var desc: [String: String]
    public var prompt: [String: String]

    public var needsPhoto: Bool { ref == "photo" }
    public var localizedTitle: String { Self.pick(title) }
    public var localizedDesc: String { Self.pick(desc) }
    public var localizedPrompt: String { Self.pick(prompt) }

    private static func pick(_ t: [String: String]) -> String {
        t[L.currentCode] ?? t["en"] ?? t["fr"] ?? ""
    }
}

public enum PromptLibrary {
    private static var cache: [String: [String: [PromptIdea]]] = [:]

    public static func ideas(for module: LoadedRenderModule, type: AssetType) -> [PromptIdea] {
        let url = module.directory.appendingPathComponent("prompts/library.json")
        if cache[url.path] == nil {
            let data = try? Data(contentsOf: url)
            cache[url.path] = data.flatMap { try? JSONDecoder().decode([String: [PromptIdea]].self, from: $0) } ?? [:]
        }
        return cache[url.path]?[type.rawValue] ?? []
    }

    public static func thumbnailPath(for module: LoadedRenderModule, idea: PromptIdea) -> String {
        module.directory.appendingPathComponent("prompts/thumbs/\(idea.id).jpg").path
    }
}
