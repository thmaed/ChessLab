package com.chesslab.puzzles

import java.util.Calendar

/**
 * Un puzzle raté revient plus loin DANS LA MÊME SÉANCE (01/12/2026, demande d'un utilisateur) : quelques positions
 * plus tard, une seule fois, puis le lendemain par la répétition espacée (SM-2). Pure : ni base, ni horloge.
 *
 * Pendant de `PuzzleRetryQueue` (`PuzzleRetry.swift`).
 */
class PuzzleRetryQueue<T> {
    private class Entry<T>(val id: String, val item: T, val availableAt: Int)

    private val entries = mutableListOf<Entry<T>>()
    /** Ceux déjà revus, ou en attente de l'être : une seule reprise par puzzle et par séance. */
    private val seen = mutableSetOf<String>()

    val isEmpty: Boolean get() = entries.isEmpty()
    val pendingCount: Int get() = entries.size

    /** Un puzzle vient d'être raté au rang [index] (à partir de 1). `false` s'il avait déjà eu sa reprise. */
    fun missed(item: T, id: String, atIndex: Int): Boolean {
        if (!seen.add(id)) return false
        entries += Entry(id, item, atIndex + SPACING)
        return true
    }

    /**
     * Le puzzle à servir au rang [next], s'il y en a un d'échu. [flush] : la série touche à sa fin, on rend ce qui
     * attend même avant l'échéance — un puzzle raté ne doit pas être oublié parce que la série s'arrête.
     */
    fun take(forIndex: Int, flush: Boolean = false): T? {
        val position = entries.indexOfFirst { flush || it.availableAt <= forIndex }
        if (position < 0) return null
        return entries.removeAt(position).item
    }

    companion object {
        /** Nombre de puzzles intercalés avant le retour : raté au n° 5, revu au n° 9. */
        const val SPACING = 4
    }
}

/**
 * La maîtrise d'un puzzle de vos parties (01/12/2026) : « réussi 2 fois sur 3 ». Trois réussites de suite, espacées par
 * la répétition espacée, et le puzzle est ACQUIS : il quitte la séance (sa prochaine échéance est repoussée de cinq
 * ans), et revient dès qu'on le rate de nouveau. Pendant de `PuzzleMastery` (iOS).
 */
object PuzzleMastery {
    const val TARGET = 3
    /** Après la maîtrise, le puzzle n'est plus dû avant longtemps. */
    const val RETIRED_YEARS = 5

    fun count(repetitions: Int?): Int = (repetitions ?: 0).coerceIn(0, TARGET)
    fun isAcquired(repetitions: Int?): Boolean = (repetitions ?: 0) >= TARGET

    /** L'échéance d'un puzzle de vos parties après cette tentative : l'ordinaire, ou « bien plus tard » s'il est acquis. */
    fun dueAt(ordinary: Long, repetitionsAfter: Int, isOwnGame: Boolean, now: Long): Long {
        if (!isOwnGame || !isAcquired(repetitionsAfter)) return ordinary
        return Calendar.getInstance().apply { timeInMillis = now; add(Calendar.YEAR, RETIRED_YEARS) }.timeInMillis
    }
}
