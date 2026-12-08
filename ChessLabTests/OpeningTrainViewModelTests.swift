import ChessKit
import Foundation
import SwiftData
import Testing
@testable import ChessLab

@MainActor
@Suite(.serialized)
struct OpeningTrainViewModelTests {

    private static let container: ModelContainer = {
        try! ModelContainer(
            for: OpeningPositionProgress.self, OpeningReviewLog.self, RepertoireMembership.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
    }()

    private func makeContext() throws -> ModelContext {
        let context = ModelContext(Self.container)
        try context.delete(model: OpeningPositionProgress.self)
        try context.delete(model: OpeningReviewLog.self)
        try context.delete(model: RepertoireMembership.self)
        try context.save()
        return context
    }

    private var rootKey: String { OpeningFENKey.key(for: .standard) }

    /// Cours à un coup : blancs au trait à la racine, coup attendu e4, puis feuille.
    private func singleCardCourse() -> OpeningCourse {
        let root = OpeningFENKey.key(for: .standard)
        var b = Board(position: .standard); _ = b.move(pieceAt: Square("e2"), to: Square("e4"))
        let k1 = OpeningFENKey.key(for: b.position)
        let e4 = MoveEdge(san: "e4", uci: "e2e4", toFEN: k1, role: .mainLine,
                          comment: .both("Contrôle le centre."), commentStatus: .validated)
        return OpeningCourse(id: "c", name: "C", side: .white, rootFEN: root,
                             positions: [root: PositionNode(fen: root, moves: [e4]), k1: PositionNode(fen: k1)])
    }

    /// Racine avec DEUX coups : principale e4, variante d4.
    private func branchingCourse() -> OpeningCourse {
        let root = OpeningFENKey.key(for: .standard)
        var be = Board(position: .standard); _ = be.move(pieceAt: Square("e2"), to: Square("e4"))
        let kE = OpeningFENKey.key(for: be.position)
        var bd = Board(position: .standard); _ = bd.move(pieceAt: Square("d2"), to: Square("d4"))
        let kD = OpeningFENKey.key(for: bd.position)
        let e4 = MoveEdge(san: "e4", uci: "e2e4", toFEN: kE, role: .mainLine)
        let d4 = MoveEdge(san: "d4", uci: "d2d4", toFEN: kD, role: .sideline)
        return OpeningCourse(id: "c", name: "C", side: .white, rootFEN: root,
                             positions: [root: PositionNode(fen: root, moves: [e4, d4]),
                                         kE: PositionNode(fen: kE), kD: PositionNode(fen: kD)])
    }

    private func vm(_ mode: OpeningTrainViewModel.Mode = .daily, _ context: ModelContext, course: OpeningCourse) -> OpeningTrainViewModel {
        OpeningTrainViewModel(mode: mode, context: context, courses: ["c": course], synchronousOpponent: true)
    }

    private func lastLogRating(in context: ModelContext, fen: String) throws -> Int? {
        let logs = try context.fetch(FetchDescriptor<OpeningReviewLog>())
        return logs.first(where: { $0.fenKey == fen })?.ratingRaw
    }

    @Test func dailySessionStartsAwaitingOnACourse() throws {
        let context = try makeContext()
        let course = OpeningGraphFixtures.linearCourse(id: "c", name: "Italienne", sans: ["e4", "e5", "Nf3", "Nc6", "Bc4"], side: .white)
        let model = vm(.daily, context, course: course)
        #expect(model.phase == .awaiting)          // trait aux blancs à la racine
        #expect(model.courseName == "Italienne")
    }

    /// Séance du jour : seules les positions DUES comptent pour le plafond —
    /// parcourir la ligne jusqu'à la position à revoir ne l'épuise pas.
    @Test func sessionLimitCountsOnlyDuePositions() throws {
        let context = try makeContext()
        let course = OpeningGraphFixtures.linearCourse(id: "c", name: "Italienne", sans: ["e4", "e5", "Nf3", "Nc6", "Bc4"], side: .white)
        // La position AVANT Bc4 est due ; les deux premières ne le sont pas.
        var board = Board(position: .standard)
        for (from, to) in [("e2", "e4"), ("e7", "e5"), ("g1", "f3"), ("b8", "c6")] {
            _ = board.move(pieceAt: Square(from), to: Square(to))
        }
        let dueKey = OpeningFENKey.key(for: board.position)
        let due = OpeningPositionProgress(fenKey: dueKey)
        due.reps = 1
        due.stateRaw = FSRSState.review.rawValue
        due.dueDate = Date().addingTimeInterval(-3600)
        context.insert(due)
        try context.save()

        let before = TrainingDays.openingsReviewedToday()
        let model = vm(.daily, context, course: course)
        model.reviewLimit = 1

        model.attemptMove(from: Square("e2"), to: Square("e4"))
        model.attemptMove(from: Square("g1"), to: Square("f3"))
        #expect(model.reviewedCount == 2)
        #expect(model.dueReviewedCount == 0, "deux coups joués, mais aucune position due")
        #expect(model.phase == .awaiting)

        model.attemptMove(from: Square("f1"), to: Square("c4"))
        #expect(model.dueReviewedCount == 1)
        #expect(model.phase == .complete)
        #expect(TrainingDays.openingsReviewedToday() == before + 1)
    }

    /// Retour de Robert (08/12/2026) : « Positions dues : 1 » ne baisse jamais malgré les réussites. Une position due
    /// peut se trouver SUR UNE VARIANTE (travaillée un jour par « Jouer la variante ») ; la séance marchait la ligne
    /// principale depuis la racine et ne l'atteignait jamais : le compteur restait figé. La séance du jour doit
    /// conduire l'utilisateur jusqu'à la position due, même hors ligne principale.
    @Test func dailySessionLeadsToADuePositionOnAVariation() throws {
        let context = try makeContext()
        // 1.e4 (principale, feuille) | 1.d4 (variante) d5 2.c4 : la position après 1.d4 d5 est due.
        let root = OpeningFENKey.key(for: .standard)
        var be = Board(position: .standard); _ = be.move(pieceAt: Square("e2"), to: Square("e4"))
        let kE = OpeningFENKey.key(for: be.position)
        var bd = Board(position: .standard)
        _ = bd.move(pieceAt: Square("d2"), to: Square("d4")); let kD = OpeningFENKey.key(for: bd.position)
        _ = bd.move(pieceAt: Square("d7"), to: Square("d5")); let kD5 = OpeningFENKey.key(for: bd.position)
        _ = bd.move(pieceAt: Square("c2"), to: Square("c4")); let kC4 = OpeningFENKey.key(for: bd.position)
        let course = OpeningCourse(
            id: "c", name: "C", side: .white, rootFEN: root,
            positions: [
                root: PositionNode(fen: root, moves: [
                    MoveEdge(san: "e4", uci: "e2e4", toFEN: kE, role: .mainLine),
                    MoveEdge(san: "d4", uci: "d2d4", toFEN: kD, role: .sideline)]),
                kE: PositionNode(fen: kE),
                kD: PositionNode(fen: kD, moves: [MoveEdge(san: "d5", uci: "d7d5", toFEN: kD5, role: .mainLine)]),
                kD5: PositionNode(fen: kD5, moves: [MoveEdge(san: "c4", uci: "c2c4", toFEN: kC4, role: .mainLine)]),
                kC4: PositionNode(fen: kC4)])
        let due = OpeningPositionProgress(fenKey: kD5)
        due.reps = 1
        due.stateRaw = FSRSState.review.rawValue
        due.dueDate = Date().addingTimeInterval(-3600)
        context.insert(due)
        try context.save()

        let model = vm(.daily, context, course: course)
        model.reviewLimit = 1
        #expect(model.phase == .awaiting)

        // Le coup attendu à la racine est d4 (le chemin vers la position due), pas e4 : aucun choix « variante » n'est proposé.
        model.attemptMove(from: Square("d2"), to: Square("d4"))
        #expect(model.phase == .awaiting, "d4 est le coup attendu : la séance mène à la position due")
        model.attemptMove(from: Square("c2"), to: Square("c4"))
        #expect(model.dueReviewedCount == 1)
        #expect(model.phase == .complete)
        let after = try #require(OpeningProgressStore.progress(forFEN: kD5, in: context))
        #expect((after.dueDate ?? .distantPast) > Date(), "la position due est replanifiée : le compteur baisse")
    }

    /// Deux positions dues sur deux variantes différentes du MÊME cours : la séance rejoue le cours vers la seconde.
    @Test func dailySessionReplaysTheCourseForASecondDuePositionOnAnotherVariation() throws {
        let context = try makeContext()
        let root = OpeningFENKey.key(for: .standard)
        var be = Board(position: .standard); _ = be.move(pieceAt: Square("e2"), to: Square("e4"))
        let kE = OpeningFENKey.key(for: be.position)
        var bd = Board(position: .standard)
        _ = bd.move(pieceAt: Square("d2"), to: Square("d4")); let kD = OpeningFENKey.key(for: bd.position)
        _ = bd.move(pieceAt: Square("d7"), to: Square("d5")); let kD5 = OpeningFENKey.key(for: bd.position)
        _ = bd.move(pieceAt: Square("c2"), to: Square("c4")); let kD5c4 = OpeningFENKey.key(for: bd.position)
        var bc = Board(position: .standard)
        _ = bc.move(pieceAt: Square("c2"), to: Square("c4")); let kC = OpeningFENKey.key(for: bc.position)
        _ = bc.move(pieceAt: Square("c7"), to: Square("c5")); let kC5 = OpeningFENKey.key(for: bc.position)
        _ = bc.move(pieceAt: Square("b1"), to: Square("c3")); let kC5n = OpeningFENKey.key(for: bc.position)
        let course = OpeningCourse(
            id: "c", name: "C", side: .white, rootFEN: root,
            positions: [
                root: PositionNode(fen: root, moves: [
                    MoveEdge(san: "e4", uci: "e2e4", toFEN: kE, role: .mainLine),
                    MoveEdge(san: "d4", uci: "d2d4", toFEN: kD, role: .sideline),
                    MoveEdge(san: "c4", uci: "c2c4", toFEN: kC, role: .sideline)]),
                kE: PositionNode(fen: kE),
                kD: PositionNode(fen: kD, moves: [MoveEdge(san: "d5", uci: "d7d5", toFEN: kD5, role: .mainLine)]),
                kD5: PositionNode(fen: kD5, moves: [MoveEdge(san: "c4", uci: "c2c4", toFEN: kD5c4, role: .mainLine)]),
                kD5c4: PositionNode(fen: kD5c4),
                kC: PositionNode(fen: kC, moves: [MoveEdge(san: "c5", uci: "c7c5", toFEN: kC5, role: .mainLine)]),
                kC5: PositionNode(fen: kC5, moves: [MoveEdge(san: "Nc3", uci: "b1c3", toFEN: kC5n, role: .mainLine)]),
                kC5n: PositionNode(fen: kC5n)])
        for key in [kD5, kC5] {
            let due = OpeningPositionProgress(fenKey: key)
            due.reps = 1; due.stateRaw = FSRSState.review.rawValue
            due.dueDate = Date().addingTimeInterval(-3600)
            context.insert(due)
        }
        try context.save()

        let model = vm(.daily, context, course: course)
        model.reviewLimit = 2
        model.attemptMove(from: Square("d2"), to: Square("d4"))
        model.attemptMove(from: Square("c2"), to: Square("c4"))        // première position due révisée, fin de la ligne
        #expect(model.dueReviewedCount == 1)
        #expect(model.phase == .awaiting, "le cours est rejoué vers la seconde position due")
        model.attemptMove(from: Square("c2"), to: Square("c4"))
        model.attemptMove(from: Square("b1"), to: Square("c3"))
        #expect(model.dueReviewedCount == 2)
        #expect(model.phase == .complete)
    }

    @Test func correctMoveRecordsGoodAndFlows() throws {
        let context = try makeContext()
        let model = vm(.daily, context, course: singleCardCourse())

        model.attemptMove(from: Square("e2"), to: Square("e4"))
        // Un seul coup dans le cours → la ligne se termine tout de suite (auto-avance).
        #expect(model.phase == .complete)
        #expect(model.reviewedCount == 1)
        #expect(model.currentComment == "Contrôle le centre.")   // commentaire du coup joué
        #expect(model.playedSANs == ["e4"])

        let progress = try #require(OpeningProgressStore.progress(forFEN: rootKey, in: context))
        #expect(progress.reps == 1)
        #expect(progress.dueDate != nil)
        #expect(try lastLogRating(in: context, fen: rootKey) == FSRSRating.good.rawValue)
    }

    @Test func wrongMoveShowsCorrectionAndRecordsAgain() throws {
        let context = try makeContext()
        let model = vm(.daily, context, course: singleCardCourse())

        model.attemptMove(from: Square("d2"), to: Square("d4"))   // coup hors répertoire
        #expect(model.phase == .wrong)
        #expect(model.wrongCorrectSAN == "e4")                    // le bon coup est révélé
        #expect(!model.hintMoves.isEmpty)                          // flèche du bon coup
        #expect(try lastLogRating(in: context, fen: rootKey) == FSRSRating.again.rawValue)

        model.continueAfterWrong()                                // joue e4 et poursuit
        #expect(model.playedSANs == ["e4"])
        #expect(model.phase == .complete)

        let progress = try #require(OpeningProgressStore.progress(forFEN: rootKey, in: context))
        #expect(progress.reps == 1)
        #expect(progress.stateRaw == FSRSState.learning.rawValue)  // « again » sur une neuve → learning
    }

    @Test func usingHintCapsRatingAtHard() throws {
        let context = try makeContext()
        let model = vm(.daily, context, course: singleCardCourse())

        model.showHint()
        #expect(model.usedHint)
        #expect(!model.hintMoves.isEmpty)
        model.attemptMove(from: Square("e2"), to: Square("e4"))    // juste, MAIS indice utilisé
        #expect(model.phase == .complete)
        #expect(try lastLogRating(in: context, fen: rootKey) == FSRSRating.hard.rawValue)
    }

    @Test func variationPromptThenPlayVariation() throws {
        let context = try makeContext()
        let model = OpeningTrainViewModel(mode: .fullLine(courseID: "c"), context: context,
                                          courses: ["c": branchingCourse()], synchronousOpponent: true)
        model.attemptMove(from: Square("d2"), to: Square("d4"))    // variante
        #expect(model.phase == .variation)
        #expect(model.variationPlayedSAN == "d4")
        #expect(model.variationMainSAN == "e4")

        model.playVariation()
        #expect(model.playedSANs == ["d4"])                        // on a suivi la variante
        #expect(model.phase == .complete)
    }

    @Test func variationKeepMainLinePlaysMainAndNotes() throws {
        let context = try makeContext()
        let model = OpeningTrainViewModel(mode: .fullLine(courseID: "c"), context: context,
                                          courses: ["c": branchingCourse()], synchronousOpponent: true)
        model.attemptMove(from: Square("d2"), to: Square("d4"))    // variante
        #expect(model.phase == .variation)

        model.keepMainLine()
        #expect(model.playedSANs == ["e4"])                        // on a joué la principale
        #expect(model.currentComment?.contains("d4") == true)      // note « aussi jouable : d4 »
        #expect(model.phase == .complete)
    }

    /// Arbre à deux niveaux : blancs e4 (principale) ou d4 ; après e4, les noirs
    /// e5 (principale) ou c5.
    private func treeCourse() -> OpeningCourse {
        func key(_ moves: [(String, String)]) -> String {
            var b = Board(position: .standard)
            for (from, to) in moves { _ = b.move(pieceAt: Square(from), to: Square(to)) }
            return OpeningFENKey.key(for: b.position)
        }
        let root = OpeningFENKey.key(for: .standard)
        let kE = key([("e2", "e4")]), kD = key([("d2", "d4")])
        let kE5 = key([("e2", "e4"), ("e7", "e5")]), kC5 = key([("e2", "e4"), ("c7", "c5")])
        let e4 = MoveEdge(san: "e4", uci: "e2e4", toFEN: kE, role: .mainLine)
        let d4 = MoveEdge(san: "d4", uci: "d2d4", toFEN: kD, role: .sideline)
        let e5 = MoveEdge(san: "e5", uci: "e7e5", toFEN: kE5, role: .mainLine)
        let c5 = MoveEdge(san: "c5", uci: "c7c5", toFEN: kC5, role: .sideline)
        return OpeningCourse(id: "c", name: "C", side: .white, rootFEN: root, positions: [
            root: PositionNode(fen: root, moves: [e4, d4]),
            kE: PositionNode(fen: kE, moves: [e5, c5]),
            kD: PositionNode(fen: kD), kE5: PositionNode(fen: kE5), kC5: PositionNode(fen: kC5),
        ])
    }

    private func line(path: [String], _ context: ModelContext) -> OpeningTrainViewModel {
        OpeningTrainViewModel(mode: .fullLine(courseID: "c", path: path), context: context,
                              courses: ["c": treeCourse()], synchronousOpponent: true)
    }

    @Test func trainingWithoutPathFollowsTheMainLine() throws {
        let model = line(path: [], try makeContext())
        model.attemptMove(from: Square("e2"), to: Square("e4"))
        #expect(model.playedSANs == ["e4", "e5"])                  // la riposte principale
    }

    @Test func trainingFollowsTheOpponentSideOfTheChosenVariation() throws {
        let model = line(path: ["e2e4", "c7c5"], try makeContext())
        model.attemptMove(from: Square("e2"), to: Square("e4"))
        #expect(model.playedSANs == ["e4", "c5"])                  // la variante demandée, pas e5
        #expect(model.phase == .complete)
    }

    @Test func trainingExpectsTheChosenVariationFromTheUser() throws {
        let model = line(path: ["d2d4"], try makeContext())
        model.attemptMove(from: Square("d2"), to: Square("d4"))    // le coup de la variante : juste
        #expect(model.phase == .complete)
        #expect(model.playedSANs == ["d4"])
    }

    @Test func playingTheMainLineWhileTrainingAVariationAsksWhichToKeep() throws {
        let model = line(path: ["d2d4"], try makeContext())
        model.attemptMove(from: Square("e2"), to: Square("e4"))    // la principale, mais on travaille d4
        #expect(model.phase == .variation)
        #expect(model.variationMainSAN == "d4")                    // le coup ATTENDU est celui de la variante
        #expect(model.variationTargetIsMainLine == false)

        model.keepMainLine()                                        // « Rester sur ma ligne »
        #expect(model.playedSANs == ["d4"])
    }

    @Test func hintPointsAtTheChosenVariation() throws {
        let model = line(path: ["d2d4"], try makeContext())
        model.showHint()
        #expect(model.hintMoves.count == 1)
        model.attemptMove(from: Square("d2"), to: Square("d4"))
        #expect(model.phase == .complete)
        #expect(model.usedHint)
    }

    @Test func mainLineTargetKeepsTheOriginalWording() throws {
        let model = line(path: [], try makeContext())
        model.attemptMove(from: Square("d2"), to: Square("d4"))
        #expect(model.phase == .variation)
        #expect(model.variationTargetIsMainLine)
    }

    @Test func opponentAutoPlaysBetweenUserMoves() throws {
        let context = try makeContext()
        let course = OpeningGraphFixtures.linearCourse(id: "c", name: "Ligne", sans: ["e4", "e5", "Nf3"], side: .white)
        let model = OpeningTrainViewModel(mode: .fullLine(courseID: "c"), context: context,
                                          courses: ["c": course], synchronousOpponent: true)

        model.attemptMove(from: Square("e2"), to: Square("e4"))    // notre coup
        // La riposte adverse (e5) est jouée automatiquement, puis c'est de nouveau à nous.
        #expect(model.playedSANs == ["e4", "e5"])
        #expect(model.phase == .awaiting)

        model.attemptMove(from: Square("g1"), to: Square("f3"))    // notre 2e coup → fin de ligne
        #expect(model.playedSANs == ["e4", "e5", "Nf3"])
        #expect(model.phase == .complete)
    }

    @Test func emptyWhenNoTrainablePositions() throws {
        let context = try makeContext()
        // Cours côté noir mais racine blanche sans suite → aucune position noire entraînable.
        let root = OpeningFENKey.key(for: .standard)
        let course = OpeningCourse(id: "c", name: "C", side: .black, rootFEN: root,
                                   positions: [root: PositionNode(fen: root)])
        let model = OpeningTrainViewModel(mode: .daily, context: context, courses: ["c": course])
        #expect(model.phase == .empty)
    }

    // MARK: Arbitrage du 18/08 (bug18aout §2) — la progression prime sur l'étoile

    /// Un répertoire étoilé ne doit pas priver de révision un cours déjà
    /// TRAVAILLÉ : la Lucena entraînée hier reste servie même si seuls trois
    /// cours d'ouvertures portent l'étoile.
    @Test func aTrainedCourseIsServedEvenOutsideTheRepertoire() throws {
        let context = try makeContext()

        // Un cours du catalogue RÉEL, hors répertoire, avec une position due.
        let lucena = try #require(OpeningCatalog.course(id: "eg-lucena"))
        let someKey = try #require(lucena.positions.keys.first)
        let progress = OpeningPositionProgress(fenKey: someKey)
        progress.reps = 3
        progress.dueDate = Date(timeIntervalSinceNow: -3600)
        context.insert(progress)

        // Et un répertoire NON VIDE qui ne le contient pas.
        context.insert(RepertoireMembership(courseID: "italian-game", sideRaw: "white", isFavorite: true))
        try context.save()

        let served = OpeningTrainViewModel.reviewableCourses(in: context)
        #expect(served.keys.contains("eg-lucena"),
                "le cours travaillé doit être servi malgré l'étoile ailleurs")
        #expect(served.keys.contains("italian-game"),
                "le cours étoilé reste servi, évidemment")
    }

    /// L'étoile continue de filtrer les cours JAMAIS travaillés.
    @Test func anUntouchedCourseStaysFilteredByTheRepertoire() throws {
        let context = try makeContext()
        context.insert(RepertoireMembership(courseID: "italian-game", sideRaw: "white", isFavorite: true))
        try context.save()

        let served = OpeningTrainViewModel.reviewableCourses(in: context)
        #expect(!served.keys.contains("eg-lucena"),
                "sans progression ni étoile, un cours n'entre pas dans la séance")
    }

}
