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

/// Le filtre posé sur la liste : cadence et résultat, chacun facultatif.
struct OnlineGameFilter: Equatable, Sendable {
    var speed: OnlineSpeed?
    var outcome: OnlineOutcome?

    func apply(to games: [OnlineGame]) -> [OnlineGame] {
        games.filter { (speed == nil || $0.speed == speed) && (outcome == nil || $0.outcome == outcome) }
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

/// Les adresses interrogées, et seulement celles-là.
enum OnlineGamesRequest {
    static let userAgent = "ChessLab"

    /// Lichess : les N dernières parties, hors variantes (`perfType` ne nomme que les cadences classiques).
    static func lichess(username: String, count: Int) -> URLRequest? {
        guard OnlineProvider.lichess.isValid(username: username) else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "lichess.org"
        components.path = "/api/games/user/\(username)"
        components.queryItems = [
            URLQueryItem(name: "max", value: String(count)),
            URLQueryItem(name: "perfType", value: "ultraBullet,bullet,blitz,rapid,classical,correspondence"),
            URLQueryItem(name: "opening", value: "true"),
            URLQueryItem(name: "clocks", value: "false"),
            URLQueryItem(name: "evals", value: "false"),
        ]
        return components.url.map { request($0, accept: "application/x-chess-pgn") }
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

    /// Les derniers mois de la réponse d'archives de Chess.com (la liste est du plus ancien au plus récent).
    static func recentArchives(fromJSON data: Data, months: Int) -> [String] {
        struct Archives: Decodable { let archives: [String] }
        guard let decoded = try? JSONDecoder().decode(Archives.self, from: data) else { return [] }
        return Array(decoded.archives.suffix(months).reversed())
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

    /// Combien de mois de Chess.com on remonte, au plus, pour trouver `count` parties.
    static let maximumMonths = 4

    init(fetch: @escaping Fetch = OnlineGamesService.liveFetch) { self.fetch = fetch }

    static let liveFetch: Fetch = { request in
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw OnlineGamesError.unreachable }
        return (data, http)
    }

    func games(provider: OnlineProvider, username: String, count: Int = 50) async throws -> [OnlineGame] {
        let name = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard provider.isValid(username: name) else { throw OnlineGamesError.invalidUsername }
        let games: [OnlineGame]
        switch provider {
        case .lichess: games = try await lichess(username: name, count: count)
        case .chessCom: games = try await chessCom(username: name, count: count)
        }
        guard !games.isEmpty else { throw OnlineGamesError.noGames }
        return Array(games.prefix(count))
    }

    private func lichess(username: String, count: Int) async throws -> [OnlineGame] {
        guard let request = OnlineGamesRequest.lichess(username: username, count: count) else { throw OnlineGamesError.invalidUsername }
        let data = try await send(request)
        return OnlineGameParser.games(fromPGN: String(decoding: data, as: UTF8.self), username: username)
    }

    private func chessCom(username: String, count: Int) async throws -> [OnlineGame] {
        guard let archivesRequest = OnlineGamesRequest.chessComArchives(username: username) else { throw OnlineGamesError.invalidUsername }
        let months = OnlineGamesRequest.recentArchives(fromJSON: try await send(archivesRequest), months: Self.maximumMonths)
        var games: [OnlineGame] = []
        for month in months {
            guard let request = OnlineGamesRequest.chessComMonth(archiveURL: month) else { continue }
            let text = String(decoding: try await send(request), as: UTF8.self)
            games += OnlineGameParser.games(fromPGN: text, username: username)
            if games.count >= count { break }
        }
        return games.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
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
