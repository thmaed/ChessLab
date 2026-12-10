package com.chesslab.dailysession

import java.time.LocalDate
import java.time.ZoneId

/**
 * Les médailles GAGNÉES, lues dans les jours d'entraînement (2.8, demande d'un utilisateur : « en avoir le compte et/ou
 * l'historique »). Pendant de `MedalHistory.swift`, mêmes règles.
 *
 * Rien n'est enregistré à part : tout se recalcule depuis la liste des jours ([TrainingDays]). Une série de jours
 * consécutifs qui atteint un palier (3, 7, 30, 100, 365) donne la médaille, datée du jour où le palier est atteint ; une
 * série brisée ne l'efface pas, et une nouvelle série peut la redonner ([Entry.count]). Fonction pure.
 */
data class MedalHistory(
    /** Un par palier, du bronze au diamant. */
    val entries: List<Entry>,
    /** La plus longue série connue. */
    val bestStreak: Int,
    /** Jours d'entraînement, en tout. */
    val totalDays: Int,
    /** La série en cours (voir [TrainingStreak.current]). */
    val currentStreak: Int,
) {
    data class Entry(
        val medal: StreakMedal,
        /** Nombre de séries qui ont atteint ce palier. */
        val count: Int,
        /** Le jour où le palier a été atteint pour la première fois, `null` si jamais. */
        val firstEarned: LocalDate?,
    ) {
        val isEarned: Boolean get() = count > 0
    }

    /** L'état d'une médaille à l'écran. Pendant de `MedalBadge.Status` (iOS). */
    sealed interface Status {
        data object Earned : Status
        /** [progress] de 0 à 1 : la part du palier déjà faite par la série en cours. */
        data class Next(val progress: Float) : Status
        data object Locked : Status
    }

    /** La prochaine médaille de la série EN COURS, `null` une fois le diamant atteint. */
    val nextMedal: StreakMedal? get() = StreakMedal.next(currentStreak)

    /** Au moins une médaille, un jour. */
    val hasAnyMedal: Boolean get() = entries.any { it.isEarned }

    fun entry(medal: StreakMedal): Entry = entries.first { it.medal == medal }

    /** Pleine si gagnée un jour ; sinon l'anneau pour le premier palier jamais atteint, un contour pour les suivants. */
    fun status(medal: StreakMedal): Status {
        if (entry(medal).isEarned) return Status.Earned
        val firstUnearned = entries.firstOrNull { !it.isEarned }?.medal
        return if (medal == firstUnearned) Status.Next(currentStreak.toFloat() / medal.days) else Status.Locked
    }

    companion object {
        /** « 2026-12-10 » → la date, `null` si la clé ne se lit pas. */
        fun parse(key: String): LocalDate? = runCatching { LocalDate.parse(key) }.getOrNull()

        /** Vrai le jour où la série ATTEINT un palier, entraînement du jour compris. */
        fun isCelebrationDay(streak: Int, trainedToday: Boolean): Boolean = trainedToday && StreakMedal.isMilestone(streak)

        fun compute(days: Set<String>, nowMillis: Long = System.currentTimeMillis(), zone: ZoneId = ZoneId.systemDefault()): MedalHistory {
            // Les jours, en dates, dans l'ordre ; une clé illisible est ignorée.
            val dates = days.mapNotNull(::parse).distinct().sorted()
            val counts = HashMap<StreakMedal, Int>()
            val firsts = HashMap<StreakMedal, LocalDate>()
            var best = 0

            var runStart: LocalDate? = null
            var runLength = 0
            var previous: LocalDate? = null
            fun close() {
                val start = runStart ?: return
                best = maxOf(best, runLength)
                for (medal in StreakMedal.entries) {
                    if (runLength < medal.days) continue
                    counts[medal] = (counts[medal] ?: 0) + 1
                    if (medal !in firsts) firsts[medal] = start.plusDays(medal.days - 1L)
                }
            }
            for (day in dates) {
                if (previous != null && previous!!.plusDays(1) == day) {
                    runLength++
                } else {
                    close()
                    runStart = day
                    runLength = 1
                }
                previous = day
            }
            close()

            return MedalHistory(
                entries = StreakMedal.entries.map { Entry(it, counts[it] ?: 0, firsts[it]) },
                bestStreak = best, totalDays = dates.size,
                currentStreak = TrainingStreak.current(days, nowMillis, zone),
            )
        }
    }
}
