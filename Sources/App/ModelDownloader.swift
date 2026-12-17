import SwiftUI

/// Téléchargement d'un modèle local, indépendant de la feuille Réglages : on peut la fermer,
/// le transfert reste suivi, annulable, et un seul téléchargement tourne à la fois.
@MainActor
final class ModelDownloader: ObservableObject {
    static let shared = ModelDownloader()

    @Published private(set) var modelId: String? = nil
    @Published private(set) var modelName: String = ""
    @Published private(set) var progress: Double = 0
    @Published private(set) var status: String? = nil
    @Published private(set) var isError = false

    private var task: Task<Void, Never>? = nil
    /// Numéro du téléchargement courant : les rappels d'un transfert annulé sont ignorés.
    private var generation = 0

    var isDownloading: Bool { modelId != nil }

    func start(_ model: GenerationEngine.CuratedLocalModel, installRoot: String) {
        guard modelId == nil else { return }
        generation += 1
        let gen = generation
        modelId = model.id
        modelName = model.name
        progress = 0.02
        isError = false
        status = "\(L.t("eng.local.downloading")) \(model.name)"

        task = Task {
            do {
                try await GenerationEngine.downloadLocalModel(model, installRoot: installRoot) { pct, text in
                    Task { @MainActor in
                        let d = ModelDownloader.shared
                        guard d.generation == gen, d.modelId != nil else { return }
                        d.progress = pct
                        d.status = text
                    }
                }
                finish(gen, message: "\(model.name) — \(L.t("eng.local.installed"))", error: false)
            } catch is CancellationError {
                finish(gen, message: L.t("gen.cancelled"), error: false)
            } catch {
                finish(gen, message: error.localizedDescription, error: true)
            }
        }
    }

    func cancel() {
        guard modelId != nil else { return }
        generation += 1
        task?.cancel()
        task = nil
        modelId = nil
        progress = 0
        isError = false
        status = L.t("gen.cancelled")
    }

    func clearStatus() { if modelId == nil { status = nil; isError = false } }

    private func finish(_ gen: Int, message: String, error: Bool) {
        guard gen == generation else { return }
        task = nil
        modelId = nil
        progress = error ? 0 : 1
        isError = error
        status = message
        AppState.shared.refreshAudit()
        // Feuille fermée : le résultat reste visible dans la barre d'état de l'atelier.
        if !AppState.shared.showSettingsSheet {
            AppState.shared.flashStatus(message, isError: error)
        }
    }
}
