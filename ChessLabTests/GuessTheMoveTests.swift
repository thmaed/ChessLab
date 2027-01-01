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
        #expect(summary.master == 1)
        #expect(summary.wrong == 2)
        #expect(summary.points == 6)
        #expect(summary.maxPoints == 12)
        #expect(summary.percent == 50)
    }

    /// Le barème mesuré le 29/11/2026 (Maia-3 et Stockfish, 1 868 coups) : 3/3/2/1/0/0, le même qu'Android.
    // MARK: Le précalcul Stockfish (29/11/2026)

    @Test("La table précalculée : trois meilleurs coups, maître parmi eux ou non")
    func engineTableParsing() throws {
        let text = "0225a9465b03cf22\te5d4\tc5b6\t-56\t\te5d4\t-57\t\tc6d4\t-631\t\t-57\t\n"
            + "04ec7ac9b1290c6d\tf3e5\tf3e5\t30\t\te1g1\t19\t\tb1d2\t14\t\t\t\n"
            + "1111111111111111\ta1a8\ta1a8\t10000\t3\t\t\t\t\t\t\t\t\n"
            + "ancien format à 9 colonnes\ta\tb\t1\t\t2\t\t3\t\n"
        let table = MasterEngineTable.parse(text)
        #expect(table.count == 3, "l'ancien format est ignoré")
        let second = try #require(table["0225a9465b03cf22"]?.first)
        #expect(second.top.map(\.lan) == ["c5b6", "e5d4", "c6d4"])
        #expect(second.masterScore == .init(cp: -57, mate: nil), "le maître joue le 2e coup")
        let best = try #require(table["04ec7ac9b1290c6d"]?.first)
        #expect(best.master == nil && best.masterScore == .init(cp: 30, mate: nil), "le maître joue le meilleur")
        #expect(best.second == .init(cp: 19, mate: nil))
        let mate = try #require(table["1111111111111111"]?.first)
        #expect(mate.best == .init(cp: 10_000, mate: 3) && mate.top.count == 1, "mat, un seul coup légal")
    }

    @Test("La table à six coups (01/12/2026) : six meilleurs, maître en dernières colonnes")
    func engineTableSixMoves() throws {
        let six = "7bd6409c02270343\te2e4\td2d4\t25\t\te2e4\t14\t\tg1f3\t14\t\tg2g3\t13\t\tc2c4\t12\t\te2e3\t10\t\t14\t\n"
            + "2222222222222222\ta1a8\ta1a8\t10000\t3\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\n"
            + "0225a9465b03cf22\te5d4\tc5b6\t-56\t\te5d4\t-57\t\tc6d4\t-631\t\t-57\t\n"
        let table = MasterEngineTable.parse(six)
        #expect(table.count == 3, "six coups et trois coups se lisent tous les deux")
        let opening = try #require(table["7bd6409c02270343"]?.first)
        #expect(opening.top.map(\.lan) == ["d2d4", "e2e4", "g1f3", "g2g3", "c2c4", "e2e3"])
        #expect(opening.masterScore == .init(cp: 14, mate: nil))
        #expect(opening.top[5].score == .init(cp: 10, mate: nil))
        let mate = try #require(table["2222222222222222"]?.first)
        #expect(mate.top.count == 1 && mate.master == nil)
        #expect(table["0225a9465b03cf22"]?.first?.top.count == 3)
    }

    // MARK: Idées de Ron (29/11/2026)

    @Test("Le camp vainqueur : Blancs sur 1-0, Noirs sur 0-1, les deux sur une nulle")
    func winnerSide() throws {
        #expect(GuessTheMove.Side.winner.resolved(result: "1-0") == .white)
        #expect(GuessTheMove.Side.winner.resolved(result: "0-1") == .black)
        #expect(GuessTheMove.Side.winner.resolved(result: "1/2-1/2") == .both)
        #expect(GuessTheMove.Side.black.resolved(result: "1-0") == .black, "un camp choisi reste choisi")
        // Rotlewi–Rubinstein, 0-1 : le vainqueur, ce sont les Noirs.
        let line = try #require(GuessTheMove.Line(pgn: Self.rotlewiRubinstein))
        let indices = line.guessIndices(.init(side: .winner, startMove: 1))
        #expect(!indices.isEmpty && indices.allSatisfy { line.plies[$0].mover == .black })
    }

    @Test("Des réglages enregistrés avant les moments clés se relisent")
    func oldSettingsDecode() throws {
        let old = #"{"side":"white","startMove":12}"#.data(using: .utf8)!
        let settings = try JSONDecoder().decode(GuessTheMove.Settings.self, from: old)
        #expect(settings == .init(side: .white, startMove: 12, keyMomentsOnly: false))
    }

    @Test("Moments clés : les coups annotés seulement ; une partie absente du précalcul se devine en entier")
    func keyMoments() throws {
        #expect(GuessTheMove.isKeyMoment(.brilliant) && GuessTheMove.isKeyMoment(.blunder) && GuessTheMove.isKeyMoment(.miss))
        #expect(!GuessTheMove.isKeyMoment(.best) && !GuessTheMove.isKeyMoment(.book) && !GuessTheMove.isKeyMoment(nil))
        let line = try #require(GuessTheMove.Line(pgn: Self.rotlewiRubinstein))
        let all = line.guessIndices(.init(side: .both, startMove: 7))
        let key = GuessTheMoveViewModel.guessIndices(line: line, settings: .init(side: .both, startMove: 7, keyMomentsOnly: true))
        #expect(Set(key).isSubset(of: Set(all)))
        if line.plies.allSatisfy({ MasterEngineTable.entry(fen: $0.fenBefore, masterLAN: $0.lan) == nil }) {
            #expect(key == all, "hors du précalcul : tous les coups plutôt que rien")
        }
    }

    @Test("La valeur d'un coup de Stockfish : pions avec signe, ou mat")
    func engineMoveEvalText() {
        #expect(GuessTheMove.EngineMove.evalText(cp: 10_000, mate: 3) == "#3")
        #expect(GuessTheMove.EngineMove.evalText(cp: -10_000, mate: -2) == "\u{2212}#2")
        #expect(GuessTheMove.EngineMove.evalText(cp: 124, mate: nil).hasPrefix("+1"))
        #expect(GuessTheMove.EngineMove.evalText(cp: -57, mate: nil).hasPrefix("\u{2212}0"))
    }

    /// La clé est calculée par Python (precompute_engine.py) et par l'app : si elles divergeaient, aucune position
    /// ne serait trouvée et le téléphone recalculerait tout, sans erreur visible. Chaque clé de la table doit donc
    /// être celle d'une position du recueil, telle que l'app l'écrit.
    @Test("Chaque entrée de la table correspond à une position du recueil (même clé que Python)")
    func engineTableKeysMatchTheRecueil() throws {
        let table = MasterEngineTable.entries
        try #require(!table.isEmpty, "master_engine.tsv est livré avec l'app")
        var appKeys = Set<String>()
        for game in MasterGameLibrary.games {
            guard let line = GuessTheMove.Line(pgn: game.pgn) else { continue }
            for ply in line.plies { appKeys.insert(MasterEngineTable.key(fen: ply.fenBefore) + ply.lan) }
        }
        let tableKeys = table.flatMap { key, entries in entries.map { key + $0.masterLAN } }
        let unknown = tableKeys.filter { !appKeys.contains($0) }
        #expect(unknown.isEmpty, "\(unknown.count) entrées sans position du recueil, par ex. \(unknown.prefix(3))")
    }

    @Test("La clé d'une position ignore la prise en passant et les compteurs")
    func engineTableKeyIgnoresEnPassant() {
        let a = MasterEngineTable.key(fen: "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2")
        let b = MasterEngineTable.key(fen: "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2")
        let c = MasterEngineTable.key(fen: "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 5 9")
        #expect(a == b && b == c)
        #expect(MasterEngineTable.key(fen: "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 2") != a, "le trait compte")
        // La tour a8 prise chez elle : ChessKit garde « q », python-chess non.
        #expect(MasterEngineTable.key(fen: "B3k2r/2p2ppp/p2p1q2/bp4Q1/4P3/5b2/Pp3P1P/R1B2RK1 w kq - 0 17")
                == MasterEngineTable.key(fen: "B3k2r/2p2ppp/p2p1q2/bp4Q1/4P3/5b2/Pp3P1P/R1B2RK1 w k - 0 17"))
        #expect(MasterEngineTable.possibleCastling("KQkq", placement: "8/8/8/8/8/8/8/4K2R") == "K")
    }

    @Test("Le barème : maître et meilleur 3, aussi bon 2, presque 1, le reste 0")
    func pointScale() {
        let scale: [GuessTheMove.Verdict: Int] = [.master: 3, .better: 3, .equal: 2, .close: 1,
                                                  .inaccurate: 0, .wrong: 0, .revealed: 0]
        for (verdict, points) in scale { #expect(verdict.points == points, "\(verdict)") }
    }

    @Test("Les statistiques générales : totaux, part pondérée, record d'au moins dix coups, tendance")
    func generalStatistics() throws {
        #expect(GuessStats.compute([]) == nil)
        #expect(GuessStats.compute([GuessAttemptRecord(gameKey: "x", points: 0, maxPoints: 0)]) == nil)
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        // Douze parties de 10 coups (30 points) : les deux plus anciennes à 10/30, puis dix à 20/30 ; et une
        // partie de 3 coups parfaite, jouée en dernier, qui ne peut pas être le record.
        var records = (0..<12).map { index in
            GuessAttemptRecord(gameKey: "g\(index)", points: index < 2 ? 10 : 20, maxPoints: 30,
                               rightCount: 5, masterCount: 2, playedAt: start.addingTimeInterval(Double(index) * 60))
        }
        records.append(GuessAttemptRecord(gameKey: "court", points: 9, maxPoints: 9, rightCount: 3, masterCount: 3,
                                          playedAt: start.addingTimeInterval(3600)))
        let stats = try #require(GuessStats.compute(records.shuffled()))
        #expect(stats.games == 13)
        #expect(stats.moves == 123)
        #expect(stats.right == 63)
        #expect(stats.master == 27)
        #expect(stats.percent == 62, "229/369 : pondéré par coup, pas par partie")
        #expect(stats.rightPercent == 51)
        #expect(stats.masterPercent == 22)
        #expect(stats.record == 67, "le 9/9 sur 3 coups n'est pas un record")
        #expect(stats.recentCount == 10)
        #expect(stats.recentAverage == 70, "neuf à 67 % et le 100 %")
        #expect(stats.previousAverage == 44, "10/30, 10/30, 20/30")
        #expect(stats.delta == 26)
        let fewer = try #require(GuessStats.compute(Array(records.prefix(12))))
        #expect(fewer.recentAverage == 67)
        #expect(fewer.previousAverage == nil, "trois parties d'avant au moins pour une tendance")
    }

    /// « rubinstein » ouvrait sur Harrwitz–Morphy 1858, une « Dutch defence, Rubinstein variation » (29/11/2026).
    @Test("La recherche classe les joueurs avant le tournoi, puis l'ouverture")
    func searchRanksPlayersFirst() {
        let results = MasterGameLibrary.Filter(query: "rubinstein").results(in: MasterGameLibrary.games)
        let isPlayer = results.map { "\($0.white) \($0.black)".lowercased().contains("rubinstein") }
        let firstOther = isPlayer.firstIndex(of: false) ?? isPlayer.count
        #expect(firstOther > 100, "les parties de Rubinstein d'abord")
        #expect(!isPlayer[firstOther...].contains(true), "toutes avant les autres")
        #expect(results.contains { $0.white.hasPrefix("Harrwitz") && $0.black.hasPrefix("Morphy") }, "l'ouverture compte toujours")
        #expect(MasterGameLibrary.Filter(query: "").results(in: MasterGameLibrary.games).count == MasterGameLibrary.games.count)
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

    @Test("Une liste ouverte d'un geste se ferme, une recherche ou des filtres s'effacent")
    func openedListSaysClose() {
        #expect(MasterGameLibrary.isOpenedList(.init(famousOnly: true)))
        #expect(MasterGameLibrary.isOpenedList(.init(player: "Tal, Mikhail")))
        #expect(!MasterGameLibrary.isOpenedList(.init(player: "Tal, Mikhail", family: .b)))
        #expect(!MasterGameLibrary.isOpenedList(.init(query: "tal")))
        #expect(!MasterGameLibrary.isOpenedList(.init(famousOnly: true, miniaturesOnly: true)))
        #expect(!MasterGameLibrary.isOpenedList(.init()))
    }

    @Test("Une autre liste remonte en haut ; taper dans la recherche ne fait pas sauter la page")
    func listChangeScrollsToTop() {
        #expect(!MasterGameLibrary.isTyping(from: .init(), to: .init(player: "Tal, Mikhail")))
        #expect(!MasterGameLibrary.isTyping(from: .init(), to: .init(query: "t")))
        #expect(MasterGameLibrary.isTyping(from: .init(query: "t"), to: .init(query: "ta")))
        #expect(!MasterGameLibrary.isTyping(from: .init(query: "tal"), to: .init(query: "tal", famousOnly: true)))
        #expect(!MasterGameLibrary.isTyping(from: .init(query: "tal"), to: .init()))
    }

    @Test("Le numéro de coup se retire comme avec l'expression d'avant")
    func moveNumberStripping() {
        let cases = ["12.": "", "12...": "", "12.e4": "e4", "3...Nf6": "Nf6", "12..": ".", "e4": "e4",
                     "1-0": "1-0", "1/2-1/2": "1/2-1/2", "O-O": "O-O", "10.Qxf7#": "Qxf7#"]
        for (token, expected) in cases {
            let regex = token.replacingOccurrences(of: "^\\d+\\.(\\.\\.)?", with: "", options: .regularExpression)
            #expect(regex == expected, "\(token)")
            #expect(PGNLoader.strippingMoveNumber(token) == expected, "\(token)")
        }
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
        var seen: [String: Int] = [:]
        for game in games {
            let line = try #require(GuessTheMove.Line(pgn: game.pgn), "partie \(game.id) illisible")
            #expect(line.plies.count == game.plyCount, "partie \(game.id) : tous les coups se rejouent")
            // Pas de QUASI-doublon (revue du 28/11/2026) : même paire, même année, mêmes 30 premiers demi-coups.
            let key = "\(game.white)|\(game.black)|\(game.year ?? 0)|" + line.plies.prefix(30).map(\.lan).joined(separator: " ")
            #expect(seen[key] == nil, "parties \(seen[key] ?? -1) et \(game.id) : la même partie deux fois")
            seen[key] = game.id
        }
    }

    @Test("La une : une célèbre pas encore jouée, puis les plus belles non jouées, puis le plus faible score")
    func featuredSkipsPlayedGames() throws {
        let games = MasterGameLibrary.games
        #expect(games.filter { $0.quality != nil }.count == 1_080, "la qualité mesurée au tri du recueil")
        let day = Date(timeIntervalSince1970: 1_796_000_000)
        func key(_ game: MasterGame) -> String { GuessScores.key(pgn: game.pgn) }
        let half = GuessScores.Best(attempts: 1, bestPoints: 5, bestMaxPoints: 10)

        let first = try #require(MasterGameLibrary.featured(in: games, on: day))
        #expect(first.isFamous)
        var played = [key(first): half]
        let second = try #require(MasterGameLibrary.featured(in: games, played: played, on: day))
        #expect(second.isFamous && second.id != first.id, "jouée, elle cède la place le jour même")

        for game in games where game.isFamous { played[key(game)] = half }
        let third = try #require(MasterGameLibrary.featured(in: games, played: played, on: day))
        let finest = games.filter { !$0.isFamous }
            .sorted { ($0.quality ?? -1, $1.id) > ($1.quality ?? -1, $0.id) }
            .prefix(MasterGameLibrary.featuredWindow)
        #expect(finest.contains { $0.id == third.id }, "les célèbres jouées : l'une des plus belles")

        for game in games { played[key(game)] = GuessScores.Best(attempts: 1, bestPoints: 8, bestMaxPoints: 10) }
        let weakest = games[500]
        played[key(weakest)] = GuessScores.Best(attempts: 2, bestPoints: 1, bestMaxPoints: 10)
        #expect(MasterGameLibrary.featured(in: games, played: played, on: day)?.id == weakest.id, "tout joué : à refaire")
    }

    @Test("La fin de partie : mat et pat sur l'échiquier, sinon abandon, temps ou accord selon le résultat")
    func gameEnding() throws {
        func outcome(_ result: String, _ moves: String, termination: String? = nil) -> GameOutcome? {
            let headers = "[Result \"\(result)\"]\n" + (termination.map { "[Termination \"\($0)\"]\n" } ?? "")
            return GuessTheMove.Line(pgn: headers + "\n" + moves + " " + result)?.outcome
        }
        #expect(outcome("0-1", "1. f3 e5 2. g4 Qh4#") == GameOutcome(winner: .black, reason: .checkmate))
        // Le pat en dix coups de Sam Loyd.
        #expect(outcome("1/2-1/2", "1. e3 a5 2. Qh5 Ra6 3. Qxa5 h5 4. h4 Rah6 5. Qxc7 f6 6. Qxd7+ Kf7 7. Qxb7 Qd3 "
                        + "8. Qxb8 Qh7 9. Qxc8 Kg6 10. Qe6") == GameOutcome(winner: nil, reason: .draw(.stalemate)))
        #expect(outcome("1-0", "1. e4 e5 2. Qh5 Nc6") == GameOutcome(winner: .white, reason: .resignation))
        #expect(outcome("0-1", "1. e4 e5", termination: "Time forfeit") == GameOutcome(winner: .black, reason: .timeout))
        #expect(outcome("1-0", "1. e4 e5", termination: "Carlsen won on time") == GameOutcome(winner: .white, reason: .timeout))
        #expect(outcome("1/2-1/2", "1. e4 e5") == GameOutcome(winner: nil, reason: .drawByAgreement))
        #expect(outcome("1/2-1/2", "1. e4 e5", termination: "Game drawn by repetition")
                == GameOutcome(winner: nil, reason: .draw(.repetition)))
        #expect(outcome("*", "1. e4 e5") == nil, "sans résultat, rien à dire")
        #expect(outcome("1-0", "1. e4 e5 2. Ke3") == nil, "une partie lue à moitié ne dit pas comment elle finit")
        // Le recueil : chaque partie a sa fin ; les 28 mats de python-chess.
        let endings = MasterGameLibrary.games.compactMap { GuessTheMove.Line(pgn: $0.pgn)?.outcome }
        #expect(endings.count == MasterGameLibrary.games.count)
        #expect(endings.filter { $0.reason == .checkmate }.count == 28)
        #expect(endings.filter { $0.winner == nil }.count == 5)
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

    /// Le temps de la roulette, et un peu plus : de quoi être sûr qu'une pause n'avance pas.
    private static let pastTheRing = GuessTheMoveViewModel.masterAdvanceNanoseconds + 400_000_000

    /// Le coup du maître (30/11/2026) : la roulette, puis la partie avance d'elle-même, et le verdict reste affiché
    /// au-dessus de la question suivante jusqu'au coup d'après. Un coup montré, lui, attend « Continuer ».
    @Test("Le coup du maître : la partie avance seule, le verdict reste affiché")
    func theMastersMoveAdvancesByItself() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 24)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        vm.attemptMove(from: Square("b7"), to: Square("e4"))
        await waitFor(vm, .verdict)
        #expect(vm.autoAdvancing, "le coup du maître : la roulette tourne")
        #expect(!vm.displayedHintMoves.isEmpty, "les flèches du verdict, le temps de les voir")
        await waitFor(vm, .awaitingGuess)
        #expect(vm.phase == .awaitingGuess, "sans clic")
        #expect(vm.currentPly?.san == "Rh3")
        #expect(vm.current?.verdict == .master, "le verdict d'avant est toujours là")
        #expect(vm.displayedHintMoves.isEmpty, "ses flèches, elles, ne valent plus pour cette position")
        vm.reveal()
        #expect(vm.current == nil, "le coup suivant se juge : l'ancien verdict s'efface")
        await waitFor(vm, .verdict)
        #expect(!vm.autoAdvancing, "coup montré : pas de roulette")
        try await Task.sleep(nanoseconds: Self.pastTheRing)
        #expect(vm.phase == .verdict, "il attend « Continuer »")
        vm.continueAfterVerdict()
        await waitFor(vm, .finished)
        #expect(vm.phase == .finished)
    }

    /// Un autre coup que celui du maître (30/11/2026) : la partie reste en pause sur les flèches — les
    /// possibilités — jusqu'à « Continuer ». Le 29/11, elle avançait seule et on ne les voyait plus.
    @Test("Un autre coup : pause sur les flèches jusqu'à Continuer")
    func anotherMovePausesOnTheArrows() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 25)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        let before = vm.plyIndex
        vm.attemptMove(from: Square("e4"), to: Square("g2"))
        await waitFor(vm, .verdict)
        #expect(vm.current?.verdict == .wrong)
        #expect(!vm.autoAdvancing, "pas de roulette")
        try await Task.sleep(nanoseconds: Self.pastTheRing)
        #expect(vm.phase == .verdict && vm.plyIndex == before, "rien ne bouge tout seul")
        #expect(!vm.displayedHintMoves.isEmpty, "les flèches restent")
        // Quitter puis revenir : une pause reste une pause.
        vm.handleDisappear()
        vm.resumeIfSuspended(startsEngine: false)
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(vm.phase == .verdict && vm.plyIndex == before, "au retour, toujours en pause")
        vm.continueAfterVerdict()
        #expect(vm.plyIndex == before + 1, "« Continuer » joue le coup du maître")
        #expect(vm.displayedHintMoves.isEmpty)
    }

    /// Toucher le plateau ou le verdict, ou revoir un coup, pendant la roulette : la partie s'arrête sur le coup
    /// du maître et attend « Continuer » (30/11/2026).
    @Test("Pendant la roulette, on peut garder la position")
    func holdingStopsTheRing() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 24)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        let before = vm.plyIndex
        vm.attemptMove(from: Square("b7"), to: Square("e4"))
        await waitFor(vm, .verdict)
        #expect(vm.autoAdvancing)
        vm.holdVerdict()
        #expect(!vm.autoAdvancing)
        try await Task.sleep(nanoseconds: Self.pastTheRing)
        #expect(vm.phase == .verdict && vm.plyIndex == before, "gardée")
        vm.continueAfterVerdict()
        await waitFor(vm, .awaitingGuess)
        #expect(vm.currentPly?.san == "Rh3")

        // ‹ pendant la roulette : on consulte, la partie attend.
        let vm2 = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 24)))
        vm2.start(startsEngine: false)
        await waitFor(vm2, .awaitingGuess)
        vm2.attemptMove(from: Square("b7"), to: Square("e4"))
        await waitFor(vm2, .verdict)
        vm2.goBack()
        try await Task.sleep(nanoseconds: Self.pastTheRing)
        #expect(vm2.phase == .verdict && !vm2.autoAdvancing, "revoir un coup arrête la roulette")
    }

    /// Le coup du maître deviné (30/11/2026) : sa qualité, quand elle se remarque, sur sa case d'arrivée — pendant le
    /// verdict, puis sur la pièce jouée jusqu'au coup suivant ; rien pour un coup ordinaire. On rejoue les coups des
    /// Noirs de Rotlewi–Rubinstein (précalcul du recueil) jusqu'à un coup remarquable.
    @Test("Le coup du maître deviné : sa qualité sur l'échiquier")
    func theMastersQualityShowsOnTheBoard() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 10)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        var sawPlain = false
        var sawKey = false
        while vm.phase == .awaitingGuess, let ply = vm.currentPly, !sawKey {
            let target = Square(String(ply.lan.dropFirst(2).prefix(2)))
            vm.attemptMove(from: Square(String(ply.lan.prefix(2))), to: target)
            await waitFor(vm, .verdict)
            #expect(vm.current?.verdict == .master)
            if let quality = vm.current?.masterQuality, GuessTheMove.isKeyMoment(quality) {
                sawKey = true
                #expect(vm.masterQualityBadge?.square == target, "\(ply.san) \(quality) : au bout de la flèche")
                #expect(vm.masterQualityBadge?.quality == quality)
                #expect(vm.autoAdvancing, "sans pause : la roulette tourne")
                vm.holdVerdict()
                vm.continueAfterVerdict()
                #expect(vm.masterQualityBadge?.square == target, "puis sur la pièce jouée")
                await waitFor(vm, .awaitingGuess)
                #expect(vm.masterQualityBadge == nil, "la réponse adverse jouée, la pastille s'en va")
            } else {
                sawPlain = true
                #expect(vm.masterQualityBadge == nil, "\(ply.san) : un coup ordinaire n'a pas de pastille")
                vm.continueAfterVerdict()
                await waitFor(vm, .awaitingGuess)
            }
        }
        #expect(sawPlain && sawKey, "un coup ordinaire et un coup remarquable rencontrés")
    }

    /// Menu « Modes » (28/11/2026) : on part vers un autre module au milieu des réponses adverses ; au retour, la
    /// partie reprend jusqu'au coup suivant à deviner au lieu de rester figée.
    @Test("Quittée en cours de partie, elle reprend au retour")
    func leavingMidGameResumesOnReturn() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 24)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        vm.attemptMove(from: Square("b7"), to: Square("e4"))
        await waitFor(vm, .verdict)
        vm.continueAfterVerdict()
        #expect(vm.phase == .replaying)
        vm.handleDisappear()
        vm.resumeIfSuspended(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        #expect(vm.currentPly?.san == "Rh3", "la réponse des Blancs a été jouée, on devine 25… Rh3")
        vm.handleDisappear()
        vm.resumeIfSuspended(startsEngine: false)
        #expect(vm.phase == .awaitingGuess, "en attente d'un coup, rien ne bouge")
    }

    /// ‹ › (28/11/2026) : on revoit les coups déjà joués, jamais au-delà ; le plateau ne prend pas de coup
    /// pendant la consultation, et le verdict compte toujours sur la position de la partie.
    @Test("On revoit les coups joués sans dépasser la partie")
    func reviewingStaysBehindTheGame() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 24)))
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        let live = vm.board.position.fen
        #expect(!vm.canGoForward, "rien au-delà de la partie")
        vm.goBack()
        #expect(vm.isReviewing && !vm.acceptsMove, "en consultation, le plateau ne prend pas de coup")
        #expect(vm.displayedBoard.position.fen == vm.line.plies[vm.plyIndex - 1].fenBefore)
        vm.attemptMove(from: Square("b7"), to: Square("e4"))
        #expect(vm.phase == .awaitingGuess && vm.answers.isEmpty, "le coup est ignoré")
        vm.goBack()
        vm.goForward()
        vm.goForward()
        #expect(!vm.isReviewing && vm.displayedBoard.position.fen == live, "›› revient à la partie et pas plus loin")
        vm.showPosition(afterPly: 0)
        #expect(vm.displayedBoard.position.fen == vm.line.plies[1].fenBefore, "toucher 1. d4 montre la position après lui")
        vm.showPosition(afterPly: vm.plyIndex - 1)
        #expect(!vm.isReviewing, "le dernier coup joué, c'est la partie")
        vm.attemptMove(from: Square("b7"), to: Square("e4"))
        await waitFor(vm, .verdict)
        #expect(vm.current?.verdict == .master)
    }

    // MARK: Les scores (28/11/2026)

    /// Le MÊME vecteur que `GuessTheMoveTest.kt` : la clé ne dépend que des coups.
    @Test("La clé d'une partie ne dépend que de ses coups")
    func scoreKeyIgnoresEverythingButTheMoves() {
        let annotated = "[Event \"Test\"]\n[White \"A\"]\n\n1. e4 e5 2. Nf3 {bon} Nc6 (2... d6 3. d4) 3. Bb5 a6 $1 4. O-O+ 0-1"
        let plain = "1.e4 e5 2.Nf3 Nc6 3.Bb5!? a6 4.0-0 *"
        #expect(GuessScores.key(pgn: annotated) == "cc45526d7f378f3b")
        #expect(GuessScores.key(pgn: plain) == "cc45526d7f378f3b")
        #expect(GuessScores.key(pgn: "1. d4 d5 *") != GuessScores.key(pgn: plain))
    }

    @Test("Le meilleur score : la plus forte part des points, et les essais comptés")
    func bestScorePerGame() {
        let records = [
            GuessAttemptRecord(gameKey: "a", points: 9, maxPoints: 18),
            GuessAttemptRecord(gameKey: "a", points: 15, maxPoints: 18),
            GuessAttemptRecord(gameKey: "a", points: 3, maxPoints: 3),
            GuessAttemptRecord(gameKey: "b", points: 0, maxPoints: 6),
            GuessAttemptRecord(gameKey: "c", points: 0, maxPoints: 0),
        ]
        let best = GuessScores.best(of: records)
        #expect(best["a"] == .init(attempts: 3, bestPoints: 3, bestMaxPoints: 3), "100 % sur 3/3 bat 83 % sur 15/18")
        #expect(best["a"]?.percent == 100)
        #expect(best["b"]?.percent == 0 && best["b"]?.attempts == 1)
        #expect(best["c"] == nil, "une partie sans coup deviné ne compte pas")
        #expect(GuessScores.isBetter(.init(attempts: 1, bestPoints: 18, bestMaxPoints: 18),
                                     than: .init(attempts: 1, bestPoints: 3, bestMaxPoints: 3)), "à part égale, le plus de points")
    }

    /// Reconstruction de l'écran (iPhone Duo ouvert / refermé, iPad en écran partagé) : le nouvel écran apparaît et
    /// l'ancien disparaît, dans un ordre ou dans l'autre — la partie ne doit PAS se mettre en pause (revue du 28/11).
    @Test("Une reconstruction de l'écran ne met pas la partie en pause, dans un ordre comme dans l'autre")
    func rebuildingTheScreenDoesNotSuspend() async throws {
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.rotlewiRubinstein, settings: .init(side: .black, startMove: 24)))
        vm.viewDidAppear(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        let grace = GuessTheMoveViewModel.disappearGraceNanoseconds + 200_000_000

        vm.viewDidAppear(startsEngine: false)   // le nouvel écran d'abord…
        vm.viewDidDisappear()                   // …puis l'ancien s'en va
        try await Task.sleep(nanoseconds: grace)
        #expect(!vm.isSuspended, "nouvel écran puis ancien : pas de pause")

        vm.viewDidDisappear()                   // l'ancien d'abord…
        vm.viewDidAppear(startsEngine: false)   // …puis le nouveau
        try await Task.sleep(nanoseconds: grace)
        #expect(!vm.isSuspended, "ancien puis nouvel écran : pas de pause")

        vm.viewDidDisappear()                   // on quitte VRAIMENT l'écran
        // Attente BORNÉE, pas un sommeil fixe (01/01/2027) : dans la suite complète, les suites du moteur
        // affament le MainActor pendant des minutes, et au réveil ce test reprenait AVANT la tâche de mise en
        // pause, pourtant échue depuis longtemps — « vm.isSuspended » échouait après 358 s, sans défaut de l'app.
        let deadline = Date().addingTimeInterval(900)
        while !vm.isSuspended, Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        #expect(vm.isSuspended, "plus aucun écran : la partie attend son retour")
        vm.viewDidAppear(startsEngine: false)
        #expect(!vm.isSuspended && vm.phase == .awaitingGuess)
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
