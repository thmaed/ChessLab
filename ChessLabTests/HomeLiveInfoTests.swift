import ChessKit
import Foundation
import Testing
@testable import ChessLab

/// Ce que la tuile « Contre l'ordinateur » dit de la dernière partie (01/12/2026) — voir ``HomeLiveInfo``.
@MainActor
struct HomeLiveInfoTests {

    private func engineGame(result: String?, userColor: Piece.Color = .white, profile: String? = nil) -> GameRecord {
        let record = GameRecord()
        record.modeRaw = GameRecordMode.vsEngine.rawValue
        record.resultRaw = result
        record.engineColorRaw = userColor.opposite.rawValue
        record.opponentProfileID = profile
        return record
    }

    private func twoPlayerGame() -> GameRecord {
        let record = GameRecord()
        record.modeRaw = GameRecordMode.twoHuman.rawValue
        record.resultRaw = "1-0"
        return record
    }

    @Test func theMostRecentEngineGameIsToldFromThePlayersSide() {
        let last = HomeLiveInfo.lastEngineGame(in: [
            engineGame(result: "1-0", userColor: .black, profile: OpponentProfile.maia.id),
            engineGame(result: "1-0", userColor: .white),
        ])
        #expect(last == .init(result: .loss, opponent: OpponentProfile.maia.firstName))
    }

    @Test func twoPlayerAndUnfinishedGamesAreSkipped() {
        let last = HomeLiveInfo.lastEngineGame(in: [
            twoPlayerGame(),
            engineGame(result: nil),
            engineGame(result: "*"),
            engineGame(result: "1/2-1/2"),
        ])
        #expect(last?.result == .draw)
    }

    @Test func theBridledEngineIsCalledStockfish() {
        #expect(HomeLiveInfo.lastEngineGame(in: [engineGame(result: "1-0")])?.opponent == "Stockfish")
        #expect(HomeLiveInfo.lastEngineGame(in: [engineGame(result: "1-0", profile: "inconnu")])?.opponent == "Stockfish")
    }

    @Test func puzzlesSubtitleNamesWhatIsWaiting() {
        #expect(HomeLiveInfo.puzzlesSubtitle(newPuzzles: 2, missed: 6) == "2 nouveaux · 6 à retenter")
        #expect(HomeLiveInfo.puzzlesSubtitle(newPuzzles: 1, missed: 0) == "1 nouveau")
        #expect(HomeLiveInfo.puzzlesSubtitle(newPuzzles: 0, missed: 3) == "3 à retenter")
        #expect(HomeLiveInfo.puzzlesSubtitle(newPuzzles: 0, missed: 0) == nil)
    }

    @Test func guessSubtitleNamesWhatIsWaiting() {
        #expect(HomeLiveInfo.guessSubtitle(isNew: false, inProgress: 2) == "2 parties en cours")
        #expect(HomeLiveInfo.guessSubtitle(isNew: false, inProgress: 1) == "1 partie en cours")
        #expect(HomeLiveInfo.guessSubtitle(isNew: true, inProgress: 0) == "Nouveau · Devinez le coup")
        #expect(HomeLiveInfo.guessSubtitle(isNew: false, inProgress: 0) == nil)
    }

    @Test func noEngineGameMeansNothingToSay() {
        #expect(HomeLiveInfo.lastEngineGame(in: []) == nil)
        #expect(HomeLiveInfo.lastEngineGame(in: [twoPlayerGame()]) == nil)
    }
}
