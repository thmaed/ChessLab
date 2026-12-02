import Foundation
import Testing
@testable import ChessLab

/// « Partager › ChessLab » pour une PARTIE (01/12/2026) : la boîte aux lettres des PGN. Pendant de `SharedPgnTest` (Android).
struct SharedPGNInboxTests {

    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("inbox-pgn-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private let game = "[Event \"Blitz\"]\n[White \"Moi\"]\n[Black \"Lui\"]\n\n1. e4 e5 2. Nf3 Nc6 1-0"

    @Test func aDepositedGameIsReadOnceThenGone() throws {
        let inbox = try makeDirectory()
        #expect(SharedPGNInbox.deposit(game, in: inbox))
        #expect(SharedPGNInbox.hasPending(in: inbox))
        #expect(SharedPGNInbox.take(in: inbox) == game)
        #expect(!SharedPGNInbox.hasPending(in: inbox))
        #expect(SharedPGNInbox.take(in: inbox) == nil)
    }

    @Test func aSecondShareReplacesTheFirst() throws {
        let inbox = try makeDirectory()
        SharedPGNInbox.deposit("1. d4 d5", in: inbox)
        SharedPGNInbox.deposit(game, in: inbox)
        #expect(SharedPGNInbox.take(in: inbox) == game)
    }

    @Test func aForgottenShareExpires() throws {
        let inbox = try makeDirectory()
        SharedPGNInbox.deposit(game, in: inbox)
        let twoDaysLater = Date.now.addingTimeInterval(2 * 24 * 60 * 60)
        #expect(!SharedPGNInbox.hasPending(in: inbox, now: twoDaysLater))
        #expect(SharedPGNInbox.take(in: inbox) == nil)
    }

    @Test func emptyTextIsRefused() throws {
        let inbox = try makeDirectory()
        #expect(!SharedPGNInbox.deposit("  \n ", in: inbox))
        #expect(!SharedPGNInbox.hasPending(in: inbox))
    }

    @Test func recognisesPGNAndNothingElse() {
        #expect(SharedPGNInbox.looksLikePGN(game))
        #expect(SharedPGNInbox.looksLikePGN("1. e4 e5 2. Nf3"))
        #expect(!SharedPGNInbox.looksLikePGN("Rendez-vous demain à 14 h"))
        #expect(!SharedPGNInbox.looksLikePGN("https://lichess.org/abcdefgh"))
    }
}
