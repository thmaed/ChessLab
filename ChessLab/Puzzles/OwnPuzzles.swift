import Foundation

/// « Tous mes puzzles » (18/12/2026, demande de Mohammed) : les puzzles tirés de VOS parties, un par un, pour les
/// trier, les marquer d'une étoile et supprimer ceux dont on ne veut plus. Pure : rien de SwiftData, testable.
/// Pendant Android : `OwnPuzzles.kt`.
enum OwnPuzzleSort: String, CaseIterable, Identifiable {
    /// Les plus récents d'abord.
    case recent
    /// Groupés par thème (ordre de ``PuzzleTheme/allCases``, le même dans toutes les langues), récents d'abord.
    case theme
    /// Les plus souvent ratés d'abord : ceux qu'on veut vraiment corriger.
    case mostMissed

    var id: String { rawValue }

    /// Clé française, localisée par l'appelant.
    var label: String {
        switch self {
        case .recent: "Récents"
        case .theme: "Par thème"
        case .mostMissed: "Les plus ratés"
        }
    }
}

/// Où en est un puzzle — même lecture que « Mes erreurs » (``MyMistakesSummary``).
enum OwnPuzzleState: Equatable {
    case acquired
    case due
    case waiting

    static func of(repetitions: Int, dueDate: Date?, now: Date = Date()) -> OwnPuzzleState {
        if PuzzleMastery.isAcquired(repetitions: repetitions) { return .acquired }
        return (dueDate.map { $0 <= now } ?? true) ? .due : .waiting
    }

    /// Clé française, localisée par l'appelant.
    var label: String {
        switch self {
        case .acquired: "Acquis"
        case .due: "À faire"
        case .waiting: "En attente"
        }
    }
}

/// Ce que la liste sait d'un puzzle — de quoi le ranger et l'afficher.
struct OwnPuzzleEntry: Equatable, Identifiable {
    var id: UUID
    var themeRaw: String
    var createdAt: Date
    var failures: Int
    var starred: Bool
}

enum OwnPuzzleOrdering {
    /// Les puzzles à montrer, dans l'ordre demandé. À égalité, le plus récent d'abord, puis l'identifiant : l'ordre ne
    /// saute pas d'un affichage à l'autre.
    static func ordered(_ entries: [OwnPuzzleEntry], by sort: OwnPuzzleSort, starredOnly: Bool) -> [OwnPuzzleEntry] {
        let kept = starredOnly ? entries.filter(\.starred) : entries
        func newerFirst(_ a: OwnPuzzleEntry, _ b: OwnPuzzleEntry) -> Bool {
            a.createdAt != b.createdAt ? a.createdAt > b.createdAt : a.id.uuidString < b.id.uuidString
        }
        switch sort {
        case .recent:
            return kept.sorted(by: newerFirst)
        case .theme:
            let rank = Dictionary(uniqueKeysWithValues: PuzzleTheme.allCases.enumerated().map { ($1.rawValue, $0) })
            return kept.sorted {
                let left = rank[$0.themeRaw] ?? Int.max, right = rank[$1.themeRaw] ?? Int.max
                return left != right ? left < right : newerFirst($0, $1)
            }
        case .mostMissed:
            return kept.sorted { $0.failures != $1.failures ? $0.failures > $1.failures : newerFirst($0, $1) }
        }
    }
}
