import ChessKit
import Foundation
import SwiftData
import Testing
@testable import ChessLab

/// Le tirage d'une série (filtres « Provenance » et « Ratés ») et la
/// tolérance aux mats alternatifs de l'écran de résolution.
///
/// - important: UN SEUL `ModelContainer` pour tout le suite, `.serialized` —
///   même raison que ``PuzzleProgressSyncTests`` (plusieurs containers en
///   mémoire dans le même process font trapper SwiftData).
@MainActor
@Suite(.serialized)
struct PuzzleSessionDrawerTests {

    private static let container: ModelContainer = {
        try! ModelContainer(
            for: Puzzle.self, PuzzleProgress.self, WoodpeckerProgram.self, WoodpeckerAttemptRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
    }()

    private func makeContext() throws -> ModelContext {
        let context = ModelContext(Self.container)
        try context.delete(model: Puzzle.self)
        try context.delete(model: PuzzleProgress.self)
        try context.delete(model: WoodpeckerProgram.self)
        try context.save()
        return context
    }

    @discardableResult
    private func insertPuzzle(
        in context: ModelContext,
        source: PuzzleSource? = .lichess,
        failures: Int = 0,
        repetitions: Int = 0,
        outcome: PuzzleOutcome? = nil,
        dueInDays: Int = 0,
        fen: String = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 1",
        solution: [String] = ["a1a8"]
    ) -> Puzzle {
        let puzzle = Puzzle()
        puzzle.sourceRaw = source?.rawValue
        puzzle.failureCount = failures
        puzzle.repetitions = repetitions
        puzzle.lastOutcomeRaw = outcome?.rawValue
        puzzle.dueDate = Calendar.current.date(byAdding: .day, value: dueInDays, to: Date())
        puzzle.fen = fen
        puzzle.solutionLANs = solution
        context.insert(puzzle)
        return puzzle
    }

    /// Tire autant de fois qu'il le faut pour couvrir un petit ensemble au
    /// hasard (le tirage est aléatoire par offset).
    private func drawnIDs(_ filter: PuzzleSessionFilter, in context: ModelContext) -> Set<UUID> {
        Set((0..<60).compactMap { _ in PuzzleSessionDrawer.drawNext(matching: filter, in: context)?.id })
    }

    // MARK: Ratés

    @Test func missedOnlyKeepsPuzzlesWhoseLastAttemptFailed() throws {
        let context = try makeContext()
        // Raté hier, révision demain : DOIT sortir quand même.
        let missed = insertPuzzle(in: context, failures: 1, repetitions: 0, dueInDays: 1)
        // Raté puis réussi : sorti de la liste.
        insertPuzzle(in: context, failures: 2, repetitions: 1, dueInDays: 1)
        // Jamais tenté.
        insertPuzzle(in: context)
        try context.save()

        #expect(drawnIDs(PuzzleSessionFilter(missedOnly: true), in: context) == [missed.id])
    }

    @Test func withoutMissedOnlyANotYetDuePuzzleStaysOut() throws {
        let context = try makeContext()
        insertPuzzle(in: context, failures: 1, repetitions: 0, dueInDays: 1)
        try context.save()

        #expect(PuzzleSessionDrawer.drawNext(matching: PuzzleSessionFilter(), in: context) == nil)
    }

    @Test func aMissedPuzzleLeavesTheListOnceSolved() throws {
        let context = try makeContext()
        let puzzle = insertPuzzle(in: context, failures: 1, repetitions: 0, dueInDays: 1)
        try context.save()

        let filter = PuzzleSessionFilter(missedOnly: true)
        let viewModel = try #require(PuzzleSolveViewModel(filter: filter, modelContext: context))
        viewModel.attemptMove(from: Square("a1"), to: Square("a8"))

        #expect(viewModel.isSolved)
        #expect(puzzle.repetitions == 1)
        #expect(PuzzleSessionDrawer.drawNext(matching: filter, in: context) == nil)
    }

    /// Retour d'Olivier (10/12/2026) : « j'ai beau terminer le puzzle tiré d'une de mes parties, il reste non résolu ».
    /// Raté au premier coup, le puzzle revient en REPRISE dans la même série ; réussi là, il restait « raté » (la reprise ne
    /// touchait à rien) et la séance du jour continuait à compter « Puzzles ratés à rejouer : 1 », sans fin possible.
    @Test func aMissedPuzzleSolvedOnItsRetryNoLongerCountsAsMissed() throws {
        let context = try makeContext()
        AppSettings.shared.puzzleAttempts = 1
        let puzzle = insertPuzzle(in: context, source: .ownGames)
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("a1"), to: Square("a2"))
        viewModel.finishRejectedAttempt()
        #expect(viewModel.outcome == .missed)
        #expect(PuzzleSessionDrawer.count(matching: PuzzleSessionFilter(source: nil, missedOnly: true), in: context) == 1)

        viewModel.loadNextPuzzle()
        #expect(viewModel.isRetry, "le puzzle raté revient en reprise")
        viewModel.attemptMove(from: Square("a1"), to: Square("a8"))
        #expect(viewModel.isSolved)

        #expect(puzzle.lastOutcomeRaw != PuzzleOutcome.missed.rawValue)
        #expect(PuzzleSessionDrawer.count(matching: PuzzleSessionFilter(source: nil, missedOnly: true), in: context) == 0)
    }

