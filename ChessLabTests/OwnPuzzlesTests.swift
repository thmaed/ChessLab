import Foundation
import SwiftData
import Testing
@testable import ChessLab

/// « Tous mes puzzles » (18/12/2026, demande de Mohammed) : tri, étoiles, et « Marqués seulement » pour « Répéter » et
/// Woodpecker. Pendant de `OwnPuzzlesTest` (Android).
@MainActor
struct OwnPuzzlesTests {
    private func makeContext() throws -> ModelContext {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return ModelContext(try ModelContainer(for: Puzzle.self, configurations: configuration))
    }

    private func entry(_ index: Int, theme: PuzzleTheme = .fork, daysAgo: Double, failures: Int = 0, starred: Bool = false) -> OwnPuzzleEntry {
        OwnPuzzleEntry(
            id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index))!,
            themeRaw: theme.rawValue, createdAt: Date(timeIntervalSince1970: 1_800_000_000 - daysAgo * 86_400),
            failures: failures, starred: starred
        )
    }

    @Test func recentPutsTheNewestFirst() {
        let entries = [entry(1, daysAgo: 5), entry(2, daysAgo: 1), entry(3, daysAgo: 3)]
        #expect(OwnPuzzleOrdering.ordered(entries, by: .recent, starredOnly: false).map(\.id) == [entries[1].id, entries[2].id, entries[0].id])
    }

    @Test func themeFollowsTheThemeOrderThenTheNewest() {
        let entries = [
            entry(1, theme: .tactic, daysAgo: 1), entry(2, theme: .fork, daysAgo: 9),
            entry(3, theme: .checkmate, daysAgo: 4), entry(4, theme: .fork, daysAgo: 2),
        ]
        let ordered = OwnPuzzleOrdering.ordered(entries, by: .theme, starredOnly: false).map(\.id)
        #expect(ordered == [entries[2].id, entries[3].id, entries[1].id, entries[0].id])
    }

    @Test func mostMissedPutsTheMostFailedFirst() {
        let entries = [entry(1, daysAgo: 1, failures: 1), entry(2, daysAgo: 2, failures: 4), entry(3, daysAgo: 3, failures: 1)]
        let ordered = OwnPuzzleOrdering.ordered(entries, by: .mostMissed, starredOnly: false).map(\.id)
        #expect(ordered == [entries[1].id, entries[0].id, entries[2].id])
    }

    @Test func starredOnlyKeepsTheStarredOnes() {
        let entries = [entry(1, daysAgo: 1), entry(2, daysAgo: 2, starred: true), entry(3, daysAgo: 3, starred: true)]
        #expect(OwnPuzzleOrdering.ordered(entries, by: .recent, starredOnly: true).map(\.id) == [entries[1].id, entries[2].id])
    }

    @Test func stateReadsLikeMyMistakes() {
        let now = Date()
        #expect(OwnPuzzleState.of(repetitions: 3, dueDate: now.addingTimeInterval(-60), now: now) == .acquired)
        #expect(OwnPuzzleState.of(repetitions: 1, dueDate: now.addingTimeInterval(-60), now: now) == .due)
        #expect(OwnPuzzleState.of(repetitions: 1, dueDate: nil, now: now) == .due)
        #expect(OwnPuzzleState.of(repetitions: 1, dueDate: now.addingTimeInterval(86_400), now: now) == .waiting)
    }

    @Test func playersComeFromTheGameHeaders() {
        #expect(OwnPuzzlesView.players(of: "[White \"Mohammed\"]\n[Black \"Maia\"]\n\n1. e4 e5 *") == "Mohammed – Maia")
        #expect(OwnPuzzlesView.players(of: "[White \"?\"]\n[Black \"Maia\"]\n\n1. e4 *") == nil)
        #expect(OwnPuzzlesView.players(of: nil) == nil)
    }

    /// Trois puzzles de vos parties, dont deux marqués ; tous acquis, donc aucun dû.
    private func insertPuzzles(in context: ModelContext) -> [Puzzle] {
        (0..<3).map { index in
            let puzzle = Puzzle()
            puzzle.sourceRaw = PuzzleSource.ownGames.rawValue
            puzzle.fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 \(index + 1)"
            puzzle.solutionLANs = ["a1a8"]
            puzzle.repetitions = 3
            puzzle.dueDate = Date().addingTimeInterval(365 * 86_400)
            puzzle.isStarred = index < 2
            context.insert(puzzle)
            return puzzle
        }
    }

    @Test func repeatingTheStarredServesOnlyThem() throws {
        let context = try makeContext()
        let puzzles = insertPuzzles(in: context)
        let starred = Set(puzzles.prefix(2).map(\.id))
        let model = try #require(PuzzleSolveViewModel(
            filter: PuzzleSessionFilter(source: .ownGames, drill: true, starredOnly: true), modelContext: context
        ))
        var served: Set<UUID> = []
        for _ in 0..<6 {
            served.insert(model.puzzle.id)
            model.attemptMove(from: .a1, to: .a8)
            model.loadNextPuzzle()
        }
        #expect(served == starred)
    }

    @Test func woodpeckerCanDrawFromTheStarredOnly() throws {
        let context = try makeContext()
        let puzzles = insertPuzzles(in: context)
        let filter = PuzzleSessionFilter(source: .ownGames, starredOnly: true)
        #expect(PuzzleSessionDrawer.countIgnoringSchedule(matching: filter, in: context) == 2)
        let sample = PuzzleSessionDrawer.sample(matching: filter, count: 25, in: context)
        #expect(Set(sample.map(\.id)) == Set(puzzles.prefix(2).map(\.id)), "tiré : \(sample.map(\.fen)) sur \(sample.count)")
        #expect(PuzzleCriteriaSheet.summary(of: filter).contains(LocalizationController.string("Marqués")))
    }

    @Test func aPuzzleFromBeforeTheStarCountsAsUnstarred() throws {
        let context = try makeContext()
        let puzzle = Puzzle()
        puzzle.sourceRaw = PuzzleSource.ownGames.rawValue
        puzzle.fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 1"
        puzzle.solutionLANs = ["a1a8"]
        puzzle.isStarred = nil
        context.insert(puzzle)
        #expect(PuzzleSessionDrawer.countIgnoringSchedule(matching: PuzzleSessionFilter(source: .ownGames, starredOnly: true), in: context) == 0)
        #expect(PuzzleSessionDrawer.countIgnoringSchedule(matching: PuzzleSessionFilter(source: .ownGames), in: context) == 1)
    }
}
