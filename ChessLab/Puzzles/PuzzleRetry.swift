import Foundation

/// Un puzzle raté revient plus loin DANS LA MÊME SÉANCE (01/12/2026, demande d'un utilisateur) : quelques positions
/// plus tard, une seule fois, puis le lendemain par la répétition espacée (SM-2). Pure : rien de SwiftData, testable.
///
/// Pendant Android : `PuzzleRetryQueue` (`PuzzleRetry.kt`).
struct PuzzleRetryQueue<Item: Equatable> {
    /// Nombre de puzzles intercalés avant le retour : raté au n° 5, revu au n° 9.
    static var spacing: Int { 4 }

    private struct Entry { let id: UUID; let item: Item; let availableAt: Int }
    private var entries: [Entry] = []
    /// Ceux déjà revus, ou en attente de l'être : une seule reprise par puzzle et par séance.
    private var seen: Set<UUID> = []

    var isEmpty: Bool { entries.isEmpty }
    var pendingCount: Int { entries.count }

    /// Un puzzle vient d'être raté au rang `index` (1-based). `false` s'il avait déjà eu sa reprise.
    @discardableResult
    mutating func missed(_ item: Item, id: UUID, atIndex index: Int) -> Bool {
        guard seen.insert(id).inserted else { return false }
        entries.append(Entry(id: id, item: item, availableAt: index + Self.spacing))
        return true
    }

    /// Le puzzle à servir au rang `next`, s'il y en a un d'échu. `flush` : la série touche à sa fin, on rend ce qui
    /// attend même avant l'échéance — un puzzle raté ne doit pas être oublié parce que la série s'arrête.
    mutating func take(forIndex next: Int, flush: Bool = false) -> Item? {
        guard let position = entries.firstIndex(where: { flush || $0.availableAt <= next }) else { return nil }
        return entries.remove(at: position).item
    }
}

/// La maîtrise d'un puzzle de vos parties (01/12/2026) : « réussi 2 fois sur 3 ». Trois réussites de suite, espacées par
/// la répétition espacée, et le puzzle est ACQUIS : il quitte la séance (sa prochaine échéance est repoussée de cinq ans),
/// et revient dès qu'on le rate de nouveau.
enum PuzzleMastery {
    static let target = 3
    /// Après la maîtrise, le puzzle n'est plus dû avant longtemps.
    static let retiredYears = 5

    static func count(repetitions: Int?) -> Int { min(target, max(0, repetitions ?? 0)) }
    static func isAcquired(repetitions: Int?) -> Bool { (repetitions ?? 0) >= target }

    /// L'échéance d'un puzzle de vos parties après cette tentative : l'ordinaire, ou « bien plus tard » s'il est acquis.
    static func dueDate(ordinary: Date, repetitionsAfter: Int, isOwnGame: Bool, now: Date = Date(), calendar: Calendar = .current) -> Date {
        guard isOwnGame, isAcquired(repetitions: repetitionsAfter) else { return ordinary }
        return calendar.date(byAdding: .year, value: retiredYears, to: now) ?? ordinary
    }
}
