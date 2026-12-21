import Foundation
import SwiftData
import Testing
@testable import ChessLab

/// Les puzzles de vos parties par iCloud (18/12/2026, demande de Mohammed) : une copie par position, l'étoile et la
/// suppression qui suivent, la progression qui voyage par ``PuzzleProgressSync``. Un seul contexte joue « cet
/// appareil » ; ce qu'un autre appareil aurait envoyé est inséré à la main dans les copies.
@MainActor
struct OwnPuzzleSyncTests {
    private let fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 1"

    private func makeContext() throws -> ModelContext {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return ModelContext(try ModelContainer(
            for: Puzzle.self, PuzzleProgress.self, SyncedOwnPuzzle.self, configurations: configuration
        ))
    }

    private func ownPuzzles(_ context: ModelContext) -> [Puzzle] {
        let own = PuzzleSource.ownGames.rawValue
        return (try? context.fetch(FetchDescriptor<Puzzle>(predicate: #Predicate { ($0.sourceRaw ?? own) == own }))) ?? []
    }

    private func copies(_ context: ModelContext) -> [SyncedOwnPuzzle] {
        (try? context.fetch(FetchDescriptor<SyncedOwnPuzzle>())) ?? []
    }

    /// Ce qu'un autre appareil aurait envoyé.
    @discardableResult
    private func remoteCopy(fen: String, starred: Bool = false, removed: Bool = false, at date: Date, in context: ModelContext) -> SyncedOwnPuzzle {
        let copy = SyncedOwnPuzzle()
        copy.fen = fen
        copy.solution = "a1a8"
        copy.playedMoveSAN = "Ra2"
        copy.themeRaw = PuzzleTheme.checkmate.rawValue
        copy.sourceGamePGN = "[White \"Mohammed\"]\n[Black \"Maia\"]\n\n1. e4 *"
        copy.isStarred = starred
        copy.removed = removed
        copy.updatedAt = date
        context.insert(copy)
        return copy
    }

    private func localPuzzle(in context: ModelContext) -> Puzzle {
        let puzzle = Puzzle()
        puzzle.fen = fen
        puzzle.solutionLANs = ["a1a8"]
        puzzle.sourceRaw = PuzzleSource.ownGames.rawValue
        context.insert(puzzle)
        return puzzle
    }

    @Test func aNewPuzzleGetsItsCopyAndAProgressKey() throws {
        let context = try makeContext()
        let puzzle = localPuzzle(in: context)
        puzzle.isStarred = true
        OwnPuzzleSync.record(puzzle, in: context)
        try context.save()
        #expect(puzzle.externalID == "own:\(fen)")
        let copy = try #require(copies(context).first)
        #expect(copies(context).count == 1)
        #expect(copy.fen == fen && copy.solution == "a1a8" && copy.isStarred && !copy.removed)
    }

    @Test func aPuzzleFromAnotherDeviceArrivesWithItsStarAndProgress() throws {
        let context = try makeContext()
        remoteCopy(fen: fen, starred: true, at: Date(), in: context)
        let progress = PuzzleProgress(externalID: OwnPuzzleSync.key(fen: fen))
        progress.repetitions = 2
        progress.successCount = 2
        progress.dueDate = Date().addingTimeInterval(86_400 * 6)
        context.insert(progress)
        try context.save()

        #expect(OwnPuzzleSync.sync(in: context))
        let puzzle = try #require(ownPuzzles(context).first)
        #expect(puzzle.isStarred == true)
        #expect(puzzle.solutionLANs == ["a1a8"])
        #expect(puzzle.repetitions == 2 && puzzle.successCount == 2)
        #expect(OwnPuzzlesView.players(of: puzzle.sourceGamePGN) == "Mohammed – Maia")
        // Une seconde fusion ne refait rien.
        #expect(!OwnPuzzleSync.sync(in: context))
        #expect(ownPuzzles(context).count == 1)
    }

    @Test func aStarSetElsewhereFollows() throws {
        let context = try makeContext()
        let puzzle = localPuzzle(in: context)
        OwnPuzzleSync.record(puzzle, in: context, now: Date(timeIntervalSince1970: 1_000))
        try context.save()
        let copy = try #require(copies(context).first)
        copy.isStarred = true
        copy.updatedAt = Date(timeIntervalSince1970: 2_000)
        OwnPuzzleSync.sync(in: context)
        #expect(puzzle.isStarred == true)
    }

    @Test func aRemovalElsewhereWaitsForAScreenWithoutPuzzles() throws {
        let context = try makeContext()
        let puzzle = localPuzzle(in: context)
        OwnPuzzleSync.record(puzzle, in: context, now: Date(timeIntervalSince1970: 1_000))
        try context.save()
        remoteCopy(fen: fen, removed: true, at: Date(timeIntervalSince1970: 2_000), in: context)
        try context.save()

        OwnPuzzleSync.sync(in: context, appliesRemovals: false)
        #expect(ownPuzzles(context).count == 1, "à la réception, une séance peut tenir ce puzzle : il reste")
        OwnPuzzleSync.sync(in: context)
        #expect(ownPuzzles(context).isEmpty, "depuis un écran sans puzzle, la suppression s'applique")
    }

    @Test func theLatestChangeWinsBetweenTwoCopiesOfOnePosition() throws {
        let context = try makeContext()
        remoteCopy(fen: fen, removed: true, at: Date(timeIntervalSince1970: 1_000), in: context)
        remoteCopy(fen: fen, starred: true, at: Date(timeIntervalSince1970: 2_000), in: context)
        try context.save()
        OwnPuzzleSync.sync(in: context)
        #expect(ownPuzzles(context).first?.isStarred == true, "recréé après la suppression : il revient")
    }

    @Test func deletingHereMarksTheCopyAndAnalysingAgainBringsItBack() throws {
        let context = try makeContext()
        let puzzle = localPuzzle(in: context)
        OwnPuzzleSync.record(puzzle, in: context, now: Date(timeIntervalSince1970: 1_000))
        puzzle.successCount = 1
        PuzzleProgressSync.mirror(puzzle, in: context)
        OwnPuzzleSync.remove(fen: fen, in: context, now: Date(timeIntervalSince1970: 2_000))
        context.delete(puzzle)
        try context.save()
        #expect(copies(context).allSatisfy { $0.removed })
        #expect(try context.fetch(FetchDescriptor<PuzzleProgress>()).isEmpty, "la progression part avec le puzzle")
        OwnPuzzleSync.sync(in: context)
        #expect(ownPuzzles(context).isEmpty, "la marque ne recrée rien")

        let again = localPuzzle(in: context)
        OwnPuzzleSync.record(again, in: context, now: Date(timeIntervalSince1970: 3_000))
        try context.save()
        OwnPuzzleSync.sync(in: context)
        #expect(ownPuzzles(context).count == 1)
        #expect(copies(context).allSatisfy { !$0.removed })
    }

    @Test func aPuzzleFromBeforeTheSyncGetsItsCopy() throws {
        let context = try makeContext()
        let puzzle = localPuzzle(in: context)
        try context.save()
        #expect(copies(context).isEmpty)
        OwnPuzzleSync.sync(in: context)
        #expect(copies(context).count == 1)
        #expect(puzzle.externalID == "own:\(fen)")
    }

    @Test func progressMadeBeforeTheSyncLeavesWithTheFirstSync() throws {
        let context = try makeContext()
        let puzzle = localPuzzle(in: context)
        puzzle.successCount = 3
        puzzle.repetitions = 3
        try context.save()
        OwnPuzzleSync.sync(in: context)
        let mirrored = try context.fetch(FetchDescriptor<PuzzleProgress>())
        #expect(mirrored.map(\.externalID) == ["own:\(fen)"])
        #expect(mirrored.first?.repetitions == 3)
    }

    @Test func progressOnAnOwnPuzzleIsNowMirrored() throws {
        let context = try makeContext()
        let puzzle = localPuzzle(in: context)
        OwnPuzzleSync.record(puzzle, in: context)
        puzzle.repetitions = 1
        puzzle.successCount = 1
        PuzzleProgressSync.mirror(puzzle, in: context)
        let mirrored = try context.fetch(FetchDescriptor<PuzzleProgress>())
        #expect(mirrored.map(\.externalID) == ["own:\(fen)"])
        #expect(mirrored.first?.successCount == 1)
    }
}
