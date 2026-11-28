import ChessKit
import Foundation
import Testing
@testable import ChessLab

/// « Devinez le coup » (28/11/2026) : la ligne de la partie, les coups à deviner, le barème, le recueil et
/// l'enchaînement de l'écran (sans moteur : le verdict « coup du maître » et « coup montré » n'en dépendent pas).
/// Pendant Android : `GuessTheMoveTest.kt`.
@MainActor
struct GuessTheMoveTests {

    /// Rotlewi – Rubinstein, Lodz 1907, telle que la donnent les sources du recueil.
    static let rotlewiRubinstein = """
    [Event "Lodz"]
    [Site "Lodz"]
    [Date "1907.12.26"]
    [White "Rotlewi, Georg"]
    [Black "Rubinstein, Akiba"]
    [Result "0-1"]
    [ECO "D02"]
    [Nickname "rubinstein-immortal"]

    1. d4 d5 2. Nf3 e6 3. e3 c5 4. c4 Nc6 5. Nc3 Nf6 6. dxc5 Bxc5 7. a3 a6 8. b4 Bd6 9. Bb2 O-O 10. Qd2 Qe7
    11. Bd3 dxc4 12. Bxc4 b5 13. Bd3 Rd8 14. Qe2 Bb7 15. O-O Ne5 16. Nxe5 Bxe5 17. f4 Bc7 18. e4 Rac8
    19. e5 Bb6+ 20. Kh1 Ng4 21. Be4 Qh4 22. g3 Rxc3 23. gxh4 Rd2 24. Qxd2 Bxe4+ 25. Qg2 Rh3 0-1
    """

    // MARK: La ligne

    @Test("La ligne se lit coup par coup, numéros et camps compris")
    func theLineReadsEveryPly() throws {
        let line = try #require(GuessTheMove.Line(pgn: Self.rotlewiRubinstein))
        #expect(line.plies.count == 50)
        #expect(line.plies[0].san == "d4" && line.plies[0].mover == .white && line.plies[0].moveNumber == 1)
        #expect(line.plies[1].mover == .black && line.plies[1].moveNumber == 1)
        #expect(line.plies[49].san == "Rh3")
        #expect(line.plies[49].moveNumber == 25)
        #expect(line.white == "Rotlewi, Georg")
        #expect(line.year == 1907)
    }

    @Test("Une partie qui ne part pas de la position initiale est refusée")
    func aGameFromAPositionIsRefused() {
        let pgn = "[FEN \"8/8/8/8/8/8/4K3/4k3 w - - 0 1\"]\n\n1. Kd3 *"
        #expect(GuessTheMove.Line(pgn: pgn) == nil)
    }

    @Test("Coups à deviner : à partir du coup choisi, du camp choisi")
    func guessIndicesFollowTheSettings() throws {
        let line = try #require(GuessTheMove.Line(pgn: Self.rotlewiRubinstein))
        let both = line.guessIndices(.init(side: .both, startMove: 7))
        #expect(both.first == 12, "les six premiers coups (douze demi-coups) sont joués d'office")
        #expect(both.count == 38)
        let black = line.guessIndices(.init(side: .black, startMove: 7))
        #expect(black.allSatisfy { line.plies[$0].mover == .black })
        #expect(black.count == 19)
        #expect(black.last == 49, "le dernier coup se devine aussi")
        let white = line.guessIndices(.init(side: .white, startMove: 1))
        #expect(white.first == 0)
    }

    @Test("La sortie de théorie est le premier coup hors de la table d'ouvertures")
    func theTheoryExitIsFound() throws {
        let line = try #require(GuessTheMove.Line(pgn: Self.rotlewiRubinstein))
        let exit = try #require(line.theoryExitIndex(book: EcoOpeningLoader.bookLines))
        #expect(exit > 0)
        #expect(exit < line.plies.count)
    }

    // MARK: Le barème

    @Test("Le coup du maître est juste, sans moteur")
    func theMastersMoveIsRight() {
        #expect(GuessTheMove.verdict(userLAN: "e2e4", masterLAN: "e2e4", userWin: nil, masterWin: nil) == .master)
    }

