import Foundation
import Testing
@testable import ChessLab

/// Les trois anneaux de la séance du jour (01/12/2026) : ce qui est fait sur ce qui était à faire aujourd'hui.
@Suite
@MainActor
struct DailyRingsTests {

    private func plan(
        openingsDue: Int = 12, missed: Int = 3, own: Int = 2, endgame: Bool = true, endgameOpened: Bool = false,
        openingsDone: Int = 0, woodpecker: WoodpeckerSessionInfo? = nil
    ) -> DailySessionPlan {
        DailySessionBuilder.plan(
            openingsDue: openingsDue, missedPuzzles: missed, ownPuzzles: own,
            endgameCourseID: endgame ? "eg-lucena" : nil, endgameOpenedToday: endgameOpened,
            streak: 3, trainedToday: false, openingsCap: 5, openingsDoneToday: openingsDone, woodpecker: woodpecker)
    }

    @Test("Le premier regard de la journée : rien n'est fait, les totaux sont ce qu'il y a à faire")
    func firstLookOfTheDay() {
        let result = DailyRingsBuilder.compute(plan: plan(), openingsDone: 0, baseline: nil, day: "2026-12-01")
        #expect(result.rings.openings == DailyRing(done: 0, total: 5))
        #expect(result.rings.puzzles == DailyRing(done: 0, total: 5))
        #expect(result.rings.finale == DailyRing(done: 0, total: 1))
        #expect(!result.rings.isComplete)
        #expect(result.baseline == DailyBaseline(day: "2026-12-01", openings: 5, puzzles: 5, finale: 1))
    }

    @Test("La journée avance : le total reste celui du matin, le fait grandit")
    func progressDuringTheDay() {
        let morning = DailyRingsBuilder.compute(plan: plan(), openingsDone: 0, baseline: nil, day: "2026-12-01")
        // Trois positions revues, un puzzle de moins à retenter, la finale ouverte.
        let later = DailyRingsBuilder.compute(
            plan: plan(openingsDue: 9, missed: 2, own: 2, endgameOpened: true, openingsDone: 3),
            openingsDone: 3, baseline: morning.baseline, day: "2026-12-01")
        #expect(later.rings.openings == DailyRing(done: 3, total: 5))
        #expect(later.rings.puzzles == DailyRing(done: 1, total: 5))
        #expect(later.rings.finale == DailyRing(done: 1, total: 1))
        #expect(abs(later.rings.openings.fraction - 0.6) < 0.0001)
    }

    @Test("Tout fait : les trois anneaux sont pleins")
    func everythingDone() {
        let morning = DailyRingsBuilder.compute(plan: plan(), openingsDone: 0, baseline: nil, day: "2026-12-01")
        let done = DailyRingsBuilder.compute(
            plan: plan(openingsDue: 7, missed: 0, own: 0, endgameOpened: true, openingsDone: 5),
            openingsDone: 5, baseline: morning.baseline, day: "2026-12-01")
        #expect(done.rings.all.allSatisfy { $0.isComplete })
        #expect(done.rings.isComplete)
    }

    @Test("Une base d'un autre jour est ignorée")
    func yesterdaysBaselineIsIgnored() {
        let yesterday = DailyBaseline(day: "2026-11-30", openings: 8, puzzles: 9, finale: 1)
        let result = DailyRingsBuilder.compute(plan: plan(), openingsDone: 0, baseline: yesterday, day: "2026-12-01")
        #expect(result.rings.openings.total == 5)
        #expect(result.rings.puzzles.total == 5)
    }

    @Test("Le total ne fait que croître : un puzzle de plus s'ajoute, rien ne s'enlève")
    func totalsOnlyGrow() {
        let morning = DailyRingsBuilder.compute(plan: plan(missed: 1, own: 1), openingsDone: 0, baseline: nil, day: "2026-12-01")
        #expect(morning.rings.puzzles.total == 2)
        let grown = DailyRingsBuilder.compute(plan: plan(missed: 3, own: 2), openingsDone: 0, baseline: morning.baseline, day: "2026-12-01")
        #expect(grown.rings.puzzles == DailyRing(done: 0, total: 5))
        let shrunk = DailyRingsBuilder.compute(plan: plan(missed: 0, own: 1), openingsDone: 0, baseline: grown.baseline, day: "2026-12-01")
        #expect(shrunk.rings.puzzles == DailyRing(done: 4, total: 5))
    }

    @Test("Un cycle Woodpecker compte pour un puzzle, fait ou non")
    func woodpeckerCountsAsOne() {
        let ongoing = WoodpeckerSessionInfo(programID: UUID(), cycle: 1, puzzlesLeft: 700, practicedToday: false)
        let practiced = WoodpeckerSessionInfo(programID: UUID(), cycle: 1, puzzlesLeft: 690, practicedToday: true)
        let before = DailyRingsBuilder.compute(plan: plan(missed: 0, own: 0, woodpecker: ongoing), openingsDone: 0, baseline: nil, day: "2026-12-01")
        #expect(before.rings.puzzles == DailyRing(done: 0, total: 1))
        let after = DailyRingsBuilder.compute(plan: plan(missed: 0, own: 0, woodpecker: practiced), openingsDone: 0, baseline: before.baseline, day: "2026-12-01")
        #expect(after.rings.puzzles == DailyRing(done: 1, total: 1))
        // Déjà travaillé avant le premier regard : fait d'emblée.
        let already = DailyRingsBuilder.compute(plan: plan(missed: 0, own: 0, woodpecker: practiced), openingsDone: 0, baseline: nil, day: "2026-12-01")
        #expect(already.rings.puzzles == DailyRing(done: 1, total: 1))
    }

    @Test("Rien à faire du tout : aucun anneau, ni vide ni plein")
    func nothingToDo() {
        let result = DailyRingsBuilder.compute(
            plan: plan(openingsDue: 0, missed: 0, own: 0, endgame: false), openingsDone: 0, baseline: nil, day: "2026-12-01")
        #expect(result.rings.isEmpty)
        #expect(!result.rings.isComplete)
        #expect(result.rings.all.allSatisfy { $0.fraction == 0 })
    }

    @Test("La base du jour est gardée dans les réglages et relue")
    func baselineIsPersisted() {
        let suite = "DailyRingsTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let now = Date(timeIntervalSince1970: 1_796_000_000)
        let first = DailyRingsBuilder.current(plan: plan(), now: now, defaults: defaults)
        #expect(first.puzzles.total == 5)
        // Plus tard le même jour : moins de puzzles à faire, le total du matin tient.
        let second = DailyRingsBuilder.current(plan: plan(missed: 1, own: 0), now: now, defaults: defaults)
        #expect(second.puzzles == DailyRing(done: 4, total: 5))
    }
}
