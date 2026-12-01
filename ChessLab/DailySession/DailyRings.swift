import Foundation

/// Un anneau de la séance du jour (01/12/2026) : ce qui est fait sur ce qu'il y avait à faire AUJOURD'HUI.
struct DailyRing: Equatable {
    let done: Int
    let total: Int

    /// 0 à 1 ; 0 quand il n'y a rien à faire dans ce groupe.
    var fraction: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }
    var isComplete: Bool { total > 0 && done >= total }
}

/// Les trois anneaux de l'accueil, du plus grand au plus petit : Ouvertures, Puzzles, Finale — les couleurs de leurs
/// tuiles. Pendant Android : `DailyRings` (`DailySession.kt`).
struct DailyRings: Equatable {
    var openings: DailyRing
    var puzzles: DailyRing
    var finale: DailyRing

    var all: [DailyRing] { [openings, puzzles, finale] }
    /// Rien du tout à faire aujourd'hui (aucun groupe n'a de travail).
    var isEmpty: Bool { all.allSatisfy { $0.total == 0 } }
    /// Tout ce qui était à faire est fait.
    var isComplete: Bool { !isEmpty && all.allSatisfy { $0.total == 0 || $0.isComplete } }
}

/// Ce qu'il y avait à faire quand on a regardé la séance pour la première fois aujourd'hui : le plan ne dit que ce qui
/// RESTE, le total du jour se garde d'un affichage à l'autre. Il ne fait que croître dans la journée (un puzzle tiré
/// d'une partie qu'on vient de finir s'ajoute, rien ne s'enlève).
struct DailyBaseline: Codable, Equatable {
    var day: String
    var openings: Int
    var puzzles: Int
    var finale: Int
}

enum DailyRingsBuilder {
    static let storageKey = "dailySession.baseline.v1"

    /// Les anneaux d'un plan, avec la base du jour (`baseline`, ignorée si elle date d'un autre jour).
    ///
    /// - Ouvertures : fait = positions revues aujourd'hui, total = fait + ce qu'il reste (plafond de la séance compris).
    /// - Puzzles : les puzzles ratés, ceux de vos parties, et un cycle Woodpecker en cours pour UN (il se travaille
    ///   sur des jours, pas des centaines de puzzles d'une séance).
    /// - Finale : la finale du jour, ouverte ou non.
    static func compute(
        plan: DailySessionPlan, openingsDone: Int, baseline: DailyBaseline?, day: String
    ) -> (rings: DailyRings, baseline: DailyBaseline) {
        func step(_ kind: DailySessionStep.Kind) -> DailySessionStep? { plan.steps.first { $0.kind == kind } }

        let openingsLeft = step(.openings)?.remaining ?? 0
        let woodpecker = step(.woodpecker)
        let woodpeckerLeft = (woodpecker?.remaining ?? 0) > 0 ? 1 : 0
        let woodpeckerDone = (woodpecker != nil && woodpeckerLeft == 0) ? 1 : 0
        let puzzlesLeft = (step(.missedPuzzles)?.remaining ?? 0) + (step(.ownPuzzles)?.remaining ?? 0) + woodpeckerLeft
        let finaleTotal = step(.endgame) != nil ? 1 : 0
        let finaleLeft = step(.endgame)?.remaining ?? 0

        let base = baseline?.day == day ? baseline : nil
        let openingsTotal = max(base?.openings ?? 0, openingsDone + openingsLeft)
        let puzzlesTotal = max(base?.puzzles ?? 0, puzzlesLeft + woodpeckerDone)

        let rings = DailyRings(
            openings: DailyRing(done: max(0, openingsTotal - openingsLeft), total: openingsTotal),
            puzzles: DailyRing(done: max(0, puzzlesTotal - puzzlesLeft), total: puzzlesTotal),
            finale: DailyRing(done: max(0, finaleTotal - finaleLeft), total: finaleTotal)
        )
        return (rings, DailyBaseline(day: day, openings: openingsTotal, puzzles: puzzlesTotal, finale: finaleTotal))
    }

    /// Les anneaux d'aujourd'hui, la base lue et remise à jour dans les réglages de l'app.
    @MainActor
    static func current(plan: DailySessionPlan, now: Date = Date(), defaults: UserDefaults = .standard) -> DailyRings {
        let day = TrainingStreak.key(for: now)
        let stored = defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(DailyBaseline.self, from: $0) }
        let result = compute(
            plan: plan, openingsDone: TrainingDays.openingsReviewedToday(now: now, defaults: defaults),
            baseline: stored, day: day)
        if result.baseline != stored, let data = try? JSONEncoder().encode(result.baseline) {
            defaults.set(data, forKey: storageKey)
        }
        return result.rings
    }
}
