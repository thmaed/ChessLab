package com.chesslab.puzzles

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** « Tous mes puzzles » (18/12/2026, demande de Mohammed) : tri, étoiles, état. Pendant de `OwnPuzzlesTests` (iOS). */
class OwnPuzzlesTest {
    private val day = 86_400_000L
    private val base = 1_800_000_000_000L

    private fun entry(id: String, theme: String = "fork", daysAgo: Int, failures: Int = 0, starred: Boolean = false) =
        OwnPuzzleEntry(id, theme, base - daysAgo * day, failures, starred)

    @Test fun `récents, le plus récent d abord`() {
        val entries = listOf(entry("1", daysAgo = 5), entry("2", daysAgo = 1), entry("3", daysAgo = 3))
        assertEquals(listOf("2", "3", "1"), OwnPuzzleOrdering.ordered(entries, OwnPuzzleSort.recent, false).map { it.id })
    }

    @Test fun `par thème, l ordre des thèmes puis le plus récent`() {
        val entries = listOf(
            entry("1", "tactic", 1), entry("2", "fork", 9), entry("3", "checkmate", 4), entry("4", "fork", 2),
        )
        assertEquals(listOf("3", "4", "2", "1"), OwnPuzzleOrdering.ordered(entries, OwnPuzzleSort.theme, false).map { it.id })
    }

    @Test fun `les plus ratés d'abord`() {
        val entries = listOf(entry("1", daysAgo = 1, failures = 1), entry("2", daysAgo = 2, failures = 4), entry("3", daysAgo = 3, failures = 1))
        assertEquals(listOf("2", "1", "3"), OwnPuzzleOrdering.ordered(entries, OwnPuzzleSort.mostMissed, false).map { it.id })
    }

    @Test fun `marqués seulement garde les marqués`() {
        val entries = listOf(entry("1", daysAgo = 1), entry("2", daysAgo = 2, starred = true), entry("3", daysAgo = 3, starred = true))
        assertEquals(listOf("2", "3"), OwnPuzzleOrdering.ordered(entries, OwnPuzzleSort.recent, true).map { it.id })
    }

    @Test fun `l'état se lit comme dans Mes erreurs`() {
        val now = base
        assertEquals(OwnPuzzleState.acquired, OwnPuzzleState.of(3, now - 60_000, now))
        assertEquals(OwnPuzzleState.due, OwnPuzzleState.of(1, now - 60_000, now))
        assertEquals(OwnPuzzleState.due, OwnPuzzleState.of(1, null, now))
        assertEquals(OwnPuzzleState.waiting, OwnPuzzleState.of(1, now + day, now))
    }

    @Test fun `les joueurs viennent des balises de la partie`() {
        assertEquals("Mohammed – Maia", OwnPuzzleOrdering.players("[White \"Mohammed\"]\n[Black \"Maia\"]\n\n1. e4 e5 *"))
        assertNull(OwnPuzzleOrdering.players("[White \"?\"]\n[Black \"Maia\"]\n\n1. e4 *"))
        assertNull(OwnPuzzleOrdering.players(""))
    }
}
