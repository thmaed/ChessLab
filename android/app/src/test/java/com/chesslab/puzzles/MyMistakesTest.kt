package com.chesslab.puzzles

import org.junit.Assert.assertEquals
import org.junit.Test

/** « Mes erreurs » (02/12/2026) : le bilan des puzzles tirés de vos parties. Pendant de `MyMistakesTests` (iOS). */
class MyMistakesTest {
    private val now = 1_796_000_000_000L
    private val day = 86_400_000L
    private fun record(theme: String, phase: String?, reps: Int, due: Long?) =
        MistakeRecord(theme, phase, reps, due?.let { now + it })

    @Test fun `acquis, dus et en attente se comptent`() {
        val summary = MyMistakesSummary.make(listOf(
            record("fork", "middlegame", 3, 5 * 365 * day),
            record("fork", "middlegame", 1, -3_600_000),
            record("pin", "endgame", 0, null),
            record("pin", "opening", 2, day),
        ), now)
        assertEquals(4, summary.total)
        assertEquals(1, summary.acquired)
        assertEquals(2, summary.due)
        assertEquals(1, summary.waiting)
    }

    @Test fun `un puzzle acquis n'est jamais du`() {
        val summary = MyMistakesSummary.make(listOf(record("fork", "endgame", 3, -day)), now)
        assertEquals(0, summary.due)
        assertEquals(1, summary.acquired)
    }

    @Test fun `les themes se rangent par ce qui reste`() {
        val summary = MyMistakesSummary.make(listOf(
            record("fork", "middlegame", 3, null), record("fork", "middlegame", 3, null),
            record("pin", "middlegame", 0, null),
            record("skewer", "middlegame", 0, null), record("skewer", "middlegame", 1, null),
        ), now)
        assertEquals(listOf("skewer", "pin", "fork"), summary.themes.map { it.key })
        assertEquals(2, summary.themes[0].remaining)
        assertEquals(2, summary.themes[2].acquired)
    }

    @Test fun `les phases gardent leur ordre, meme vides`() {
        val summary = MyMistakesSummary.make(listOf(record("fork", "endgame", 0, null), record("fork", null, 0, null)), now)
        assertEquals(listOf("opening", "middlegame", "endgame"), summary.phases.map { it.key })
        assertEquals(listOf(0, 0, 1), summary.phases.map { it.total })
        assertEquals("un puzzle sans phase compte au total, pas dans une phase", 2, summary.total)
    }

    @Test fun `rien donne un bilan vide`() {
        assertEquals(0, MyMistakesSummary.make(emptyList(), now).total)
    }
}
