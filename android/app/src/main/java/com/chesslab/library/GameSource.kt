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
                tags.filter { tag -> !tag.startsWith(ACCOUNT_PREFIX) && entries.none { it.tag.equals(tag, ignoreCase = true) } }

        // ---- Le compte d'où vient la partie (02/12/2026)

        /**
         * Le COMPTE d'où l'on a importé (« madfly7 ») se range aussi en étiquette, précédée d'un « @ » : c'est ce qui fait les
         * dossiers de la bibliothèque (Chess.com › madfly7). Comme la source, il se cache des étiquettes qu'on édite.
         */
        const val ACCOUNT_PREFIX = "@"

        fun accountTag(name: String) = ACCOUNT_PREFIX + name

        /** Le compte porté par les étiquettes, sans son « @ » ; `null` : on ne sait pas. */
        fun account(tags: List<String>): String? = tags.firstOrNull { it.startsWith(ACCOUNT_PREFIX) && it.length > 1 }?.drop(1)

        /** Ce que l'app pose elle-même et qu'une édition d'étiquettes ne doit jamais perdre : la source et le compte. */
        fun managedTags(tags: List<String>): List<String> =
            tags.filter { tag -> tag.startsWith(ACCOUNT_PREFIX) || entries.any { it.tag.equals(tag, ignoreCase = true) } }

        /** Le compte d'une partie : celui qu'on a donné (l'import en ligne), sinon un pseudo déjà retenu qui joue cette partie, avec la casse du PGN. */
        fun accountName(white: String?, black: String?, preferred: String?, knownNames: List<String>): String? {
            for (candidate in (listOfNotNull(preferred) + knownNames).map { it.lowercase() }.filter { it.isNotEmpty() }) {
                if (white?.lowercase() == candidate) return white
                if (black?.lowercase() == candidate) return black
            }
            return null
        }

        /** Les étiquettes automatiques d'une partie importée : sa source, et son compte quand on le connaît. */
        fun autoTags(pgn: String, account: String? = null, knownNames: List<String> = emptyList()): List<String> {
            val source = of(pgn) ?: return emptyList()
            val headers = OnlineGameParser.tags(pgn)
            val name = accountName(headers["White"], headers["Black"], account, knownNames)
            return listOfNotNull(source.tag, name?.let(::accountTag))
        }

        private const val ACCOUNT_BACKFILL = "accountBackfill.v1"

        /**
         * Une fois : les parties déjà importées reçoivent leur compte. D'abord d'après les pseudos retenus ; puis, faute de mieux,
         * d'après le joueur qui revient dans le plus de parties de la même source (le titulaire du compte est dans toutes les siennes).
         */
        suspend fun backfillAccounts(context: Context, dao: GameDao, knownNames: List<String>) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (prefs.getBoolean(ACCOUNT_BACKFILL, false)) return
            class Pending(val record: GameRecord, val source: GameSource, val white: String?, val black: String?)
            val pending = mutableListOf<Pending>()
            for (record in dao.allOnce()) {
                if (record.source != "imported") continue
                val tags = record.tagList
                val source = split(tags).first ?: continue
                if (account(tags) != null) continue
                val headers = OnlineGameParser.tags(record.pgn)
                val name = accountName(headers["White"], headers["Black"], null, knownNames)
                if (name != null) dao.setTags(record.id, (tags + accountTag(name)).joinToString(","))
                else pending += Pending(record, source, headers["White"], headers["Black"])
            }
            val counts = mutableMapOf<GameSource, MutableMap<String, Int>>()
            for (item in pending) for (n in listOfNotNull(item.white, item.black)) {
                val table = counts.getOrPut(item.source) { mutableMapOf() }
                table[n.lowercase()] = (table[n.lowercase()] ?: 0) + 1
            }
            for (item in pending) {
                val table = counts[item.source].orEmpty()
                val w = item.white?.let { table[it.lowercase()] } ?: 0
                val b = item.black?.let { table[it.lowercase()] } ?: 0
                if (maxOf(w, b) < 2 || w == b) continue
                val name = (if (w > b) item.white else item.black) ?: continue
                dao.setTags(item.record.id, (item.record.tagList + accountTag(name)).joinToString(","))
            }
            prefs.edit().putBoolean(ACCOUNT_BACKFILL, true).apply()
        }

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
