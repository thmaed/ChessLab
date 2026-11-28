package com.chesslab.guess

import android.content.res.AssetManager
import java.text.Normalizer

/**
 * Le recueil de parties de maîtres (`master_games.pgn`, recopié depuis `ChessLab/Resources` au build — voir
 * `tools/master-games/README.md`). Seuls les EN-TÊTES sont lus au chargement. Pendant de
 * `MasterGameLibrary.swift`.
 */
data class MasterGame(
    val id: Int,
    val white: String,
    val black: String,
    val event: String?,
    val site: String?,
    val year: Int?,
    val result: String?,
    val eco: String?,
    val opening: String?,
    /** Identifiant d'une partie CÉLÈBRE, traduit par [GuessTheMoveNames]. */
    val nickname: String?,
    val plyCount: Int,
    val pgn: String,
    /** Partie célèbre SANS surnom traduit (liste de Wikipédia, en-tête `[Famous "1"]`). */
    val famous: Boolean = false,
) {
    /** Partie célèbre, avec ou sans surnom. */
    val isFamous: Boolean get() = nickname != null || famous
    val moveCount: Int get() = (plyCount + 1) / 2
    val ecoFamily: MasterGameLibrary.EcoFamily?
        get() = eco?.firstOrNull()?.let { c -> MasterGameLibrary.EcoFamily.entries.firstOrNull { it.letter == c } }
    val era: MasterGameLibrary.Era? get() = year?.let { MasterGameLibrary.Era.of(it) }
}

object MasterGameLibrary {

    enum class EcoFamily(val letter: Char) { a('A'), b('B'), c('C'), d('D'), e('E') }

    enum class Era {
        romantic, classical, modern, contemporary;

        companion object {
            fun of(year: Int): Era = when {
                year < 1900 -> romantic
                year < 1946 -> classical
                year < 2000 -> modern
                else -> contemporary
            }
        }
    }

    data class Player(
        val name: String,
        val gameCount: Int,
        val firstYear: Int?,
        val lastYear: Int?,
        /** L'année MÉDIANE de ses parties : elle range un joueur dans sa période (Lasker n'est pas « avant 1900 »). */
        val medianYear: Int? = null,
    ) {
        val displayName: String get() = displayName(name)
        val era: Era? get() = medianYear?.let { Era.of(it) }
    }

    const val MINIATURE_MAX_MOVES = 25

    @Volatile private var cached: List<MasterGame>? = null

    /** Le recueil, lu une fois. Vide si le fichier manque. */
    fun games(assets: AssetManager): List<MasterGame> = cached ?: synchronized(this) {
        cached ?: runCatching {
            parse(assets.open("master_games.pgn").bufferedReader().use { it.readText() })
        }.getOrDefault(emptyList()).also { cached = it }
    }

    fun parse(text: String): List<MasterGame> = split(text).mapIndexed { index, chunk ->
        val h = headers(chunk)
        MasterGame(
            id = index,
            white = h["White"] ?: "?",
            black = h["Black"] ?: "?",
            event = h["Event"],
            site = h["Site"],
            year = h["Date"]?.take(4)?.toIntOrNull(),
            result = h["Result"],
            eco = h["ECO"],
            opening = h["Opening"],
            nickname = h["Nickname"],
            plyCount = movetext(chunk).size,
            pgn = chunk,
            famous = h["Famous"] != null,
        )
    }

    /** Les parties d'un fichier : chacune commence par une ligne d'en-tête qui suit une ligne de coups. */
    fun split(text: String): List<String> {
        val chunks = ArrayList<String>()
        val current = ArrayList<String>()
        var inMoves = false
        for (line in text.split("\n")) {
            val trimmed = line.trim()
            if (trimmed.startsWith("[")) {
                if (inMoves && current.isNotEmpty()) {
                    chunks += current.joinToString("\n").trim()
                    current.clear()
                }
                inMoves = false
            } else if (trimmed.isNotEmpty()) {
                inMoves = true
            }
            current += line
        }
        val last = current.joinToString("\n").trim()
        if (last.isNotEmpty()) chunks += last
        return chunks.filter { it.contains("[") }
    }

