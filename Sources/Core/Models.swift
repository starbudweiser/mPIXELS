import Foundation

public enum AssetType: String, Codable, CaseIterable, Identifiable {
    case decor, sprite, object, portrait
    public var id: String { rawValue }
    public var title: String { L.t("type.\(rawValue)") }
}

public enum OutputBackground: String, Codable, CaseIterable, Identifiable {
    case transparent = "transparent"
    case chromaGreen = "chroma-green"
    public var id: String { rawValue }
    public var title: String { self == .transparent ? L.t("bg.transparent") : L.t("bg.green") }
}

public enum DecorRatio: String, Codable, CaseIterable, Identifiable {
    case r43 = "4:3"
    case r169 = "16:9"
    public var id: String { rawValue }
    public var title: String { self == .r43 ? L.t("ratio.43") : L.t("ratio.169") }
}

public enum ExecMode: String, Codable, CaseIterable, Identifiable {
    case local, cloud, agent
    public var id: String { rawValue }
}

public enum CharacterSheetMode: String, Codable, CaseIterable, Identifiable {
    case fast, production
    public var id: String { rawValue }
    public var title: String { L.t("sheet.mode.\(rawValue)") }
}

public enum CharacterSheetStyle: String, Codable, CaseIterable, Identifiable {
    case photoreal, anim3d, conceptJV, bdAnime
    public var id: String { rawValue }
    public var title: String { L.t("sheet.style.\(rawValue)") }

    public var promptClause: String {
        switch self {
        case .photoreal:
            return "Photorealistic live-action cinema production still, natural skin pores, realistic fabric weave, neutral softbox studio lighting, 85mm cinema lens clarity."
        case .anim3d:
            return "High-end 3D feature animation character model sheet (Pixar / Arcane production quality), clean sculpted forms, soft subsurface scattering, studio rim light."
        case .conceptJV:
            return "AAA video game character concept art sheet, clean digital painting, readable costume materials and silhouette, balanced studio lighting."
        case .bdAnime:
            return "Clean European graphic novel / anime character model sheet, crisp uniform linework, flat cel-shaded colors, clear readable expressions."
        }
    }
}

public enum CloudProvider: String, Codable, CaseIterable, Identifiable {
    case gemini, openai, fal
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .gemini: return "Google Gemini (Nano Banana)"
        case .openai: return "OpenAI GPT-Image"
        case .fal:    return "Fal.ai FLUX Pro"
        }
    }
    public var estimatedUnitCostEUR: Double {
        switch self {
        case .gemini: return 0.04
        case .openai: return 0.06
        case .fal:    return 0.05
        }
    }
}

public struct FilterOperation: Codable, Hashable {
    public var type: String
    public var targetLongEdge: Int?
    public var colors: Int?
    public var dither: String?
    public var edgeStrength: Double?
    public var blackCrush: Double?
    public var dotSize: Int?
    public var opacity: Double?
    public var style: String?
    public var contrast: Double?
    public var radius: Int?
    public var texture: String?
    public var amount: Double?
    public var tintHex: String?
    public var colorHex: String?
    public var threshold: Double?
    public var despillStrength: Double?

    public func toJSONObject() -> [String: Any] {
        var d: [String: Any] = ["type": type]
        if let v = targetLongEdge { d["targetLongEdge"] = v }
        if let v = colors { d["colors"] = v }
        if let v = dither { d["dither"] = v }
        if let v = edgeStrength { d["edgeStrength"] = v }
        if let v = blackCrush { d["blackCrush"] = v }
        if let v = dotSize { d["dotSize"] = v }
        if let v = opacity { d["opacity"] = v }
        if let v = style { d["style"] = v }
        if let v = contrast { d["contrast"] = v }
        if let v = radius { d["radius"] = v }
        if let v = texture { d["texture"] = v }
        if let v = amount { d["amount"] = v }
        if let v = tintHex { d["tintHex"] = v }
        if let v = colorHex { d["colorHex"] = v }
        if let v = threshold { d["threshold"] = v }
        if let v = despillStrength { d["despillStrength"] = v }
        return d
    }
}

public struct ModuleFilterSpec: Codable, Identifiable, Hashable {
    public var id: String
    public var labelKey: String
    public var operations: [FilterOperation]
}

public struct RenderModuleManifest: Codable, Identifiable, Hashable {
    public var schemaVersion: Int
    public var id: String
    public var version: String
    public var symbol: String
    public var colorHex: String
    public var inkHex: String
    public var nameKey: String
    public var shortNameKey: String
    public var summaryKey: String
    public var assetTypes: [String]
    public var assetTypeLabels: [String: String]?
    public var supportsCharacterSheet: Bool?
    public var resolutions: [Int]
    public var decorRatios: [String]
    public var backgrounds: [String]
    public var chromaHex: String
    public var previewOverlay: String
    public var compatibleBackends: [String]
    public var filters: [ModuleFilterSpec]
    public var exports: [String]
}

public struct LoadedRenderModule: Identifiable, Hashable {
    public var id: String { manifest.id }
    public var manifest: RenderModuleManifest
    public var directory: URL
    public var promptTemplate: String
    public var isUserInstalled: Bool

