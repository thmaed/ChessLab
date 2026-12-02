import Foundation
import Testing
@testable import ChessLab

/// Les filtres de « Vos parties » dans Coup de maître (02/12/2026). Pendant de `OwnGamesFilterTest` (Android).
struct OwnGamesFilterTests {
    private func info(_ white: String, _ black: String, _ result: String, tags: [String], tc: String = "300", eco: String = "B20", opening: String = "Sicilian Defense") -> OwnGameInfo {
        let pgn = "[Event \"Live\"]\n[White \"\(white)\"]\n[Black \"\(black)\"]\n[Result \"\(result)\"]\n[TimeControl \"\(tc)\"]\n[ECO \"\(eco)\"]\n[Opening \"\(opening)\"]\n[Date \"2026.11.30\"]\n\n1. e4 c5 \(result)"
        return OwnGameInfo(white: white, black: black, result: result, tags: tags, pgn: pgn)
    }

    private var games: [OwnGameInfo] {
        [
            info("madfly7", "A", "1-0", tags: ["Chess.com", "@madfly7"]),
            info("B", "madfly7", "1-0", tags: ["Chess.com", "@madfly7"], tc: "60", eco: "D04", opening: "Queen's Pawn"),
            info("thierry", "Z", "1/2-1/2", tags: ["Lichess", "@thierry"], tc: "900+10", eco: "C50", opening: "Italian Game"),
            info("Club", "Club2", "0-1", tags: []),
        ]
    }

    @Test func infoReadsSourceAccountOutcomeSpeedAndFamily() {
        let g = games
        #expect(g[0].source == .chessCom && g[0].account == "madfly7" && g[0].outcome == .win && g[0].speed == .blitz && g[0].family == .b)
        #expect(g[1].outcome == .loss, "madfly7 perd avec les Noirs")
        #expect(g[1].speed == .bullet && g[1].family == .d)
        #expect(g[2].source == .lichess && g[2].outcome == .draw && g[2].speed == .rapid && g[2].family == .c)
        #expect(g[3].source == .other && g[3].account == nil && g[3].outcome == nil)
    }

    @Test func filtersCombineAndTheEmptyFilterKeepsEverything() {
        let g = games
        #expect(g.filter(OwnGamesFilter().matches).count == 4)
        #expect(g.filter(OwnGamesFilter(source: .chessCom).matches).count == 2)
        #expect(g.filter(OwnGamesFilter(account: "MADFLY7").matches).count == 2)
        #expect(g.filter(OwnGamesFilter(source: .chessCom, outcome: .win).matches).count == 1)
        #expect(g.filter(OwnGamesFilter(speed: .rapid).matches).count == 1)
        #expect(g.filter(OwnGamesFilter(family: .d).matches).count == 1)
        #expect(g.filter(OwnGamesFilter(outcome: .loss).matches).count == 1, "une partie sans compte n'a pas de résultat vu de soi")
    }

    @Test func searchReadsNamesOpeningAndYear() {
        let g = games
        #expect(g.filter(OwnGamesFilter(query: "italian").matches).count == 1)
        #expect(g.filter(OwnGamesFilter(query: " Club2 ").matches).count == 1)
        #expect(g.filter(OwnGamesFilter(query: "2026").matches).count == 4)
        #expect(g.filter(OwnGamesFilter(query: "zzz").matches).isEmpty)
    }

    @Test func accountsAreRestrictedToTheChosenSiteAndSortedByCount() {
        let g = games
        #expect(OwnGamesFilter.accounts(in: g, source: nil) == ["madfly7", "thierry"])
        #expect(OwnGamesFilter.accounts(in: g, source: .lichess) == ["thierry"])
        #expect(OwnGamesFilter.accounts(in: g, source: .other).isEmpty)
    }
}
