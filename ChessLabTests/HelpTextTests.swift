import Foundation
import Testing
@testable import ChessLab

/// Le découpage des textes de l'Aide en intertitres (29/11/2026). Même règle sur Android (`HelpTextTest`).
@MainActor
struct HelpTextTests {
    @Test("Une première ligne en capitales devient un intertitre ; le reste du texte reste tel quel")
    func headingsAreSplit() {
        let text = "Rejouez une partie.\n\nCHOISIR UNE PARTIE\nPlus de 1 100 parties.\nDeux lignes.\n\nLES CINQ MARCHES\n1. Les cases\n2. Les lignes"
        #expect(HelpText.sections(text) == [
            .init(heading: nil, body: "Rejouez une partie."),
            .init(heading: "CHOISIR UNE PARTIE", body: "Plus de 1 100 parties.\nDeux lignes."),
            .init(heading: "LES CINQ MARCHES", body: "1. Les cases\n2. Les lignes"),
        ])
    }

    @Test("Ni une ligne seule, ni des puces, ni une ligne en minuscules ne sont des intertitres")
    func noFalseHeadings() {
        #expect(HelpText.sections("FIN") == [.init(heading: nil, body: "FIN")], "un paragraphe d'une seule ligne")
        #expect(HelpText.sections("• Voix : dictez.\n• À l'aveugle.").allSatisfy { $0.heading == nil })
        #expect(HelpText.sections("1 – 0\nsuite").allSatisfy { $0.heading == nil }, "pas de lettre")
    }

    @Test("Les textes raccourcis gardent leurs intertitres dans les cinq langues")
    func translatedBodiesKeepTheirHeadings() throws {
        let key = "AJOUTER LE VÔTRE\nDans Ouvertures, touchez « + » : collez un PGN ou ouvrez un fichier .pgn. Les variantes sont conservées : vous obtenez l'arbre complet. Indiquez le camp étudié. Vos annotations suivent : ? et ?? deviennent des pièges, ?! des imprécisions, et vos commentaires s'affichent sous le plateau.\n\nLE PARTAGER\n« … » à droite du répertoire, puis « Partager » : un simple fichier, par AirDrop, Messages ou Fichiers. Celui qui le reçoit touche « + », puis « Ouvrir un fichier ». Ni compte ni serveur : le fichier EST le répertoire. Il emporte les coups, les commentaires et les annotations, jamais votre progression — elle est attachée aux positions, et profite aussi aux répertoires que vous importez.\n\nSUPPRIMER\n« … », puis « Supprimer » : le fichier quitte l'appareil, votre progression reste. Les 58 ouvertures livrées ne se suppriment ni ne se partagent.\n\nÀ SAVOIR\nVos répertoires suivent la synchronisation iCloud quand elle est activée. Le contenu d'un livre ou d'un cours payant appartient à son auteur : ne partagez que ce que vous avez le droit de partager."
        for language in ["fr", "en", "es", "de", "it", "pt"] {
            let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
            let text = try #require(Bundle(path: path)).localizedString(forKey: key, value: nil, table: nil)
            #expect(HelpText.sections(text).compactMap(\.heading).count == 4, "\(language)")
        }
    }
}
