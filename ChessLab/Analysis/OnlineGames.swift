import Foundation

/// L'import EN LIGNE de ses parties (02/12/2026, retour de Mohammed) : Lichess, puis Chess.com.
///
/// Le réseau ne sert qu'à CE geste, déclenché par l'utilisateur : on envoie un pseudo (rien d'autre) à lichess.org ou
/// api.chess.com, on reçoit du PGN public. Aucun compte, aucune clé. Une fois les parties rangées, tout fonctionne sans
/// réseau, comme avant. Pendant Android : `OnlineGames.kt`.
enum OnlineProvider: String, CaseIterable, Identifiable, Sendable {
    case lichess, chessCom
    var id: String { rawValue }

    var displayName: String { self == .lichess ? "Lichess" : "Chess.com" }
    /// Le serveur contacté, dit à l'utilisateur avant la recherche.
    var host: String { self == .lichess ? "lichess.org" : "api.chess.com" }

    /// Les pseudos des deux sites : lettres, chiffres, tiret et tiret bas. Valider AVANT d'écrire dans une adresse.
    func isValid(username: String) -> Bool {
        let range = self == .lichess ? 2...30 : 3...25
        return range.contains(username.count)
            && username.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }
}

/// La cadence, selon les seuils de Lichess : durée estimée = temps de base + 40 coups d'incrément.
enum OnlineSpeed: String, CaseIterable, Identifiable, Sendable {
    case bullet, blitz, rapid, classical
    var id: String { rawValue }

    /// « 300+3 », « 600 », « 1/259200 » (par correspondance) ou « - ».
    static func of(timeControl: String?) -> OnlineSpeed? {
        guard let timeControl, !timeControl.isEmpty else { return nil }
        if timeControl == "-" || timeControl.contains("/") { return .classical }
        let parts = timeControl.split(separator: "+").map { Int($0) }
        guard let base = parts.first ?? nil else { return nil }
        let increment = parts.count > 1 ? (parts[1] ?? 0) : 0
        let estimated = base + 40 * increment
        switch estimated {
        case ..<180: return .bullet
        case ..<480: return .blitz
        case ..<1500: return .rapid
        default: return .classical
        }
    }
}

enum OnlineOutcome: String, CaseIterable, Identifiable, Sendable {
    case win, draw, loss
    var id: String { rawValue }
}

/// Une partie lue dans la réponse d'un site, avant son rangement.
struct OnlineGame: Identifiable, Equatable, Sendable {
    let id: String
    let pgn: String
    let white: String
    let black: String
    let userIsWhite: Bool
    /// « 1-0 », « 0-1 », « 1/2-1/2 » ou « * ».
    let result: String
    let date: Date?
    let speed: OnlineSpeed?
    let opening: String?

    var opponent: String { userIsWhite ? black : white }

    var outcome: OnlineOutcome? {
        switch result {
        case "1-0": return userIsWhite ? .win : .loss
        case "0-1": return userIsWhite ? .loss : .win
        case "1/2-1/2": return .draw
        default: return nil
        }
    }
}

/// Le filtre posé sur la liste : cadence, résultat et dates (du … au …, jours inclus), chacun facultatif.
struct OnlineGameFilter: Equatable, Sendable {
    var speed: OnlineSpeed?
    var outcome: OnlineOutcome?
    var from: Date?
    var to: Date?

    var hasDates: Bool { from != nil || to != nil }

    func apply(to games: [OnlineGame], calendar: Calendar = .current) -> [OnlineGame] {
        games.filter { game in
            guard speed == nil || game.speed == speed, outcome == nil || game.outcome == outcome else { return false }
            guard hasDates else { return true }
            guard let date = game.date else { return false }
            if let from, date < calendar.startOfDay(for: from) { return false }
            if let to, let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: to)), date >= end { return false }
            return true
        }
    }
}

/// Les parties d'un même mois : la liste se lit et se coche par mois (une recherche Chess.com en rend des centaines).
struct OnlineMonthGroup: Identifiable, Equatable, Sendable {
    /// « 2026-08 », ou « unknown » pour les parties sans date.
    let id: String
    let start: Date?
    let games: [OnlineGame]
}

