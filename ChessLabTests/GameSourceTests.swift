import Foundation
import Testing
@testable import ChessLab

/// La source d'une partie importée, lue dans son PGN (02/12/2026). Pendant de `GameSourceTest` (Android).
struct GameSourceTests {
    @Test func lichessIsRecognisedByItsSite() {
        #expect(GameSource.of(pgn: "[Event \"Rated Blitz game\"]\n[Site \"https://lichess.org/AAAAAAAA\"]\n[White \"a\"]\n\n1. e4 e5") == .lichess)
    }

    @Test func chessComIsRecognisedByItsSiteOrItsLink() {
        #expect(GameSource.of(pgn: "[Event \"Live Chess\"]\n[Site \"Chess.com\"]\n[White \"a\"]\n\n1. e4 e5") == .chessCom)
        #expect(GameSource.of(pgn: "[Event \"x\"]\n[Link \"https://www.chess.com/game/live/123\"]\n\n1. e4 e5") == .chessCom)
    }

    @Test func aFileOrAPastedGameHasNoSource() {
        #expect(GameSource.of(pgn: "[Event \"Club\"]\n[Site \"Paris\"]\n\n1. d4 d5") == nil)
        #expect(GameSource.of(pgn: "1. e4 e5") == nil)
    }

    @Test func taggedDetectionIgnoresCase() {
        #expect(GameSource.isTagged(["chess.com", "à revoir"]))
        #expect(!GameSource.isTagged(["à revoir"]))
    }

    // MARK: Le compte (02/12/2026)

    private let chessComPGN = "[Event \"Live Chess\"]\n[Site \"Chess.com\"]\n[White \"madfly7\"]\n[Black \"Rival\"]\n\n1. e4 e5"

    @Test func accountComesFromTheImportOrFromARememberedName() {
        #expect(GameSource.autoTags(pgn: chessComPGN, account: "MADFLY7") == ["Chess.com", "@madfly7"], "la casse de l'en-tête, pas celle de la saisie")
        #expect(GameSource.autoTags(pgn: chessComPGN, account: nil, knownNames: ["Autre", "madfly7"]) == ["Chess.com", "@madfly7"])
        #expect(GameSource.autoTags(pgn: chessComPGN) == ["Chess.com"], "sans pseudo connu : la source seule")
        #expect(GameSource.autoTags(pgn: "[Event \"Club\"]\n\n1. d4 d5", account: "madfly7").isEmpty)
    }

    @Test func accountAndSourceAreHiddenFromEditableTags() {
        let split = GameSource.split(["Chess.com", "@madfly7", "à revoir"])
        #expect(split.source == .chessCom)
        #expect(split.others == ["à revoir"])
        #expect(GameSource.account(in: ["Chess.com", "@madfly7"]) == "madfly7")
        #expect(GameSource.managedTags(of: ["Chess.com", "@madfly7", "à revoir"]) == ["Chess.com", "@madfly7"])
    }
}
