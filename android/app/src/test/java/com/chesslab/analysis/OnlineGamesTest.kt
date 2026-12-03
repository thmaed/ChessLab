package com.chesslab.analysis

import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** L'import en ligne (02/12/2026) : lecture des réponses de Lichess et de Chess.com, sans réseau. Pendant de `OnlineGamesTests` (iOS). */
class OnlineGamesTest {

    private val lichessText = """
        [Event "Rated Blitz game"]
        [Site "https://lichess.org/AAAAAAAA"]
        [UTCDate "2026.11.30"]
        [UTCTime "18:20:00"]
        [White "Mohammed77"]
        [Black "Rival"]
        [Result "1-0"]
        [TimeControl "300+3"]
        [Variant "Standard"]
        [Opening "Sicilian Defense"]

        1. e4 c5 2. Nf3 d6 1-0

        [Event "Rated Bullet game"]
        [Site "https://lichess.org/BBBBBBBB"]
        [UTCDate "2026.12.01"]
        [UTCTime "09:00:00"]
        [White "Autre"]
        [Black "mohammed77"]
        [Result "1-0"]
        [TimeControl "60+0"]
        [Variant "Standard"]

        1. d4 d5 2. c4 e6 1-0

        [Event "Rated Chess960 game"]
        [Site "https://lichess.org/CCCCCCCC"]
        [UTCDate "2026.12.01"]
        [White "Mohammed77"]
        [Black "Rival"]
        [Result "1/2-1/2"]
        [TimeControl "600+0"]
        [Variant "Chess960"]
        [FEN "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1"]
        [SetUp "1"]

        1. e4 e5 1/2-1/2

        [Event "Autre"]
        [Site "https://lichess.org/DDDDDDDD"]
        [UTCDate "2026.12.01"]
        [White "X"]
        [Black "Y"]
        [Result "0-1"]

        1. e4 e5 0-1
    """.trimIndent()

    @Test fun `mes parties, la plus recente d'abord, et rien d'autre`() {
        val games = OnlineGameParser.games(lichessText, "Mohammed77")
        assertEquals("Chess960 et la partie d'un autre sont écartées", 2, games.size)
        assertEquals(listOf("Autre", "Rival"), games.map { it.opponent })
        assertFalse(games[0].userIsWhite)
        assertEquals(OnlineOutcome.Loss, games[0].outcome)
        assertEquals(OnlineOutcome.Win, games[1].outcome)
        assertEquals("Sicilian Defense", games[1].opening)
        assertEquals(OnlineSpeed.Bullet, games[0].speed)
        assertEquals(OnlineSpeed.Blitz, games[1].speed)
    }

    @Test fun `les parties sans aucun coup sont écartées`() {
        val empty = "[Event \"Rated Blitz game\"]\n[Site \"https://lichess.org/EMPTY000\"]\n[White \"Mohammed77\"]\n[Black \"Rival\"]\n[Result \"0-1\"]\n[TimeControl \"300+3\"]\n[Termination \"Time forfeit\"]\n\n0-1"
        assertEquals(2, OnlineGameParser.games(empty + "\n\n" + lichessText, "Mohammed77").size)
    }

    @Test fun `seuils de cadence`() {
        assertEquals(OnlineSpeed.Bullet, OnlineSpeed.of("60+0"))
        assertEquals(OnlineSpeed.Blitz, OnlineSpeed.of("180+0"))
        assertEquals(OnlineSpeed.Blitz, OnlineSpeed.of("300+3"))
        assertEquals(OnlineSpeed.Rapid, OnlineSpeed.of("600"))
        assertEquals(OnlineSpeed.Rapid, OnlineSpeed.of("900+10"))
        assertEquals(OnlineSpeed.Classical, OnlineSpeed.of("1800"))
        assertEquals(OnlineSpeed.Classical, OnlineSpeed.of("1/259200"))
        assertEquals(OnlineSpeed.Classical, OnlineSpeed.of("-"))
        assertNull(OnlineSpeed.of(null))
    }

