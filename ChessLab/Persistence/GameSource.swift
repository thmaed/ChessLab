import Foundation
import SwiftData

/// D'où vient une partie importée (02/12/2026, retour d'un utilisateur : tout s'importait « mélangé » dans la
/// bibliothèque). La source se lit dans les en-têtes du PGN — Lichess met son adresse dans `Site`, Chess.com écrit
/// « Chess.com » et ajoute un `Link` — et se range comme une ÉTIQUETTE ordinaire : le filtre par étiquette, la recherche
/// et l'affichage des lignes la reprennent sans rien de nouveau dans le modèle (donc sans migration CloudKit).
/// Pendant Android : `GameSource.kt`.
enum GameSource: String, CaseIterable, Identifiable, Sendable {
    case lichess = "Lichess"
    case chessCom = "Chess.com"

    var id: String { rawValue }
    /// L'étiquette posée sur la partie : le nom du site, tel quel (jamais traduit).
    var tag: String { rawValue }

    /// La source d'après les en-têtes d'un PGN ; `nil` : un fichier, un collage, une photo — on ne sait pas.
    static func of(pgn: String) -> GameSource? {
        let tags = OnlineGameParser.tags(in: pgn)
        let site = (tags["Site"] ?? "").lowercased()
        if site.contains("lichess.org") { return .lichess }
        if site.contains("chess.com") || (tags["Link"] ?? "").lowercased().contains("chess.com")
            || (tags["ECOUrl"] ?? "").lowercased().contains("chess.com") { return .chessCom }
        return nil
    }

    /// La source portée par les étiquettes d'une partie, et les étiquettes qui restent (celles que l'utilisateur a posées).
    static func split(_ tags: [String]) -> (source: GameSource?, others: [String]) {
        let source = allCases.first { candidate in tags.contains { $0.lowercased() == candidate.tag.lowercased() } }
        return (source, tags.filter { tag in !tag.hasPrefix(accountPrefix) && !allCases.contains { $0.tag.lowercased() == tag.lowercased() } })
    }

    // MARK: Le compte d'où vient la partie (02/12/2026)

    /// Le COMPTE d'où l'on a importé (« madfly7 ») se range aussi en étiquette, précédée d'un « @ » : c'est ce qui fait les
    /// dossiers de la bibliothèque (Chess.com › madfly7). Comme la source, il se cache des étiquettes qu'on édite.
    static let accountPrefix = "@"

    static func accountTag(_ name: String) -> String { accountPrefix + name }

    /// Le compte porté par les étiquettes, sans son « @ » ; `nil` : on ne sait pas.
    static func account(in tags: [String]) -> String? {
        tags.first { $0.hasPrefix(accountPrefix) && $0.count > 1 }.map { String($0.dropFirst()) }
    }

    /// Ce que l'app pose elle-même et qu'une édition d'étiquettes ne doit jamais perdre : la source et le compte.
    static func managedTags(of tags: [String]) -> [String] {
        tags.filter { tag in tag.hasPrefix(accountPrefix) || allCases.contains { $0.tag.lowercased() == tag.lowercased() } }
    }

    /// Le compte d'une partie : celui qu'on a donné (l'import en ligne), sinon un pseudo déjà retenu qui joue cette partie.
    /// Rend le nom TEL QU'ÉCRIT dans le PGN (la casse de l'en-tête).
    static func accountName(white: String?, black: String?, preferred: String?, knownNames: [String]) -> String? {
        let candidates = ([preferred].compactMap { $0 } + knownNames).map { $0.lowercased() }.filter { !$0.isEmpty }
        for candidate in candidates {
            if white?.lowercased() == candidate { return white }
            if black?.lowercased() == candidate { return black }
        }
        return nil
    }

    /// Les étiquettes automatiques d'une partie importée : sa source, et son compte quand on le connaît.
    static func autoTags(pgn: String, account: String? = nil, knownNames: [String] = []) -> [String] {
        guard let source = of(pgn: pgn) else { return [] }
        let tags = OnlineGameParser.tags(in: pgn)
        var result = [source.tag]
        if let name = accountName(white: tags["White"], black: tags["Black"], preferred: account, knownNames: knownNames) {
            result.append(accountTag(name))
        }
        return result
    }

    private static let accountBackfillKey = "library.accountBackfill.v1"

    /// Une fois : les parties déjà importées reçoivent leur compte. D'abord d'après les pseudos retenus ; puis, faute de mieux,
    /// d'après le joueur qui revient dans le plus de parties de la même source (le titulaire du compte est dans toutes les siennes).
    @MainActor
    static func backfillAccounts(in context: ModelContext, knownNames: [String] = PlayerIdentity.names(), defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: accountBackfillKey) else { return }
        let imported = GameRecordMode.imported.rawValue
        let records = (try? context.fetch(FetchDescriptor<GameRecord>(predicate: #Predicate { $0.modeRaw == imported }))) ?? []
        var pending: [(record: GameRecord, source: GameSource, white: String?, black: String?)] = []
        var changed = false
        for record in records {
            let tags = record.tags
            guard let source = split(tags).source, account(in: tags) == nil, let pgn = record.pgn else { continue }
            let headers = OnlineGameParser.tags(in: pgn)
            if let name = accountName(white: headers["White"], black: headers["Black"], preferred: nil, knownNames: knownNames) {
                record.tags = tags + [accountTag(name)]
                changed = true
            } else {
                pending.append((record, source, headers["White"], headers["Black"]))
            }
        }
        var counts: [GameSource: [String: Int]] = [:]
        for item in pending {
            for name in [item.white, item.black].compactMap({ $0?.lowercased() }) { counts[item.source, default: [:]][name, default: 0] += 1 }
        }
        for item in pending {
            let table = counts[item.source] ?? [:]
            let w = item.white.map { table[$0.lowercased()] ?? 0 } ?? 0
            let b = item.black.map { table[$0.lowercased()] ?? 0 } ?? 0
            guard max(w, b) >= 2, w != b, let name = w > b ? item.white : item.black else { continue }
            item.record.tags = item.record.tags + [accountTag(name)]
            changed = true
        }
        if changed { PersistenceLog.save(context) }
        defaults.set(true, forKey: accountBackfillKey)
    }

    /// Cette partie porte-t-elle déjà une étiquette de source ?
    static func isTagged(_ tags: [String]) -> Bool {
        tags.contains { tag in allCases.contains { $0.tag.lowercased() == tag.lowercased() } }
    }

    private static let backfillKey = "library.sourceBackfill.v1"

    /// Une fois : les parties importées AVANT cette étiquette (l'import Chess.com du premier jour, un fichier collé…)
    /// reçoivent la leur, d'après leur PGN. Ne touche que les parties importées qui n'en ont pas ; rien ne se perd.
    @MainActor
    static func backfill(in context: ModelContext, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: backfillKey) else { return }
        let imported = GameRecordMode.imported.rawValue
        let records = (try? context.fetch(FetchDescriptor<GameRecord>(predicate: #Predicate { $0.modeRaw == imported }))) ?? []
        var changed = false
        for record in records where !isTagged(record.tags) {
            guard let pgn = record.pgn, let source = of(pgn: pgn) else { continue }
            record.tags = record.tags + [source.tag]
            changed = true
        }
        if changed { PersistenceLog.save(context) }
        defaults.set(true, forKey: backfillKey)
    }
}
