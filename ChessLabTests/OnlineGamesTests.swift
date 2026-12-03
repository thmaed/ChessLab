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

    @Test func gamesWithoutAnyMoveAreLeftOut() {
        let empty = "[Event \"Rated Blitz game\"]\n[Site \"https://lichess.org/EMPTY000\"]\n[White \"Mohammed77\"]\n[Black \"Rival\"]\n[Result \"0-1\"]\n[TimeControl \"300+3\"]\n[Termination \"Time forfeit\"]\n\n0-1"
        let games = OnlineGameParser.games(fromPGN: empty + "\n\n" + Self.lichessText, username: "Mohammed77")
        #expect(games.count == 2, "la partie sans coup n'est pas proposée")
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

    // MARK: Critères et pages (02/12/2026)

    @Test func lichessRequestCarriesTheCriteria() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var query = OnlineQuery(period: .quarter, speeds: [.blitz, .rapid], color: .white, opponent: "Rival42", pageSize: 200)
        let url = OnlineGamesRequest.lichess(username: "Mohammed77", query: query, until: 1_799_000_000_000, now: now)?.url?.absoluteString ?? ""
        #expect(url.contains("max=200"))
        #expect(url.contains("perfType=blitz,rapid") || url.contains("perfType=blitz%2Crapid"))
        #expect(url.contains("color=white"))
        #expect(url.contains("vs=Rival42"))
        #expect(url.contains("until=1799000000000"))
        #expect(url.contains("since=\(Int64((now.timeIntervalSince1970 - 90 * 86_400) * 1000))"))
        query.speeds = [.classical]
        #expect(OnlineGamesRequest.lichess(username: "Mohammed77", query: query, now: now)?.url?.absoluteString.contains("classical") == true)
        query.period = .all
        #expect(OnlineGamesRequest.lichess(username: "Mohammed77", query: query, now: now)?.url?.absoluteString.contains("since=") == false)
    }

    @Test func queryFiltersOnTheClientToo() {
        let games = OnlineGameParser.games(fromPGN: Self.lichessText, username: "Mohammed77")
        #expect(OnlineQuery(period: .all, speeds: [.blitz]).matches(games[1]))
        #expect(!OnlineQuery(period: .all, speeds: [.rapid]).matches(games[1]))
        #expect(OnlineQuery(period: .all, color: .white).matches(games[1]))
        #expect(!OnlineQuery(period: .all, color: .black).matches(games[1]))
        #expect(OnlineQuery(period: .all, opponent: "riv").matches(games[1]))
        #expect(!OnlineQuery(period: .all, opponent: "zzz").matches(games[1]))
        // La période coupe ce qui est plus vieux : les parties de 2026 sont hors d'une fenêtre de 30 jours en 2027.
        let later = Date(timeIntervalSince1970: 1_830_000_000)
        #expect(!OnlineQuery(period: .month).matches(games[1], now: later))
    }

    @Test func chessComMonthsAreFilteredByPeriodAndOrdered() {
        let archives = #"{"archives":["https://api.chess.com/a/2025/10","https://api.chess.com/a/2026/09","https://api.chess.com/a/2026/10","https://api.chess.com/a/2026/11"]}"#
        let now = Date(timeIntervalSince1970: 1_796_000_000) // fin nov. 2026
        let months = OnlineGamesRequest.archiveMonths(fromJSON: Data(archives.utf8), since: OnlinePeriod.quarter.since(now: now))
        #expect(months == ["https://api.chess.com/a/2026/11", "https://api.chess.com/a/2026/10", "https://api.chess.com/a/2026/09"])
        #expect(OnlineGamesRequest.archiveMonths(fromJSON: Data(archives.utf8), since: nil).count == 4)
    }

    // MARK: Dates précises et liste par mois (02/12/2026)

    private static var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private static func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        utc.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private static func game(_ id: String, _ date: Date?) -> OnlineGame {
        OnlineGame(id: id, pgn: "", white: "me", black: "you", userIsWhite: true, result: "1-0", date: date, speed: .blitz, opening: nil)
    }

    @Test func customDatesCoverWholeDaysAndIgnoreTheOrderOfTheBounds() {
        var query = OnlineQuery(period: .custom)
        query.from = Self.day(2026, 11, 20)
        query.to = Self.day(2026, 11, 5) // à l'envers : on remet dans l'ordre
        let window = query.window(calendar: Self.utc)
        #expect(window.since == Self.day(2026, 11, 5, 0))
        #expect(window.until == Self.day(2026, 11, 21, 0)) // le 20 compte en entier : fin exclue le 21 à minuit
        #expect(OnlineQuery(period: .all).window().until == nil)
    }

    @Test func customDatesBoundTheLichessRequestOnBothEnds() {
        var query = OnlineQuery(period: .custom)
        query.from = Self.day(2026, 11, 5)
        query.to = Self.day(2026, 11, 20)
        // `window` suit le calendrier courant de l'appareil : on compare aux bornes qu'il rend.
        let window = query.window()
        let url = OnlineGamesRequest.lichess(username: "Mohammed77", query: query)?.url?.absoluteString ?? ""
        #expect(url.contains("since=\(Int64(window.since!.timeIntervalSince1970 * 1000))"))
        #expect(url.contains("until=\(Int64(window.until!.timeIntervalSince1970 * 1000) - 1)"))
        // Une reprise plus ancienne que la fin de la fenêtre l'emporte.
        let older = Int64(window.since!.timeIntervalSince1970 * 1000) + 5_000
        let resumed = OnlineGamesRequest.lichess(username: "Mohammed77", query: query, until: older)?.url?.absoluteString ?? ""
        #expect(resumed.contains("until=\(older)"))
    }

    @Test func customDatesFilterTheClientAndDropUndatedGames() {
        var query = OnlineQuery(period: .custom)
        query.from = Self.day(2026, 11, 5)
        query.to = Self.day(2026, 11, 20)
        let window = query.window()
        let inside = Self.game("in", window.since!.addingTimeInterval(3_600))
        let before = Self.game("before", window.since!.addingTimeInterval(-3_600))
        let after = Self.game("after", window.until!.addingTimeInterval(3_600))
        #expect(query.matches(inside))
        #expect(!query.matches(before))
        #expect(!query.matches(after))
        #expect(!query.matches(Self.game("undated", nil)))
    }

    @Test func chessComMonthsAreBoundedOnBothEnds() {
        let archives = #"{"archives":["https://api.chess.com/a/2026/08","https://api.chess.com/a/2026/09","https://api.chess.com/a/2026/10","https://api.chess.com/a/2026/11"]}"#
        // Du 15 sept. au 31 oct. inclus (fin exclue : 1er nov. minuit) : septembre et octobre seulement.
        let months = OnlineGamesRequest.archiveMonths(
            fromJSON: Data(archives.utf8), since: Self.day(2026, 9, 15, 0), until: Self.day(2026, 11, 1, 0))
        #expect(months == ["https://api.chess.com/a/2026/10", "https://api.chess.com/a/2026/09"])
    }

    @Test func listFilterKeepsGamesBetweenTwoDays() {
        let games = [Self.game("a", Self.day(2026, 11, 3)), Self.game("b", Self.day(2026, 11, 10)), Self.game("c", Self.day(2026, 11, 28)), Self.game("d", nil)]
        var filter = OnlineGameFilter()
        #expect(filter.apply(to: games, calendar: Self.utc).count == 4)
        filter.from = Self.day(2026, 11, 10, 0)
        filter.to = Self.day(2026, 11, 28, 0) // jours inclus
        #expect(filter.apply(to: games, calendar: Self.utc).map(\.id) == ["b", "c"])
        filter.to = nil
        #expect(filter.apply(to: games, calendar: Self.utc).map(\.id) == ["b", "c"])
        filter.from = nil
        filter.to = Self.day(2026, 11, 10, 0)
        #expect(filter.apply(to: games, calendar: Self.utc).map(\.id) == ["a", "b"])
    }

    @Test func gamesAreGroupedByMonthNewestFirstUndatedLast() {
        let games = [
            Self.game("a", Self.day(2026, 11, 28)), Self.game("n", nil), Self.game("b", Self.day(2026, 11, 2)),
            Self.game("c", Self.day(2026, 10, 30)), Self.game("d", Self.day(2025, 12, 1)),
        ]
        let groups = OnlineGrouping.byMonth(games, calendar: Self.utc)
        #expect(groups.map(\.id) == ["2026-11", "2026-10", "2025-12", "unknown"])
        #expect(groups[0].games.map(\.id) == ["a", "b"])
        #expect(groups[3].games.map(\.id) == ["n"])
        #expect(groups[3].start == nil)
        #expect(groups[0].start == Self.day(2026, 11, 1, 0))
        #expect(OnlineGrouping.byMonth([], calendar: Self.utc).isEmpty)
    }

    @Test func chessComReportsHowManyGamesItHasFoundSoFar() async throws {
        let archives = #"{"archives":["https://api.chess.com/pub/player/mohammed77/games/2026/10","https://api.chess.com/pub/player/mohammed77/games/2026/11"]}"#
        let month = Self.lichessText.replacingOccurrences(of: "lichess.org", with: "chess.com")
        let service = OnlineGamesService { request in
            let body = request.url!.path.hasSuffix("/archives") ? archives : month
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let log = CallLog()
        var query = OnlineQuery(period: .all)
        query.pageSize = 500
        _ = try await service.page(provider: .chessCom, username: "Mohammed77", query: query) { done, total, found in
            Task { await log.add("\(done)/\(total)/\(found)") }
        }
        try await Task.sleep(for: .milliseconds(200))
        let seen = await log.urls
        #expect(seen.last?.hasPrefix("2/2/") == true)
        #expect(Int(seen.last?.split(separator: "/").last ?? "0") ?? 0 > 0)
    }

    @Test func lichessPagesContinueFromTheOldestDate() async throws {
        // Une page PLEINE (deux parties pour une page de deux) : il y a une suite, qui repart de la date de la plus ancienne.
        let service = OnlineGamesService { request in
            (Data(Self.lichessText.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        var query = OnlineQuery(period: .all)
        query.pageSize = 2
        let first = try await service.page(provider: .lichess, username: "Mohammed77", query: query)
        #expect(first.games.count == 2)
        #expect(first.next?.until != nil)
        // Quatre parties reçues pour une page de trois : pleine, même si deux seulement sont les nôtres.
        query.pageSize = 3
        let full = try await service.page(provider: .lichess, username: "Mohammed77", query: query)
        #expect(full.games.count == 2 && full.next != nil, "la page est pleine sur ce que le serveur a rendu")
        query.pageSize = 5
        let partial = try await service.page(provider: .lichess, username: "Mohammed77", query: query)
        #expect(partial.next == nil, "une page incomplète : il n'y a plus rien de plus ancien")
    }

    @Test func chessComPagesWalkTheRemainingMonths() async throws {
        let month = Self.lichessText.replacingOccurrences(of: "lichess.org", with: "chess.com")
        let calls = CallLog()
        let service = OnlineGamesService { request in
            await calls.add(request.url!.absoluteString)
            let ok = { (body: String) in (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!) }
            if request.url!.path.hasSuffix("/archives") {
                return ok(#"{"archives":["https://api.chess.com/pub/player/mohammed77/games/2026/09","https://api.chess.com/pub/player/mohammed77/games/2026/10","https://api.chess.com/pub/player/mohammed77/games/2026/11"]}"#)
            }
            return ok(month)
        }
        var query = OnlineQuery(period: .all)
        query.pageSize = 2
        let first = try await service.page(provider: .chessCom, username: "Mohammed77", query: query)
        #expect(first.games.count == 2)
        #expect(first.next?.months.count == 2, "deux mois restent à lire")
        let second = try await service.page(provider: .chessCom, username: "Mohammed77", query: query, cursor: first.next)
        #expect(second.games.count == 2)
        #expect(second.next?.months.count == 1)
        let urls = await calls.urls
        #expect(urls.count == 1 + 1 + 1, "archives, puis un mois par page")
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