enum OnlineGrouping {
    /// Du mois le plus récent au plus ancien ; les parties sans date à la fin. Garde l'ordre des parties.
    static func byMonth(_ games: [OnlineGame], calendar: Calendar = .current) -> [OnlineMonthGroup] {
        var order: [String] = []
        var buckets: [String: (start: Date?, games: [OnlineGame])] = [:]
        for game in games {
            let key: String, start: Date?
            if let date = game.date {
                let parts = calendar.dateComponents([.year, .month], from: date)
                key = String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
                start = calendar.date(from: parts)
            } else {
                key = "unknown"; start = nil
            }
            if buckets[key] == nil { order.append(key); buckets[key] = (start, []) }
            buckets[key]?.games.append(game)
        }
        let groups = order.map { OnlineMonthGroup(id: $0, start: buckets[$0]?.start, games: buckets[$0]?.games ?? []) }
        return groups.filter { $0.id != "unknown" } + groups.filter { $0.id == "unknown" }
    }
}

enum OnlineGameParser {
    /// Les parties d'un PGN reçu, de la plus récente à la plus ancienne, vues depuis `username`. Les variantes et les
    /// positions de départ particulières (Chess960…) sont écartées : l'analyse et les puzzles de l'app sont ceux des
    /// échecs classiques.
    static func games(fromPGN text: String, username: String) -> [OnlineGame] {
        let wanted = username.lowercased()
        var games: [OnlineGame] = []
        for (index, block) in PGNSanitizer.splitIntoGames(text).enumerated() {
            let tags = tags(in: block)
            let white = tags["White"] ?? "?", black = tags["Black"] ?? "?"
            let isWhite = white.lowercased() == wanted
            guard isWhite || black.lowercased() == wanted else { continue }
            if let variant = tags["Variant"], !["standard", "chess"].contains(variant.lowercased()) { continue }
            if tags["FEN"] != nil || tags["SetUp"] == "1" { continue }
            // Une partie sans le moindre coup (abandon au 1er trait, temps écoulé avant de jouer) ne s'analyse ni ne se devine : elle
            // n'a rien à faire dans la liste (constaté sur 100 parties réelles de Lance5500 : 8 de ce genre).
            if GameLibraryService.movetext(of: block).isEmpty { continue }
            let id = tags["Site"].map { "\($0)#\(index)" } ?? "\(index)"
            games.append(OnlineGame(
                id: id, pgn: block, white: white, black: black, userIsWhite: isWhite,
                result: tags["Result"] ?? "*",
                date: date(tags["UTCDate"] ?? tags["Date"], time: tags["UTCTime"] ?? tags["EndTime"]),
                speed: OnlineSpeed.of(timeControl: tags["TimeControl"]),
                opening: tags["Opening"] ?? tags["ECOUrl"].flatMap(openingName(fromECOURL:))))
        }
        return games.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    /// Les balises `[Nom "valeur"]` d'une partie.
    static func tags(in pgn: String) -> [String: String] {
        var result: [String: String] = [:]
        for line in pgn.split(whereSeparator: \.isNewline) {
            guard line.hasPrefix("["), line.hasSuffix("]"), let space = line.firstIndex(of: " ") else {
                if result.isEmpty { continue } else { break }
            }
            let name = line[line.index(after: line.startIndex)..<space]
            let rest = line[line.index(after: space)...].dropLast()
            guard let first = rest.firstIndex(of: "\""), let last = rest.lastIndex(of: "\""), first < last else { continue }
            result[String(name)] = String(rest[rest.index(after: first)..<last])
        }
        return result
    }

    /// La date d'une partie (son bloc PGN), pour reprendre au-delà d'elle : la dernière page de Lichess le dit.
    static func date(ofPGN block: String) -> Date? {
        let tags = tags(in: block)
        return date(tags["UTCDate"] ?? tags["Date"], time: tags["UTCTime"] ?? tags["EndTime"])
    }

    private static func date(_ day: String?, time: String?) -> Date? {
        guard let day, day.count == 10, !day.contains("?") else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy.MM.dd HH:mm:ss"
        return formatter.date(from: "\(day) \(time ?? "00:00:00")") ?? {
            formatter.dateFormat = "yyyy.MM.dd"
            return formatter.date(from: day)
        }()
    }

    /// « …/openings/Sicilian-Defense-Open-Najdorf-Variation-6.Bg5 » → « Sicilian Defense Open Najdorf Variation ».
    static func openingName(fromECOURL url: String) -> String? {
        guard let slug = url.split(separator: "/").last else { return nil }
        var words: [Substring] = []
        for word in slug.split(separator: "-") {
            // « Defense...4.Bb2 » : le mot est bon jusqu'au premier point, les coups commencent après.
            if let dot = word.firstIndex(of: ".") {
                let head = word[..<dot]
                if !head.isEmpty, !head.allSatisfy(\.isNumber) { words.append(head) }
                break
            }
            if word.allSatisfy(\.isNumber) { break }
            words.append(word)
        }
        return words.isEmpty ? nil : words.joined(separator: " ")
    }
}

// MARK: - Critères et pages

/// Jusqu'où remonter dans le temps.
enum OnlinePeriod: String, CaseIterable, Identifiable, Sendable {
    case month, quarter, half, year, all
    /// Des dates précises (du … au …), les mêmes pour Lichess et Chess.com.
    case custom
    var id: String { rawValue }

