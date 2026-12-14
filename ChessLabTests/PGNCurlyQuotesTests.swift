import Testing
@testable import ChessLab

/// Des guillemets typographiques DANS une valeur de balise (retour d'Andrei, 13/12/2026) : un adversaire s'appelle
/// « Maia “Neutral” » en anglais. Pendant de `PgnCurlyQuotesTest` (Android).
struct PGNCurlyQuotesTests {
    @Test func aQuotedNicknameStaysInTheName() throws {
        let pgn = "[Event \"Against the computer\"]\n[White \"You\"]\n[Black \"Maia “Neutral”\"]\n[Result \"1-0\"]\n\n1. e4 e5 2. Nf3 Nc6 1-0"
        let game = try #require(PGNLoader.game(from: pgn))
        #expect(game.moves.indices.count == 4)
        #expect(game.tags.black == "Maia “Neutral”")
        #expect(game.tags.result == "1-0")
    }
}
