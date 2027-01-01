import Testing
@testable import ChessLab

/// La recherche de l'Aide (31/12/2026) : ce que l'on tape au clavier du téléphone doit trouver ce qu'on lit.
struct HelpSearchTests {

    @Test func uneSaisieVideNeFiltreRien() {
        #expect(HelpSearch.matches("", in: ["Puzzles"]))
        #expect(HelpSearch.matches("   ", in: ["Puzzles"]))
        #expect(!HelpSearch.isActive("  "))
        #expect(HelpSearch.isActive(" roi "))
    }

    @Test func niLaCasseNiLesAccentsNeComptent() {
        #expect(HelpSearch.matches("reglages", in: ["Réglages"]))
        #expect(HelpSearch.matches("RÉGLAGES", in: ["réglages"]))
        #expect(HelpSearch.matches("echiquier", in: ["Voir l'échiquier dans sa tête"]))
        #expect(!HelpSearch.matches("pendule", in: ["Réglages"]))
    }

    @Test func tousLesMotsDoiventSYTrouverDansNImporteQuelTexte() {
        let texts = ["Puzzles", "La tactique de Lichess ou de vos parties", "Un programme Woodpecker reprend la même série."]
        #expect(HelpSearch.matches("woodpecker puzzles", in: texts), "un mot dans le titre, l'autre dans le corps")
        #expect(HelpSearch.matches("serie woodpecker", in: texts), "l'ordre des mots ne compte pas")
        #expect(!HelpSearch.matches("woodpecker finale", in: texts), "un mot absent suffit à écarter la rubrique")
    }

    @Test func unMorceauDeMotSuffit() {
        #expect(HelpSearch.matches("synchro", in: ["Synchronisation iCloud"]))
    }

    @Test func lExtraitEntoureLeMotSansCouperLesMots() throws {
        let text = "Des problèmes tactiques de la bibliothèque Lichess embarquée.\n\nWOODPECKER\nUn programme Woodpecker reprend la même série de puzzles, cycle après cycle, de plus en plus vite."
        let excerpt = try #require(HelpSearch.excerpt("reprend", in: text, radius: 20))
        #expect(excerpt == "… Woodpecker reprend la même série de …")
        #expect(!excerpt.contains("\n"), "l'extrait tient sur une ligne")
    }

    @Test func lExtraitNeSortPasDeLaLigneDuMot() {
        let text = "Trois essais restent possibles dans les Réglages.\n\nVOTRE COTE\nSur l'échelle des puzzles."
        #expect(HelpSearch.excerpt("reglages", in: text, radius: 30) == "… restent possibles dans les Réglages.")
        #expect(HelpSearch.excerpt("echelle", in: text, radius: 30) == "Sur l'échelle des puzzles.")
    }

    @Test func unePhraseVautMieuxQuUnIntertitre() {
        let text = "Voir l'échiquier.\n\nRÉGLAGES\nCochez les marches à travailler : la série mélange celles qui sont cochées.\n\nSUITE\nDans les Réglages, la voix."
        #expect(HelpSearch.excerpt("reglages", in: text, radius: 30) == "Dans les Réglages, la voix.",
                "la première occurrence est un intertitre : on prend la phrase qui porte le mot plus loin")
    }

    @Test func leMotSeulementDansUnIntertitreMontreLaLigneQuIlCoiffe() {
        let text = "Voir l'échiquier.\n\nRÉGLAGES\nCochez les marches à travailler : la série mélange celles qui sont cochées."
        #expect(HelpSearch.excerpt("reglages", in: text, radius: 10) == "RÉGLAGES · Cochez les marches …")
        #expect(HelpSearch.excerpt("reglages", in: "Texte.\n\nRÉGLAGES", radius: 10) == "RÉGLAGES", "rien dessous : l'intertitre seul")
    }

    @Test func lesVoyellesBrevesDeLArabeNeComptentPas() {
        #expect(HelpSearch.matches("مقيد", in: ["لا نسخ مقيَّدة من Stockfish."]))
        #expect(HelpSearch.excerpt("مقيد", in: "لا نسخ مقيَّدة من Stockfish.") == "لا نسخ مقيَّدة من Stockfish.",
                "une écriture sans capitales n'a pas d'intertitre : la ligne entière est une phrase")
    }

    @Test func lExtraitNeMetPasDePointsDeSuspensionAuxBords() throws {
        #expect(HelpSearch.excerpt("mode", in: "Le mode table.", radius: 44) == "Le mode table.")
    }

    @Test func pasDExtraitSansMotTrouve() {
        #expect(HelpSearch.excerpt("pendule", in: "Le mode table.") == nil)
        #expect(HelpSearch.excerpt("", in: "Le mode table.") == nil)
    }
}
