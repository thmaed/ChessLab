import Foundation
import Testing
@testable import ChessLab

/// Les dossiers de la bibliothèque (02/12/2026) : source, compte, adversaire. Pendant de `LibraryFoldersTest` (Android).
struct LibraryFoldersTests {
    private func entry(_ mode: String = "imported", tags: [String] = [], white: String? = nil, black: String? = nil, result: String? = nil, day: Double = 0) -> LibraryEntry {
        LibraryEntry(mode: mode, tags: tags, result: result, white: white, black: black, playedAt: Date(timeIntervalSince1970: 1_790_000_000 + day * 86_400))
    }

    private var sample: [LibraryEntry] {
        [
            entry(tags: ["Chess.com", "@madfly7"], white: "madfly7", black: "A", result: "1-0", day: 1),
            entry(tags: ["Chess.com", "@madfly7"], white: "B", black: "madfly7", result: "1-0", day: 2),
            entry(tags: ["Chess.com", "@friend"], white: "friend", black: "C", result: "1/2-1/2", day: 3),
            entry(tags: ["Chess.com"], white: "X", black: "Y", day: 4),
            entry(tags: ["Lichess", "@thierry"], white: "thierry", black: "Z", result: "0-1", day: 5),
            entry("vsEngine", white: "Vous", black: "Maia", result: "0-1"),
            entry("twoHuman", white: "a", black: "b"),
            entry(tags: ["à revoir"], white: "Club", black: "Club2"),
        ]
    }

    @Test func rootsListOnlyTheFoldersThatHoldGames() {
        let roots = LibraryFolders.roots(sample)
        #expect(roots.map(\.scope) == [.source(.chessCom), .source(.lichess), .mode("vsEngine"), .mode("twoHuman"), .files])
        #expect(roots[0].count == 4)
        #expect(LibraryFolders.roots(Array(sample.prefix(1))).map(\.scope) == [.source(.chessCom)])
        #expect(LibraryFolders.roots([]).isEmpty)
    }

    @Test func aFolderHoldsExactlyItsGames() {
        #expect(sample.filter(LibraryScope.source(.chessCom).contains).count == 4)
        #expect(sample.filter(LibraryScope.account(.chessCom, "MADFLY7").contains).count == 2, "le nom du compte ne tient pas compte de la casse")
        #expect(sample.filter(LibraryScope.files.contains).count == 1, "un fichier sans site : les parties de Lichess et Chess.com n'y sont pas")
        #expect(sample.filter(LibraryScope.mode("vsEngine").contains).count == 1)
        #expect(sample.filter(LibraryScope.all.contains).count == sample.count)
    }

    @Test func accountsAreSortedAndCarryTheirGauge() {
        let result = LibraryFolders.accounts(sample, source: .chessCom)
        #expect(result.folders.map(\.scope) == [.account(.chessCom, "madfly7"), .account(.chessCom, "friend")])
        #expect(result.withoutAccount == 1, "la partie sans compte connu est comptée à part")
        let madfly = result.folders[0]
        #expect(madfly.count == 2)
        #expect(madfly.wins == 1 && madfly.losses == 1 && madfly.draws == 0, "madfly7 gagne avec les Blancs, perd avec les Noirs")
    }

    @Test func outcomeIsSeenFromTheAccountAndOpponentIsTheOtherPlayer() {
        let game = entry(white: "B", black: "madfly7", result: "1-0")
        #expect(LibraryFolders.outcome(of: game, account: "madfly7") == .loss)
        #expect(LibraryFolders.outcome(of: game, account: "Stranger") == nil)
        #expect(LibraryFolders.opponent(of: game, account: "MadFly7") == "B")
    }
}
