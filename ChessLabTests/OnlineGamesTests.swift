import Foundation
import Testing
@testable import ChessLab

/// L'import en ligne (02/12/2026) : lecture des réponses de Lichess et de Chess.com, sans réseau. Pendant de `OnlineGamesTest` (Android).
struct OnlineGamesTests {

    static let lichessText = """
    [Event "Rated Blitz game"]
    [Site "https://lichess.org/AAAAAAAA"]
    [UTCDate "2026.11.30"]
    [UTCTime "18:20:00"]
    [White "Mohammed77"]
    [Black "Rival"]
    [Result "1-0"]
    [TimeControl "300+3"]
    [Variant "Standard"]
    [Opening "Sicilian Defense"]

    1. e4 c5 2. Nf3 d6 1-0

    [Event "Rated Bullet game"]
    [Site "https://lichess.org/BBBBBBBB"]
    [UTCDate "2026.12.01"]
    [UTCTime "09:00:00"]
    [White "Autre"]
    [Black "mohammed77"]
    [Result "1-0"]
    [TimeControl "60+0"]
    [Variant "Standard"]

    1. d4 d5 2. c4 e6 1-0

    [Event "Rated Chess960 game"]
    [Site "https://lichess.org/CCCCCCCC"]
    [UTCDate "2026.12.01"]
    [White "Mohammed77"]
    [Black "Rival"]
    [Result "1/2-1/2"]
    [TimeControl "600+0"]
    [Variant "Chess960"]
    [FEN "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1"]
    [SetUp "1"]

    1. e4 e5 1/2-1/2

    [Event "Autre"]
    [Site "https://lichess.org/DDDDDDDD"]
    [UTCDate "2026.12.01"]
    [White "X"]
    [Black "Y"]
    [Result "0-1"]

    1. e4 e5 0-1
    """

    @Test func readsMyGamesNewestFirstAndDropsTheRest() {
        let games = OnlineGameParser.games(fromPGN: Self.lichessText, username: "Mohammed77")
        #expect(games.count == 2, "Chess960 et la partie d'un autre sont écartées")
        #expect(games.map(\.opponent) == ["Autre", "Rival"])
        #expect(games[0].userIsWhite == false)
        #expect(games[0].outcome == .loss)
        #expect(games[1].outcome == .win)
        #expect(games[1].opening == "Sicilian Defense")
        #expect(games[0].speed == .bullet)
        #expect(games[1].speed == .blitz)
    }

    @Test func cadenceThresholds() {
        #expect(OnlineSpeed.of(timeControl: "60+0") == .bullet)
        #expect(OnlineSpeed.of(timeControl: "180+0") == .blitz)
        #expect(OnlineSpeed.of(timeControl: "300+3") == .blitz)
        #expect(OnlineSpeed.of(timeControl: "600") == .rapid)
        #expect(OnlineSpeed.of(timeControl: "900+10") == .rapid)
        #expect(OnlineSpeed.of(timeControl: "1800") == .classical)
        #expect(OnlineSpeed.of(timeControl: "1/259200") == .classical)
        #expect(OnlineSpeed.of(timeControl: "-") == .classical)
        #expect(OnlineSpeed.of(timeControl: nil) == nil)
    }

    @Test func filtersCombine() {
        let games = OnlineGameParser.games(fromPGN: Self.lichessText, username: "mohammed77")
        #expect(OnlineGameFilter(speed: .blitz, outcome: nil).apply(to: games).count == 1)
        #expect(OnlineGameFilter(speed: nil, outcome: .loss).apply(to: games).count == 1)
        #expect(OnlineGameFilter(speed: .blitz, outcome: .loss).apply(to: games).isEmpty)
        #expect(OnlineGameFilter().apply(to: games).count == 2)
    }

    @Test func usernamesAreCheckedBeforeEnteringAnAddress() {
        #expect(OnlineProvider.lichess.isValid(username: "Mohammed_77-x"))
        #expect(!OnlineProvider.lichess.isValid(username: "a"))
        #expect(!OnlineProvider.lichess.isValid(username: "a/../b"))
        #expect(!OnlineProvider.chessCom.isValid(username: "ab"))
        #expect(!OnlineProvider.chessCom.isValid(username: "bob?x=1"))
        #expect(OnlineGamesRequest.lichess(username: "x y", count: 10) == nil)
    }

