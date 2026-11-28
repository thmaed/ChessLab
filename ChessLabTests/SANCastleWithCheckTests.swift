import ChessKit
import Foundation
import Testing
@testable import ChessLab

/// Un roque qui donne échec (« O-O-O+ ») : ChessKit le refusait, et une partie importée s'arrêtait à ce coup
/// sans rien dire. Relevé le 28/11/2026 sur Steinitz–Chigorin, Vienne 1898 (recueil de « Devinez le coup »).
struct SANCastleWithCheckTests {
    /// Après 1. d4 d5 2. c4 Nc6 3. cxd5 Qxd5 4. Nf3 e5 5. Nc3 Bb4 6. dxe5 Qxd1+ 7. Kxd1 Bg4 8. h3 Bxf3 9. exf3 :
    /// le roi blanc est en d1, le grand roque noir l'attaque par la tour d8.
    private static let beforeLongCastle = "r3k1nr/ppp2ppp/2n5/4P3/1b6/2N2P1P/PP3PP1/R1BK1B1R b kq - 0 9"

    @Test func aLongCastleWithCheckIsRead() throws {
        let position = try #require(Position(fen: Self.beforeLongCastle))
        let move = try #require(SAN.move("O-O-O+", in: position))
        #expect(move.start == Square("e8"))
        #expect(move.end == Square("c8"))
    }

    @Test func theSameCastleWithoutItsSignIsStillRead() throws {
        let position = try #require(Position(fen: Self.beforeLongCastle))
        #expect(SAN.move("O-O-O", in: position) != nil)
    }

    @Test func aGameWithACastleCheckIsReadToTheEnd() throws {
        let pgn = "1. d4 d5 2. c4 Nc6 3. cxd5 Qxd5 4. Nf3 e5 5. Nc3 Bb4 6. dxe5 Qxd1+ 7. Kxd1 Bg4 8. h3 Bxf3 9. exf3 O-O-O+ 10. Kc2 *"
        let game = try #require(PGNLoader.game(from: pgn))
        var index = game.startingIndex
        var plies = 0
        while game.moves.hasIndex(after: index) {
            index = game.moves.index(after: index)
            plies += 1
        }
        #expect(plies == 19, "les dix-neuf demi-coups (jusqu’à 10. Kc2), roque compris")
    }
}
