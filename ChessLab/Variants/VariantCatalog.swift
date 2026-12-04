import SwiftUI

/// Les douze variantes vues d'un seul bloc — de quoi dessiner le hub et l'en-tête des écrans de partie sans savoir
/// QUEL type les porte (``FairyVariant``, ``EngineLegalityVariant``, ``StolenMoveVariant``, ``DuckChessVariant``, ou
/// Chess960, qui n'en a pas). Chaque type garde sa mécanique de jeu ; ceci ne rassemble que ce qui se VOIT.
///
/// Prototype du 04/12/2026 (refonte du hub Variantes) — pendant Android : à porter après validation.
enum VariantFamily: CaseIterable {
    /// Même jeu, autre point de départ.
    case start
    /// Même jeu, autre façon de gagner.
    case win
    /// Autres règles pour les coups.
    case moves

    var title: LocalizedStringKey {
        switch self {
        case .start: "Autres départs"
        case .win: "Autres façons de gagner"
        case .moves: "Autres règles de jeu"
        }
    }
}

struct VariantEntry: Identifiable {
    enum Route {
        case chess960
        case fairy(FairyVariant)
        case engine(EngineLegalityVariant)
        case stolenMove
        case duck
    }

    let id: String
    let title: String
    let shortTitle: String
    let tagline: String
    let shortTagline: String
    let rules: String
    let icon: String
    let customGlyph: ModeGlyph?
    let tint: Color
    /// La position de départ DESSINÉE sur la tuile — pour Chess960, un exemple.
    let fen: String
    let family: VariantFamily
    let route: Route

    /// Dans l'ordre où le hub les montre.
    static var all: [VariantEntry] {
        var list: [VariantEntry] = []
        list.append(VariantEntry(
            id: "chess960", title: "Chess960", shortTitle: "Chess960",
            tagline: LocalizationController.string("960 départs, zéro théorie"),
            shortTagline: LocalizationController.string("Zéro théorie"),
            rules: LocalizationController.string("Les pièces du fond sont mélangées, identiquement des deux côtés. La théorie d'ouverture ne sert plus à rien : il faut jouer."),
            icon: "die.face.5.fill", customGlyph: nil, tint: Theme.violet,
            fen: "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1",
            family: .start, route: .chess960))
        for v in FairyVariant.all {
            list.append(VariantEntry(
                id: v.id, title: v.displayName, shortTitle: v.shortName, tagline: v.shortTagline,
                shortTagline: v.shortTagline, rules: v.rules, icon: v.icon, customGlyph: nil, tint: v.tint,
                fen: v.startFEN, family: v.id == FairyVariant.horde.id ? .start : .win, route: .fairy(v)))
        }
        for v in EngineLegalityVariant.hubOrdered {
            let family: VariantFamily = (v.id == EngineLegalityVariant.crazyhouse.id) ? .moves : .win
            list.append(VariantEntry(
                id: v.id, title: v.displayName, shortTitle: v.shortName, tagline: v.shortTagline,
                shortTagline: v.shortTagline, rules: v.rules, icon: v.icon, customGlyph: nil, tint: v.tint,
                fen: v.startFEN, family: family, route: .engine(v)))
        }
        let stolen = StolenMoveVariant.shared
        list.append(VariantEntry(
            id: stolen.id, title: stolen.displayName, shortTitle: stolen.shortName, tagline: stolen.shortTagline,
            shortTagline: stolen.shortTagline, rules: stolen.rules, icon: stolen.icon, customGlyph: nil,
            tint: stolen.tint, fen: stolen.startFEN, family: .moves, route: .stolenMove))
        let duck = DuckChessVariant.shared
        list.append(VariantEntry(
            id: duck.id, title: duck.displayName, shortTitle: duck.shortName, tagline: duck.shortTagline,
            shortTagline: duck.shortTagline, rules: duck.rules, icon: duck.icon, customGlyph: .duck,
            tint: duck.tint, fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
            family: .moves, route: .duck))
        for v in EngineLegalityVariant.hubTrailing {
            list.append(VariantEntry(
                id: v.id, title: v.displayName, shortTitle: v.shortName, tagline: v.shortTagline,
                shortTagline: v.shortTagline, rules: v.rules, icon: v.icon, customGlyph: nil, tint: v.tint,
                fen: v.startFEN, family: .start, route: .engine(v)))
        }
        return list
    }

    static func entry(id: String) -> VariantEntry? { all.first { $0.id == id } }
}

/// La dernière variante OUVERTE : le hub la remet en avant (« Reprendre »).
enum VariantsMemory {
    private static let key = "variants.lastOpenedID"

    static var lastOpenedID: String? {
        get { UserDefaults.standard.string(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }
}
