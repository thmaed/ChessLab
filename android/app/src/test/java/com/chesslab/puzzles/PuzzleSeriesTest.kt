package com.chesslab.puzzles

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Ce qu'une série sert après le puzzle courant (23/12/2026, alignement sur iOS) : l'ordre de
 * `PuzzleSolveViewModel.finish` — reprise échue, limite, puzzle suivant, puis ce qui attend encore.
 */
class PuzzleSeriesTest {

    /** Une file de reprises réduite à ce que la règle en demande. */
    private class Retries(private val queue: PuzzleRetryQueue<String> = PuzzleRetryQueue()) {
        fun missed(id: String, atIndex: Int) = queue.missed(id, id = id, atIndex = atIndex)
        val take: (Int, Boolean) -> Boolean = { forIndex, flush -> queue.take(forIndex = forIndex, flush = flush) != null }
        val isEmpty get() = queue.isEmpty
    }

    private fun after(
        nextIndex: Int, queueSize: Int, sessionIndex: Int, limit: Int? = null, refills: Boolean = false,
        retries: Retries = Retries(),
    ) = PuzzleSeries.after(nextIndex, queueSize, sessionIndex, limit, refills, retries.take)

    @Test fun `le puzzle suivant de la file, tant qu'il y en a un`() {
        assertEquals(PuzzleSeries.Step.Serve(3), after(nextIndex = 3, queueSize = 10, sessionIndex = 3))
    }

    @Test fun `un raté ne revient pas tout de suite - quatre positions plus loin`() {
        // Raté au n° 1 d'une série où chaque puzzle répondu quitte la file : le suivant est en tête (rang 0).
        // Avant le 23/12/2026, « rang 0 » valait « la file boucle » et la reprise revenait AUSSITÔT.
        val retries = Retries().apply { missed("a", atIndex = 1) }
        assertEquals(PuzzleSeries.Step.Serve(0), after(nextIndex = 0, queueSize = 9, sessionIndex = 1, retries = retries))
        assertEquals(PuzzleSeries.Step.Serve(0), after(nextIndex = 0, queueSize = 7, sessionIndex = 3, retries = retries))
        assertFalse(retries.isEmpty)
    }

    @Test fun `la reprise échoit au rang prévu`() {
        val retries = Retries().apply { missed("a", atIndex = 1) }
        assertEquals(PuzzleSeries.Step.Serve(0), after(nextIndex = 0, queueSize = 8, sessionIndex = 3, retries = retries))
        assertEquals(PuzzleSeries.Step.Retry, after(nextIndex = 0, queueSize = 7, sessionIndex = 4, retries = retries))
        assertTrue(retries.isEmpty)
    }

    @Test fun `plus rien de dû - ce qui attend en reprise passe avant la fin`() {
        val retries = Retries().apply { missed("a", atIndex = 2) }
        assertEquals(PuzzleSeries.Step.Retry, after(nextIndex = 0, queueSize = 0, sessionIndex = 3, retries = retries))
        assertEquals(PuzzleSeries.Step.End, after(nextIndex = 0, queueSize = 0, sessionIndex = 4, retries = retries))
    }

    @Test fun `la limite de la séance du jour compte les reprises, et rend ce qui attend`() {
        val retries = Retries().apply { missed("a", atIndex = 9) }
        // Dixième puzzle d'une série bornée à dix : il reste des puzzles dans la file, on ne les sert pas.
        assertEquals(PuzzleSeries.Step.Retry, after(nextIndex = 4, queueSize = 8, sessionIndex = 10, limit = 10, retries = retries))
        assertEquals(PuzzleSeries.Step.End, after(nextIndex = 4, queueSize = 8, sessionIndex = 11, limit = 10, retries = retries))
        // Sous la limite, la série continue.
        assertEquals(PuzzleSeries.Step.Serve(4), after(nextIndex = 4, queueSize = 8, sessionIndex = 9, limit = 10))
    }

    @Test fun `la bibliothèque - le lot passé, un autre lot, pas le même en boucle`() {
        assertEquals(PuzzleSeries.Step.Refill, after(nextIndex = 0, queueSize = 0, sessionIndex = 40, refills = true))
        // Une reprise qui n'est pas échue attend le lot suivant : la série ne s'arrête pas.
        val retries = Retries().apply { missed("a", atIndex = 39) }
        assertEquals(PuzzleSeries.Step.Refill, after(nextIndex = 0, queueSize = 0, sessionIndex = 40, refills = true, retries = retries))
        assertFalse(retries.isEmpty)
    }

    @Test fun `des puzzles passés sans réponse restent dus - la file reprend à son début`() {
        assertEquals(PuzzleSeries.Step.Serve(0), after(nextIndex = 3, queueSize = 3, sessionIndex = 7))
    }

    @Test fun `quelles séries suivent les échéances, lesquelles renouvellent leur lot`() {
        val general = PuzzleFilter()
        val own = PuzzleFilter(source = PuzzleSource.ownGames)
        val collection = PuzzleFilter(collection = "Ron")
        assertTrue(PuzzleSeries.followsSchedule(general) && PuzzleSeries.refills(general))
        assertTrue(PuzzleSeries.refills(PuzzleFilter(source = PuzzleSource.lichess, theme = PuzzleThemeKind.fork)))
        // Vos parties et une collection : dues seulement, mais un ensemble fini — rien à renouveler.
        assertTrue(PuzzleSeries.followsSchedule(own) && !PuzzleSeries.refills(own))
        assertTrue(PuzzleSeries.followsSchedule(collection) && !PuzzleSeries.refills(collection))
        assertFalse(PuzzleSeries.refills(PuzzleFilter(source = PuzzleSource.imported)))
        assertFalse(PuzzleSeries.refills(general.copy(starredOnly = true)))
        // « Répéter », « Ratés », « À revoir » ignorent l'échéance.
        assertFalse(PuzzleSeries.followsSchedule(own.copy(drill = true)))
        assertFalse(PuzzleSeries.followsSchedule(general.copy(missedOnly = true)))
        assertFalse(PuzzleSeries.followsSchedule(general.copy(reviewOnly = true)))
    }
}
