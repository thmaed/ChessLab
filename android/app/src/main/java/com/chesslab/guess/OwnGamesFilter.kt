package com.chesslab.guess

import com.chesslab.analysis.OnlineOutcome
import com.chesslab.analysis.OnlineSpeed
import com.chesslab.library.GameRecord
import com.chesslab.library.GameSource
import com.chesslab.library.LibraryEntry
import com.chesslab.library.LibraryFolders

/**
 * Les filtres de « Vos parties » dans Coup de maître (02/12/2026) : la liste des parties importées n'en avait aucun. Source,
 * compte, résultat (vu du compte), cadence, famille d'ouverture et recherche libre. Pure : testable sans base.
 * Pendant de `OwnGamesFilter.swift`.
 */
enum class OwnSource { Lichess, ChessCom, Other }

/** Ce qu'on sait d'une partie importée pour la filtrer — calculé UNE fois (les en-têtes du PGN se lisent, pas à chaque frappe). */
data class OwnGameInfo(
    val source: OwnSource,
    val account: String?,
    val outcome: OnlineOutcome?,
    val speed: OnlineSpeed?,
    val family: MasterGameLibrary.EcoFamily?,
    /** Noms, ouverture et année, en minuscules : ce que la recherche parcourt. */
    val haystack: String,
) {
    companion object {
        fun of(white: String?, black: String?, result: String?, tags: List<String>, pgn: String): OwnGameInfo {
            val headers = MasterGameLibrary.headers(pgn)
            val account = GameSource.account(tags)
            val outcome = account?.let { LibraryFolders.outcome(LibraryEntry("imported", tags, result, white, black, null), it) }
            val year = headers["Date"]?.take(4).orEmpty()
            return OwnGameInfo(
                source = when (GameSource.split(tags).first) {
                    GameSource.Lichess -> OwnSource.Lichess
                    GameSource.ChessCom -> OwnSource.ChessCom
                    null -> OwnSource.Other
                },
                account = account,
                outcome = outcome,
                speed = OnlineSpeed.of(headers["TimeControl"]),
                family = headers["ECO"]?.firstOrNull()?.let { c -> MasterGameLibrary.EcoFamily.entries.firstOrNull { it.letter == c } },
                haystack = listOfNotNull(white, black, headers["Opening"], headers["Event"], year).joinToString(" ").lowercase(),
            )
        }

        fun of(record: GameRecord) = of(record.white, record.black, record.result, record.tagList, record.pgn)
    }
}

data class OwnGamesFilter(
    val source: OwnSource? = null,
    val account: String? = null,
    val outcome: OnlineOutcome? = null,
    val speed: OnlineSpeed? = null,
    val family: MasterGameLibrary.EcoFamily? = null,
    val query: String = "",
) {
    val isActive: Boolean get() = source != null || account != null || outcome != null || speed != null || family != null

    fun matches(info: OwnGameInfo): Boolean {
        if (source != null && info.source != source) return false
        if (account != null && info.account?.lowercase() != account.lowercase()) return false
        if (outcome != null && info.outcome != outcome) return false
        if (speed != null && info.speed != speed) return false
        if (family != null && info.family != family) return false
        val needle = query.trim().lowercase()
        return needle.isEmpty() || info.haystack.contains(needle)
    }

    companion object {
        /** Les comptes proposés : ceux du site choisi, ou tous. Les plus fournis d'abord. */
        fun accounts(infos: List<OwnGameInfo>, source: OwnSource?): List<String> {
            val counts = linkedMapOf<String, Pair<String, Int>>()
            for (info in infos) {
                if (source != null && info.source != source) continue
                val name = info.account ?: continue
                val current = counts[name.lowercase()]
                counts[name.lowercase()] = name to ((current?.second ?: 0) + 1)
            }
            return counts.values.sortedWith(compareByDescending<Pair<String, Int>> { it.second }.thenBy { it.first }).map { it.first }
        }
    }
}
