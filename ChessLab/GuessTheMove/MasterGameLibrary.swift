import Foundation

/// Le recueil de parties de maîtres livré avec l'app (`master_games.pgn`, construit par
/// `tools/master-games/build_collection.py` depuis des sources du domaine public — voir le README de ce dossier).
///
/// Seuls les EN-TÊTES sont lus au chargement : quelques centaines de parties s'explorent sans rejouer un seul
/// coup ; la ligne d'une partie ne se rejoue qu'une fois choisie (``GuessTheMove/Line``). Pendant Android :
/// `MasterGameLibrary.kt`.
struct MasterGame: Identifiable, Hashable {
    /// Rang dans le fichier : stable d'une ouverture à l'autre, le fichier étant figé dans l'app.
    let id: Int
    let white: String
    let black: String
    let event: String?
    let site: String?
    let year: Int?
    let result: String?
    let eco: String?
    let opening: String?
    /// Identifiant d'une partie CÉLÈBRE (« immortal », « opera »…), traduit par ``MasterGameLibrary/nicknameKey(_:)``.
    let nickname: String?
    /// Partie célèbre SANS surnom traduit (liste de Wikipédia, en-tête `[Famous "1"]`).
    var famous: Bool = false
    /// La position de la vignette (12e coup), calculée par le script de construction.
    var thumbFEN: String?
    let plyCount: Int
    let pgn: String

    /// Partie célèbre, avec ou sans surnom.
    var isFamous: Bool { nickname != nil || famous }

    /// Nombre de coups (pas de demi-coups).
    var moveCount: Int { (plyCount + 1) / 2 }
    var ecoFamily: MasterGameLibrary.EcoFamily? { eco?.first.flatMap { MasterGameLibrary.EcoFamily(rawValue: String($0)) } }
    var era: MasterGameLibrary.Era? { year.map(MasterGameLibrary.Era.init(year:)) }
}

enum MasterGameLibrary {

    /// Les grandes familles de la classification ECO.
    enum EcoFamily: String, CaseIterable, Identifiable {
        case a = "A", b = "B", c = "C", d = "D", e = "E"
        var id: String { rawValue }
    }

    /// Trois époques : avant 1900, 1900–1945, après 1945 (archives jusqu'en 1989, puis les parties mythiques
    /// relevées dans Wikipédia jusqu'en 2016).
    enum Era: String, CaseIterable, Identifiable {
        /// `contemporary` depuis le 28/11/2026 : les parties d'élite depuis 2020 rangeaient Gukesh avec Petrosian.
        case romantic, classical, modern, contemporary
        var id: String { rawValue }

        init(year: Int) {
            switch year {
            case ..<1900: self = .romantic
            case ..<1946: self = .classical
            case ..<2000: self = .modern
            default: self = .contemporary
            }
        }
    }

    /// Un joueur du recueil, avec ses parties.
    struct Player: Identifiable, Hashable {
        /// Le nom tel que l'écrivent les sources (« Rubinstein, Akiba »).
        let name: String
        let gameCount: Int
        let firstYear: Int?
        let lastYear: Int?
        /// L'année MÉDIANE de ses parties : elle range un joueur dans sa période. La première partie ne suffit
        /// pas — Lasker (1889) aurait été rangé « avant 1900 », l'essentiel de sa carrière étant après.
        var medianYear: Int?
        var id: String { name }
        var displayName: String { MasterGameLibrary.displayName(name) }
        var era: Era? { medianYear.map(Era.init(year:)) }
    }

    /// Le recueil, lu une fois. Vide si le fichier manque : l'écran le dit plutôt que de planter.
    static let games: [MasterGame] = {
        guard let url = Bundle.main.url(forResource: "master_games", withExtension: "pgn"),
              let text = try? String(contentsOf: url, encoding: .utf8)
        else { return [] }
        return parse(text)
    }()

    /// Découpe un fichier PGN en parties et lit leurs en-têtes.
    static func parse(_ text: String) -> [MasterGame] {
        var games: [MasterGame] = []
        for (index, chunk) in split(text).enumerated() {
            let headers = headers(of: chunk)
            // Les jetons de coups, numéros et résultat retirés : pas besoin de rejouer pour compter.
            let plies = PGNLoader.movetext(of: chunk).count
            games.append(MasterGame(
                id: index,
                white: headers["White"] ?? "?",
                black: headers["Black"] ?? "?",
                event: headers["Event"],
                site: headers["Site"],
                year: headers["Date"].flatMap { Int($0.prefix(4)) },
                result: headers["Result"],
                eco: headers["ECO"],
                opening: headers["Opening"],
                nickname: headers["Nickname"],
                famous: headers["Famous"] != nil,
                thumbFEN: headers["Thumb"],
                plyCount: plies,
                pgn: chunk
            ))
        }
        return games
    }

