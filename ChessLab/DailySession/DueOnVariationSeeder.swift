import ChessKit
import Foundation
import SwiftData

/// Dépose UNE position due SUR UNE VARIANTE de l'Italienne, pour vérifier de bout en bout le retour de Robert (08/12/2026) :
/// « Positions dues : 1 » ne baissait jamais, car la séance ne marchait que la ligne principale.
///
/// Position : 1.e4 e5 2.Nf3 d6, aux blancs de jouer (3.d4 attendu) — hors ligne principale (la principale est 2…Nc6).
/// Activé par `-seedDueOnVariation`, même convention que ``LibrarySampleSeeder``. Rejouable : la position est rendue due à chaque lancement.
///
/// **Compilé sous `#if DEBUG` uniquement.**
enum DueOnVariationSeeder {

    #if DEBUG
    /// Une seule fois par lancement : l'écran appelle à chaque apparition, et un second amorçage rendrait la position due
    /// juste après qu'on l'a révisée.
    @MainActor private static var done = false

    @MainActor
    static func seedIfRequested(in context: ModelContext) {
        guard CommandLine.arguments.contains("-seedDueOnVariation"), !done else { return }
        done = true
        // Départ propre : ni quota du jour entamé (les tests unitaires hébergés par l'app en laissent dans les réglages du
        // simulateur), ni plafond modifié.
        UserDefaults.standard.removeObject(forKey: "dailySession.openingsDone")
        UserDefaults.standard.removeObject(forKey: DailySessionBuilder.openingsCapKey)
        var board = Board(position: .standard)
        for (from, to) in [("e2", "e4"), ("e7", "e5"), ("g1", "f3"), ("d7", "d6")] {
            _ = board.move(pieceAt: Square(from), to: Square(to))
        }
        let key = OpeningFENKey.key(for: board.position)
        // Le rapprochement du journal (`OpeningProgressSync.reconcile`) rejoue les révisions : un essai précédent en a laissé,
        // et elles ramèneraient la position à « demain ». On les retire pour que l'état amorcé soit celui qui compte.
        for log in (try? context.fetch(FetchDescriptor<OpeningReviewLog>(predicate: #Predicate { $0.fenKey == key }))) ?? [] {
            context.delete(log)
        }
        // Rejouable : à chaque lancement la position redevient due (un essai précédent l'a replanifiée à demain).
        let due = OpeningProgressStore.progress(forFEN: key, in: context) ?? {
            let created = OpeningPositionProgress(fenKey: key)
            context.insert(created)
            return created
        }()
        due.reps = 1
        due.stateRaw = FSRSState.review.rawValue
        due.stability = 3
        due.lastReviewedAt = Date().addingTimeInterval(-4 * 86_400)
        due.dueDate = Date().addingTimeInterval(-3600)
        try? context.save()
    }
    #else
    @MainActor
    static func seedIfRequested(in context: ModelContext) {}
    #endif
}
