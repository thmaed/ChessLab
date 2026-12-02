package com.chesslab.library

import android.content.Context
import com.chesslab.analysis.OnlineGameParser

/**
 * D'où vient une partie importée (02/12/2026, retour d'un utilisateur : tout s'importait « mélangé » dans la
 * bibliothèque). La source se lit dans les en-têtes du PGN — Lichess met son adresse dans `Site`, Chess.com écrit
 * « Chess.com » et ajoute un `Link` — et se range comme une ÉTIQUETTE ordinaire : le filtre par étiquette, la recherche
 * et l'affichage des lignes la reprennent sans rien de nouveau dans la base (donc sans migration). Pendant de
 * `GameSource.swift`.
 */
enum class GameSource(val tag: String) {
    Lichess("Lichess"),
    ChessCom("Chess.com");

    companion object {
        /** La source d'après les en-têtes d'un PGN ; `null` : un fichier, un collage, une photo — on ne sait pas. */
        fun of(pgn: String): GameSource? {
            val tags = OnlineGameParser.tags(pgn)
            val site = (tags["Site"] ?: "").lowercase()
            return when {
                site.contains("lichess.org") -> Lichess
                site.contains("chess.com") || (tags["Link"] ?: "").lowercase().contains("chess.com") ||
                    (tags["ECOUrl"] ?: "").lowercase().contains("chess.com") -> ChessCom
                else -> null
            }
        }

        /** La source portée par les étiquettes d'une partie, et les étiquettes qui restent (celles que l'utilisateur a posées). */
        fun split(tags: List<String>): Pair<GameSource?, List<String>> =
            entries.firstOrNull { candidate -> tags.any { it.equals(candidate.tag, ignoreCase = true) } } to
                tags.filter { tag -> entries.none { it.tag.equals(tag, ignoreCase = true) } }

        /** Cette partie porte-t-elle déjà une étiquette de source ? */
        fun isTagged(tags: List<String>): Boolean =
            tags.any { tag -> entries.any { it.tag.equals(tag, ignoreCase = true) } }

        private const val PREFS = "library_source"
        private const val BACKFILL = "backfill.v1"

        /**
         * Une fois : les parties importées AVANT cette étiquette (l'import Chess.com du premier jour, un fichier collé…)
         * reçoivent la leur, d'après leur PGN. Ne touche que les parties importées qui n'en ont pas.
         */
        suspend fun backfill(context: Context, dao: GameDao) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (prefs.getBoolean(BACKFILL, false)) return
            for (record in dao.allOnce()) {
                if (record.source != "imported" || isTagged(record.tagList)) continue
                val source = of(record.pgn) ?: continue
                dao.setTags(record.id, (record.tagList + source.tag).joinToString(","))
            }
            prefs.edit().putBoolean(BACKFILL, true).apply()
        }
    }
}
