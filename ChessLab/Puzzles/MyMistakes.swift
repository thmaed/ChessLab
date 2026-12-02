import Foundation

/// « Mes erreurs » (02/12/2026, étape 3 du plan du retour de Mohammed) : l'état des puzzles tirés de VOS parties — ce
/// qui est à revoir, ce qui attend son tour, ce qui est acquis — et où se trouvent les erreurs qui reviennent (par
/// thème, par phase de la partie). Pure : rien de SwiftData, testable. Pendant Android : `MyMistakes.kt`.
struct MistakeRecord: Equatable {
    var theme: String
    var phase: String?
    var repetitions: Int
    var dueDate: Date?
}

struct MyMistakesSummary: Equatable {
    /// Un groupe (un thème, une phase) : combien de puzzles, dont combien acquis, combien à revoir maintenant.
    struct Bucket: Equatable, Identifiable {
        let key: String
        var total = 0
        var acquired = 0
        var due = 0
        var id: String { key }
        /// Ce qui reste à travailler : tout sauf l'acquis.
        var remaining: Int { total - acquired }
    }

    var total = 0
    /// Trois réussites d'affilée : le puzzle est sorti de la séance (voir ``PuzzleMastery``).
    var acquired = 0
    /// Dus maintenant : ils reviennent dans la séance du jour.
    var due = 0
    /// Les autres : pas encore acquis, mais leur échéance n'est pas venue.
    var waiting: Int { total - acquired - due }
    var themes: [Bucket] = []
    var phases: [Bucket] = []

    /// Les trois phases dans l'ordre d'une partie, même à zéro : le tableau garde sa forme.
    static let phaseOrder = ["opening", "middlegame", "endgame"]

    static func make(from records: [MistakeRecord], now: Date = Date()) -> MyMistakesSummary {
        var summary = MyMistakesSummary()
        var themes: [String: Bucket] = [:]
        var phases: [String: Bucket] = Dictionary(uniqueKeysWithValues: phaseOrder.map { ($0, Bucket(key: $0)) })
        for record in records {
            let acquired = PuzzleMastery.isAcquired(repetitions: record.repetitions)
            let due = !acquired && (record.dueDate.map { $0 <= now } ?? true)
            summary.total += 1
            if acquired { summary.acquired += 1 }
            if due { summary.due += 1 }
            func add(_ bucket: inout Bucket) {
                bucket.total += 1
                if acquired { bucket.acquired += 1 }
                if due { bucket.due += 1 }
            }
            add(&themes[record.theme, default: Bucket(key: record.theme)])
            if let phase = record.phase, phases[phase] != nil { add(&phases[phase]!) }
        }
        // Les thèmes où il reste le plus à faire d'abord ; à égalité, le plus gros groupe, puis l'ordre alphabétique.
        summary.themes = themes.values.sorted {
            ($0.remaining, $0.total, $1.key) > ($1.remaining, $1.total, $0.key)
        }
        summary.phases = phaseOrder.compactMap { phases[$0] }
        return summary
    }
}
