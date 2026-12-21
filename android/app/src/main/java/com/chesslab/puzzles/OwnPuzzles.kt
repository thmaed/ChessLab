package com.chesslab.puzzles

import androidx.annotation.StringRes
import com.chesslab.R

/**
 * « Tous mes puzzles » (18/12/2026, demande de Mohammed) : les puzzles tirés de VOS parties, un par un, pour les trier,
 * les marquer d'une étoile et supprimer ceux dont on ne veut plus. Pur : ni base, ni horloge. Pendant de
 * `OwnPuzzles.swift`.
 */
enum class OwnPuzzleSort(@StringRes val labelRes: Int) {
    /** Les plus récents d'abord. */
    recent(R.string.own_puzzles_sort_recent),
    /** Groupés par thème (ordre de [PuzzleThemeKind], le même qu'iOS), récents d'abord. */
    theme(R.string.own_puzzles_sort_theme),
    /** Les plus souvent ratés d'abord : ceux qu'on veut vraiment corriger. */
    mostMissed(R.string.own_puzzles_sort_missed),
}

/** Où en est un puzzle — même lecture que « Mes erreurs » ([MyMistakesSummary]). Pendant de `OwnPuzzleState`. */
enum class OwnPuzzleState(@StringRes val labelRes: Int) {
    acquired(R.string.own_puzzles_state_acquired),
    due(R.string.own_puzzles_state_due),
    waiting(R.string.own_puzzles_state_waiting);

    companion object {
        fun of(repetitions: Int, dueAt: Long?, now: Long): OwnPuzzleState = when {
            PuzzleMastery.isAcquired(repetitions) -> acquired
            dueAt?.let { it <= now } ?: true -> due
            else -> waiting
        }
    }
}

/** Ce que la liste sait d'un puzzle — de quoi le ranger. Pendant de `OwnPuzzleEntry`. */
data class OwnPuzzleEntry(
    val id: String,
    val theme: String,
    val createdAt: Long,
    val failures: Int,
    val starred: Boolean,
)

object OwnPuzzleOrdering {
    /**
     * Les puzzles à montrer, dans l'ordre demandé. À égalité, le plus récent d'abord, puis l'identifiant : l'ordre ne
     * saute pas d'un affichage à l'autre.
     */
    fun ordered(entries: List<OwnPuzzleEntry>, sort: OwnPuzzleSort, starredOnly: Boolean): List<OwnPuzzleEntry> {
        val kept = if (starredOnly) entries.filter { it.starred } else entries
        val newerFirst = compareByDescending<OwnPuzzleEntry> { it.createdAt }.thenBy { it.id }
        return when (sort) {
            OwnPuzzleSort.recent -> kept.sortedWith(newerFirst)
            OwnPuzzleSort.theme -> {
                val rank = PuzzleThemeKind.entries.associate { it.raw to it.ordinal }
                kept.sortedWith(compareBy<OwnPuzzleEntry> { rank[it.theme] ?: Int.MAX_VALUE }.then(newerFirst))
            }
            OwnPuzzleSort.mostMissed -> kept.sortedWith(compareByDescending<OwnPuzzleEntry> { it.failures }.then(newerFirst))
        }
    }

    /** « Blancs – Noirs » de la partie d'origine, si son PGN les nomme. Pendant de `OwnPuzzlesView.players(of:)`. */
    fun players(pgn: String?): String? {
        if (pgn.isNullOrBlank()) return null
        val headers = Regex("""^\[(\w+)\s+"(.*)"\]\s*$""", RegexOption.MULTILINE).findAll(pgn)
            .associate { it.groupValues[1] to it.groupValues[2].trim() }
        fun name(key: String) = headers[key]?.takeIf { it.isNotEmpty() && it != "?" }
        val white = name("White") ?: return null
        val black = name("Black") ?: return null
        return "$white – $black"
    }
}