    @Test fun `les filtres se combinent`() {
        val games = OnlineGameParser.games(lichessText, "mohammed77")
        assertEquals(1, OnlineGameFilter(speed = OnlineSpeed.Blitz).apply(games).size)
        assertEquals(1, OnlineGameFilter(outcome = OnlineOutcome.Loss).apply(games).size)
        assertTrue(OnlineGameFilter(OnlineSpeed.Blitz, OnlineOutcome.Loss).apply(games).isEmpty())
        assertEquals(2, OnlineGameFilter().apply(games).size)
    }

    @Test fun `un pseudo est verifie avant d'entrer dans une adresse`() {
        assertTrue(OnlineProvider.Lichess.isValid("Mohammed_77-x"))
        assertFalse(OnlineProvider.Lichess.isValid("a"))
        assertFalse(OnlineProvider.Lichess.isValid("a/../b"))
        assertFalse(OnlineProvider.ChessCom.isValid("ab"))
        assertFalse(OnlineProvider.ChessCom.isValid("bob?x=1"))
        assertNull(OnlineGamesRequest.lichess("x y", 10))
    }

    @Test fun `les requetes ne nomment que les serveurs attendus`() {
        val lichess = OnlineGamesRequest.lichess("Mohammed77", 50)!!
        assertTrue(lichess.url.startsWith("https://lichess.org/api/games/user/Mohammed77?"))
        assertTrue(lichess.url.contains("max=50"))
        assertEquals("https://api.chess.com/pub/player/mohammed77/games/archives", OnlineGamesRequest.chessComArchives("Mohammed77")!!.url)
        assertTrue(OnlineGamesRequest.chessComMonth("https://api.chess.com/pub/player/x/games/2026/11")!!.url.endsWith("/pgn"))
        assertNull(OnlineGamesRequest.chessComMonth("https://evil.example/pub/player/x/games/2026/11"))
        assertNull(OnlineGamesRequest.chessComMonth("http://api.chess.com/pub/x"))
        val archives = """{"archives":["https://api.chess.com/pub/player/x/games/2026/09","https://api.chess.com/pub/player/x/games/2026/10","https://api.chess.com/pub/player/x/games/2026/11"]}"""
        assertEquals(
            listOf("https://api.chess.com/pub/player/x/games/2026/11", "https://api.chess.com/pub/player/x/games/2026/10"),
            OnlineGamesRequest.recentArchives(archives, 2),
        )
    }

    @Test fun `le nom d'une ouverture Chess_com`() {
        assertEquals("Sicilian Defense Open Najdorf Variation", OnlineGameParser.openingName("https://www.chess.com/openings/Sicilian-Defense-Open-Najdorf-Variation-6.Bg5"))
        assertEquals("Italian Game", OnlineGameParser.openingName("https://www.chess.com/openings/Italian-Game-3...Nf6"))
    }

    // ---- Critères et pages (02/12/2026)

    @Test fun `la requête Lichess porte les critères`() {
        val now = 1_800_000_000_000L
        val query = OnlineQuery(OnlinePeriod.Quarter, setOf(OnlineSpeed.Blitz, OnlineSpeed.Rapid), OnlineColor.White, "Rival42", 200)
        val url = OnlineGamesRequest.lichess("Mohammed77", query, until = 1_799_000_000_000L, now = now)!!.url
        assertTrue(url.contains("max=200"))
        assertTrue(url.contains("perfType=blitz,rapid"))
        assertTrue(url.contains("color=white"))
        assertTrue(url.contains("vs=Rival42"))
        assertTrue(url.contains("until=1799000000000"))
        assertTrue(url.contains("since=${now - 90 * 86_400_000L}"))
        assertFalse(OnlineGamesRequest.lichess("Mohammed77", OnlineQuery(period = OnlinePeriod.All), now = now)!!.url.contains("since="))
        assertTrue(OnlineGamesRequest.lichess("Mohammed77", OnlineQuery(speeds = setOf(OnlineSpeed.Classical)), now = now)!!.url.contains("classical,correspondence"))
    }

