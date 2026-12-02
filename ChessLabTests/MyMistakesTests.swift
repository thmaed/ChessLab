import Foundation
import Testing
@testable import ChessLab

/// « Mes erreurs » (02/12/2026) : le bilan des puzzles tirés de vos parties. Pendant de `MyMistakesTest` (Android).
struct MyMistakesTests {
    private let now = Date(timeIntervalSince1970: 1_796_000_000)
    private func record(_ theme: String, _ phase: String?, reps: Int, due: TimeInterval?) -> MistakeRecord {
        MistakeRecord(theme: theme, phase: phase, repetitions: reps, dueDate: due.map { now.addingTimeInterval($0) })
    }

    @Test func countsAcquiredDueAndWaiting() {
        let summary = MyMistakesSummary.make(from: [
            record("fork", "middlegame", reps: 3, due: 5 * 365 * 86_400), // acquis
            record("fork", "middlegame", reps: 1, due: -3_600),           // dû
            record("pin", "endgame", reps: 0, due: nil),                  // jamais planifié : dû
            record("pin", "opening", reps: 2, due: 86_400),               // en attente
        ], now: now)
        #expect(summary.total == 4)
        #expect(summary.acquired == 1)
        #expect(summary.due == 2)
        #expect(summary.waiting == 1)
    }

    @Test func anAcquiredPuzzleIsNeverDue() {
        let summary = MyMistakesSummary.make(from: [record("fork", "endgame", reps: 3, due: -86_400)], now: now)
        #expect(summary.due == 0)
        #expect(summary.acquired == 1)
    }

    @Test func themesAreSortedByWhatRemains() {
        let summary = MyMistakesSummary.make(from: [
            record("fork", "middlegame", reps: 3, due: nil),
            record("fork", "middlegame", reps: 3, due: nil),
            record("pin", "middlegame", reps: 0, due: nil),
            record("skewer", "middlegame", reps: 0, due: nil),
            record("skewer", "middlegame", reps: 1, due: nil),
        ], now: now)
        #expect(summary.themes.map(\.key) == ["skewer", "pin", "fork"])
        #expect(summary.themes[0].remaining == 2)
        #expect(summary.themes[2].acquired == 2)
    }

    @Test func phasesKeepTheirOrderEvenWhenEmpty() {
        let summary = MyMistakesSummary.make(from: [record("fork", "endgame", reps: 0, due: nil), record("fork", nil, reps: 0, due: nil)], now: now)
        #expect(summary.phases.map(\.key) == ["opening", "middlegame", "endgame"])
        #expect(summary.phases.map(\.total) == [0, 0, 1])
        #expect(summary.total == 2, "un puzzle sans phase compte au total, pas dans une phase")
    }

    @Test func nothingGivesAnEmptySummary() {
        #expect(MyMistakesSummary.make(from: [], now: now).total == 0)
    }
}