    /// Les périodes toutes faites ; « Dates… » se choisit à part.
    static let presets: [OnlinePeriod] = [.month, .quarter, .half, .year, .all]

    var days: Int? {
        switch self {
        case .month: 30
        case .quarter: 90
        case .half: 182
        case .year: 365
        case .all, .custom: nil
        }
    }

    func since(now: Date = .now) -> Date? { days.map { now.addingTimeInterval(-Double($0) * 86_400) } }
}

enum OnlineColor: String, CaseIterable, Identifiable, Sendable {
    case white, black
    var id: String { rawValue }
}

/// Ce qu'on demande : une fenêtre de temps, des cadences, un camp, un adversaire, et la taille d'une page. Un compte de
/// plusieurs milliers de parties se parcourt page par page, jamais d'un bloc (02/12/2026).
struct OnlineQuery: Equatable, Sendable {
    var period: OnlinePeriod = .quarter
    /// Vide : toutes les cadences.
    var speeds: Set<OnlineSpeed> = []
    var color: OnlineColor?
    /// Une partie de son pseudo suffit ; vide : tous.
    var opponent = ""
    var pageSize = 100
    /// Les dates précises, lues quand `period == .custom` (jours inclus). Par défaut : les trois derniers mois.
    var from: Date = Calendar.current.date(byAdding: .month, value: -3, to: .now) ?? .now
    var to: Date = .now

    static let pageSizes = [50, 100, 200, 500]

    /// La fenêtre de temps demandée : `since` inclus, `until` EXCLU (le lendemain minuit du dernier jour choisi). `nil` : sans borne.
    func window(now: Date = .now, calendar: Calendar = .current) -> (since: Date?, until: Date?) {
        guard period == .custom else { return (period.since(now: now), nil) }
        let low = calendar.startOfDay(for: min(from, to))
        let high = calendar.startOfDay(for: max(from, to))
        return (low, calendar.date(byAdding: .day, value: 1, to: high))
    }

    var trimmedOpponent: String { opponent.trimmingCharacters(in: .whitespaces) }

    /// Le même tri côté client : Chess.com ne filtre rien lui-même, et Lichess n'a pas tout.
    func matches(_ game: OnlineGame, now: Date = .now) -> Bool {
        if !speeds.isEmpty, let speed = game.speed, !speeds.contains(speed) { return false }
        if !speeds.isEmpty, game.speed == nil { return false }
        if let color, (color == .white) != game.userIsWhite { return false }
        if !trimmedOpponent.isEmpty, !game.opponent.lowercased().contains(trimmedOpponent.lowercased()) { return false }
        let window = window(now: now)
        if let date = game.date {
            if let since = window.since, date < since { return false }
            if let until = window.until, date >= until { return false }
        } else if period == .custom {
            return false
        }
        return true
    }
}

/// Où reprendre pour la page suivante : Lichess par une date (`until`), Chess.com par les mois qu'il reste.
struct OnlineCursor: Equatable, Sendable {
    var until: Int64?
    var months: [String] = []
}

struct OnlinePage: Sendable {
    var games: [OnlineGame]
    /// `nil` : il n'y a plus rien de plus ancien.
    var next: OnlineCursor?
}

/// Les adresses interrogées, et seulement celles-là.
enum OnlineGamesRequest {
    static let userAgent = "ChessLab"

