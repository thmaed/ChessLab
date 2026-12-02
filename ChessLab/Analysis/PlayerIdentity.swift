import ChessKit
import Foundation

/// Qui êtes-vous dans une partie IMPORTÉE ? (01/12/2026, demande d'un utilisateur : des exercices tirés de ses erreurs
/// aussi pour les parties venues de Chess.com ou Lichess.) Pour une partie contre l'ordinateur, l'app le sait ; pour un
/// PGN importé, elle ne le sait pas — elle le demande une fois, ou le reconnaît à votre pseudo.
///
/// Rien ne quitte l'appareil : pseudos et choix vivent dans les réglages locaux (ils ne suivent pas iCloud).
/// Pendant Android : `PlayerIdentity` (`PlayerIdentity.kt`).
enum PlayerIdentity {
    /// Votre réponse pour UNE partie.
    enum Choice: String { case white = "w", black = "b", neither = "-" }

    static let namesKey = "playerIdentity.names"
    static let choicesKey = "playerIdentity.choices"
    private static let retained = 400

    static func normalized(_ name: String?) -> String {
        (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Les pseudos retenus (Chess.com, Lichess…), tels qu'on les a saisis.
    static func names(defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: namesKey) ?? []
    }

    static func addName(_ name: String, defaults: UserDefaults = .standard) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !names(defaults: defaults).contains(where: { normalized($0) == normalized(trimmed) }) else { return }
        defaults.set(names(defaults: defaults) + [trimmed], forKey: namesKey)
    }

    static func removeName(_ name: String, defaults: UserDefaults = .standard) {
        defaults.set(names(defaults: defaults).filter { normalized($0) != normalized(name) }, forKey: namesKey)
    }

    /// Le camp, d'après les pseudos retenus : celui dont le nom correspond — jamais si les deux ou aucun.
    static func color(white: String?, black: String?, knownNames: [String]) -> Piece.Color? {
        let known = Set(knownNames.map { normalized($0) }.filter { !$0.isEmpty })
        let isWhite = known.contains(normalized(white)), isBlack = known.contains(normalized(black))
        if isWhite == isBlack { return nil }
        return isWhite ? .white : .black
    }

    // MARK: Le choix, par partie

    static func choice(forKey key: String, defaults: UserDefaults = .standard) -> Choice? {
        (defaults.dictionary(forKey: choicesKey) as? [String: String])?[key].flatMap(Choice.init(rawValue:))
    }

    static func remember(_ choice: Choice, forKey key: String, defaults: UserDefaults = .standard) {
        var all = (defaults.dictionary(forKey: choicesKey) as? [String: String]) ?? [:]
        all[key] = choice.rawValue
        // Au-delà, les plus anciens s'oublient (l'ordre d'un dictionnaire ne dit rien : on coupe au hasard, sans conséquence —
        // la question serait reposée une fois).
        if all.count > retained { all = Dictionary(uniqueKeysWithValues: all.prefix(retained).map { ($0.key, $0.value) }) }
        defaults.set(all, forKey: choicesKey)
    }

    /// Le camp de l'utilisateur dans une partie importée : sa réponse, sinon son pseudo, sinon on ne sait pas.
    static func userColor(key: String, white: String?, black: String?, defaults: UserDefaults = .standard) -> Piece.Color? {
        switch choice(forKey: key, defaults: defaults) {
        case .white: return .white
        case .black: return .black
        case .neither: return nil
        case nil: return color(white: white, black: black, knownNames: names(defaults: defaults))
        }
    }
}