    /// Les parties d'un fichier : chacune commence par une ligne d'en-tête qui suit une ligne de coups.
    static func split(_ text: String) -> [String] {
        var chunks: [String] = []
        var current: [Substring] = []
        var inMoves = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("[") {
                if inMoves, !current.isEmpty {
                    chunks.append(current.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
                    current = []
                }
                inMoves = false
            } else if !trimmed.isEmpty {
                inMoves = true
            }
            current.append(line)
        }
        let last = current.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !last.isEmpty { chunks.append(last) }
        return chunks.filter { $0.contains("[") }
    }

    static func headers(of pgn: String) -> [String: String] {
        var out: [String: String] = [:]
        for line in pgn.split(separator: "\n") where line.hasPrefix("[") {
            guard let space = line.firstIndex(of: " "),
                  let open = line.firstIndex(of: "\""), let close = line.lastIndex(of: "\""), open < close
            else { continue }
            let key = String(line[line.index(after: line.startIndex)..<space])
            out[key] = String(line[line.index(after: open)..<close])
        }
        return out
    }

    /// Les joueurs qui ont au moins `minimumGames` parties dans le recueil, les plus présents d'abord — ce sont
    /// les grands maîtres pour qui le recueil a été composé (leurs adversaires n'y figurent qu'une ou deux fois).
    static func players(in games: [MasterGame], minimumGames: Int = 8) -> [Player] {
        var counts: [String: (count: Int, years: [Int])] = [:]
        for game in games {
            for name in [game.white, game.black] {
                var entry = counts[name] ?? (0, [])
                entry.count += 1
                if let year = game.year { entry.years.append(year) }
                counts[name] = entry
            }
        }
        return counts
            // Un joueur a un nom (« Nom, Prénom ») : « NN » ou « ? » n'est pas un maître du recueil.
            .filter { $0.value.count >= minimumGames && $0.key.contains(",") }
            .map { name, entry in
                let years = entry.years.sorted()
                return Player(name: name, gameCount: entry.count, firstYear: years.first, lastYear: years.last,
                              medianYear: years.isEmpty ? nil : years[years.count / 2])
            }
            // Par ordre ALPHABÉTIQUE du nom de famille (28/11/2026) : l'ordre chronologique avait un sens, mais
            // il ne se voyait pas et la rangée paraissait aléatoire.
            .sorted {
                surname($0.name).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                    < surname($1.name).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            }
    }

    /// La partie « à la une » du jour : une partie célèbre, la même toute la journée, une autre le lendemain.
    static func featured(in games: [MasterGame], on date: Date = Date(), calendar: Calendar = .current) -> MasterGame? {
        let famous = games.filter(\.isFamous)
        guard !famous.isEmpty else { return nil }
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return famous[day % famous.count]
    }

    /// Le prénom seul (« Rubinstein, Akiba » → « Akiba »), vide sans virgule.
    static func givenName(_ name: String) -> String {
        let parts = name.split(separator: ",", maxSplits: 1)
        return parts.count == 2 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
    }

    /// Initiales pour un médaillon (« Rubinstein, Akiba » → « AR »).
    static func initials(_ name: String) -> String {
        let first = givenName(name).first.map(String.init) ?? ""
        let last = surname(name).first.map(String.init) ?? ""
        return (first + last).uppercased()
    }

    /// « Rubinstein, Akiba » → « Akiba Rubinstein ». Un nom sans virgule reste tel quel.
    static func displayName(_ name: String) -> String {
        let parts = name.split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, !parts[1].isEmpty else { return name }
        return "\(parts[1]) \(parts[0])"
    }

    /// Le nom de famille seul, pour les titres courts (« Rotlewi – Rubinstein »).
    static func surname(_ name: String) -> String {
        String(name.split(separator: ",", maxSplits: 1).first ?? Substring(name)).trimmingCharacters(in: .whitespaces)
    }

    /// Les filtres de l'explorateur. Tous combinés (ET) ; `nil` = pas de filtre.
    struct Filter: Equatable {
        var query = ""
        var player: String?
        var era: Era?
        var family: EcoFamily?
        /// « 1-0 », « 0-1 » ou « 1/2-1/2 ».
        var result: String?
        var famousOnly = false
        /// Les miniatures : 25 coups au plus.
        var miniaturesOnly = false

        static let miniatureMaxMoves = 25

        var isEmpty: Bool { self == Filter() }

        func matches(_ game: MasterGame) -> Bool {
            if let player, game.white != player, game.black != player { return false }
            if let era, game.era != era { return false }
            if let family, game.ecoFamily != family { return false }
            if let result, game.result != result { return false }
            if famousOnly, !game.isFamous { return false }
            if miniaturesOnly, game.moveCount > Self.miniatureMaxMoves { return false }
            let needle = query.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            if !needle.isEmpty {
                let haystack = [game.white, game.black, game.event ?? "", game.site ?? "", game.opening ?? "",
                                game.eco ?? "", game.year.map(String.init) ?? ""]
                    .joined(separator: " ")
                    .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
                if !needle.split(separator: " ").allSatisfy({ haystack.contains($0) }) { return false }
            }
            return true
        }
    }
}
