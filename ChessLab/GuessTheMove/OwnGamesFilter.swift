import Foundation

/// Les filtres de « Vos parties » dans Coup de maître (02/12/2026) : la liste des parties importées n'en avait aucun. Source,
/// compte, résultat (vu du compte), cadence, famille d'ouverture et recherche libre. Pure : testable sans base.
/// Pendant Android : `OwnGamesFilter.kt`.
enum OwnSource: Hashable, CaseIterable {
    case lichess, chessCom, other
}

/// Ce qu'on sait d'une partie importée pour la filtrer — calculé UNE fois (les en-têtes du PGN se lisent, pas à chaque frappe).
struct OwnGameInfo: Equatable {
    var source: OwnSource
    var account: String?
    var outcome: OnlineOutcome?
    var speed: OnlineSpeed?
    var family: MasterGameLibrary.EcoFamily?
    /// Noms, ouverture et année, en minuscules : ce que la recherche parcourt.
    var haystack: String

    init(white: String?, black: String?, result: String?, tags: [String], pgn: String) {
        let headers = OnlineGameParser.tags(in: pgn)
        switch GameSource.split(tags).source {
        case .lichess?: source = .lichess
        case .chessCom?: source = .chessCom
        case nil: source = .other
        }
        account = GameSource.account(in: tags)
        outcome = account.flatMap {
            LibraryFolders.outcome(of: LibraryEntry(mode: "imported", tags: tags, result: result, white: white, black: black, playedAt: nil), account: $0)
        }
        speed = OnlineSpeed.of(timeControl: headers["TimeControl"])
        family = headers["ECO"]?.first.flatMap { MasterGameLibrary.EcoFamily(rawValue: String($0)) }
        let year = headers["Date"].map { String($0.prefix(4)) } ?? ""
        haystack = [white, black, headers["Opening"], headers["Event"], year].compactMap { $0 }.joined(separator: " ").lowercased()
    }
}

struct OwnGamesFilter: Equatable {
    var source: OwnSource?
    var account: String?
    var outcome: OnlineOutcome?
    var speed: OnlineSpeed?
    var family: MasterGameLibrary.EcoFamily?
    var query = ""

    /// Le même filtre avec la recherche libre d'en haut de l'écran.
    func with(query: String) -> OwnGamesFilter { var copy = self; copy.query = query; return copy }

    var isActive: Bool { source != nil || account != nil || outcome != nil || speed != nil || family != nil }

    func matches(_ info: OwnGameInfo) -> Bool {
        if let source, info.source != source { return false }
        if let account, info.account?.lowercased() != account.lowercased() { return false }
        if let outcome, info.outcome != outcome { return false }
        if let speed, info.speed != speed { return false }
        if let family, info.family != family { return false }
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        return needle.isEmpty || info.haystack.contains(needle)
    }

    /// Les comptes proposés : ceux du site choisi, ou tous. Les plus fournis d'abord.
    static func accounts(in infos: [OwnGameInfo], source: OwnSource?) -> [String] {
        var counts: [String: (name: String, count: Int)] = [:]
        for info in infos where source == nil || info.source == source {
            guard let name = info.account else { continue }
            counts[name.lowercased(), default: (name, 0)].count += 1
        }
        return counts.values.sorted { ($0.count, $1.name) > ($1.count, $0.name) }.map(\.name)
    }
}
