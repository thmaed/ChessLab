package com.chesslab.help

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Le découpage des textes de l'Aide en intertitres (29/11/2026). Mêmes cas que `HelpTextTests` (iOS). */
class HelpTextTest {
    @Test fun `une premiere ligne en capitales devient un intertitre`() {
        val text = "Rejouez une partie.\n\nCHOISIR UNE PARTIE\nPlus de 1 100 parties.\nDeux lignes.\n\nLES CINQ MARCHES\n1. Les cases\n2. Les lignes"
        assertEquals(
            listOf(
                HelpText.Section(null, "Rejouez une partie."),
                HelpText.Section("CHOISIR UNE PARTIE", "Plus de 1 100 parties.\nDeux lignes."),
                HelpText.Section("LES CINQ MARCHES", "1. Les cases\n2. Les lignes"),
            ),
            HelpText.sections(text),
        )
    }

    @Test fun `ni ligne seule, ni puces, ni ligne sans lettre`() {
        assertEquals(listOf(HelpText.Section(null, "FIN")), HelpText.sections("FIN"))
        assertTrue(HelpText.sections("• Voix : dictez.\n• À l'aveugle.").all { it.heading == null })
        assertTrue(HelpText.sections("1 – 0\nsuite").all { it.heading == null })
    }
}