    fun headers(pgn: String): Map<String, String> {
        val out = HashMap<String, String>()
        for (line in pgn.split("\n")) {
            if (!line.startsWith("[")) continue
            val space = line.indexOf(' ')
            val open = line.indexOf('"')
            val close = line.lastIndexOf('"')
            if (space < 0 || open < 0 || close <= open) continue
            out[line.substring(1, space)] = line.substring(open + 1, close)
        }
        return out
    }

    private val RESULTS = setOf("1-0", "0-1", "1/2-1/2", "*")

    /** Jetons de coups : en-têtes, commentaires, variantes, numéros, annotations et résultat retirés. */
    fun movetext(pgn: String): List<String> {
        var text = pgn.split("\n").filterNot { it.startsWith("[") }.joinToString(" ")
        text = text.replace(Regex("""\{[^\}]*\}"""), " ")
        text = text.replace(Regex("""\([^)]*\)"""), " ")
        text = text.replace(Regex("""\$\d+"""), " ")
        return text.split(Regex("""\s+"""))
            .map { it.replace(Regex("""^\d+\.(\.\.)?"""), "").trimEnd('!', '?').replace("e.p.", "") }
            .filter { it.isNotEmpty() && it !in RESULTS }
    }

    /** Les joueurs qui ont au moins [minimumGames] parties, du plus ancien au plus récent. */
    fun players(games: List<MasterGame>, minimumGames: Int = 8): List<Player> {
        val years = HashMap<String, MutableList<Int>>()
        val counts = HashMap<String, Int>()
        for (game in games) for (name in listOf(game.white, game.black)) {
            counts[name] = (counts[name] ?: 0) + 1
            val list = years.getOrPut(name) { ArrayList() }
            game.year?.let { list += it }
        }
        // Un joueur a un nom (« Nom, Prénom ») : « NN » ou « ? » n'est pas un maître du recueil. Ordre
        // ALPHABÉTIQUE du nom de famille, comme iOS (28/11/2026).
        return counts.filter { it.value >= minimumGames && it.key.contains(",") }
            .map { (name, count) ->
                val sorted = years[name].orEmpty().sorted()
                Player(name, count, sorted.firstOrNull(), sorted.lastOrNull(), sorted.getOrNull(sorted.size / 2))
            }
            .sortedBy { fold(surname(it.name)) }
    }

    /** « Rubinstein, Akiba » → « Akiba Rubinstein ». */
    fun displayName(name: String): String {
        val parts = name.split(",", limit = 2).map { it.trim() }
        return if (parts.size == 2 && parts[1].isNotEmpty()) "${parts[1]} ${parts[0]}" else name
    }

    fun surname(name: String): String = name.split(",", limit = 2).first().trim()

    private fun fold(text: String): String =
        Normalizer.normalize(text, Normalizer.Form.NFD).replace(Regex("\\p{M}+"), "").lowercase()

    /** Les filtres de l'explorateur, tous combinés. Pendant de `MasterGameLibrary.Filter`. */
    data class Filter(
        val query: String = "",
        val player: String? = null,
        val era: Era? = null,
        val family: EcoFamily? = null,
        val result: String? = null,
        val famousOnly: Boolean = false,
        /** Les miniatures : 25 coups au plus. */
        val miniaturesOnly: Boolean = false,
    ) {
        val isEmpty: Boolean get() = this == Filter()

        fun matches(game: MasterGame): Boolean {
            if (player != null && game.white != player && game.black != player) return false
            if (era != null && game.era != era) return false
            if (family != null && game.ecoFamily != family) return false
            if (result != null && game.result != result) return false
            if (famousOnly && !game.isFamous) return false
            if (miniaturesOnly && game.moveCount > MINIATURE_MAX_MOVES) return false
            val needle = fold(query.trim())
            if (needle.isNotEmpty()) {
                val haystack = fold(listOf(game.white, game.black, game.event ?: "", game.site ?: "",
                    game.opening ?: "", game.eco ?: "", game.year?.toString() ?: "").joinToString(" "))
                if (!needle.split(" ").filter { it.isNotEmpty() }.all { haystack.contains(it) }) return false
            }
            return true
        }
    }
}
