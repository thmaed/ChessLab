package com.chesslab.dailysession

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Les trois anneaux de la séance du jour (01/12/2026) — les cas de `DailyRingsTests` (iOS). */
class DailyRingsTest {

    private val day = "2026-12-01"

    private fun plan(
        openingsDue: Int = 12, missed: Int = 3, own: Int = 2, endgame: Boolean = true, endgameOpened: Boolean = false,
        openingsDone: Int = 0, woodpecker: WoodpeckerSessionInfo? = null,
    ) = DailySessionBuilder.plan(
        openingsDue = openingsDue, missedPuzzles = missed, ownPuzzles = own,
        endgameCourseId = if (endgame) "eg-lucena" else null, endgameOpenedToday = endgameOpened,
        streak = 3, trainedToday = false, openingsCap = 5, openingsDoneToday = openingsDone, woodpecker = woodpecker,
    )

    @Test fun `le premier regard de la journee, rien n'est fait`() {
        val (rings, base) = DailyRingsBuilder.compute(plan(), 0, null, day)
        assertEquals(DailyRing(0, 5), rings.openings)
        assertEquals(DailyRing(0, 5), rings.puzzles)
        assertEquals(DailyRing(0, 1), rings.finale)
        assertFalse(rings.isComplete)
        assertEquals(DailyBaseline(day, 5, 5, 1), base)
    }

    @Test fun `la journee avance, le total reste celui du matin`() {
        val morning = DailyRingsBuilder.compute(plan(), 0, null, day).second
        val (rings, _) = DailyRingsBuilder.compute(
            plan(openingsDue = 9, missed = 2, own = 2, endgameOpened = true, openingsDone = 3), 3, morning, day)
        assertEquals(DailyRing(3, 5), rings.openings)
        assertEquals(DailyRing(1, 5), rings.puzzles)
        assertEquals(DailyRing(1, 1), rings.finale)
        assertEquals(0.6f, rings.openings.fraction, 0.0001f)
    }

    @Test fun `tout fait, les trois anneaux sont pleins`() {
        val morning = DailyRingsBuilder.compute(plan(), 0, null, day).second
        val (rings, _) = DailyRingsBuilder.compute(
            plan(openingsDue = 7, missed = 0, own = 0, endgameOpened = true, openingsDone = 5), 5, morning, day)
        assertTrue(rings.all.all { it.isComplete })
        assertTrue(rings.isComplete)
    }

    @Test fun `une base d'un autre jour est ignoree`() {
        val yesterday = DailyBaseline("2026-11-30", 8, 9, 1)
        val (rings, _) = DailyRingsBuilder.compute(plan(), 0, yesterday, day)
        assertEquals(5, rings.openings.total)
        assertEquals(5, rings.puzzles.total)
    }

    @Test fun `le total ne fait que croitre`() {
        val morning = DailyRingsBuilder.compute(plan(missed = 1, own = 1), 0, null, day)
        assertEquals(2, morning.first.puzzles.total)
        val grown = DailyRingsBuilder.compute(plan(missed = 3, own = 2), 0, morning.second, day)
        assertEquals(DailyRing(0, 5), grown.first.puzzles)
        val shrunk = DailyRingsBuilder.compute(plan(missed = 0, own = 1), 0, grown.second, day)
        assertEquals(DailyRing(4, 5), shrunk.first.puzzles)
    }

    @Test fun `un cycle Woodpecker compte pour un puzzle, fait ou non`() {
        val ongoing = WoodpeckerSessionInfo("p", 1, 700, false)
        val practiced = WoodpeckerSessionInfo("p", 1, 690, true)
        val before = DailyRingsBuilder.compute(plan(missed = 0, own = 0, woodpecker = ongoing), 0, null, day)
        assertEquals(DailyRing(0, 1), before.first.puzzles)
        val after = DailyRingsBuilder.compute(plan(missed = 0, own = 0, woodpecker = practiced), 0, before.second, day)
        assertEquals(DailyRing(1, 1), after.first.puzzles)
        val already = DailyRingsBuilder.compute(plan(missed = 0, own = 0, woodpecker = practiced), 0, null, day)
        assertEquals(DailyRing(1, 1), already.first.puzzles)
    }

    @Test fun `rien a faire du tout, aucun anneau ni vide ni plein`() {
        val (rings, _) = DailyRingsBuilder.compute(plan(openingsDue = 0, missed = 0, own = 0, endgame = false), 0, null, day)
        assertTrue(rings.isEmpty)
        assertFalse(rings.isComplete)
        assertTrue(rings.all.all { it.fraction == 0f })
    }
}
