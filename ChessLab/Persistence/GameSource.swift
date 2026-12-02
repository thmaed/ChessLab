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
        return (source, tags.filter { tag in !allCases.contains { $0.tag.lowercased() == tag.lowercased() } })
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
