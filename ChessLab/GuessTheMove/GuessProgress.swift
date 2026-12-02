import ChessKit
import Foundation
import Observation

/// Une partie de « Coup de maître » INTERROMPUE, à reprendre (01/12/2026, demande de l'utilisateur : une partie de
/// quarante coups ne survivait pas à la fermeture de l'app).
///
/// Ce qui suffit à la reconstruire : la partie, les réglages et les réponses déjà données. Le verdict de chaque
/// coup est DANS la réponse (valeurs du moteur comprises) : rien n'est recalculé à la reprise. La position se
/// retrouve en rejouant les coups du maître jusqu'au premier coup à deviner après la dernière réponse.
///
/// Propre à l'appareil (pas d'iCloud, décision du 01/12/2026). Pendant Android : `GuessProgress.kt`.
struct GuessProgress: Codable, Equatable, Identifiable {
    /// L'identité de la partie (``GuessScores/key(pgn:)``) : UNE partie en cours par partie du recueil.
    var key: String
    var pgn: String
    var settings: GuessTheMove.Settings
    var answers: [StoredAnswer]
    var savedAt: Date
    /// Pour l'écran de choix, sans relire la partie : le numéro du prochain coup à deviner (`nil` : tout est
    /// deviné, la reprise mène au bilan) et le score du moment.
    var nextMoveNumber: Int?
    var points: Int
    var maxPoints: Int

    var id: String { key }

    /// Une réponse, sous une forme qui se relit d'une version à l'autre (les énumérations par leur nom).
    struct StoredAnswer: Codable, Equatable {
        var ply: Int
        var move: Int
        var white: Bool
        var master: String
        var user: String?
        var verdict: String
        var quality: String?
        /// Les meilleurs coups du moteur : [coup, valeur].
        var top: [[String]]
        var why: String?

        init(_ answer: GuessTheMove.Answer) {
            ply = answer.plyIndex
            move = answer.moveNumber
            white = answer.mover == .white
            master = answer.masterSAN
            user = answer.userSAN
            verdict = answer.verdict.rawValue
            quality = answer.masterQuality?.rawValue
            top = answer.engineTop.map { [$0.san, $0.eval] }
            why = answer.explanation
        }

        /// `nil` si le verdict ne se lit plus (version future) : la sauvegarde entière est alors ignorée.
        var answer: GuessTheMove.Answer? {
            guard let verdict = GuessTheMove.Verdict(rawValue: verdict) else { return nil }
            return GuessTheMove.Answer(
                plyIndex: ply, moveNumber: move, mover: white ? .white : .black,
                masterSAN: master, userSAN: user, verdict: verdict,
                masterQuality: quality.flatMap(MoveQuality.init(rawValue:)),
                engineTop: top.compactMap { $0.count == 2 ? GuessTheMove.EngineMove(san: $0[0], eval: $0[1]) : nil },
                explanation: why
            )
        }
    }
}

/// Les parties interrompues, les plus récentes d'abord, ``capacity`` au plus — dans un fichier JSON des Documents.
@Observable
@MainActor
final class GuessProgressStore {
    static let shared = GuessProgressStore(url: AutosaveStore.documentURL(fileName))
    nonisolated static let fileName = "guess_progress.json"
    /// Au-delà, la plus ancienne est oubliée.
    static let capacity = 10

    private(set) var entries: [GuessProgress] = []
    private let url: URL?

    /// `url == nil` : en mémoire seulement (tests).
    init(url: URL?) {
        self.url = url
        if let url, let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([GuessProgress].self, from: data) {
            entries = decoded.filter { $0.answers.allSatisfy { $0.answer != nil } }
        }
    }

    func progress(for key: String) -> GuessProgress? {
        entries.first { $0.key == key }
    }

    func save(_ progress: GuessProgress) {
        entries.removeAll { $0.key == progress.key }
        entries.insert(progress, at: 0)
        if entries.count > Self.capacity { entries.removeLast(entries.count - Self.capacity) }
        persist()
    }

    func remove(key: String) {
        guard entries.contains(where: { $0.key == key }) else { return }
        entries.removeAll { $0.key == key }
        persist()
    }

    /// Abandonne toutes les parties en cours d'un coup (02/12/2026).
    func removeAll() {
        guard !entries.isEmpty else { return }
        entries.removeAll()
        persist()
    }

    /// Tests d'interface (`-resetPlaySettings`) : repartir sans partie en cours. Avant toute lecture du magasin.
    nonisolated static func clearFile() {
        try? FileManager.default.removeItem(at: AutosaveStore.documentURL(fileName))
    }

    private func persist() {
        guard let url else { return }
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