    @Test func requestsOnlyNameTheExpectedServers() {
        let lichess = OnlineGamesRequest.lichess(username: "Mohammed77", count: 50)
        #expect(lichess?.url?.host == "lichess.org")
        #expect(lichess?.url?.path == "/api/games/user/Mohammed77")
        #expect(lichess?.url?.query?.contains("max=50") == true)
        #expect(OnlineGamesRequest.chessComArchives(username: "Mohammed77")?.url?.absoluteString == "https://api.chess.com/pub/player/mohammed77/games/archives")
        #expect(OnlineGamesRequest.chessComMonth(archiveURL: "https://api.chess.com/pub/player/x/games/2026/11")?.url?.path.hasSuffix("/pgn") == true)
        #expect(OnlineGamesRequest.chessComMonth(archiveURL: "https://evil.example/pub/player/x/games/2026/11") == nil)
        #expect(OnlineGamesRequest.chessComMonth(archiveURL: "http://api.chess.com/pub/x") == nil)
        let archives = #"{"archives":["https://api.chess.com/a/1","https://api.chess.com/a/2","https://api.chess.com/a/3"]}"#
        #expect(OnlineGamesRequest.recentArchives(fromJSON: Data(archives.utf8), months: 2) == ["https://api.chess.com/a/3", "https://api.chess.com/a/2"])
    }

    @Test func openingNameKeepsTheWordBeforeTheFirstMove() {
        #expect(OnlineGameParser.openingName(fromECOURL: "https://www.chess.com/openings/English-Opening-Anglo-Indian-Kings-Indian-Defense...4.Bb2-O-O") == "English Opening Anglo Indian Kings Indian Defense")
    }

    @Test func openingNameFromAChessComSlug() {
        #expect(OnlineGameParser.openingName(fromECOURL: "https://www.chess.com/openings/Sicilian-Defense-Open-Najdorf-Variation-6.Bg5") == "Sicilian Defense Open Najdorf Variation")
        #expect(OnlineGameParser.openingName(fromECOURL: "https://www.chess.com/openings/Italian-Game-3...Nf6") == "Italian Game")
    }

    private func response(_ request: URLRequest, status: Int = 200) -> HTTPURLResponse {
        HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
    }

    @Test func lichessFlowReturnsGames() async throws {
        let service = OnlineGamesService { request in
            (Data(Self.lichessText.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let games = try await service.games(provider: .lichess, username: "Mohammed77")
        #expect(games.count == 2)
    }

    @Test func chessComFlowWalksTheMonthsBackwards() async throws {
        let month = Self.lichessText.replacingOccurrences(of: "lichess.org", with: "chess.com")
        let calls = CallLog()
        let service = OnlineGamesService { request in
            await calls.add(request.url!.absoluteString)
            let ok = { (body: String) in (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!) }
            if request.url!.path.hasSuffix("/archives") {
                return ok(#"{"archives":["https://api.chess.com/pub/player/mohammed77/games/2026/10","https://api.chess.com/pub/player/mohammed77/games/2026/11"]}"#)
            }
            return ok(month)
        }
        let games = try await service.games(provider: .chessCom, username: "Mohammed77", count: 2)
        #expect(games.count == 2)
        let urls = await calls.urls
        #expect(urls.count == 2, "le mois le plus récent suffit : on ne remonte pas plus loin")
        #expect(urls.last?.hasSuffix("/2026/11/pgn") == true)
    }

    @Test func errorsAreNamed() async {
        func service(_ status: Int) -> OnlineGamesService {
            OnlineGamesService { request in (Data(), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!) }
        }
        await #expect(throws: OnlineGamesError.notFound) { try await service(404).games(provider: .lichess, username: "Nobody") }
        await #expect(throws: OnlineGamesError.rateLimited) { try await service(429).games(provider: .lichess, username: "Nobody") }
        await #expect(throws: OnlineGamesError.unreachable) { try await service(500).games(provider: .lichess, username: "Nobody") }
        await #expect(throws: OnlineGamesError.invalidUsername) { try await service(200).games(provider: .lichess, username: "a/b") }
        await #expect(throws: OnlineGamesError.noGames) { try await service(200).games(provider: .lichess, username: "Nobody") }
        let offline = OnlineGamesService { _ in throw URLError(.notConnectedToInternet) }
        await #expect(throws: OnlineGamesError.unreachable) { try await offline.games(provider: .lichess, username: "Nobody") }
    }
}

private actor CallLog {
    private(set) var urls: [String] = []
    func add(_ url: String) { urls.append(url) }
}
