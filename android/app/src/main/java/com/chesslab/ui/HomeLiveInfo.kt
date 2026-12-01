package com.chesslab.ui

import android.content.Context
import com.chesslab.guess.GuessProgressStore
import com.chesslab.library.GameRecord
import com.chesslab.library.LibraryDatabase
import com.chesslab.maia.OpponentGallery
import com.chesslab.progression.ProgressionSummary
import com.chesslab.settings.StatsStore

/**
 * Ce que les tuiles de l'accueil disent de VOUS (01/12/2026) : la dernière partie contre l'ordinateur, la cote de
 * puzzle et les puzzles à retenter, les positions d'ouverture dues, les parties de « Coup de maître » en cours. Sans
 * rien à dire, une tuile garde son accroche fixe. Pendant de `HomeLiveInfo.swift`.
 */
data class HomeLiveInfo(
    val lastEngineGame: LastEngineGame? = null,
    /** `null` tant qu'aucun puzzle coté n'a été joué. */
    val puzzleRating: Int? = null,
    /** Moins de dix puzzles : la cote s'affiche « ~1 480 ». */
    val puzzleRatingSettled: Boolean = false,
    val missedPuzzles: Int = 0,
    /** Toutes les positions dues, sans le plafond de la séance du jour. */
    val openingsDue: Int = 0,
    val guessInProgress: Int = 0,
    /** « Nouveau » sur la tuile Coup de maître : jamais ouvert, jamais joué. */
    val guessIsNew: Boolean = false,
    /** La série de jours d'entraînement, pour l'en-tête (0 : rien à dire, le slogan reste). */
    val streak: Int = 0,
) {
    /** La dernière partie contre l'ordinateur, vue du joueur. [opponent] : le prénom du personnage, ou « Stockfish ». */
    data class LastEngineGame(val result: ProgressionSummary.GameResult, val opponent: String)

    companion object {
        private const val PREFS = "home"
        private const val GUESS_SEEN = "guessTheMoveSeen"

        fun markGuessSeen(context: Context) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(GUESS_SEEN, true).apply()
        }

        /** La plus récente partie contre l'ordinateur au résultat lisible, [records] du plus récent au plus ancien. */
        fun lastEngineGame(records: List<GameRecord>): LastEngineGame? {
            for (record in records) {
                val result = ProgressionSummary.userResult(record) ?: continue
                val name = record.opponentId?.let { OpponentGallery.byId(it)?.firstName }
                return LastEngineGame(result, name ?: "Stockfish")
            }
            return null
        }

        suspend fun load(context: Context, nowMillis: Long = System.currentTimeMillis()): HomeLiveInfo {
            val db = LibraryDatabase.get(context)
            val recent = runCatching { db.games().recent(12) }.getOrDefault(emptyList())
            val rating = runCatching { StatsStore.puzzleRating(context) }.getOrNull()
            val missed = runCatching { db.puzzleProgress().missedIds().size }.getOrDefault(0)
            val due = runCatching { db.training().dueCount(nowMillis) }.getOrDefault(0)
            val inProgress = GuessProgressStore.get(context).entries.size
            val seen = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(GUESS_SEEN, false)
            val isNew = !seen && inProgress == 0 &&
                runCatching { db.guessAttempts().all().isEmpty() }.getOrDefault(false)
            return HomeLiveInfo(
                lastEngineGame = lastEngineGame(recent),
                puzzleRating = rating?.takeIf { it.count > 0 }?.displayed,
                puzzleRatingSettled = rating?.isSettled == true,
                missedPuzzles = missed,
                openingsDue = due,
                guessInProgress = inProgress,
                guessIsNew = isNew,
                streak = runCatching { com.chesslab.dailysession.TrainingDays.streak(context, nowMillis) }.getOrDefault(0),
            )
        }
    }
}
