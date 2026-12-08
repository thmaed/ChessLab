import ChessKit
import Foundation
import Testing
@testable import ChessLab

/// « Analyser cette position » depuis un puzzle ne retourne plus le plateau (retour d'un utilisateur, 08/12/2026) :
/// le puzzle montre en bas le camp qui doit jouer, l'analyse remettait toujours les Blancs.
@MainActor
struct AnalysisOrientationTests {
    private let blackToMove = "rnbqkb1r/pp2pppp/4p3/2pp4/3P4/2P1B3/PP3PPP/RN1QKB1R b KQkq - 1 6"

    @Test func aPositionOpensOnTheSideToMove() {
        #expect(AnalysisViewModel(source: .fen(blackToMove)).initialOrientation == .black)
        let whiteToMove = "rnbqkb1r/pp2pppp/4p3/2pp4/3P4/2P1B3/PP3PPP/RN1QKB1R w KQkq - 1 6"
        #expect(AnalysisViewModel(source: .fen(whiteToMove)).initialOrientation == .white)
    }

    @Test func aGameOrABlankBoardKeepsWhiteAtTheBottom() {
        #expect(AnalysisViewModel(source: .blank).initialOrientation == .white)
        #expect(AnalysisViewModel(source: .pgn("1. e4 e5 2. Nf3")).initialOrientation == .white)
    }
}
