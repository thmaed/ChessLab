import Foundation
import SwiftData
import Testing
@testable import ChessLab

/// « Répéter » (« Mes erreurs », 13/12/2026) : tous vos puzzles, dus ou non, en boucle, sans toucher à la répétition
/// espacée. Pendant de `PuzzleDrillTest` (Android).
@MainActor
struct PuzzleDrillTests {
    private func makeContext() throws -> ModelContext {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return ModelContext(try ModelContainer(for: Puzzle.self, configurations: configuration))
    }

    /// Un mat en un coup (Ta8#), résolu et acquis : sa prochaine échéance est dans un an.
    private func insertOwnPuzzles(_ count: Int, in context: ModelContext) -> [Puzzle] {
        (0..<count).map { index in
            let puzzle = Puzzle()
            puzzle.sourceRaw = PuzzleSource.ownGames.rawValue
            puzzle.fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 \(index + 1)"
            puzzle.solutionLANs = ["a1a8"]
            puzzle.repetitions = 3
            puzzle.dueDate = Date().addingTimeInterval(365 * 86_400)
            context.insert(puzzle)
            return puzzle
        }
    }

    private let drill = PuzzleSessionFilter(source: .ownGames, drill: true)

    @Test func nothingDueStillOffersADrill() throws {
        let context = try makeContext()
        _ = insertOwnPuzzles(2, in: context)
        #expect(PuzzleSolveViewModel(filter: PuzzleSessionFilter(source: .ownGames), modelContext: context) == nil)
        #expect(PuzzleSolveViewModel(filter: drill, modelContext: context) != nil)
    }

    @Test func theDrillLoopsOverEveryPuzzleAndLeavesTheScheduleAlone() throws {
        let context = try makeContext()
        let puzzles = insertOwnPuzzles(3, in: context)
        let due = puzzles.map(\.dueDate)
        let model = try #require(PuzzleSolveViewModel(filter: drill, modelContext: context))

        var served: [UUID] = []
        for turn in 0..<7 {
            served.append(model.puzzle.id)
            model.attemptMove(from: .a1, to: .a8)
            #expect(model.isSolved, "tour \(turn)")
            #expect(model.hasNextPuzzle)
            model.loadNextPuzzle()
        }

        // Deux tours complets, et jamais deux fois de suite le même.
        #expect(Set(served[0..<3]).count == 3)
        #expect(Set(served[3..<6]).count == 3)
        #expect(zip(served, served.dropFirst()).allSatisfy { $0 != $1 })
        #expect(puzzles.map(\.dueDate) == due)
        #expect(puzzles.allSatisfy { $0.repetitions == 3 && $0.successCount == 0 && $0.failureCount == 0 && $0.lastOutcomeRaw == nil })
    }

    @Test func aSinglePuzzleRepeatsAsOftenAsWanted() throws {
        let context = try makeContext()
        _ = insertOwnPuzzles(1, in: context)
        let model = try #require(PuzzleSolveViewModel(filter: drill, modelContext: context))
        for _ in 0..<3 {
            model.attemptMove(from: .a1, to: .a8)
            #expect(model.isSolved)
            model.loadNextPuzzle()
            #expect(!model.isFinished)
        }
    }

    /// « Tous mes puzzles » : toucher une ligne rejoue CE puzzle, seul, autant de fois qu'on veut, sans rien écrire.
    @Test func aSinglePuzzleIsReplayedAloneAndLeavesTheScheduleAlone() throws {
        let context = try makeContext()
        let puzzles = insertOwnPuzzles(3, in: context)
        let target = puzzles[1]
        let due = puzzles.map(\.dueDate)
        let filter = PuzzleSessionFilter(source: .ownGames, drill: true, onlyFEN: target.fen)
        let model = try #require(PuzzleSolveViewModel(filter: filter, modelContext: context))

        #expect(model.isSinglePuzzleDrill)
        #expect(model.sessionProgressText == nil, "pas de rang « 1/1 » pour un puzzle seul")
        for turn in 0..<3 {
            #expect(model.puzzle.id == target.id, "tour \(turn)")
            model.attemptMove(from: .a1, to: .a8)
            #expect(model.isSolved)
            #expect(model.hasNextPuzzle, "le bouton de suite relance le même puzzle")
            model.loadNextPuzzle()
        }
        #expect(puzzles.map(\.dueDate) == due)
        #expect(puzzles.allSatisfy { $0.repetitions == 3 && $0.successCount == 0 && $0.failureCount == 0 && $0.lastOutcomeRaw == nil })
    }

    /// Une position inconnue ne tire rien — et surtout pas un autre puzzle.
    @Test func anUnknownPositionOpensNothing() throws {
        let context = try makeContext()
        _ = insertOwnPuzzles(2, in: context)
        let filter = PuzzleSessionFilter(source: .ownGames, drill: true, onlyFEN: "8/8/8/8/8/8/8/K6k w - - 0 1")
        #expect(PuzzleSolveViewModel(filter: filter, modelContext: context) == nil)
    }

    /// Le tour à plusieurs garde son rang.
    @Test func aRoundOfSeveralKeepsItsRank() throws {
        let context = try makeContext()
        _ = insertOwnPuzzles(2, in: context)
        let model = try #require(PuzzleSolveViewModel(filter: drill, modelContext: context))
        #expect(!model.isSinglePuzzleDrill)
        #expect(model.sessionProgressText != nil)
    }
}
