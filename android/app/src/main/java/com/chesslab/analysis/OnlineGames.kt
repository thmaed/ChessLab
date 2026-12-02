package com.chesslab.analysis

import java.net.HttpURLConnection
import kotlinx.coroutines.ensureActive
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * L'import EN LIGNE de ses parties (02/12/2026, retour de Mohammed) : Lichess, puis Chess.com.
 *
 * Le réseau ne sert qu'à CE geste, déclenché par l'utilisateur : on envoie un pseudo (rien d'autre) à lichess.org ou
 * api.chess.com, on reçoit du PGN public. Aucun compte, aucune clé. Une fois les parties rangées, tout fonctionne sans
 * réseau, comme avant. C'est la SEULE raison de la permission `INTERNET`. Pendant d'`OnlineGames.swift`.
 */
enum class OnlineProvider(val displayName: String, val host: String) {
    Lichess("Lichess", "lichess.org"),
    ChessCom("Chess.com", "api.chess.com");

    /** Les pseudos des deux sites : lettres, chiffres, tiret et tiret bas. Valider AVANT d'écrire dans une adresse. */
    fun isValid(username: String): Boolean {
        val range = if (this == Lichess) 2..30 else 3..25
        return username.length in range &&
            username.all { it.code < 128 && (it.isLetterOrDigit() || it == '_' || it == '-') }
    }
}

/** La cadence, selon les seuils de Lichess : durée estimée = temps de base + 40 coups d'incrément. */
enum class OnlineSpeed {
    Bullet, Blitz, Rapid, Classical;

    companion object {
        /** « 300+3 », « 600 », « 1/259200 » (par correspondance) ou « - ». */
        fun of(timeControl: String?): OnlineSpeed? {
            if (timeControl.isNullOrEmpty()) return null
            if (timeControl == "-" || timeControl.contains('/')) return Classical
            val parts = timeControl.split('+')
            val base = parts.firstOrNull()?.toIntOrNull() ?: return null
            val increment = parts.getOrNull(1)?.toIntOrNull() ?: 0
            return when (base + 40 * increment) {
                in Int.MIN_VALUE until 180 -> Bullet
                in 180 until 480 -> Blitz
                in 480 until 1500 -> Rapid
                else -> Classical
            }
        }
    }
}

enum class OnlineOutcome { Win, Draw, Loss }

/** Une partie lue dans la réponse d'un site, avant son rangement. */
data class OnlineGame(
    val id: String,
    val pgn: String,
    val white: String,
    val black: String,
    val userIsWhite: Boolean,
    /** « 1-0 », « 0-1 », « 1/2-1/2 » ou « * ». */
    val result: String,
    val dateMs: Long?,
    val speed: OnlineSpeed?,
    val opening: String?,
) {
    val opponent: String get() = if (userIsWhite) black else white

    val outcome: OnlineOutcome?
        get() = when (result) {
            "1-0" -> if (userIsWhite) OnlineOutcome.Win else OnlineOutcome.Loss
            "0-1" -> if (userIsWhite) OnlineOutcome.Loss else OnlineOutcome.Win
            "1/2-1/2" -> OnlineOutcome.Draw
            else -> null
        }
}

/** Le filtre posé sur la liste : cadence et résultat, chacun facultatif. */
data class OnlineGameFilter(val speed: OnlineSpeed? = null, val outcome: OnlineOutcome? = null) {
    fun apply(games: List<OnlineGame>): List<OnlineGame> =
        games.filter { (speed == null || it.speed == speed) && (outcome == null || it.outcome == outcome) }
}

object OnlineGameParser {
    /**
     * Les parties d'un PGN reçu, de la plus récente à la plus ancienne, vues depuis [username]. Les variantes et les
     * positions de départ particulières (Chess960…) sont écartées : l'analyse et les puzzles de l'app sont ceux des
     * échecs classiques.
     */
    fun games(pgnText: String, username: String): List<OnlineGame> {
        val wanted = username.lowercase()
        val games = mutableListOf<OnlineGame>()
        PgnSanitizer.splitIntoGames(pgnText).forEachIndexed { index, block ->
            val tags = tags(block)
            val white = tags["White"] ?: "?"
            val black = tags["Black"] ?: "?"
            val isWhite = white.lowercase() == wanted
            if (!isWhite && black.lowercase() != wanted) return@forEachIndexed
            tags["Variant"]?.let { if (it.lowercase() !in setOf("standard", "chess")) return@forEachIndexed }
            if (tags["FEN"] != null || tags["SetUp"] == "1") return@forEachIndexed
            // Une partie sans le moindre coup (abandon au 1er trait, temps écoulé avant de jouer) ne s'analyse ni ne se devine : elle
            // n'a rien à faire dans la liste (constaté sur 100 parties réelles de Lance5500 : 8 de ce genre).
            if (com.chesslab.library.GameSignature.movetext(block).isEmpty()) return@forEachIndexed
            games += OnlineGame(
                id = tags["Site"]?.let { "$it#$index" } ?: "$index",
                pgn = block, white = white, black = black, userIsWhite = isWhite,
                result = tags["Result"] ?: "*",
                dateMs = date(tags["UTCDate"] ?: tags["Date"], tags["UTCTime"] ?: tags["EndTime"]),
                speed = OnlineSpeed.of(tags["TimeControl"]),
                opening = tags["Opening"] ?: tags["ECOUrl"]?.let(::openingName),
            )
        }
        return games.sortedByDescending { it.dateMs ?: Long.MIN_VALUE }
    }

    /** La date d'une partie (son bloc PGN), pour reprendre au-delà d'elle : la dernière page de Lichess le dit. */
    fun dateMs(pgn: String): Long? {
        val tags = tags(pgn)
        return date(tags["UTCDate"] ?: tags["Date"], tags["UTCTime"] ?: tags["EndTime"])
    }

    private val TAG = Regex("""^\[(\w+)\s+"(.*)"\]\s*$""")

    /** Les balises `[Nom "valeur"]` d'une partie. */
    fun tags(pgn: String): Map<String, String> {
        val result = linkedMapOf<String, String>()
        for (line in pgn.lineSequence()) {
            val match = TAG.matchEntire(line.trim())
            if (match == null) {
                if (result.isEmpty()) continue else break
            }
            result[match.groupValues[1]] = match.groupValues[2]
        }
        return result
    }

    private fun date(day: String?, time: String?): Long? {
        if (day == null || day.length != 10 || day.contains('?')) return null
        fun parse(pattern: String, text: String) = runCatching {
            SimpleDateFormat(pattern, Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }.parse(text)?.time
        }.getOrNull()
        return parse("yyyy.MM.dd HH:mm:ss", "$day ${time ?: "00:00:00"}") ?: parse("yyyy.MM.dd", day)
    }

    /** « …/openings/Sicilian-Defense-Open-Najdorf-Variation-6.Bg5 » → « Sicilian Defense Open Najdorf Variation ». */
    fun openingName(url: String): String? {
        val slug = url.trimEnd('/').substringAfterLast('/')
        val words = mutableListOf<String>()
        for (word in slug.split('-')) {
            if (word.isEmpty()) break
            // « Defense...4.Bb2 » : le mot est bon jusqu'au premier point, les coups commencent après.
            if (word.contains('.')) {
                val head = word.substringBefore('.')
                if (head.isNotEmpty() && !head.all { it.isDigit() }) words += head
                break
            }
            if (word.all { it.isDigit() }) break
            words += word
        }
        return words.takeIf { it.isNotEmpty() }?.joinToString(" ")
    }
}

// ---- Critères et pages (02/12/2026) : un compte de milliers de parties se parcourt page par page, jamais d'un bloc

/** Jusqu'où remonter dans le temps. */
enum class OnlinePeriod(val days: Int?) {
    Month(30), Quarter(90), Half(182), Year(365), All(null);

    fun since(now: Long = System.currentTimeMillis()): Long? = days?.let { now - it * 86_400_000L }
}

enum class OnlineColor { White, Black }

/** Ce qu'on demande : une fenêtre de temps, des cadences, un camp, un adversaire, et la taille d'une page. */
data class OnlineQuery(
    val period: OnlinePeriod = OnlinePeriod.Quarter,
    /** Vide : toutes les cadences. */
    val speeds: Set<OnlineSpeed> = emptySet(),
    val color: OnlineColor? = null,
    /** Une partie de son pseudo suffit ; vide : tous. */
    val opponent: String = "",
    val pageSize: Int = 100,
) {
    val trimmedOpponent: String get() = opponent.trim()

    /** Le même tri côté client : Chess.com ne filtre rien lui-même, et Lichess n'a pas tout. */
    fun matches(game: OnlineGame, now: Long = System.currentTimeMillis()): Boolean {
        if (speeds.isNotEmpty() && (game.speed == null || game.speed !in speeds)) return false
        if (color != null && (color == OnlineColor.White) != game.userIsWhite) return false
        if (trimmedOpponent.isNotEmpty() && !game.opponent.lowercase().contains(trimmedOpponent.lowercase())) return false
        val since = period.since(now)
        if (since != null && game.dateMs != null && game.dateMs < since) return false
        return true
    }

    companion object { val PAGE_SIZES = listOf(50, 100, 200, 500) }
}

/** Où reprendre pour la page suivante : Lichess par une date (`until`), Chess.com par les mois qu'il reste. */
data class OnlineCursor(val until: Long? = null, val months: List<String> = emptyList())

/** [next] `null` : il n'y a plus rien de plus ancien. */
data class OnlinePage(val games: List<OnlineGame>, val next: OnlineCursor?)

/** Une requête, et sa réponse : ce que les tests rejouent sans réseau. */
data class OnlineRequest(val url: String, val accept: String)
class OnlineResponse(val status: Int, val body: String)

/** Les adresses interrogées, et seulement celles-là. */
object OnlineGamesRequest {
    const val USER_AGENT = "ChessLab"

    /**
     * Lichess : les parties du joueur, hors variantes (`perfType` ne nomme que les cadences classiques). Le serveur filtre
     * la période (`since`), les cadences, le camp et l'adversaire ; `until` reprend plus loin pour la page suivante.
     */
    fun lichess(username: String, query: OnlineQuery, until: Long? = null, now: Long = System.currentTimeMillis()): OnlineRequest? {
        if (!OnlineProvider.Lichess.isValid(username)) return null
        val wanted = query.speeds.ifEmpty { OnlineSpeed.entries.toSet() }
        val perf = buildList {
            if (OnlineSpeed.Bullet in wanted) addAll(listOf("ultraBullet", "bullet"))
            if (OnlineSpeed.Blitz in wanted) add("blitz")
            if (OnlineSpeed.Rapid in wanted) add("rapid")
            if (OnlineSpeed.Classical in wanted) addAll(listOf("classical", "correspondence"))
        }
        val url = StringBuilder("https://lichess.org/api/games/user/$username?max=${query.pageSize}")
            .append("&perfType=").append(perf.joinToString(","))
            .append("&opening=true&clocks=false&evals=false")
        query.period.since(now)?.let { url.append("&since=").append(it) }
        until?.let { url.append("&until=").append(it) }
        query.color?.let { url.append("&color=").append(it.name.lowercase()) }
        if (OnlineProvider.Lichess.isValid(query.trimmedOpponent)) url.append("&vs=").append(query.trimmedOpponent)
        return OnlineRequest(url.toString(), "application/x-chess-pgn")
    }

    fun lichess(username: String, count: Int): OnlineRequest? = lichess(username, OnlineQuery(period = OnlinePeriod.All, pageSize = count))

    /** Chess.com : la liste des mois où le joueur a joué. */
    fun chessComArchives(username: String): OnlineRequest? {
        if (!OnlineProvider.ChessCom.isValid(username)) return null
        return OnlineRequest("https://api.chess.com/pub/player/${username.lowercase()}/games/archives", "application/json")
    }

    /** Chess.com : les parties d'un mois, en PGN. N'accepte qu'une adresse de `api.chess.com` en https. */
    fun chessComMonth(archiveUrl: String): OnlineRequest? {
        if (!archiveUrl.startsWith("https://api.chess.com/")) return null
        return OnlineRequest("$archiveUrl/pgn", "application/x-chess-pgn")
    }

    private val ARCHIVE = Regex("\"(https://api\\.chess\\.com/[^\"]*?/(\\d{4})/(\\d{2}))\"")

    /** Les mois de la réponse d'archives de Chess.com, du plus récent au plus ancien, sans ceux d'avant [since]. */
    fun archiveMonths(json: String, since: Long? = null): List<String> {
        val floor = since?.let { millis ->
            val c = java.util.Calendar.getInstance(java.util.TimeZone.getTimeZone("UTC")).apply { timeInMillis = millis }
            c.get(java.util.Calendar.YEAR) * 100 + c.get(java.util.Calendar.MONTH) + 1
        }
        return ARCHIVE.findAll(json).filter { floor == null || it.groupValues[2].toInt() * 100 + it.groupValues[3].toInt() >= floor }
            .map { it.groupValues[1] }.toList().reversed()
    }

    /** Les derniers mois (compatibilité : les tests d'avant les critères). */
    fun recentArchives(json: String, months: Int): List<String> = archiveMonths(json).take(months)
}

enum class OnlineGamesError { InvalidUsername, NotFound, RateLimited, Unreachable, NoGames }

class OnlineGamesException(val error: OnlineGamesError) : Exception(error.name)

/** Va chercher les parties. [fetch] est injectable : les tests rejouent des réponses écrites à la main, sans réseau. */
class OnlineGamesService(private val fetch: suspend (OnlineRequest) -> OnlineResponse = ::liveFetch) {

    /**
     * Une page de parties, de la plus récente à la plus ancienne ; [cursor] reprend là où la page d'avant s'est arrêtée.
     * [progress] (mois faits, mois à faire) ne parle que pour Chess.com, qui se lit mois par mois.
     */
    suspend fun page(
        provider: OnlineProvider, username: String, query: OnlineQuery, cursor: OnlineCursor? = null,
        progress: ((Int, Int) -> Unit)? = null,
    ): OnlinePage {
        val name = username.trim()
        if (!provider.isValid(name)) throw OnlineGamesException(OnlineGamesError.InvalidUsername)
        val page = when (provider) {
            OnlineProvider.Lichess -> lichess(name, query, cursor)
            OnlineProvider.ChessCom -> chessCom(name, query, cursor, progress)
        }
        if (cursor == null && page.games.isEmpty()) throw OnlineGamesException(OnlineGamesError.NoGames)
        return page
    }

    /** La première page, sans critères (période complète) : l'ancien appel, gardé pour les tests. */
    suspend fun games(provider: OnlineProvider, username: String, count: Int = 50): List<OnlineGame> =
        page(provider, username, OnlineQuery(period = OnlinePeriod.All, pageSize = count)).games.take(count)

    private suspend fun lichess(username: String, query: OnlineQuery, cursor: OnlineCursor?): OnlinePage {
        val request = OnlineGamesRequest.lichess(username, query, cursor?.until) ?: throw OnlineGamesException(OnlineGamesError.InvalidUsername)
        val text = send(request)
        val games = withContext(Dispatchers.Default) { OnlineGameParser.games(text, username).filter { query.matches(it) } }
        // Une page PLEINE — comptée sur ce que le serveur a RENDU, pas sur ce qu'il reste après nos écarts (parties sans coup,
        // variantes) : 100 reçues dont 8 écartées font toujours une page pleine (constaté sur Lance5500, 02/12/2026). Il y a sans
        // doute plus ancien, qu'on reprend à la date de la plus vieille partie reçue.
        val blocks = PgnSanitizer.splitIntoGames(text)
        val oldest = blocks.lastOrNull()?.let(OnlineGameParser::dateMs)
        return OnlinePage(games, if (blocks.size >= query.pageSize && oldest != null) OnlineCursor(until = oldest) else null)
    }

    private suspend fun chessCom(username: String, query: OnlineQuery, cursor: OnlineCursor?, progress: ((Int, Int) -> Unit)?): OnlinePage {
        var months = if (cursor != null) cursor.months else {
            val archives = OnlineGamesRequest.chessComArchives(username) ?: throw OnlineGamesException(OnlineGamesError.InvalidUsername)
            OnlineGamesRequest.archiveMonths(send(archives), query.period.since())
        }
        val total = months.size
        val games = mutableListOf<OnlineGame>()
        while (months.isNotEmpty() && games.size < query.pageSize) {
            kotlin.coroutines.coroutineContext.ensureActive()
            val month = months.first()
            months = months.drop(1)
            progress?.invoke(total - months.size, total)
            val request = OnlineGamesRequest.chessComMonth(month) ?: continue
            val text = send(request)
            games += withContext(Dispatchers.Default) { OnlineGameParser.games(text, username).filter { query.matches(it) } }
        }
        games.sortByDescending { it.dateMs ?: Long.MIN_VALUE }
        return OnlinePage(games, if (months.isEmpty()) null else OnlineCursor(months = months))
    }

    private suspend fun send(request: OnlineRequest): String {
        val response = try {
            fetch(request)
        } catch (e: kotlinx.coroutines.CancellationException) {
            throw e
        } catch (e: Exception) {
            throw OnlineGamesException(OnlineGamesError.Unreachable)
        }
        return when (response.status) {
            in 200..299 -> response.body
            404, 410 -> throw OnlineGamesException(OnlineGamesError.NotFound)
            429 -> throw OnlineGamesException(OnlineGamesError.RateLimited)
            else -> throw OnlineGamesException(OnlineGamesError.Unreachable)
        }
    }

    companion object {
        /** Le seul endroit de l'app qui ouvre une connexion. https uniquement, délai borné. */
        suspend fun liveFetch(request: OnlineRequest): OnlineResponse = withContext(Dispatchers.IO) {
            val connection = URL(request.url).openConnection() as HttpURLConnection
            try {
                connection.connectTimeout = 15_000
                connection.readTimeout = 25_000
                connection.setRequestProperty("Accept", request.accept)
                connection.setRequestProperty("User-Agent", OnlineGamesRequest.USER_AGENT)
                val status = connection.responseCode
                val stream = if (status in 200..299) connection.inputStream else connection.errorStream
                OnlineResponse(status, stream?.bufferedReader()?.use { it.readText() }.orEmpty())
            } finally {
                connection.disconnect()
            }
        }
    }
}