    /// Lichess : les parties du joueur, hors variantes (`perfType` ne nomme que les cadences classiques). Le serveur filtre
    /// la période (`since`), les cadences, le camp et l'adversaire ; `until` reprend plus loin pour la page suivante.
    static func lichess(username: String, query: OnlineQuery, until: Int64? = nil, now: Date = .now) -> URLRequest? {
        guard OnlineProvider.lichess.isValid(username: username) else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "lichess.org"
        components.path = "/api/games/user/\(username)"
        var perf: [String] = []
        let wanted = query.speeds.isEmpty ? Set(OnlineSpeed.allCases) : query.speeds
        if wanted.contains(.bullet) { perf += ["ultraBullet", "bullet"] }
        if wanted.contains(.blitz) { perf.append("blitz") }
        if wanted.contains(.rapid) { perf.append("rapid") }
        if wanted.contains(.classical) { perf += ["classical", "correspondence"] }
        var items = [
            URLQueryItem(name: "max", value: String(query.pageSize)),
            URLQueryItem(name: "perfType", value: perf.joined(separator: ",")),
            URLQueryItem(name: "opening", value: "true"),
            URLQueryItem(name: "clocks", value: "false"),
            URLQueryItem(name: "evals", value: "false"),
        ]
        let window = query.window(now: now)
        if let since = window.since {
            items.append(URLQueryItem(name: "since", value: String(Int64(since.timeIntervalSince1970 * 1000))))
        }
        // La fin de la fenêtre (dates précises) et la reprise d'une page plus ancienne : la plus ancienne des deux.
        let end = [until, window.until.map { Int64($0.timeIntervalSince1970 * 1000) - 1 }].compactMap { $0 }.min()
        if let end { items.append(URLQueryItem(name: "until", value: String(end))) }
        if let color = query.color { items.append(URLQueryItem(name: "color", value: color.rawValue)) }
        let opponent = query.trimmedOpponent
        if OnlineProvider.lichess.isValid(username: opponent) { items.append(URLQueryItem(name: "vs", value: opponent)) }
        components.queryItems = items
        return components.url.map { request($0, accept: "application/x-chess-pgn") }
    }

    static func lichess(username: String, count: Int) -> URLRequest? {
        var query = OnlineQuery(period: .all)
        query.pageSize = count
        return lichess(username: username, query: query)
    }

    /// Chess.com : la liste des mois où le joueur a joué.
    static func chessComArchives(username: String) -> URLRequest? {
        guard OnlineProvider.chessCom.isValid(username: username),
              let url = URL(string: "https://api.chess.com/pub/player/\(username.lowercased())/games/archives")
        else { return nil }
        return request(url, accept: "application/json")
    }

    /// Chess.com : les parties d'un mois, en PGN. N'accepte qu'une adresse de `api.chess.com` en https.
    static func chessComMonth(archiveURL: String) -> URLRequest? {
        guard let url = URL(string: archiveURL + "/pgn"), url.scheme == "https", url.host == "api.chess.com" else { return nil }
        return request(url, accept: "application/x-chess-pgn")
    }

    private static func request(_ url: URL, accept: String) -> URLRequest {
        var request = URLRequest(url: url, timeoutInterval: 25)
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        return request
    }

    /// Les mois de la réponse d'archives de Chess.com, du plus récent au plus ancien, sans ceux d'avant `since` ni d'après `until`
    /// (exclu : le mois du dernier jour compte).
    static func archiveMonths(fromJSON data: Data, since: Date? = nil, until: Date? = nil) -> [String] {
        struct Archives: Decodable { let archives: [String] }
        guard let decoded = try? JSONDecoder().decode(Archives.self, from: data) else { return [] }
        let months = decoded.archives.reversed().map { $0 }
        guard since != nil || until != nil else { return months }
        let calendar = Calendar(identifier: .gregorian)
        func key(_ date: Date) -> Int {
            let parts = calendar.dateComponents(in: TimeZone(identifier: "UTC")!, from: date)
            return (parts.year ?? 0) * 100 + (parts.month ?? 0)
        }
        let floorKey = since.map(key) ?? 0
        let ceilKey = until.map { key($0.addingTimeInterval(-1)) } ?? Int.max
        return months.filter { url in
            let parts = url.split(separator: "/").suffix(2).compactMap { Int($0) }
            guard parts.count == 2 else { return true }
            let month = parts[0] * 100 + parts[1]
            return month >= floorKey && month <= ceilKey
        }
    }

    /// Les derniers mois (compatibilité : les tests d'avant les critères).
    static func recentArchives(fromJSON data: Data, months: Int) -> [String] {
        Array(archiveMonths(fromJSON: data).prefix(months))
    }
}

enum OnlineGamesError: Error, Equatable {
    case invalidUsername
    case notFound
    case rateLimited
    case unreachable
    case noGames
}

/// Va chercher les parties. `fetch` est injectable : les tests rejouent des réponses écrites à la main, sans réseau.
struct OnlineGamesService: Sendable {
    typealias Fetch = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    let fetch: Fetch

