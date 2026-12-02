import Foundation
import SwiftData

/// Ce que les tuiles de l'accueil disent de VOUS (01/12/2026) : la dernière partie contre l'ordinateur, la cote de
/// puzzle et les puzzles à retenter, les positions d'ouverture dues, les parties de « Coup de maître » en cours.
/// Sans rien à dire, une tuile garde son accroche fixe.
///
/// Valeur pure, lue à l'apparition de l'accueil et à chaque retour (comme ``ProgressionSummary``) — jamais à chaque
/// dessin. Pendant Android : `HomeLiveInfo.kt`.
struct HomeLiveInfo: Equatable {
    /// La dernière partie contre l'ordinateur, vue du joueur.
    struct LastEngineGame: Equatable {
        let result: ProgressionSummary.GameResult
        /// Le prénom du personnage, ou « Stockfish » pour le moteur bridé.
        let opponent: String
    }

    var lastEngineGame: LastEngineGame?
    /// `nil` tant qu'aucun puzzle coté n'a été joué.
    var puzzleRating: Int?
    /// Moins de ``PuzzleRating/settledCount`` puzzles : la cote s'affiche « ~1 480 ».
    var puzzleRatingSettled = false
    var missedPuzzles = 0
    /// Toutes les positions dues, sans le plafond de la séance du jour.
    var openingsDue = 0
    var guessInProgress = 0
    /// « Nouveau » sur la tuile Coup de maître : jamais ouvert, jamais joué.
    var guessIsNew = false
    /// La série de jours d'entraînement, pour l'en-tête (0 : rien à dire, le slogan reste).
    var streak = 0

    static let empty = HomeLiveInfo()

    /// La clé posée à la première ouverture de « Coup de maître ».
    static let guessSeenKey = "home.guessTheMoveSeen"

    static func markGuessSeen(defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: guessSeenKey)
    }

    /// Sous « Coup de maître » : « 2 parties en cours » ; jamais ouvert ni joué : « Nouveau · Devinez le coup » ;
    /// sinon `nil` (l'accroche fixe).
    static func guessSubtitle(isNew: Bool, inProgress: Int) -> String? {
        if inProgress == 1 { return LocalizationController.string("1 partie en cours") }
        if inProgress > 1 { return LocalizationController.string("%lld parties en cours", inProgress) }
        if isNew { return LocalizationController.string("Nouveau") + " · " + LocalizationController.string("Devinez le coup") }
        return nil
    }

    /// « 2 nouveaux · 6 à retenter » : sous « Puzzles », ce qui attend. Les nouveaux sont ceux tirés de votre dernière
    /// partie (ils avaient une ligne à eux dans la carte « Aujourd'hui »). `nil` : l'accroche fixe.
    static func puzzlesSubtitle(newPuzzles: Int, missed: Int) -> String? {
        var parts: [String] = []
        if newPuzzles == 1 {
            parts.append(LocalizationController.string("1 nouveau"))
        } else if newPuzzles > 1 {
            parts.append(LocalizationController.string("%lld nouveaux", newPuzzles))
        }
        if missed > 0 { parts.append(LocalizationController.string("%lld à retenter", missed)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// La plus récente partie contre l'ordinateur au résultat lisible, `records` triés du plus récent au plus ancien.
    static func lastEngineGame(in records: [GameRecord], profiles: [OpponentProfile] = OpponentProfile.all) -> LastEngineGame? {
        for record in records where record.mode == .vsEngine {
            guard let result = ProgressionSummary.userResult(of: record) else { continue }
            let name = record.opponentProfileID.flatMap { id in profiles.first { $0.id == id }?.firstName }
            return LastEngineGame(result: result, opponent: name ?? "Stockfish")
        }
        return nil
    }

    @MainActor
    static func load(in context: ModelContext, now: Date = Date(), defaults: UserDefaults = .standard) -> HomeLiveInfo {
        var info = HomeLiveInfo()

        var recent = FetchDescriptor<GameRecord>(sortBy: [SortDescriptor(\.playedAt, order: .reverse)])
        recent.fetchLimit = 12
        info.lastEngineGame = lastEngineGame(in: (try? context.fetch(recent)) ?? [])

        let rating = PuzzleRatingStore.load(from: defaults)
        if rating.count > 0 {
            info.puzzleRating = rating.displayed
            info.puzzleRatingSettled = rating.isSettled
        }
        info.missedPuzzles = PuzzleSessionDrawer.count(
            matching: PuzzleSessionFilter(source: nil, missedOnly: true), in: context)

        let progress = (try? context.fetch(FetchDescriptor<OpeningPositionProgress>())) ?? []
        info.openingsDue = progress.filter { ($0.dueDate ?? .distantFuture) <= now }.count

        info.streak = TrainingDays.streak(now: now)
        info.guessInProgress = GuessProgressStore.shared.entries.count
        if !defaults.bool(forKey: guessSeenKey) {
            let played = (try? context.fetchCount(FetchDescriptor<GuessAttemptRecord>())) ?? 0
            info.guessIsNew = played == 0 && info.guessInProgress == 0
        }
        return info
    }
}
