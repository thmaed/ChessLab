package com.chesslab.puzzles

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Calendar

/** Le retour d'un puzzle raté dans la séance, et la maîtrise d'un puzzle de vos parties. Pendant de `PuzzleRetryTests` (iOS). */
class PuzzleRetryTest {

    @Test fun `raté au 5, revu au 9 - quatre positions plus loin`() {
        val queue = PuzzleRetryQueue<String>()
        assertTrue(queue.missed("a", id = "1", atIndex = 5))
        assertNull(queue.take(forIndex = 6))
        assertNull(queue.take(forIndex = 8))
        assertEquals("a", queue.take(forIndex = 9))
        assertTrue(queue.isEmpty)
    }

    @Test fun `une seule reprise par puzzle et par séance`() {
        val queue = PuzzleRetryQueue<String>()
        queue.missed("a", id = "1", atIndex = 1)
        queue.take(forIndex = 5)
        assertFalse(queue.missed("a", id = "1", atIndex = 5))
        assertTrue(queue.isEmpty)
    }

    @Test fun `la série touche à sa fin - ce qui attend est rendu avant l'échéance, dans l'ordre`() {
        val queue = PuzzleRetryQueue<String>()
        queue.missed("a", id = "1", atIndex = 2)
        queue.missed("b", id = "2", atIndex = 3)
        assertNull(queue.take(forIndex = 4))
        assertEquals("a", queue.take(forIndex = 4, flush = true))
        assertEquals("b", queue.take(forIndex = 4, flush = true))
        assertNull(queue.take(forIndex = 4, flush = true))
    }

    @Test fun `la maitrise - trois reussites d'affilee, jauge bornee`() {
        assertEquals(0, PuzzleMastery.count(null))
        assertEquals(2, PuzzleMastery.count(2))
        assertEquals(3, PuzzleMastery.count(9))
        assertFalse(PuzzleMastery.isAcquired(2))
        assertTrue(PuzzleMastery.isAcquired(3))
    }

    @Test fun `acquis, un puzzle de vos parties sort de la seance - un puzzle de la bibliotheque, jamais`() {
        val now = 1_796_000_000_000L
        val ordinary = now + 15 * PuzzleSchedule.DAY_MS
        assertEquals(ordinary, PuzzleMastery.dueAt(ordinary, repetitionsAfter = 2, isOwnGame = true, now = now))
        val retired = PuzzleMastery.dueAt(ordinary, repetitionsAfter = 3, isOwnGame = true, now = now)
        assertTrue(retired > now + 4 * 365 * PuzzleSchedule.DAY_MS)
        assertEquals(ordinary, PuzzleMastery.dueAt(ordinary, repetitionsAfter = 3, isOwnGame = false, now = now))
        val years = Calendar.getInstance().apply { timeInMillis = retired }.get(Calendar.YEAR) -
            Calendar.getInstance().apply { timeInMillis = now }.get(Calendar.YEAR)
        assertEquals(5, years)
    }

    // Retour d'Olivier (10/12/2026) : un puzzle raté, retrouvé à sa reprise, restait compté « raté » dans la séance du jour.
    @Test fun `raté puis retrouvé à la reprise - n'est plus raté, l'échéance ne bouge pas`() {
        val missed = PuzzleProgress(externalId = "1", failureCount = 1, dueAt = 1_000L, lastOutcome = PuzzleResult.missed.raw)
        val after = PuzzleSchedule.afterRetrySolved(missed)
        assertEquals(PuzzleResult.partial.raw, after.lastOutcome)
        assertEquals(1_000L, after.dueAt)
        assertEquals(missed.repetitions, after.repetitions)
    }

    @Test fun `un ancien enregistrement sans issue, lu comme raté, est lui aussi retrouvé`() {
        val legacy = PuzzleProgress(externalId = "1", failureCount = 2, repetitions = 0, lastOutcome = null)
        assertEquals(PuzzleResult.partial.raw, PuzzleSchedule.afterRetrySolved(legacy).lastOutcome)
    }

    @Test fun `un puzzle qui n'était pas raté reste tel quel à sa reprise`() {
        val mastered = PuzzleProgress(externalId = "1", repetitions = 2, lastOutcome = PuzzleResult.mastered.raw)
        assertEquals(mastered, PuzzleSchedule.afterRetrySolved(mastered))
    }
}