    init(fetch: @escaping Fetch = OnlineGamesService.liveFetch) { self.fetch = fetch }

    static let liveFetch: Fetch = { request in
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw OnlineGamesError.unreachable }
        return (data, http)
    }

    /// Une page de parties, de la plus récente à la plus ancienne ; `cursor` reprend là où la page d'avant s'est arrêtée.
    /// `progress` (mois faits, mois à faire, parties trouvées) ne parle que pour Chess.com, qui se lit mois par mois.
    func page(
        provider: OnlineProvider, username: String, query: OnlineQuery, cursor: OnlineCursor? = nil,
        progress: (@Sendable (Int, Int, Int) -> Void)? = nil
    ) async throws -> OnlinePage {
        let name = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard provider.isValid(username: name) else { throw OnlineGamesError.invalidUsername }
        let page: OnlinePage
        switch provider {
        case .lichess: page = try await lichess(username: name, query: query, cursor: cursor)
        case .chessCom: page = try await chessCom(username: name, query: query, cursor: cursor, progress: progress)
        }
        if cursor == nil, page.games.isEmpty { throw OnlineGamesError.noGames }
        return page
    }

    /// La première page, sans critères (période complète) : l'ancien appel, gardé pour les tests.
    func games(provider: OnlineProvider, username: String, count: Int = 50) async throws -> [OnlineGame] {
        var query = OnlineQuery(period: .all)
        query.pageSize = count
        return Array(try await page(provider: provider, username: username, query: query).games.prefix(count))
    }

    private func lichess(username: String, query: OnlineQuery, cursor: OnlineCursor?) async throws -> OnlinePage {
        guard let request = OnlineGamesRequest.lichess(username: username, query: query, until: cursor?.until) else {
            throw OnlineGamesError.invalidUsername
        }
        let text = String(decoding: try await send(request), as: UTF8.self)
        let games = OnlineGameParser.games(fromPGN: text, username: username).filter { query.matches($0) }
        // Une page PLEINE — comptée sur ce que le serveur a RENDU, pas sur ce qu'il reste après nos écarts (parties sans coup,
        // variantes) : 100 reçues dont 8 écartées font toujours une page pleine (constaté sur Lance5500, 02/12/2026). Il y a sans
        // doute plus ancien, qu'on reprend à la date de la plus vieille partie reçue.
        let blocks = PGNSanitizer.splitIntoGames(text)
        var next: OnlineCursor?
        if blocks.count >= query.pageSize, let oldest = blocks.last.flatMap(OnlineGameParser.date(ofPGN:)) {
            next = OnlineCursor(until: Int64(oldest.timeIntervalSince1970 * 1000))
        }
        return OnlinePage(games: games, next: next)
    }

    private func chessCom(
        username: String, query: OnlineQuery, cursor: OnlineCursor?, progress: (@Sendable (Int, Int, Int) -> Void)?
    ) async throws -> OnlinePage {
        var months: [String]
        if let cursor {
            months = cursor.months
        } else {
            guard let request = OnlineGamesRequest.chessComArchives(username: username) else { throw OnlineGamesError.invalidUsername }
            let window = query.window()
            months = OnlineGamesRequest.archiveMonths(fromJSON: try await send(request), since: window.since, until: window.until)
        }
        let total = months.count
        var games: [OnlineGame] = []
        while !months.isEmpty, games.count < query.pageSize {
            try Task.checkCancellation()
            let month = months.removeFirst()
            progress?(total - months.count, total, games.count)
            guard let request = OnlineGamesRequest.chessComMonth(archiveURL: month) else { continue }
            let text = String(decoding: try await send(request), as: UTF8.self)
            games += OnlineGameParser.games(fromPGN: text, username: username).filter { query.matches($0) }
            progress?(total - months.count, total, games.count)
        }
        games.sort { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        return OnlinePage(games: games, next: months.isEmpty ? nil : OnlineCursor(months: months))
    }

    private func send(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await fetch(request)
            switch response.statusCode {
            case 200..<300: return data
            case 404, 410: throw OnlineGamesError.notFound
            case 429: throw OnlineGamesError.rateLimited
            default: throw OnlineGamesError.unreachable
            }
        } catch let error as OnlineGamesError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw OnlineGamesError.unreachable
        }
    }
}