    public var name: String { L.moduleText(moduleDir: directory, key: manifest.nameKey) }
    public var shortName: String { L.moduleText(moduleDir: directory, key: manifest.shortNameKey) }
    public var summary: String { L.moduleText(moduleDir: directory, key: manifest.summaryKey) }

    public func filterLabel(_ f: ModuleFilterSpec) -> String {
        f.labelKey == "filter.era" ? L.t(f.labelKey) : L.moduleText(moduleDir: directory, key: f.labelKey)
    }

    public var supportsSVG: Bool { manifest.exports.contains("svg") }
    public var supportsPDF: Bool { manifest.exports.contains("pdf") }
    public var supportsCharacterSheet: Bool { manifest.supportsCharacterSheet == true }

    public func assetTypeTitle(_ type: AssetType) -> String {
        if let key = manifest.assetTypeLabels?[type.rawValue] {
            return L.moduleText(moduleDir: directory, key: key)
        }
        return type.title
    }
}

public struct ReferenceImage: Codable, Identifiable, Hashable {
    public var id: String
    public var label: String
    public var path: String
    public var isPinnedToBible: Bool
}

public struct RecipePreset: Codable, Identifiable, Hashable {
    public var id: String
    public var name: String
    public var moduleId: String
    public var assetType: AssetType
    public var resolution: Int
    public var decorRatio: DecorRatio
    public var background: OutputBackground
    public var filterId: String
}

public struct VariantRecord: Codable, Identifiable, Hashable {
    public var id: String      // "A", "B", "C", "D"...
    public var label: String
    public var seed: Int
    public var masterPath: String
    public var alphaPath: String
    public var previewPath: String
    public var paletteHex: [String]
    public var subViewPaths: [String: String]?
    public var pdfPath: String?
    public var isFastDraft: Bool?
    public var engineLabel: String?

    public init(
        id: String,
        label: String,
        seed: Int,
        masterPath: String,
        alphaPath: String,
        previewPath: String,
        paletteHex: [String],
        subViewPaths: [String: String]? = nil,
        pdfPath: String? = nil,
        isFastDraft: Bool? = nil,
        engineLabel: String? = nil
    ) {
        self.id = id
        self.label = label
        self.seed = seed
        self.masterPath = masterPath
        self.alphaPath = alphaPath
        self.previewPath = previewPath
        self.paletteHex = paletteHex
        self.subViewPaths = subViewPaths
        self.pdfPath = pdfPath
        self.isFastDraft = isFastDraft
        self.engineLabel = engineLabel
    }
}

public struct BatchRecord: Codable, Identifiable, Hashable {
    public var id: String
    public var createdAt: Date
    public var moduleId: String
    public var assetType: AssetType
    public var prompt: String
    public var width: Int
    public var height: Int
    public var decorRatio: DecorRatio
    public var background: OutputBackground
    public var activeFilterId: String
    public var selectedVariantId: String
    public var source: String // "ui" | "mcp" | "cli"
    public var likeAssetId: String?
    public var references: [String]
    public var variants: [VariantRecord]
    public var schoolId: String? = nil
}

public struct ProjectRecord: Codable, Identifiable, Hashable {
    public var id: String
    public var name: String
    public var exportFolderPath: String
    public var decorPreviewPath: String?
    public var bibleReferences: [ReferenceImage]
    public var presets: [RecipePreset]
}

public struct AppConfig: Codable {
    public var hasCompletedAudit: Bool = false
    public var execMode: ExecMode = .local
    public var cloudProvider: CloudProvider = .gemini
    public var externalCLICommand: String = ""
    public var themeMode: String = "dark"       // "dark" | "light" | "auto"
    public var cornerRadius: Double = 8.0       // Flat Round Doux = 8
    public var activeProjectId: String = "default"
    public var activeModuleId: String = "pixel-art-90s"
    public var autoUpdate: Bool = true
    public var fastMultiVariant: Bool? = true
    public var customModelsDir: String? = nil
}

public struct HostAuditReport: Codable {
    public var chipName: String
    public var ramGB: Int
    public var freeDiskGB: Int
    public var hasMetal: Bool
    public var fluxImagePath: String?
    public var fiboImagePath: String?
    public var fastDraftModelPath: String?
    public var mfluxPythonPath: String?
    public var birefnetModelPath: String?
    public var detectedModelsRoot: String?
    public var resolvedModelsInstallRoot: String
    public var modelsRootSource: String // "detected" | "custom" | "default"
    public var calculLourdPath: String?
    public var python3Path: String?
    public var hasPillowAndNumpy: Bool
    public var ffmpegPath: String?
    public var cachedModels: [String]
    public var hasClaudeCode: Bool
    public var hasAntigravity: Bool
    public var claudeMCPConfigured: Bool
    public var antigravityMCPConfigured: Bool
    public var cliInstalledPath: String?
    public var installedLocalModels: [String]
    public var configuredCloudProviders: [String]
}

public struct ManagedLocalModelRecord: Codable, Identifiable, Hashable {
    public var id: String
    public var name: String
    public var path: String
    public var installedAt: Date
    public var isComplete: Bool?

    public init(id: String, name: String, path: String, installedAt: Date = Date(), isComplete: Bool? = true) {
        self.id = id
        self.name = name
        self.path = path
        self.installedAt = installedAt
        self.isComplete = isComplete
    }
}