    @Test fun `les critères filtrent aussi côté client`() {
        val games = OnlineGameParser.games(lichessText, "Mohammed77")
        assertTrue(OnlineQuery(OnlinePeriod.All, setOf(OnlineSpeed.Blitz)).matches(games[1]))
        assertFalse(OnlineQuery(OnlinePeriod.All, setOf(OnlineSpeed.Rapid)).matches(games[1]))
        assertTrue(OnlineQuery(OnlinePeriod.All, color = OnlineColor.White).matches(games[1]))
        assertFalse(OnlineQuery(OnlinePeriod.All, color = OnlineColor.Black).matches(games[1]))
        assertTrue(OnlineQuery(OnlinePeriod.All, opponent = "riv").matches(games[1]))
        assertFalse(OnlineQuery(OnlinePeriod.All, opponent = "zzz").matches(games[1]))
        assertFalse(OnlineQuery(OnlinePeriod.Month).matches(games[1], now = 1_830_000_000_000L))
    }

    @Test fun `les mois Chess_com se filtrent par période et se rangent du plus récent`() {
        val archives = """{"archives":["https://api.chess.com/a/2025/10","https://api.chess.com/a/2026/09","https://api.chess.com/a/2026/10","https://api.chess.com/a/2026/11"]}"""
        val now = 1_796_000_000_000L // fin nov. 2026
        assertEquals(
            listOf("https://api.chess.com/a/2026/11", "https://api.chess.com/a/2026/10", "https://api.chess.com/a/2026/09"),
            OnlineGamesRequest.archiveMonths(archives, OnlinePeriod.Quarter.since(now)),
        )
        assertEquals(4, OnlineGamesRequest.archiveMonths(archives, null).size)
    }

    @Test fun `les pages Lichess repartent de la date de la plus ancienne`() = runBlocking {
        val service = OnlineGamesService { OnlineResponse(200, lichessText) }
        val first = service.page(OnlineProvider.Lichess, "Mohammed77", OnlineQuery(OnlinePeriod.All, pageSize = 2))
        assertEquals(2, first.games.size)
        assertNotNull(first.next?.until)
        // Quatre parties reçues pour une page de trois : pleine, même si deux seulement sont les nôtres.
        val full = service.page(OnlineProvider.Lichess, "Mohammed77", OnlineQuery(OnlinePeriod.All, pageSize = 3))
        assertTrue("la page est pleine sur ce que le serveur a rendu", full.games.size == 2 && full.next != null)
        assertNull("une page incomplète : plus rien de plus ancien", service.page(OnlineProvider.Lichess, "Mohammed77", OnlineQuery(OnlinePeriod.All, pageSize = 5)).next)
    }

    @Test fun `les pages Chess_com parcourent les mois restants`() = runBlocking {
        val calls = mutableListOf<String>()
        val month = lichessText.replace("lichess.org", "chess.com")
        val service = OnlineGamesService { request ->
            calls += request.url
            if (request.url.endsWith("/archives")) {
                OnlineResponse(200, """{"archives":["https://api.chess.com/pub/player/mohammed77/games/2026/09","https://api.chess.com/pub/player/mohammed77/games/2026/10","https://api.chess.com/pub/player/mohammed77/games/2026/11"]}""")
            } else OnlineResponse(200, month)
        }
        val query = OnlineQuery(OnlinePeriod.All, pageSize = 2)
        val first = service.page(OnlineProvider.ChessCom, "Mohammed77", query)
        assertEquals(2, first.games.size)
        assertEquals("deux mois restent à lire", 2, first.next?.months?.size)
        val second = service.page(OnlineProvider.ChessCom, "Mohammed77", query, first.next)
        assertEquals(2, second.games.size)
        assertEquals(1, second.next?.months?.size)
        assertEquals("archives, puis un mois par page", 3, calls.size)
    }

    // ---- Dates précises et liste par mois (02/12/2026)

    private val utc = java.util.TimeZone.getTimeZone("UTC")

