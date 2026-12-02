package com.chesslab.analysis

import java.net.HttpURLConnection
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

/** Une requête, et sa réponse : ce que les tests rejouent sans réseau. */
data class OnlineRequest(val url: String, val accept: String)
class OnlineResponse(val status: Int, val body: String)

/** Les adresses interrogées, et seulement celles-là. */
object OnlineGamesRequest {
    const val USER_AGENT = "ChessLab"

    /** Lichess : les N dernières parties, hors variantes (`perfType` ne nomme que les cadences classiques). */
    fun lichess(username: String, count: Int): OnlineRequest? {
        if (!OnlineProvider.Lichess.isValid(username)) return null
        return OnlineRequest(
            "https://lichess.org/api/games/user/$username?max=$count" +
                "&perfType=ultraBullet,bullet,blitz,rapid,classical,correspondence" +
                "&opening=true&clocks=false&evals=false",
            "application/x-chess-pgn",
        )
    }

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

    /** Les derniers mois de la réponse d'archives de Chess.com (la liste est du plus ancien au plus récent). */
    fun recentArchives(json: String, months: Int): List<String> =
        Regex("\"(https://api\\.chess\\.com/[^\"]+/games/\\d{4}/\\d{2})\"").findAll(json)
            .map { it.groupValues[1] }.toList().takeLast(months).reversed()
}

enum class OnlineGamesError { InvalidUsername, NotFound, RateLimited, Unreachable, NoGames }

class OnlineGamesException(val error: OnlineGamesError) : Exception(error.name)

/** Va chercher les parties. [fetch] est injectable : les tests rejouent des réponses écrites à la main, sans réseau. */
class OnlineGamesService(private val fetch: suspend (OnlineRequest) -> OnlineResponse = ::liveFetch) {

    suspend fun games(provider: OnlineProvider, username: String, count: Int = 50): List<OnlineGame> {
        val name = username.trim()
        if (!provider.isValid(name)) throw OnlineGamesException(OnlineGamesError.InvalidUsername)
        val games = when (provider) {
            OnlineProvider.Lichess -> lichess(name, count)
            OnlineProvider.ChessCom -> chessCom(name, count)
        }
        if (games.isEmpty()) throw OnlineGamesException(OnlineGamesError.NoGames)
        return games.take(count)
    }

    private suspend fun lichess(username: String, count: Int): List<OnlineGame> {
        val request = OnlineGamesRequest.lichess(username, count) ?: throw OnlineGamesException(OnlineGamesError.InvalidUsername)
        val text = send(request)
        return withContext(Dispatchers.Default) { OnlineGameParser.games(text, username) }
    }

    private suspend fun chessCom(username: String, count: Int): List<OnlineGame> {
        val archives = OnlineGamesRequest.chessComArchives(username) ?: throw OnlineGamesException(OnlineGamesError.InvalidUsername)
        val months = OnlineGamesRequest.recentArchives(send(archives), MAXIMUM_MONTHS)
        val games = mutableListOf<OnlineGame>()
        for (month in months) {
            val request = OnlineGamesRequest.chessComMonth(month) ?: continue
            val text = send(request)
            games += withContext(Dispatchers.Default) { OnlineGameParser.games(text, username) }
            if (games.size >= count) break
        }
        return games.sortedByDescending { it.dateMs ?: Long.MIN_VALUE }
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
        /** Combien de mois de Chess.com on remonte, au plus, pour trouver `count` parties. */
        const val MAXIMUM_MONTHS = 4

        /** Le seul endroit de l'app qui ouvre une connexion. https uniquement, délai borné, pas de redirection vers autre chose. */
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