    @Test func aMissedPuzzleFailedAgainOnItsRetryStaysMissed() throws {
        let context = try makeContext()
        AppSettings.shared.puzzleAttempts = 1
        let puzzle = insertPuzzle(in: context, source: .ownGames)
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("a1"), to: Square("a2"))
        viewModel.finishRejectedAttempt()
        viewModel.loadNextPuzzle()
        viewModel.attemptMove(from: Square("a1"), to: Square("a2"))
        viewModel.finishRejectedAttempt()

        #expect(puzzle.lastOutcomeRaw == PuzzleOutcome.missed.rawValue)
        #expect(PuzzleSessionDrawer.count(matching: PuzzleSessionFilter(source: nil, missedOnly: true), in: context) == 1)
    }

    // MARK: À revoir (réussite partielle)

    @Test func reviewOnlyKeepsPartialPuzzlesAndMissedOnlyLeavesThemOut() throws {
        let context = try makeContext()
        let partial = insertPuzzle(in: context, failures: 1, repetitions: 0, outcome: .partial, dueInDays: 2)
        let missed = insertPuzzle(in: context, failures: 1, repetitions: 0, outcome: .missed, dueInDays: 1)
        insertPuzzle(in: context, failures: 1, repetitions: 1, outcome: .mastered, dueInDays: 1)
        try context.save()

        #expect(drawnIDs(PuzzleSessionFilter(reviewOnly: true), in: context) == [partial.id])
        #expect(drawnIDs(PuzzleSessionFilter(missedOnly: true), in: context) == [missed.id])
    }

    @Test func aPuzzleTriedBeforeTheOutcomeFieldIsStillReadAsMissed() throws {
        let context = try makeContext()
        // `lastOutcomeRaw == nil` : ancien enregistrement, lu par `failureCount`/`repetitions`.
        let legacy = insertPuzzle(in: context, failures: 1, repetitions: 0, outcome: nil, dueInDays: 1)
        try context.save()

        #expect(drawnIDs(PuzzleSessionFilter(missedOnly: true), in: context) == [legacy.id])
        #expect(PuzzleSessionDrawer.drawNext(matching: PuzzleSessionFilter(reviewOnly: true), in: context) == nil)
    }

    @Test func missingTheFirstMoveIsMissedNotPartial() throws {
        let context = try makeContext()
        AppSettings.shared.puzzleAttempts = 1
        let puzzle = insertPuzzle(in: context)
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("a1"), to: Square("a2"))
        viewModel.finishRejectedAttempt()

        #expect(viewModel.isFailed)
        #expect(viewModel.outcome == .missed)
        #expect(puzzle.lastOutcomeRaw == PuzzleOutcome.missed.rawValue)
    }

    @Test func failingLaterInTheSequenceIsPartial() async throws {
        let context = try makeContext()
        AppSettings.shared.puzzleAttempts = 1
        // Ta2, riposte forcée Rg8, puis Ta8+ : on joue juste, puis on se trompe.
        let puzzle = insertPuzzle(in: context, solution: ["a1a2", "h8g8", "a2a8"])
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("a1"), to: Square("a2"))
        try await Task.sleep(for: .seconds(1.2))   // la riposte adverse est différée
        viewModel.attemptMove(from: Square("a2"), to: Square("a3"))
        viewModel.finishRejectedAttempt()

        #expect(viewModel.isFailed)
        #expect(viewModel.outcome == .partial)
        #expect(puzzle.lastOutcomeRaw == PuzzleOutcome.partial.rawValue)
        #expect(puzzle.repetitions == 0)
        #expect(puzzle.intervalDays == SpacedRepetition.partialIntervalDays)
    }

    @Test func solvingAfterAWrongAttemptIsPartial() throws {
        let context = try makeContext()
        AppSettings.shared.puzzleAttempts = 3
        defer { AppSettings.shared.puzzleAttempts = 1 }
        let puzzle = insertPuzzle(in: context)
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("a1"), to: Square("a2"))
        viewModel.finishRejectedAttempt()
        viewModel.attemptMove(from: Square("a1"), to: Square("a8"))

        #expect(viewModel.isSolved)
        #expect(viewModel.outcome == .partial)
        #expect(puzzle.successCount == 1)
        #expect(puzzle.lastOutcomeRaw == PuzzleOutcome.partial.rawValue)
    }

    // MARK: Provenance

    @Test func sourceFilterSeparatesOwnGamesFromTheLibrary() throws {
        let context = try makeContext()
        let own = insertPuzzle(in: context, source: .ownGames)
        // Puzzle maison d'avant le champ `sourceRaw`.
        let legacyOwn = insertPuzzle(in: context, source: nil)
        let library = insertPuzzle(in: context, source: .lichess)
        try context.save()

        #expect(drawnIDs(PuzzleSessionFilter(source: .ownGames), in: context) == [own.id, legacyOwn.id])
        #expect(drawnIDs(PuzzleSessionFilter(source: .lichess), in: context) == [library.id])
        #expect(drawnIDs(PuzzleSessionFilter(), in: context) == [own.id, legacyOwn.id, library.id])
    }

    @Test func hasAnyPuzzleIgnoresTheDueDate() throws {
        let context = try makeContext()
        insertPuzzle(in: context, source: .ownGames, dueInDays: 6)
        try context.save()

        #expect(PuzzleSessionDrawer.hasAnyPuzzle(from: .ownGames, in: context))
        #expect(!PuzzleSessionDrawer.hasAnyPuzzle(from: .lichess, in: context))
    }

    @Test func hasOwnPuzzleMatchesOnlyOwnGamesAtThatPosition() throws {
        let context = try makeContext()
        let fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 1"
        insertPuzzle(in: context, source: .lichess, fen: fen)
        try context.save()
        #expect(!PuzzleSessionDrawer.hasOwnPuzzle(fen: fen, in: context))

        // Pas encore sauvegardé : compte quand même (génération en cours).
        insertPuzzle(in: context, source: .ownGames, fen: fen)
        #expect(PuzzleSessionDrawer.hasOwnPuzzle(fen: fen, in: context))
        #expect(!PuzzleSessionDrawer.hasOwnPuzzle(fen: "8/8/8/8/8/8/8/K6k w - - 0 1", in: context))
    }

    // MARK: Mat alternatif

    @Test func anotherCheckmatingMoveSolvesThePuzzle() throws {
        let context = try makeContext()
        // Deux mats du couloir : Ta8# (la solution enregistrée) et Tb8#.
        insertPuzzle(in: context)
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("b1"), to: Square("b8"))

        #expect(viewModel.isSolved)
        #expect(viewModel.rejectedMove == nil)
    }

    @Test func aMateEndsThePuzzleEvenBeforeTheEndOfTheStoredLine() throws {
        let context = try makeContext()
        // La ligne enregistrée prend un détour ; le mat immédiat clôt tout.
        insertPuzzle(in: context, solution: ["g1f2", "h7h6", "a1a8"])
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("a1"), to: Square("a8"))

        #expect(viewModel.isSolved)
    }

    @Test func aNonMatingWrongMoveIsStillRejected() throws {
        let context = try makeContext()
        insertPuzzle(in: context)
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(), modelContext: context))
        viewModel.attemptMove(from: Square("b1"), to: Square("b7"))

        #expect(!viewModel.isSolved)
        #expect(viewModel.rejectedMove != nil)
    }

    // MARK: Woodpecker

    @Test func aWoodpeckerSampleIsDistinctAndIgnoresTheDueDate() throws {
        let context = try makeContext()
        for _ in 0..<5 { insertPuzzle(in: context, dueInDays: 6) }
        insertPuzzle(in: context, source: .ownGames)
        try context.save()

        let sample = PuzzleSessionDrawer.sample(matching: PuzzleSessionFilter(source: .lichess), count: 4, in: context)
        #expect(sample.count == 4)
        #expect(Set(sample.map(\.id)).count == 4)
        #expect(sample.allSatisfy { $0.source == .lichess })
        // Plus demandé que disponible : tout ce qui correspond, pas plus.
        #expect(PuzzleSessionDrawer.sample(matching: PuzzleSessionFilter(), count: 50, in: context).count == 6)
    }

    /// Un cycle complet joué à l'écran : les réponses vont au PROGRAMME, la
    /// bibliothèque n'est pas touchée (aucune échéance, aucun compteur), puis
    /// le cycle suivant repart sur le même lot.
    @Test func aWoodpeckerCycleIsRecordedInTheProgramOnly() throws {
        let context = try makeContext()
        let library = insertPuzzle(in: context)
        try context.save()

        let item = WoodpeckerPlan.Item(library)
        let plan = try #require(WoodpeckerPlan.start(items: [item, item]))
        let program = WoodpeckerProgram()
        program.plan = plan
        context.insert(program)
        try context.save()

        let viewModel = try #require(PuzzleSolveViewModel(woodpecker: program, modelContext: context))
        #expect(viewModel.isWoodpecker)
        #expect(viewModel.sessionProgressText?.contains("1/2") == true)

        viewModel.attemptMove(from: Square("a1"), to: Square("a8"))
        #expect(viewModel.isSolved)
        #expect(!viewModel.isCycleComplete)
        viewModel.loadNextPuzzle()
        viewModel.attemptMove(from: Square("b1"), to: Square("b8"))   // l'autre mat : juste aussi

        #expect(viewModel.isCycleComplete)
        let saved = try #require(program.plan)
        #expect(saved.currentCycle.isComplete)
        #expect(saved.currentCycle.solvedCount == 2)
        // La bibliothèque n'a rien vu passer.
        #expect(library.successCount == 0)
        #expect(library.repetitions == 0)
        #expect(library.firstOpenedAt == nil)
        #expect(try context.fetchCount(FetchDescriptor<Puzzle>()) == 1, "aucun puzzle transitoire inséré")

        viewModel.startNextCycle()
        #expect(program.plan?.currentCycle.number == 2)
        #expect(!viewModel.isFinished)
        #expect(viewModel.sessionProgressText?.contains("Cycle 2") == true)
    }

    /// Un cycle bouclé puis laissé là : rouvrir le programme, c'est vouloir
    /// continuer — le cycle suivant démarre.
    @Test func reopeningAFinishedCycleStartsTheNextOne() throws {
        let context = try makeContext()
        var plan = try #require(WoodpeckerPlan.start(items: [WoodpeckerPlan.Item(fen: "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 1", solutionLANs: ["a1a8"])]))
        plan.record(solved: false, seconds: 3)
        let program = WoodpeckerProgram()
        program.plan = plan
        context.insert(program)

        let viewModel = try #require(PuzzleSolveViewModel(woodpecker: program, modelContext: context))
        #expect(program.plan?.currentCycle.number == 2)
        #expect(!viewModel.isFinished)
    }

    // MARK: À mon niveau

    @Test func aRatingWindowKeepsOnlyPuzzlesAroundThePlayer() throws {
        let context = try makeContext()
        for rating in [1000, 1400, 1500, 1600, 2000] {
            let puzzle = insertPuzzle(in: context)
            puzzle.rating = rating
        }
        try context.save()
        let drawn = Set((0..<80).compactMap {
            _ in PuzzleSessionDrawer.drawNext(matching: PuzzleSessionFilter(ratingWindow: 1400...1600), in: context)?.rating
        })
        #expect(drawn == [1400, 1500, 1600])
    }

    /// Un puzzle de la bibliothèque, réussi, nourrit la cote ; un puzzle de vos
    /// parties (sans cote) ne la touche pas.
    @Test func onlyRatedPuzzlesFeedThePlayerRating() throws {
        let defaults = UserDefaults.standard
        let before = PuzzleRatingStore.load(from: defaults)
        defer { PuzzleRatingStore.save(before, to: defaults) }
        PuzzleRatingStore.save(.initial, to: defaults)

        let context = try makeContext()
        let rated = insertPuzzle(in: context)
        rated.rating = 1500
        let own = insertPuzzle(in: context, source: .ownGames, fen: "k7/8/8/8/8/8/6RR/K7 w - - 0 1", solution: ["h2h8"])
        try context.save()

        let first = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(source: .lichess), modelContext: context))
        first.attemptMove(from: Square("a1"), to: Square("a8"))
        #expect(PuzzleRatingStore.load(from: defaults).count == 1)

        _ = own
        let second = try #require(PuzzleSolveViewModel(filter: PuzzleSessionFilter(source: .ownGames), modelContext: context))
        second.attemptMove(from: Square("h2"), to: Square("h8"))
        #expect(PuzzleRatingStore.load(from: defaults).count == 1, "pas de cote, pas de mise à jour")
    }

    // MARK: Contre la montre (17/11/2026)

    private func rated(_ rating: Int, plies: Int, source: PuzzleSource = .lichess, in context: ModelContext) -> Puzzle {
        let puzzle = insertPuzzle(in: context, source: source, solution: Array(repeating: "a1a8", count: plies))
        puzzle.rating = rating
        return puzzle
    }

    @Test func rushDrawsShortLibraryPuzzlesAroundTheTarget() throws {
        let context = try makeContext()
        let wanted = rated(1200, plies: 3, in: context)
        rated(1210, plies: 5, in: context)                      // trop long
        rated(1190, plies: 1, source: .ownGames, in: context)    // pas de la bibliothèque
        rated(1800, plies: 1, in: context)                      // trop loin
        try context.save()
        let drawn = Set((0..<30).compactMap { _ in PuzzleRushDrawer.next(target: 1200, excluding: [], in: context)?.id })
        #expect(drawn == [wanted.id])
    }

    @Test func rushNeverServesTheSamePuzzleTwice_andWidensWhenTheWindowIsEmpty() throws {
        let context = try makeContext()
        let near = rated(2000, plies: 1, in: context)
        let far = rated(2350, plies: 3, in: context)
        try context.save()
        #expect(PuzzleRushDrawer.next(target: 2000, excluding: [near.id], in: context)?.id == far.id,
                "rien de neuf à ± 75 : la fenêtre s'élargit")
        #expect(PuzzleRushDrawer.next(target: 2000, excluding: [near.id, far.id], in: context) == nil)
    }

    @Test func rushSolutionReadsAsNumberedMoves() throws {
        let puzzle = Puzzle()
        puzzle.fen = "r5k1/1bp2pp1/p3p2p/1p2q3/4B3/2P5/PPQ2PPP/4R1K1 w - - 0 19"
        puzzle.solutionLANs = ["e4h7", "g8f8", "e1e5"]
        let text = PuzzleRushViewModel.solutionText(of: puzzle)
        #expect(text.hasPrefix("19. "))
        #expect(text.contains(" 20. "))
        #expect(text.split(separator: " ").count == 5, "19. X Y 20. Z : \(text)")
    }

    /// Le parcours d'une série sur l'écran : un puzzle trouvé (+1, la difficulté monte), un coup faux
    /// (une erreur, la bonne réponse fléchée, le puzzle dans les ratés), puis la bibliothèque épuisée clôt la
    /// série — sans toucher NI la cote NI la répétition espacée (décision du 17/11/2026).
    @Test func rushRunSolvesMissesAndEndsWithoutTouchingTheLibrary() async throws {
        let context = try makeContext()
        let mateInOne = rated(1100, plies: 1, in: context)          // Ta8#
        let second = rated(1130, plies: 1, in: context)
        try context.save()
        let defaults = try #require(UserDefaults(suiteName: "rush.\(UUID().uuidString)"))
        let model = PuzzleRushViewModel(modelContext: context, duration: 60, playerRating: 1500,
                                        recordDefaults: defaults, remoteRecord: { nil })
        model.begin()
        // Le compte à rebours dure ~2,5 s : on attend la série au lieu de parier sur une durée fixe — sous la charge
        // de la suite complète, 2,7 s ne suffisaient pas toujours (18/11/2026).
        for _ in 0..<100 where model.phase != .playing || model.puzzle == nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(model.phase == .playing)
        let first = try #require(model.puzzle?.id)

        // Le puzzle servi en premier : on le trouve (Ta8 mate, même si ce n'était pas « sa » solution).
        model.attemptMove(from: Square("a1"), to: Square("a8"))
        #expect(model.score == 1)
        try await Task.sleep(for: .milliseconds(500))
        #expect(model.puzzle?.id != first, "le suivant arrive")

        // Le second : un coup faux (le roi), puis la fin de l'animation de rejet.
        model.attemptMove(from: Square("g1"), to: Square("f1"))
        model.finishRejectedAttempt()
        #expect(model.errors == 1)
        #expect(model.missed.count == 1)
        #expect(!model.hintMoves.isEmpty, "la bonne réponse est fléchée")
        try await Task.sleep(for: .milliseconds(900))
        #expect(model.phase == .finished, "plus rien à servir : bilan")
        #expect(model.isNewRecord)
        #expect(defaults.integer(forKey: PuzzleRushRecordStore.key) == 1)
        for puzzle in [mateInOne, second] {
            #expect(puzzle.successCount == 0 && puzzle.failureCount == 0 && puzzle.firstOpenedAt == nil,
                    "la bibliothèque sort de la série telle qu'elle y est entrée")
        }
    }
}
