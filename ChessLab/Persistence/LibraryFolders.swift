import Foundation

/// Les DOSSIERS de la bibliothèque (02/12/2026) : au lieu d'une liste unique, on entre par l'origine des parties — Chess.com,
/// Lichess, l'ordinateur, deux joueurs, les fichiers — puis, pour un site, par COMPTE (le pseudo avec lequel on a joué).
/// Rien n'est stocké : un dossier est un tri des parties d'après leurs étiquettes de source et de compte (``GameSource``).
/// Pure : testable sans base. Pendant Android : `LibraryFolders.kt`.
enum LibraryScope: Hashable {
    case all
    case mode(String)
    /// Importées sans site connu : un fichier PGN, un collage, une base.
    case files
    /// Le hub d'un site : ses comptes (ou directement ses parties s'il n'y en a qu'un).
    case source(GameSource)
    /// Toutes les parties d'un site, comptes confondus.
    case sourceGames(GameSource)
    case account(GameSource, String)

    /// La partie appartient-elle à ce dossier ?
    func contains(_ entry: LibraryEntry) -> Bool {
        let split = GameSource.split(entry.tags)
        switch self {
        case .all: return true
        case .mode(let raw): return entry.mode == raw && split.source == nil
        case .files: return entry.mode == GameRecordMode.imported.rawValue && split.source == nil
        case .source(let source), .sourceGames(let source): return split.source == source
        case .account(let source, let name):
            return split.source == source && GameSource.account(in: entry.tags)?.lowercased() == name.lowercased()
        }
    }
}

/// Ce que la bibliothèque sait d'une partie pour la ranger : pas le PGN, rien de lourd.
struct LibraryEntry: Equatable {
    var mode: String
    var tags: [String]
    var result: String?
    var white: String?
    var black: String?
    var playedAt: Date?
}

struct LibraryFolder: Identifiable, Equatable {
    let scope: LibraryScope
    var count = 0
    var lastPlayed: Date?
    var wins = 0
    var draws = 0
    var losses = 0
    var id: LibraryScope { scope }
}

enum LibraryFolders {
    /// Le résultat vu du COMPTE : gagnée, nulle, perdue ; `nil` si la partie est sans résultat ou si le compte n'y joue pas.
    static func outcome(of entry: LibraryEntry, account: String) -> OnlineOutcome? {
        let name = account.lowercased()
        let isWhite = entry.white?.lowercased() == name
        guard isWhite || entry.black?.lowercased() == name else { return nil }
        switch entry.result {
        case "1-0": return isWhite ? .win : .loss
        case "0-1": return isWhite ? .loss : .win
        case "1/2-1/2": return .draw
        default: return nil
        }
    }

    private static func summarise(_ scope: LibraryScope, _ entries: [LibraryEntry], account: String? = nil) -> LibraryFolder {
        var folder = LibraryFolder(scope: scope)
        for entry in entries {
            folder.count += 1
            if let date = entry.playedAt, date > (folder.lastPlayed ?? .distantPast) { folder.lastPlayed = date }
            if let account, let outcome = outcome(of: entry, account: account) {
                switch outcome {
                case .win: folder.wins += 1
                case .draw: folder.draws += 1
                case .loss: folder.losses += 1
                }
            }
        }
        return folder
    }

    /// Les dossiers de la racine : les sites d'abord, puis l'ordinateur, deux joueurs, les fichiers. Les vides n'y sont pas.
    static func roots(_ entries: [LibraryEntry]) -> [LibraryFolder] {
        func folder(_ scope: LibraryScope) -> LibraryFolder? {
            let inside = entries.filter(scope.contains)
            return inside.isEmpty ? nil : summarise(scope, inside)
        }
        // Le site où l'on a le plus de parties d'abord.
        let sites = GameSource.allCases.compactMap { folder(.source($0)) }.sorted { $0.count > $1.count }
        let others = [LibraryScope.mode(GameRecordMode.vsEngine.rawValue), .mode(GameRecordMode.twoHuman.rawValue), .files].compactMap(folder)
        return sites + others
    }

    /// Les comptes d'un site, le plus fourni d'abord. Les parties sans compte connu forment un dernier dossier à part (`nil`).
    static func accounts(_ entries: [LibraryEntry], source: GameSource) -> (folders: [LibraryFolder], withoutAccount: Int) {
        let mine = entries.filter { GameSource.split($0.tags).source == source }
        var groups: [String: [LibraryEntry]] = [:]
        var display: [String: String] = [:]
        var orphans = 0
        for entry in mine {
            guard let name = GameSource.account(in: entry.tags) else { orphans += 1; continue }
            groups[name.lowercased(), default: []].append(entry)
            display[name.lowercased()] = name
        }
        let folders = groups.map { key, inside in summarise(.account(source, display[key] ?? key), inside, account: display[key] ?? key) }
            .sorted { ($0.count, $1.scope.title) > ($1.count, $0.scope.title) }
        return (folders, orphans)
    }

    /// L'adversaire d'une partie vue du compte : l'autre joueur.
    static func opponent(of entry: LibraryEntry, account: String) -> String? {
        let name = account.lowercased()
        if entry.white?.lowercased() == name { return entry.black }
        if entry.black?.lowercased() == name { return entry.white }
        return nil
    }
}

extension LibraryScope {
    /// Un nom pour tri et pour un titre simple ; l'écran, lui, le localise.
    var title: String {
        switch self {
        case .all: "Toutes les parties"
        case .mode(let raw): raw == GameRecordMode.vsEngine.rawValue ? "Ordinateur" : "Deux joueurs"
        case .files: "Fichiers et collages"
        case .source(let source), .sourceGames(let source): source.tag
        case .account(_, let name): name
        }
    }
}

extension LibraryEntry {
    init(_ record: GameRecord) {
        self.init(mode: record.modeRaw ?? GameRecordMode.vsEngine.rawValue, tags: record.tags, result: record.resultRaw,
                  white: record.whiteName, black: record.blackName, playedAt: record.playedAt)
    }
}