    @Test("Les seuils sont ceux de la classification des coups")
    func thresholdsFollowTheClassifier() {
        func v(_ user: Double, _ master: Double) -> GuessTheMove.Verdict {
            GuessTheMove.verdict(userLAN: "a2a3", masterLAN: "e2e4", userWin: user, masterWin: master)
        }
        #expect(v(60, 55) == .better)
        #expect(v(55, 56) == .equal)
        #expect(v(52, 55) == .close)
        #expect(v(48, 55) == .inaccurate)
        #expect(v(40, 55) == .wrong)
        #expect(GuessTheMove.verdict(userLAN: "a2a3", masterLAN: "e2e4", userWin: nil, masterWin: 50) == .wrong,
                "sans évaluation de votre coup, il ne peut être compté juste")
    }

    @Test("Juste ou faux, et les points")
    func rightWrongAndPoints() {
        #expect(GuessTheMove.Verdict.equal.isRight)
        #expect(GuessTheMove.Verdict.better.isRight)
        #expect(!GuessTheMove.Verdict.close.isRight)
        #expect(!GuessTheMove.Verdict.revealed.isRight)
        let answers = [GuessTheMove.Verdict.master, .equal, .close, .wrong].enumerated().map { index, verdict in
            GuessTheMove.Answer(plyIndex: index, moveNumber: 7, mover: .white, masterSAN: "e4", userSAN: "d4", verdict: verdict)
        }
        let summary = GuessTheMove.Summary(answers)
        #expect(summary.right == 2)
        #expect(summary.wrong == 2)
        #expect(summary.points == 8)
        #expect(summary.maxPoints == 12)
        #expect(summary.percent == 67)
    }

    // MARK: Le recueil

    static let twoGames = """
    [Event "London"]
    [Date "1851.06.21"]
    [White "Anderssen, Adolf"]
    [Black "Kieseritzky, Lionel"]
    [Result "1-0"]
    [ECO "C33"]
    [Nickname "immortal"]

    1. e4 e5 2. f4 exf4 1-0

    [Event "Lodz"]
    [Date "1907.12.26"]
    [White "Rotlewi, Georg"]
    [Black "Rubinstein, Akiba"]
    [Result "0-1"]
    [ECO "D02"]

    1. d4 d5 2. Nf3 e6 0-1
    """

    @Test("Le recueil se découpe en parties et lit leurs en-têtes")
    func theLibraryParsesHeaders() {
        let games = MasterGameLibrary.parse(Self.twoGames)
        #expect(games.count == 2)
        #expect(games[0].nickname == "immortal")
        #expect(games[0].year == 1851)
        #expect(games[0].era == .romantic)
        #expect(games[0].ecoFamily == .c)
        #expect(games[0].plyCount == 4)
        #expect(games[1].era == .classical)
        #expect(games[1].pgn.contains("Rubinstein"))
    }

    @Test("Les filtres se combinent, la recherche ignore accents et casse")
    func filtersCombine() {
        let games = MasterGameLibrary.parse(Self.twoGames)
        var filter = MasterGameLibrary.Filter()
        filter.query = "rubinstein lodz"
        #expect(games.filter(filter.matches).map(\.year) == [1907])
        filter = .init(famousOnly: true)
        #expect(games.filter(filter.matches).count == 1)
        filter = .init(result: "1-0")
        #expect(games.filter(filter.matches).first?.white == "Anderssen, Adolf")
        filter = .init(player: "Rubinstein, Akiba", family: .d)
        #expect(games.filter(filter.matches).count == 1)
        filter.era = .romantic
        #expect(games.filter(filter.matches).isEmpty)
        // Miniatures : 25 coups au plus — l'immortelle de Rubinstein (25 coups) en est une, de justesse.
        let rubinstein = MasterGameLibrary.parse(Self.rotlewiRubinstein)
        #expect(MasterGameLibrary.Filter(miniaturesOnly: true).matches(rubinstein[0]))
        let longer = MasterGameLibrary.parse(Self.rotlewiRubinstein.replacingOccurrences(of: " 0-1", with: " 26. Qf3 Kf8 0-1"))
        #expect(!MasterGameLibrary.Filter(miniaturesOnly: true).matches(longer[0]))
    }

    @Test("Une partie célèbre sans surnom est reconnue à son en-tête")
    func aFamousGameWithoutNicknameIsFamous() {
        let games = MasterGameLibrary.parse("[White \"Tal, Mikhail\"]\n[Black \"Botvinnik, Mikhail\"]\n[Famous \"1\"]\n\n1. e4 e6 1-0")
        #expect(games.first?.isFamous == true)
        #expect(games.first?.nickname == nil)
        #expect(MasterGameLibrary.Filter(famousOnly: true).matches(games[0]))
    }

    @Test("Noms : « Rubinstein, Akiba » s'affiche « Akiba Rubinstein »")
    func namesAreDisplayedFirstNameFirst() {
        #expect(MasterGameLibrary.displayName("Rubinstein, Akiba") == "Akiba Rubinstein")
        #expect(MasterGameLibrary.displayName("NN") == "NN")
        #expect(MasterGameLibrary.surname("Capablanca, José Raúl") == "Capablanca")
    }

    @Test("Les joueurs du recueil : ceux qui ont assez de parties")
    func playersAreThoseWithEnoughGames() {
        let games = MasterGameLibrary.parse(Self.twoGames)
        #expect(MasterGameLibrary.players(in: games, minimumGames: 1).count == 4)
        #expect(MasterGameLibrary.players(in: games, minimumGames: 2).isEmpty)
    }

    @Test("Le recueil livré avec l'app est lisible, partie par partie")
    func theBundledLibraryIsPlayable() throws {
        let games = MasterGameLibrary.games
        #expect(games.count >= 1_000, "plus de mille parties")
        #expect(games.filter(\.isFamous).count >= 60, "les parties célèbres, avec ou sans surnom")
        #expect(games.contains { $0.white == "Kasparov, Garry" || $0.black == "Kasparov, Garry" })
        #expect(games.contains { $0.nickname == "rubinstein-immortal" })
        #expect(games.filter { $0.white == "Rubinstein, Akiba" || $0.black == "Rubinstein, Akiba" }.count >= 40)
        // Les parties d'élite depuis 2020 (retransmissions Lichess) : les maîtres d'aujourd'hui ont leur époque.
        let today = MasterGameLibrary.players(in: games).filter { $0.era == .contemporary }.map(\.name)
        #expect(today.contains("Carlsen, Magnus") && today.contains("Gukesh, D"), "Carlsen et Gukesh depuis 2000")
        #expect(games.contains { $0.isFamous && $0.pgn.contains("FIDE World Championship Match 2024") },
                "les parties décisives du match Ding–Gukesh sont célèbres")
        #expect(MasterGameLibrary.Era(year: 1999) == .modern && MasterGameLibrary.Era(year: 2000) == .contemporary)
        for game in games {
            let line = try #require(GuessTheMove.Line(pgn: game.pgn), "partie \(game.id) illisible")
            #expect(line.plies.count == game.plyCount, "partie \(game.id) : tous les coups se rejouent")
        }
    }

    // MARK: L'écran, sans moteur

    private func waitFor(_ vm: GuessTheMoveViewModel, _ phase: GuessTheMoveViewModel.Phase) async {
        for _ in 0..<200 where vm.phase != phase {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    @Test("L'ouverture est jouée d'office, puis on devine")
    func theOpeningIsPlayedThenWeGuess() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 20)))
        #expect(vm.plyIndex == 39, "jusqu'au 20e coup des Noirs")
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        #expect(vm.phase == .awaitingGuess)
        #expect(vm.currentPly?.san == "Ng4")
    }

    @Test("Le coup du maître, puis la suite jusqu'au bilan")
    func playingTheMastersMovesReachesTheSummary() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 24)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        // 24… Bxe4+ : le fou b7 prend en e4.
        vm.attemptMove(from: Square("b7"), to: Square("e4"))
        await waitFor(vm, .verdict)
        #expect(vm.current?.verdict == .master)
        vm.continueAfterVerdict()
        await waitFor(vm, .awaitingGuess)
        #expect(vm.currentPly?.san == "Rh3")
        vm.reveal()
        await waitFor(vm, .verdict)
        #expect(vm.current?.verdict == .revealed)
        vm.continueAfterVerdict()
        await waitFor(vm, .finished)
        #expect(vm.phase == .finished)
        #expect(vm.summary.right == 1)
        #expect(vm.summary.wrong == 1)
    }

    @Test("Sans moteur, un autre coup que celui du maître est compté faux")
    func withoutEngineAnotherMoveIsWrong() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 25)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        // 25… Bxg2+ (le fou prend la dame) au lieu de 25… Rh3.
        vm.attemptMove(from: Square("e4"), to: Square("g2"))
        await waitFor(vm, .verdict)
        #expect(vm.current?.verdict == .wrong)
        #expect(vm.hintMoves.contains { $0.from == Square("e4") }, "votre coup a sa flèche")
        #expect(vm.hintMoves.contains { $0.from == Square("c3") && $0.to == Square("h3") }, "le coup du maître aussi")
    }
}
