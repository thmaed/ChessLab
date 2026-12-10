package com.chesslab.dailysession

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.time.ZoneId

/** Les médailles gagnées, lues dans les jours d'entraînement (2.8). Pendant de `MedalHistoryTests.swift`, mêmes cas. */
class MedalHistoryTest {
    private val zone = ZoneId.of("Europe/Zurich")

    private fun noon(year: Int, month: Int, day: Int): Long =
        LocalDate.of(year, month, day).atTime(12, 0).atZone(zone).toInstant().toEpochMilli()

    /** `count` jours de suite à partir d'un jour. */
    private fun run(year: Int, month: Int, day: Int, count: Int): Set<String> =
        (0 until count).mapTo(HashSet()) { LocalDate.of(year, month, day).plusDays(it.toLong()).toString() }

    @Test
    fun `aucun jour, aucune médaille`() {
        val history = MedalHistory.compute(emptySet(), noon(2026, 12, 10), zone)
        assertFalse(history.hasAnyMedal)
        assertEquals(0, history.bestStreak)
        assertEquals(0, history.totalDays)
        assertEquals(0, history.currentStreak)
        assertEquals(StreakMedal.bronze, history.nextMedal)
    }

    @Test
    fun `une série gagne chaque palier atteint, daté du jour où elle l'atteint`() {
        val history = MedalHistory.compute(run(2026, 11, 1, 35), noon(2026, 12, 5), zone)
        assertEquals(1, history.entry(StreakMedal.bronze).count)
        assertEquals(1, history.entry(StreakMedal.silver).count)
        assertEquals(1, history.entry(StreakMedal.gold).count)
        assertEquals(0, history.entry(StreakMedal.platinum).count)
        assertNull(history.entry(StreakMedal.platinum).firstEarned)
        assertEquals("2026-11-03", history.entry(StreakMedal.bronze).firstEarned.toString())
        assertEquals("2026-11-07", history.entry(StreakMedal.silver).firstEarned.toString())
        assertEquals("2026-11-30", history.entry(StreakMedal.gold).firstEarned.toString())
        assertEquals(35, history.bestStreak)
        assertEquals(35, history.totalDays)
        assertEquals(35, history.currentStreak)
        assertEquals(StreakMedal.platinum, history.nextMedal)
    }

    /** Le cœur de la demande : une série BRISÉE ne retire pas la médaille, et une nouvelle série la redonne. */
    @Test
    fun `une série brisée garde ses médailles et une nouvelle les redonne`() {
        val days = run(2026, 9, 1, 8) +         // bronze + argent
            run(2026, 10, 1, 4) +               // bronze
            run(2026, 12, 9, 2)                 // série en cours : 2 jours, rien
        val history = MedalHistory.compute(days, noon(2026, 12, 10), zone)
        assertEquals(2, history.entry(StreakMedal.bronze).count)
        assertEquals(1, history.entry(StreakMedal.silver).count)
        assertEquals("2026-09-03", history.entry(StreakMedal.bronze).firstEarned.toString())
        assertEquals(8, history.bestStreak)
        assertEquals(14, history.totalDays)
        assertEquals(2, history.currentStreak)
        assertTrue(history.hasAnyMedal)
        // La prochaine médaille suit la série EN COURS, pas le palmarès.
        assertEquals(StreakMedal.bronze, history.nextMedal)
    }

    @Test
    fun `une série à cheval sur le nouvel an est une seule série`() {
        val history = MedalHistory.compute(run(2026, 12, 29, 7), noon(2027, 1, 4), zone)      // 29/12 → 04/01
        assertEquals(7, history.bestStreak)
        assertEquals("2027-01-04", history.entry(StreakMedal.silver).firstEarned.toString())
    }

    @Test
    fun `une clé illisible est ignorée`() {
        val history = MedalHistory.compute(run(2026, 12, 8, 3) + setOf("", "pas-une-date", "2026-13"), noon(2026, 12, 10), zone)
        assertEquals(3, history.totalDays)
        assertEquals(1, history.entry(StreakMedal.bronze).count)
    }

    // Ce que l'écran montre

    @Test
    fun `le premier palier jamais atteint porte l'anneau, les suivants un contour`() {
        val history = MedalHistory.compute(run(2026, 12, 1, 10), noon(2026, 12, 10), zone)    // bronze + argent, série en cours 10
        assertEquals(MedalHistory.Status.Earned, history.status(StreakMedal.bronze))
        assertEquals(MedalHistory.Status.Earned, history.status(StreakMedal.silver))
        assertEquals(MedalHistory.Status.Next(10f / 30f), history.status(StreakMedal.gold))
        assertEquals(MedalHistory.Status.Locked, history.status(StreakMedal.platinum))
    }

    @Test
    fun `un palier ne se fête qu'un jour d'entraînement, le jour où il est atteint`() {
        assertFalse(MedalHistory.isCelebrationDay(7, trainedToday = false))
        assertFalse(MedalHistory.isCelebrationDay(8, trainedToday = true))
        assertTrue(MedalHistory.isCelebrationDay(7, trainedToday = true))
    }
}
