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
    /** La position de la vignette (12e coup), calculée par le script de construction (en-tête `Thumb`). */
    val thumbFen: String? = null,
    /** La qualité mesurée par Stockfish au tri du recueil (0-100, en-tête `Quality`), `null` si non mesurée. */
    val quality: Int? = null,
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
    private const val IOS_ERA_DAY_OF_EPOCH = 719_163L

    @Volatile private var cached: List<MasterGame>? = null

    /** Le recueil s'il est déjà lu, sans le lire (`null` sinon) — l'écran n'attend alors rien. */
    fun gamesIfLoaded(): List<MasterGame>? = cached

    /** Le recueil, lu une fois. Vide si le fichier manque. À appeler HORS du fil de l'interface la première fois. */
    fun games(assets: AssetManager): List<MasterGame> = cached ?: synchronized(this) {
        cached ?: runCatching {
            parse(assets.open("master_games.pgn").bufferedReader().use { it.readText() })
        }.getOrDefault(emptyList()).also { games ->
            // Les clés de score, calculées UNE fois avec le recueil, hors du fil de l'interface (pendant de
            // `MasterGameLibrary.scoreKeys`, 29/11/2026) : les listes masquent désormais les parties déjà jouées.
            scoreKeys = games.map { GuessScores.key(it.pgn) }
            cached = games
        }
    }

    @Volatile private var scoreKeys: List<String> = emptyList()

    /** La clé de score de chaque partie du recueil, dans l'ordre de [games] (vide tant qu'il n'est pas lu). */
    fun scoreKeys(): List<String> = scoreKeys

    /** La clé de score ([GuessScores.key]) d'une partie du recueil, lue dans le cache ; calculée sinon. */
    fun scoreKey(game: MasterGame): String {
        val keys = scoreKeys
        val games = cached
        return if (games != null && game.id in keys.indices && games[game.id].pgn == game.pgn) keys[game.id]
        else GuessScores.key(game.pgn)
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
            thumbFen = h["Thumb"],
            quality = h["Quality"]?.toIntOrNull(),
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

    // Compilées UNE fois (29/11/2026) : `movetext` les recompilait à chaque appel, dont une PAR COUP — quelque
    // 100 000 compilations pour lire le recueil, douze secondes d'écran figé sur le Galaxy A16 (ANR).
    private val COMMENT = Regex("""\{[^\}]*\}""")
    private val VARIATION = Regex("""\([^)]*\)""")
    private val NAG = Regex("""\$\d+""")
    private val SPACES = Regex("""\s+""")

    /** Jetons de coups : en-têtes, commentaires, variantes, numéros, annotations et résultat retirés. */
    fun movetext(pgn: String): List<String> {
        var text = pgn.split("\n").filterNot { it.startsWith("[") }.joinToString(" ")
        text = text.replace(COMMENT, " ")
        text = text.replace(VARIATION, " ")
        text = text.replace(NAG, " ")
        return text.split(SPACES)
            .map { stripMoveNumber(it).trimEnd('!', '?').replace("e.p.", "") }
            .filter { it.isNotEmpty() && it !in RESULTS }
    }

    /** « 12. », « 12... » ou « 12.e4 » → ce qui suit le numéro ; sans numéro, le jeton tel quel. Même effet que
     *  l'expression `^\d+\.(\.\.)?`, écrit à la main : par coup, une expression coûtait trop cher sur téléphone. */
    private fun stripMoveNumber(token: String): String {
        var i = 0
        while (i < token.length && token[i].isDigit()) i++
        if (i == 0 || i >= token.length || token[i] != '.') return token
        i++
        if (token.startsWith("..", i)) i += 2
        return token.substring(i)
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

    /**
     * La partie « à la une » du jour : une partie célèbre, la même toute la journée, une autre le lendemain.
     * Pendant de `featured(in:on:)`, qui compte les jours depuis l'an 1 (`ordinality(of: .day, in: .era)`, mesuré :
     * 719 163 le 1er janvier 1970) : le même décalage donne LA MÊME partie à la une que l'iPhone, le même jour.
     */
    /** Parmi combien des plus belles parties non jouées la une tourne, une fois les célèbres toutes jouées. */
    const val FEATURED_WINDOW = 30

    /**
     * La partie « à la une » du jour (revue le 29/11/2026 : elle revenait une fois jouée). Une partie célèbre PAS
     * ENCORE JOUÉE, une autre chaque jour ; les célèbres toutes jouées, l'une des [FEATURED_WINDOW] plus belles parties
     * ([MasterGame.quality]) pas encore jouées ; tout joué, celle de votre plus faible score. [played] : le meilleur
     * score de chaque partie jouée, par clé [GuessScores.key] ([GuessScores.best]). Pendant de
     * `MasterGameLibrary.featured(in:played:on:calendar:)` (iOS), même jour, même choix.
     */
    fun featured(
        games: List<MasterGame>,
        played: Map<String, GuessScores.Best> = emptyMap(),
        day: java.time.LocalDate = java.time.LocalDate.now(),
    ): MasterGame? {
        if (games.isEmpty()) return null
        val index = day.toEpochDay() + IOS_ERA_DAY_OF_EPOCH
        fun score(game: MasterGame): GuessScores.Best? = if (played.isEmpty()) null else played[scoreKey(game)]
        fun <T> pick(list: List<T>): T = list[Math.floorMod(index, list.size.toLong()).toInt()]
        val famous = games.filter { it.isFamous && score(it) == null }
        if (famous.isNotEmpty()) return pick(famous)
        val window = games.asSequence()
            .sortedWith(compareByDescending<MasterGame> { it.quality ?: -1 }.thenBy { it.id })
            .filter { score(it) == null }
            .take(FEATURED_WINDOW)
            .toList()
        if (window.isNotEmpty()) return pick(window)
        return games.minWith(compareBy<MasterGame> { score(it)?.percent ?: 0 }.thenBy { it.id })
    }

    /**
     * « Une autre » (29/11/2026) : une partie tirée au sort parmi les parties célèbres et les [FEATURED_WINDOW] plus
     * belles, jamais une partie déjà jouée ni [excluding] ; parmi toutes les non jouées s'il n'en reste pas. Pendant de
     * `MasterGameLibrary.suggestion(in:played:excluding:)`.
     */
    fun suggestion(
        games: List<MasterGame>,
        played: Map<String, GuessScores.Best>,
        excluding: MasterGame?,
        random: kotlin.random.Random = kotlin.random.Random.Default,
    ): MasterGame? {
        val unplayed = games.filter { it.id != excluding?.id && (played.isEmpty() || played[scoreKey(it)] == null) }
        val finest = unplayed.filter { !it.isFamous }
            .sortedWith(compareByDescending<MasterGame> { it.quality ?: -1 }.thenBy { it.id })
            .take(FEATURED_WINDOW)
        val pool = unplayed.filter { it.isFamous } + finest
        return (pool.ifEmpty { unplayed }).randomOrNull(random)
    }

    /** Le prénom seul (« Rubinstein, Akiba » → « Akiba »), vide sans virgule. */
    fun givenName(name: String): String {
        val parts = name.split(",", limit = 2)
        return if (parts.size == 2) parts[1].trim() else ""
    }

    /** Initiales pour un médaillon (« Rubinstein, Akiba » → « AR »). */
    fun initials(name: String): String =
        ((givenName(name).firstOrNull()?.toString() ?: "") + (surname(name).firstOrNull()?.toString() ?: "")).uppercase()

    /** « Rubinstein, Akiba » → « Akiba Rubinstein ». */
    fun displayName(name: String): String {
        val parts = name.split(",", limit = 2).map { it.trim() }
        return if (parts.size == 2 && parts[1].isNotEmpty()) "${parts[1]} ${parts[0]}" else name
    }

    fun surname(name: String): String = name.split(",", limit = 2).first().trim()

    private val MARKS = Regex("\\p{M}+")
    private fun fold(text: String): String =
        Normalizer.normalize(text, Normalizer.Form.NFD).replace(MARKS, "").lowercase()

    /**
     * Une liste OUVERTE d'un geste — « Tout voir » des parties célèbres, ou un maître touché — et non composée par une
     * recherche ou des filtres : son bouton dit « Fermer », pas « Tout effacer » (29/11/2026). Pendant de
     * `isOpenedList(_:)`.
     */
    fun isOpenedList(filter: Filter): Boolean =
        filter == Filter(famousOnly = true) || (filter.player != null && filter == Filter(player = filter.player))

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

        /**
         * L'ordre des résultats d'une recherche (29/11/2026, pendant de `Filter.relevance` iOS) : d'abord les parties
         * où les mots cherchés sont des JOUEURS, puis le tournoi, le lieu ou l'année, enfin l'ouverture.
         * « Rubinstein » trouvait d'abord Harrwitz–Morphy 1858, une « Dutch defence, Rubinstein variation ».
         */
        fun relevance(game: MasterGame): Int {
            val words = fold(query.trim()).split(" ").filter { it.isNotEmpty() }
            if (words.isEmpty()) return 0
            val players = fold("${game.white} ${game.black}")
            if (words.all { players.contains(it) }) return 0
            val context = fold(listOf(players, game.event ?: "", game.site ?: "", game.year?.toString() ?: "").joinToString(" "))
            return if (words.all { context.contains(it) }) 1 else 2
        }

        /** Les parties qui correspondent, les plus pertinentes d'abord ; à pertinence égale, l'ordre du recueil. */
        fun results(games: List<MasterGame>): List<MasterGame> {
            val matching = games.filter(::matches)
            if (query.isBlank()) return matching
            return matching.sortedBy(::relevance) // tri stable : l'ordre du recueil départage
        }
    }
}