    private fun day(y: Int, m: Int, d: Int, h: Int = 12): Long =
        java.util.Calendar.getInstance(utc).apply { clear(); set(y, m - 1, d, h, 0) }.timeInMillis

    private fun game(id: String, date: Long?) =
        OnlineGame(id, "", "me", "you", true, "1-0", date, OnlineSpeed.Blitz, null)

    @Test fun `des dates précises couvrent des jours entiers et se remettent dans l'ordre`() {
        val query = OnlineQuery(OnlinePeriod.Custom, from = day(2026, 11, 20), to = day(2026, 11, 5)) // à l'envers
        val (since, until) = query.window()
        assertEquals(OnlineQuery.startOfDay(day(2026, 11, 5)), since)
        assertEquals("le 20 compte en entier : fin exclue le 21 à minuit", OnlineQuery.plusDays(OnlineQuery.startOfDay(day(2026, 11, 20)), 1), until)
        assertNull(OnlineQuery(OnlinePeriod.All).window().second)
    }

    @Test fun `des dates précises bornent la requête Lichess aux deux bouts`() {
        val query = OnlineQuery(OnlinePeriod.Custom, from = day(2026, 11, 5), to = day(2026, 11, 20))
        val (since, until) = query.window()
        val url = OnlineGamesRequest.lichess("Mohammed77", query)!!.url
        assertTrue(url, url.contains("since=$since"))
        assertTrue(url, url.contains("until=${until!! - 1}"))
        // Une reprise plus ancienne que la fin de la fenêtre l'emporte.
        val older = since!! + 5_000
        assertTrue(OnlineGamesRequest.lichess("Mohammed77", query, until = older)!!.url.contains("until=$older"))
    }

    @Test fun `des dates précises filtrent côté client et écartent les parties sans date`() {
        val query = OnlineQuery(OnlinePeriod.Custom, from = day(2026, 11, 5), to = day(2026, 11, 20))
        val (since, until) = query.window()
        assertTrue(query.matches(game("in", since!! + 3_600_000)))
        assertFalse(query.matches(game("before", since - 3_600_000)))
        assertFalse(query.matches(game("after", until!! + 3_600_000)))
        assertFalse(query.matches(game("undated", null)))
    }

    @Test fun `les mois Chess_com sont bornés des deux côtés`() {
        val archives = """{"archives":["https://api.chess.com/a/2026/08","https://api.chess.com/a/2026/09","https://api.chess.com/a/2026/10","https://api.chess.com/a/2026/11"]}"""
        // Du 15 sept. au 31 oct. inclus (fin exclue : 1er nov. minuit) : septembre et octobre seulement.
        val months = OnlineGamesRequest.archiveMonths(archives, since = day(2026, 9, 15, 0), until = day(2026, 11, 1, 0))
        assertEquals(listOf("https://api.chess.com/a/2026/10", "https://api.chess.com/a/2026/09"), months)
    }

    @Test fun `le filtre de la liste garde les parties entre deux jours`() {
        val games = listOf(game("a", day(2026, 11, 3)), game("b", day(2026, 11, 10)), game("c", day(2026, 11, 28)), game("d", null))
        assertEquals(4, OnlineGameFilter().apply(games, utc).size)
        val both = OnlineGameFilter(from = day(2026, 11, 10, 0), to = day(2026, 11, 28, 0))
        assertEquals(listOf("b", "c"), both.apply(games, utc).map { it.id })
        assertEquals(listOf("b", "c"), OnlineGameFilter(from = day(2026, 11, 10, 0)).apply(games, utc).map { it.id })
        assertEquals(listOf("a", "b"), OnlineGameFilter(to = day(2026, 11, 10, 0)).apply(games, utc).map { it.id })
    }

