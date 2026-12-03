import Foundation
import Testing
@testable import ChessLab

/// Les statistiques détaillées de « Coup de maître » (01/12/2026). Mêmes cas qu'Android (`GuessInsightsTest.kt`).
@MainActor
struct GuessInsightsTests {
    private func answer(_ verdict: GuessTheMove.Verdict, _ quality: MoveQuality?) -> GuessTheMove.Answer {
        GuessTheMove.Answer(plyIndex: 0, moveNumber: 1, mover: .white, masterSAN: "e4", userSAN: nil,
                            verdict: verdict, masterQuality: quality)
    }

    private func game(_ id: Int, _ white: String, _ black: String, year: Int, eco: String, famous: Bool = false) -> MasterGame {
        MasterGame(id: id, white: white, black: black, event: nil, site: nil, year: year, result: "1-0", eco: eco,
                   opening: nil, nickname: nil, famous: famous, thumbFEN: nil, quality: nil, plyCount: 40, pgn: "\(id)")
    }

    @Test("Le détail : deux lettres par coup, verdict puis qualité du coup du maître")
    func detailRoundTrip() {
        let answers = [answer(.master, .brilliant), answer(.better, .blunder), answer(.revealed, nil), answer(.close, .best)]
        let text = GuessDetail.encode(answers)
        #expect(text == "mBbUr-cS", "le même texte qu'Android")
        #expect(GuessDetail.decode(text) == [
            .init(verdict: .master, masterQuality: .brilliant), .init(verdict: .better, masterQuality: .blunder),
            .init(verdict: .revealed, masterQuality: nil), .init(verdict: .close, masterQuality: .best),
        ])
        #expect(GuessDetail.decode("") == [])
        #expect(GuessDetail.decode("zBm") == [], "une paire illisible est sautée, une lettre seule ignorée")
        // Toutes les lettres sont distinctes et se relisent.
        for quality in MoveQuality.allCases {
            #expect(GuessDetail.decode(GuessDetail.encode([answer(.wrong, quality)])).first?.masterQuality == quality)
        }
    }

    @Test("Le bilan détaillé : courbe, réponses, moments clés, maîtres, époques, ouvertures, collection")
    func insights() throws {
        let tal = "Tal, Mikhail", fischer = "Fischer, Robert James", other = "Smith, John"
        let games = [
            game(0, tal, other, year: 1960, eco: "B20", famous: true),
            game(1, fischer, tal, year: 1970, eco: "E60"),
            game(2, fischer, other, year: 1895, eco: "C50"),
        ]
        let keys = ["k0", "k1", "k2"]
        let masters = [tal, fischer].map {
            MasterGameLibrary.Player(name: $0, gameCount: 10, firstYear: nil, lastYear: nil, medianYear: nil)
        }
        let start = Date(timeIntervalSince1970: 1_000_000)
        let records = [
            // 10 coups, 30/30 — détail inconnu (essai ancien).
            GuessAttemptRecord(gameKey: "k0", points: 30, maxPoints: 30, playedAt: start),
            // 10 coups, 15/30 : un « !! » trouvé, un « ? » corrigé, un « ?? » recopié.
            GuessAttemptRecord(gameKey: "k1", points: 15, maxPoints: 30,
                               detail: "mBbMmUwSwScEcEiOrOr-", playedAt: start.addingTimeInterval(10)),
            // Une partie importée, 5 coups.
            GuessAttemptRecord(gameKey: "importée", points: 6, maxPoints: 15, playedAt: start.addingTimeInterval(20)),
            // Partie 0 rejouée, 10 coups, 0/30 : comptée deux fois dans les points, une fois dans les parties.
            GuessAttemptRecord(gameKey: "k0", points: 0, maxPoints: 30, playedAt: start.addingTimeInterval(30)),
            GuessAttemptRecord(gameKey: "k2", points: 0, maxPoints: 0, playedAt: start.addingTimeInterval(40)),
        ]
        let insights = try #require(GuessInsights.compute(records, games: games, keys: keys, masters: masters))

        #expect(insights.history.map(\.percent) == [100, 50, 40, 0])
        #expect(insights.history.map(\.rolling) == [100, 75, 63, 48])

        #expect(insights.detailedMoves == 10)
        #expect(insights.verdicts == [.master: 2, .better: 1, .wrong: 2, .close: 2, .inaccurate: 1, .revealed: 2])
        #expect(insights.brilliantTotal == 1 && insights.brilliantFound == 1)
        #expect(insights.masterErrorsTotal == 2 && insights.masterErrorsImproved == 1)

        // Tal : parties 0 (deux fois) et 1 → 45/90 sur 30 coups ; Fischer : partie 1 seulement → 15/30, 10 coups,
        // sous le seuil de 15 coups.
        #expect(insights.masters.map(\.name) == [tal])
        let talShare = try #require(insights.masters.first?.share)
        #expect(talShare.points == 45 && talShare.maxPoints == 90 && talShare.games == 2 && talShare.percent == 50)
        #expect(insights.mastersMet == 2 && insights.mastersTotal == 2)

        #expect(insights.eras.map(\.era) == [.modern])
        #expect(insights.eras.first?.share.games == 2)
        #expect(insights.families.map(\.family) == [.b, .e])
        #expect(insights.families.first?.share.percent == 50)

        #expect(insights.libraryPlayed == 2 && insights.libraryTotal == 3)
        #expect(insights.famousPlayed == 1 && insights.famousTotal == 1)
        #expect(insights.importedPlayed == 1)

        #expect(GuessInsights.compute([], games: games, keys: keys, masters: masters) == nil)
    }

    @Test("Les mieux lus et les plus résistants, sans doublon")
    func masterExtremes() {
        func share(_ name: String, _ percent: Int) -> GuessInsights.MasterShare {
            .init(name: name, share: .init(points: percent, maxPoints: 100, games: 1))
        }
        var insights = GuessInsights(history: [], detailedMoves: 0, verdicts: [:], brilliantTotal: 0, brilliantFound: 0,
                                     masterErrorsTotal: 0, masterErrorsImproved: 0, masters: [], eras: [], families: [],
                                     libraryPlayed: 0, libraryTotal: 0, famousPlayed: 0, famousTotal: 0, mastersMet: 0,
                                     mastersTotal: 0, importedPlayed: 0)
        insights.masters = [share("A", 90), share("B", 80), share("C", 70), share("D", 60)]
        #expect(insights.masterExtremes().best.map(\.name) == ["A", "B", "C"])
        #expect(insights.masterExtremes().toughest.map(\.name) == ["D"])
        insights.masters = [share("A", 90), share("B", 80)]
        #expect(insights.masterExtremes().best.map(\.name) == ["A", "B"])
        #expect(insights.masterExtremes().toughest.isEmpty)
    }

    /// L'échelle du graphique (03/12/2026) : 0–100 % avec peu de parties, sinon resserrée par paliers de dix autour des extrêmes.
    @Test("L'échelle du graphique se resserre sur ce qui est joué, avec au moins 40 points d'amplitude")
    func chartRangeTightens() {
        func points(_ values: [Int]) -> [GuessInsights.Point] {
            values.enumerated().map { GuessInsights.Point(index: $0.offset + 1, percent: $0.element, rolling: $0.element) }
        }
        #expect(GuessInsights.chartRange(history: points([50, 60, 70])) == 0...100, "trop peu de parties")
        let tight = GuessInsights.chartRange(history: points([48, 62, 71, 83]))
        #expect(tight == 30...100, "\(tight)")
        let flat = GuessInsights.chartRange(history: points([60, 61, 60, 62]))
        #expect(flat.upperBound - flat.lowerBound >= 40 && flat.contains(60) && flat.lowerBound >= 0 && flat.upperBound <= 100, "\(flat)")
        #expect(GuessInsights.chartRange(history: points([5, 95, 40, 50])) == 0...100)
        #expect(GuessInsights.chartRange(history: points([90, 95, 100, 98])).upperBound == 100)
    }
}
