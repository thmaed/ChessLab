import Foundation

/// La boîte aux lettres des PARTIES (PGN) reçues par « Partager › ChessLab » (01/12/2026, demande d'un utilisateur :
/// envoyer une partie de Lichess ou de Chess.com vers ChessLab sans passer par un copier-coller).
///
/// Même principe que ``SharedImageInbox`` : l'extension de partage dépose le texte dans le conteneur de groupe, l'app
/// le trouve à son réveil, l'importe dans la bibliothèque et ouvre l'analyse. Compilé dans les DEUX cibles.
///
/// Un seul dépôt à la fois (un second remplace le premier, non lu) ; rien n'y reste plus de ``maximumAge``.
/// Aucune donnée ne sort de l'appareil : le conteneur de groupe est local.
/// Pendant Android : `SharedPgn` (filtres `ACTION_SEND` texte et `ACTION_VIEW` .pgn du manifeste).
enum SharedPGNInbox {
    /// Au-delà, le texte déposé est tenu pour oublié.
    static let maximumAge: TimeInterval = 24 * 60 * 60
    /// Une base entière de parties tient en quelques mégaoctets ; au-delà, ce n'est plus une partie qu'on partage.
    static let maximumBytes = 20 * 1024 * 1024

    private static let fileName = "partage-pgn"

    static var defaultDirectory: URL? { SharedImageInbox.defaultDirectory }

    private static func file(in directory: URL) -> URL {
        directory.appendingPathComponent(fileName, isDirectory: false)
    }

    /// Le texte ressemble-t-il à du PGN ? Des étiquettes « [Event "…"] », ou une suite de coups numérotée « 1. e4 ».
    /// Volontairement large : l'import, lui, vérifie chaque partie.
    static func looksLikePGN(_ text: String) -> Bool {
        if text.contains("[Event ") || text.contains("[White ") || text.contains("[Site ") { return true }
        return text.range(of: #"(^|\s)1\.\s*\S+"#, options: .regularExpression) != nil
    }

    // MARK: Écriture (extension)

    /// Dépose le texte reçu, en remplaçant celui qui attendait. `false` s'il est vide, trop gros ou illisible.
    @discardableResult
    static func deposit(_ text: String, in directory: URL? = defaultDirectory) -> Bool {
        guard let directory else { return false }
        let data = Data(text.utf8)
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, data.count <= maximumBytes else { return false }
        let destination = file(in: directory)
        let temporary = directory.appendingPathComponent("\(fileName).\(UUID().uuidString).tmp")
        do {
            try data.write(to: temporary, options: .atomic)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: temporary, to: destination)
            return true
        } catch {
            try? FileManager.default.removeItem(at: temporary)
            return false
        }
    }

    // MARK: Lecture (app)

    static func hasPending(in directory: URL? = defaultDirectory, now: Date = .now) -> Bool {
        guard let directory else { return false }
        let url = file(in: directory)
        guard let values = try? url.resourceValues(forKeys: [.contentModificationDateKey]),
              let modified = values.contentModificationDate else { return false }
        if now.timeIntervalSince(modified) > maximumAge {
            try? FileManager.default.removeItem(at: url)
            return false
        }
        return true
    }

    /// Lit puis vide, d'un seul geste : un partage ne se lit qu'une fois.
    static func take(in directory: URL? = defaultDirectory, now: Date = .now) -> String? {
        guard let directory, hasPending(in: directory, now: now) else { return nil }
        let url = file(in: directory)
        defer { try? FileManager.default.removeItem(at: url) }
        return (try? Data(contentsOf: url)).flatMap { String(data: $0, encoding: .utf8) }
    }
}