    @Test fun `les parties se rangent par mois, le plus récent d'abord, sans date à la fin`() {
        val games = listOf(
            game("a", day(2026, 11, 28)), game("n", null), game("b", day(2026, 11, 2)),
            game("c", day(2026, 10, 30)), game("d", day(2025, 12, 1)),
        )
        val groups = OnlineGrouping.byMonth(games, utc)
        assertEquals(listOf("2026-11", "2026-10", "2025-12", "unknown"), groups.map { it.id })
        assertEquals(listOf("a", "b"), groups[0].games.map { it.id })
        assertEquals(listOf("n"), groups[3].games.map { it.id })
        assertNull(groups[3].startMs)
        assertEquals(day(2026, 11, 1, 0), groups[0].startMs)
        assertTrue(OnlineGrouping.byMonth(emptyList(), utc).isEmpty())
    }

    @Test fun `Chess_com dit combien de parties il a déjà trouvées`() = runBlocking {
        val archives = """{"archives":["https://api.chess.com/pub/player/mohammed77/games/2026/10","https://api.chess.com/pub/player/mohammed77/games/2026/11"]}"""
        val month = lichessText.replace("lichess.org", "chess.com")
        val service = OnlineGamesService { request ->
            OnlineResponse(200, if (request.url.endsWith("/archives")) archives else month)
        }
        val seen = mutableListOf<Triple<Int, Int, Int>>()
        service.page(OnlineProvider.ChessCom, "Mohammed77", OnlineQuery(OnlinePeriod.All, pageSize = 500)) { done, total, found -> seen += Triple(done, total, found) }
        assertEquals(2, seen.last().first)
        assertEquals(2, seen.last().second)
        assertTrue(seen.last().third > 0)
    }

    @Test fun `le sélecteur de date et l'appareil parlent du même jour`() {
        val local = day(2026, 11, 5)
        assertEquals(pickerToLocalDay(localDayToPicker(local)).let { OnlineQuery.startOfDay(it) }, OnlineQuery.startOfDay(local))
    }

    @Test fun `le mot avant le premier coup est gardé`() {
        assertEquals("English Opening Anglo Indian Kings Indian Defense", OnlineGameParser.openingName("https://www.chess.com/openings/English-Opening-Anglo-Indian-Kings-Indian-Defense...4.Bb2-O-O"))
    }

    @Test fun `Lichess - la liste revient`() = runBlocking {
        val service = OnlineGamesService { OnlineResponse(200, lichessText) }
        assertEquals(2, service.games(OnlineProvider.Lichess, "Mohammed77").size)
    }

    @Test fun `Chess_com remonte les mois du plus recent au plus ancien et s'arrete a temps`() = runBlocking {
        val calls = mutableListOf<String>()
        val month = lichessText.replace("lichess.org", "chess.com")
        val service = OnlineGamesService { request ->
            calls += request.url
            if (request.url.endsWith("/archives")) {
                OnlineResponse(200, """{"archives":["https://api.chess.com/pub/player/mohammed77/games/2026/10","https://api.chess.com/pub/player/mohammed77/games/2026/11"]}""")
            } else OnlineResponse(200, month)
        }
        val games = service.games(OnlineProvider.ChessCom, "Mohammed77", count = 2)
        assertEquals(2, games.size)
        assertEquals("le mois le plus récent suffit", 2, calls.size)
        assertTrue(calls.last().endsWith("/2026/11/pgn"))
    }

    @Test fun `les erreurs ont un nom`() = runBlocking {
        fun service(status: Int) = OnlineGamesService { OnlineResponse(status, "") }
        suspend fun error(service: OnlineGamesService, user: String = "Nobody") =
            runCatching { service.games(OnlineProvider.Lichess, user) }.exceptionOrNull().let { (it as OnlineGamesException).error }
        assertEquals(OnlineGamesError.NotFound, error(service(404)))
        assertEquals(OnlineGamesError.RateLimited, error(service(429)))
        assertEquals(OnlineGamesError.Unreachable, error(service(500)))
        assertEquals(OnlineGamesError.InvalidUsername, error(service(200), "a/b"))
        assertEquals(OnlineGamesError.NoGames, error(service(200)))
        assertEquals(OnlineGamesError.Unreachable, error(OnlineGamesService { throw java.io.IOException("hors ligne") }))
    }
}
