package com.chesslab.help

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** La recherche de l'Aide (31/12/2026). Mêmes cas que `HelpSearchTests` (iOS). */
class HelpSearchTest {

    @Test fun `une saisie vide ne filtre rien`() {
        assertTrue(HelpSearch.matches("", listOf("Puzzles")))
        assertTrue(HelpSearch.matches("   ", listOf("Puzzles")))
        assertFalse(HelpSearch.isActive("  "))
        assertTrue(HelpSearch.isActive(" roi "))
    }

    @Test fun `ni la casse ni les accents ne comptent`() {
        assertTrue(HelpSearch.matches("reglages", listOf("Réglages")))
        assertTrue(HelpSearch.matches("RÉGLAGES", listOf("réglages")))
        assertTrue(HelpSearch.matches("echiquier", listOf("Voir l'échiquier dans sa tête")))
        assertFalse(HelpSearch.matches("pendule", listOf("Réglages")))
    }

    @Test fun `tous les mots doivent s'y trouver, dans n'importe quel texte`() {
        val texts = listOf("Puzzles", "La tactique de Lichess ou de vos parties", "Un programme Woodpecker reprend la même série.")
        assertTrue("un mot dans le titre, l'autre dans le corps", HelpSearch.matches("woodpecker puzzles", texts))
        assertTrue("l'ordre des mots ne compte pas", HelpSearch.matches("serie woodpecker", texts))
        assertFalse("un mot absent suffit à écarter la rubrique", HelpSearch.matches("woodpecker finale", texts))
    }

    @Test fun `un morceau de mot suffit`() {
        assertTrue(HelpSearch.matches("synchro", listOf("Synchronisation iCloud")))
    }

    @Test fun `l'extrait entoure le mot sans couper les mots`() {
        val text = "Des problèmes tactiques de la bibliothèque Lichess embarquée.\n\nWOODPECKER\nUn programme Woodpecker reprend la même série de puzzles, cycle après cycle, de plus en plus vite."
        val excerpt = HelpSearch.excerpt("reprend", text, radius = 20)
        assertEquals("… Woodpecker reprend la même série de …", excerpt)
    }

    @Test fun `l'extrait ne sort pas de la ligne du mot`() {
        val text = "Trois essais restent possibles dans les Réglages.\n\nVOTRE COTE\nSur l'échelle des puzzles."
        assertEquals("… restent possibles dans les Réglages.", HelpSearch.excerpt("reglages", text, radius = 30))
        assertEquals("Sur l'échelle des puzzles.", HelpSearch.excerpt("echelle", text, radius = 30))
    }

    @Test fun `une phrase vaut mieux qu'un intertitre`() {
        val text = "Voir l'échiquier.\n\nRÉGLAGES\nCochez les marches à travailler : la série mélange celles qui sont cochées.\n\nSUITE\nDans les Réglages, la voix."
        assertEquals("Dans les Réglages, la voix.", HelpSearch.excerpt("reglages", text, radius = 30))
    }

    @Test fun `le mot seulement dans un intertitre montre la ligne qu'il coiffe`() {
        val text = "Voir l'échiquier.\n\nRÉGLAGES\nCochez les marches à travailler : la série mélange celles qui sont cochées."
        assertEquals("RÉGLAGES · Cochez les marches …", HelpSearch.excerpt("reglages", text, radius = 10))
        assertEquals("rien dessous : l'intertitre seul", "RÉGLAGES", HelpSearch.excerpt("reglages", "Texte.\n\nRÉGLAGES", radius = 10))
    }

    @Test fun `les voyelles breves de l'arabe ne comptent pas`() {
        assertTrue(HelpSearch.matches("مقيد", listOf("لا نسخ مقيَّدة من Stockfish.")))
        assertEquals("لا نسخ مقيَّدة من Stockfish.", HelpSearch.excerpt("مقيد", "لا نسخ مقيَّدة من Stockfish."))
    }

    @Test fun `l'extrait ne met pas de points de suspension aux bords`() {
        assertEquals("Le mode table.", HelpSearch.excerpt("mode", "Le mode table.", radius = 44))
    }

    @Test fun `pas d'extrait sans mot trouve`() {
        assertNull(HelpSearch.excerpt("pendule", "Le mode table."))
        assertNull(HelpSearch.excerpt("", "Le mode table."))
    }
}
