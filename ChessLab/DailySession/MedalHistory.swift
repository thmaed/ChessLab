import Foundation

/// Les médailles GAGNÉES, lues dans les jours d'entraînement (2.8, demande d'Olivier du 10/12/2026 : « en avoir le compte
/// et/ou l'historique »).
///
/// Rien n'est enregistré à part : tout se recalcule depuis la liste des jours (``TrainingDays``). Une série de jours
/// consécutifs qui atteint un palier (3, 7, 30, 100, 365) donne la médaille, datée du jour où le palier est atteint ; une
/// série brisée ne l'efface pas, et une nouvelle série peut la redonner (`count`). Fonction pure : ni horloge implicite, ni
/// base. Pendant Android : `MedalHistory.kt`, mêmes règles.
struct MedalHistory: Equatable {
    struct Entry: Equatable, Identifiable {
        let medal: StreakMedal
        /// Nombre de séries qui ont atteint ce palier.
        let count: Int
        /// Le jour où le palier a été atteint pour la première fois, `nil` si jamais.
        let firstEarned: Date?
        var id: Int { medal.rawValue }
        var isEarned: Bool { count > 0 }
    }

    /// Un par palier, du bronze au diamant.
    let entries: [Entry]
    /// La plus longue série connue.
    let bestStreak: Int
    /// Jours d'entraînement, en tout.
    let totalDays: Int
    /// La série en cours (voir ``TrainingStreak/current(days:now:calendar:)``).
    let currentStreak: Int

    static let empty = compute(days: [])

    /// La prochaine médaille de la série EN COURS, `nil` une fois le diamant atteint.
    var nextMedal: StreakMedal? { StreakMedal.next(afterStreak: currentStreak) }

    /// Au moins une médaille, un jour.
    var hasAnyMedal: Bool { entries.contains(where: \.isEarned) }

    func entry(for medal: StreakMedal) -> Entry {
        entries.first { $0.medal == medal } ?? Entry(medal: medal, count: 0, firstEarned: nil)
    }

    static func compute(days: Set<String>, now: Date = Date(), calendar: Calendar = .current) -> MedalHistory {
        // Les jours, en dates, dans l'ordre ; une clé illisible est ignorée.
        let dates = days.compactMap { date(fromKey: $0, calendar: calendar) }.sorted()
        var counts: [StreakMedal: Int] = [:]
        var firsts: [StreakMedal: Date] = [:]
        var best = 0

        var runStart: Date?
        var runLength = 0
        var previous: Date?
        func close() {
            guard let start = runStart, runLength > 0 else { return }
            best = max(best, runLength)
            for medal in StreakMedal.allCases where runLength >= medal.days {
                counts[medal, default: 0] += 1
                if firsts[medal] == nil { firsts[medal] = calendar.date(byAdding: .day, value: medal.days - 1, to: start) }
            }
        }
        for day in dates {
            if let previous, let expected = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(expected, inSameDayAs: day) {
                runLength += 1
            } else {
                close()
                runStart = day
                runLength = 1
            }
            previous = day
        }
        close()

        return MedalHistory(
            entries: StreakMedal.allCases.map { Entry(medal: $0, count: counts[$0] ?? 0, firstEarned: firsts[$0]) },
            bestStreak: best, totalDays: dates.count,
            currentStreak: TrainingStreak.current(days: days, now: now, calendar: calendar))
    }

    /// « 2026-12-10 » → ce jour à midi (loin des changements d'heure), `nil` si la clé ne se lit pas.
    static func date(fromKey key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12))
    }
}

/// La fête d'un palier ne se joue qu'UNE fois (avant : à chaque ouverture de l'écran, le jour du palier).
@MainActor
enum MedalCelebration {
    private static let key = "medalCelebration.lastDay"

    /// Vrai une seule fois, le jour où la série ATTEINT un palier (jour d'entraînement compris).
    static func shouldCelebrate(streak: Int, trainedToday: Bool, now: Date = Date(), defaults: UserDefaults = .standard) -> Bool {
        guard trainedToday, StreakMedal.isMilestone(streak) else { return false }
        let today = TrainingStreak.key(for: now)
        guard defaults.string(forKey: key) != today else { return false }
        defaults.set(today, forKey: key)
        return true
    }
}
