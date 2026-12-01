package com.chesslab.guess

import chesskit.Piece
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import com.chesslab.guess.GuessTheMove.Ending.Reason as EndReason
import java.io.File

/** Pendant de `GuessTheMoveTests` (iOS) : la ligne, les coups à deviner, le barème et le recueil, sans écran. */
class GuessTheMoveTest {

    private val rotlewiRubinstein = """
        [Event "Lodz"]
        [Date "1907.12.26"]
        [White "Rotlewi, Georg"]
        [Black "Rubinstein, Akiba"]
        [Result "0-1"]
        [ECO "D02"]
        [Nickname "rubinstein-immortal"]

        1. d4 d5 2. Nf3 e6 3. e3 c5 4. c4 Nc6 5. Nc3 Nf6 6. dxc5 Bxc5 7. a3 a6 8. b4 Bd6 9. Bb2 O-O 10. Qd2 Qe7
        11. Bd3 dxc4 12. Bxc4 b5 13. Bd3 Rd8 14. Qe2 Bb7 15. O-O Ne5 16. Nxe5 Bxe5 17. f4 Bc7 18. e4 Rac8
        19. e5 Bb6+ 20. Kh1 Ng4 21. Be4 Qh4 22. g3 Rxc3 23. gxh4 Rd2 24. Qxd2 Bxe4+ 25. Qg2 Rh3 0-1
    """.trimIndent()

    @Test fun `la ligne se lit coup par coup`() {
        val line = GuessTheMove.Line.parse(rotlewiRubinstein)!!
        assertEquals(50, line.plies.size)
        assertEquals("d4", line.plies[0].san)
        assertEquals(Piece.Color.white, line.plies[0].mover)
        assertEquals(1, line.plies[1].moveNumber)
        assertEquals(Piece.Color.black, line.plies[1].mover)
        assertEquals("Rh3", line.plies[49].san)
        assertEquals(25, line.plies[49].moveNumber)
        assertEquals(1907, line.year)
    }

    @Test fun `une partie a partir d'une position est refusee`() {
        assertNull(GuessTheMove.Line.parse("[FEN \"8/8/8/8/8/8/4K3/4k3 w - - 0 1\"]\n\n1. Kd3 *"))
    }

    @Test fun `coups a deviner selon les reglages`() {
        val line = GuessTheMove.Line.parse(rotlewiRubinstein)!!
        val both = line.guessIndices(GuessTheMove.Settings(GuessTheMove.Side.both, 7))
        assertEquals(12, both.first())
        assertEquals(38, both.size)
        val black = line.guessIndices(GuessTheMove.Settings(GuessTheMove.Side.black, 7))
        assertTrue(black.all { line.plies[it].mover == Piece.Color.black })
        assertEquals(19, black.size)
        assertEquals(49, black.last())
        assertEquals(0, line.guessIndices(GuessTheMove.Settings(GuessTheMove.Side.white, 1)).first())
    }

    @Test fun `le bareme suit les seuils de la classification`() {
        fun v(user: Double, master: Double) = GuessTheMove.verdict("a2a3", "e2e4", user, master)
        assertEquals(GuessTheMove.Verdict.master, GuessTheMove.verdict("e2e4", "e2e4", null, null))
        assertEquals(GuessTheMove.Verdict.better, v(60.0, 55.0))
        assertEquals(GuessTheMove.Verdict.equal, v(55.0, 56.0))
        assertEquals(GuessTheMove.Verdict.close, v(52.0, 55.0))
        assertEquals(GuessTheMove.Verdict.inaccurate, v(48.0, 55.0))
        assertEquals(GuessTheMove.Verdict.wrong, v(40.0, 55.0))
        assertEquals(GuessTheMove.Verdict.wrong, GuessTheMove.verdict("a2a3", "e2e4", null, 50.0))
    }

    @Test fun `juste ou faux et les points`() {
        assertTrue(GuessTheMove.Verdict.equal.isRight)
        assertFalse(GuessTheMove.Verdict.close.isRight)
        assertFalse(GuessTheMove.Verdict.revealed.isRight)
        val answers = listOf(GuessTheMove.Verdict.master, GuessTheMove.Verdict.equal, GuessTheMove.Verdict.close, GuessTheMove.Verdict.wrong)
            .mapIndexed { i, v -> GuessTheMove.Answer(i, 7, Piece.Color.white, "e4", "d4", v) }
        val summary = GuessTheMove.Summary.of(answers)
        assertEquals(2, summary.right)
        assertEquals(1, summary.master)
        assertEquals(2, summary.wrong)
        assertEquals(6, summary.points)
        assertEquals(12, summary.maxPoints)
        assertEquals(50, summary.percent)
    }

    /** Le précalcul Stockfish (29/11/2026) : mêmes lignes que `engineTableParsing` (iOS). */
    @Test fun `la table precalculee se lit`() {
        val text = "0225a9465b03cf22\te5d4\tc5b6\t-56\t\te5d4\t-57\t\tc6d4\t-631\t\t-57\t\n" +
            "04ec7ac9b1290c6d\tf3e5\tf3e5\t30\t\te1g1\t19\t\tb1d2\t14\t\t\t\n" +
            "1111111111111111\ta1a8\ta1a8\t10000\t3\t\t\t\t\t\t\t\t\n" +
            "ancien format à 9 colonnes\ta\tb\t1\t\t2\t\t3\t\n"
        val table = MasterEngineTable.parse(text)
        assertEquals("l'ancien format est ignoré", 3, table.size)
        val second = table["0225a9465b03cf22"]!!.first()
        assertEquals(listOf("c5b6", "e5d4", "c6d4"), second.top.map { it.lan })
        assertEquals(MasterEngineTable.Score(-57, null), second.masterScore)
        val best = table["04ec7ac9b1290c6d"]!!.first()
        assertNull(best.master); assertEquals(MasterEngineTable.Score(30, null), best.masterScore)
        assertEquals(MasterEngineTable.Score(19, null), best.second)
        val mate = table["1111111111111111"]!!.first()
        assertEquals(MasterEngineTable.Score(10_000, 3), mate.best); assertEquals(1, mate.top.size)
    }

    /** La table à six coups (01/12/2026) : mêmes lignes que `engineTableSixMoves` (iOS). */
    @Test fun `la table a six coups se lit`() {
        val six = "7bd6409c02270343\te2e4\td2d4\t25\t\te2e4\t14\t\tg1f3\t14\t\tg2g3\t13\t\tc2c4\t12\t\te2e3\t10\t\t14\t\n" +
            "2222222222222222\ta1a8\ta1a8\t10000\t3\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\t\n" +
            "0225a9465b03cf22\te5d4\tc5b6\t-56\t\te5d4\t-57\t\tc6d4\t-631\t\t-57\t\n"
        val table = MasterEngineTable.parse(six)
        assertEquals("six coups et trois coups se lisent tous les deux", 3, table.size)
        val opening = table["7bd6409c02270343"]!!.first()
        assertEquals(listOf("d2d4", "e2e4", "g1f3", "g2g3", "c2c4", "e2e3"), opening.top.map { it.lan })
        assertEquals(MasterEngineTable.Score(14, null), opening.masterScore)
        assertEquals(MasterEngineTable.Score(10, null), opening.top[5].score)
        val mate = table["2222222222222222"]!!.first()
        assertEquals(1, mate.top.size); assertNull(mate.master)
        assertEquals(3, table["0225a9465b03cf22"]!!.first().top.size)
    }

    @Test fun `la valeur d'un coup de Stockfish`() {
        assertEquals("#3", GuessTheMove.EngineMove.evalText(10_000, 3))
        assertEquals("\u2212#2", GuessTheMove.EngineMove.evalText(-10_000, -2))
        assertTrue(GuessTheMove.EngineMove.evalText(124, null).startsWith("+1"))
        assertTrue(GuessTheMove.EngineMove.evalText(-57, null).startsWith("\u22120"))
    }

    /** Idées de Ron (29/11/2026), mêmes cas qu'iOS. */
    @Test fun `le camp vainqueur`() {
        assertEquals(GuessTheMove.Side.white, GuessTheMove.Side.winner.resolved("1-0"))
        assertEquals(GuessTheMove.Side.black, GuessTheMove.Side.winner.resolved("0-1"))
        assertEquals(GuessTheMove.Side.both, GuessTheMove.Side.winner.resolved("1/2-1/2"))
        assertEquals(GuessTheMove.Side.black, GuessTheMove.Side.black.resolved("1-0"))
        val line = GuessTheMove.Line.parse(rotlewiRubinstein)!!
        val indices = line.guessIndices(GuessTheMove.Settings(GuessTheMove.Side.winner, 1))
        assertTrue(indices.isNotEmpty() && indices.all { line.plies[it].mover == chesskit.Piece.Color.black })
    }

    @Test fun `les moments cles`() {
        assertTrue(GuessTheMove.isKeyMoment(com.chesslab.analysis.MoveQuality.brilliant))
        assertTrue(GuessTheMove.isKeyMoment(com.chesslab.analysis.MoveQuality.blunder))
        assertTrue(GuessTheMove.isKeyMoment(com.chesslab.analysis.MoveQuality.miss))
        assertFalse(GuessTheMove.isKeyMoment(com.chesslab.analysis.MoveQuality.best))
        assertFalse(GuessTheMove.isKeyMoment(com.chesslab.analysis.MoveQuality.book))
        assertFalse(GuessTheMove.isKeyMoment(null))
    }

    @Test fun `la cle ignore la prise en passant et les compteurs`() {
        val a = MasterEngineTable.key("rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6 0 2")
        assertEquals(a, MasterEngineTable.key("rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 5 9"))
        assertTrue(a != MasterEngineTable.key("rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 2"))
        // La tour a8 prise chez elle : ChessKit garde « q », python-chess non.
        assertEquals(MasterEngineTable.key("B3k2r/2p2ppp/p2p1q2/bp4Q1/4P3/5b2/Pp3P1P/R1B2RK1 w k - 0 17"),
            MasterEngineTable.key("B3k2r/2p2ppp/p2p1q2/bp4Q1/4P3/5b2/Pp3P1P/R1B2RK1 w kq - 0 17"))
        assertEquals("K", MasterEngineTable.possibleCastling("KQkq", "8/8/8/8/8/8/8/4K2R"))
    }

    /** Chaque clé de la table (calculée par Python) est celle d'une position du recueil, telle qu'Android l'écrit. */
    @Test fun `chaque entree de la table correspond a une position du recueil`() {
        val table = MasterEngineTable.parse(File("../../ChessLab/Resources/master_engine.tsv").readText())
        assertTrue("master_engine.tsv est livré", table.isNotEmpty())
        val appKeys = HashSet<String>()
        for (game in MasterGameLibrary.parse(File("../../ChessLab/Resources/master_games.pgn").readText())) {
            val line = GuessTheMove.Line.parse(game.pgn) ?: continue
            for (ply in line.plies) appKeys += MasterEngineTable.key(ply.fenBefore) + ply.lan
        }
        val unknown = table.flatMap { (key, entries) -> entries.map { key + it.masterLan } }.filter { it !in appKeys }
        assertTrue("${unknown.size} entrées sans position du recueil : ${unknown.take(3)}", unknown.isEmpty())
    }

    /** Le barème mesuré le 29/11/2026 (Maia-3 et Stockfish, 1 868 coups) : 3/3/2/1/0/0, le même qu'iOS. */
    @Test fun `le bareme`() {
        val scale = mapOf(
            GuessTheMove.Verdict.master to 3, GuessTheMove.Verdict.better to 3, GuessTheMove.Verdict.equal to 2,
            GuessTheMove.Verdict.close to 1, GuessTheMove.Verdict.inaccurate to 0, GuessTheMove.Verdict.wrong to 0,
            GuessTheMove.Verdict.revealed to 0,
        )
        for ((verdict, points) in scale) assertEquals(verdict.name, points, verdict.points)
    }

    /** Mêmes données et mêmes chiffres que `generalStatistics` (iOS). */
    @Test fun `les statistiques generales`() {
        assertNull(GuessStats.compute(emptyList()))
        assertNull(GuessStats.compute(listOf(GuessAttempt("x", "x", 0, 0, 0L))))
        val start = 1_700_000_000_000L
        val records = (0 until 12).map { i ->
            GuessAttempt("g$i", "g$i", if (i < 2) 10 else 20, 30, start + i * 60_000L, rightCount = 5, masterCount = 2)
        } + GuessAttempt("court", "court", 9, 9, start + 3_600_000L, rightCount = 3, masterCount = 3)
        val stats = GuessStats.compute(records.shuffled())!!
        assertEquals(13, stats.games)
        assertEquals(123, stats.moves)
        assertEquals(63, stats.right)
        assertEquals(27, stats.master)
        assertEquals("229/369 : pondéré par coup", 62, stats.percent)
        assertEquals(51, stats.rightPercent)
        assertEquals(22, stats.masterPercent)
        assertEquals("le 9/9 sur 3 coups n'est pas un record", 67, stats.record)
        assertEquals(10, stats.recentCount)
        assertEquals(70, stats.recentAverage)
        assertEquals(44, stats.previousAverage)
        assertEquals(26, stats.delta)
        val fewer = GuessStats.compute(records.take(12))!!
        assertEquals(67, fewer.recentAverage)
        assertNull("trois parties d'avant au moins", fewer.previousAverage)
    }

    /** « rubinstein » ouvrait sur Harrwitz–Morphy 1858, une « Dutch defence, Rubinstein variation » (29/11/2026). */
    @Test fun `la recherche classe les joueurs d'abord`() {
        val games = MasterGameLibrary.parse(File("../../ChessLab/Resources/master_games.pgn").readText())
        val results = MasterGameLibrary.Filter(query = "rubinstein").results(games)
        val isPlayer = results.map { "${it.white} ${it.black}".lowercase().contains("rubinstein") }
        val firstOther = isPlayer.indexOf(false).let { if (it < 0) isPlayer.size else it }
        assertTrue("les parties de Rubinstein d'abord", firstOther > 100)
        assertFalse("toutes avant les autres", isPlayer.drop(firstOther).contains(true))
        assertTrue("l'ouverture compte toujours", results.any { it.white.startsWith("Harrwitz") && it.black.startsWith("Morphy") })
        assertEquals(games.size, MasterGameLibrary.Filter().results(games).size)
    }

    private val twoGames = """
        [Event "London"]
        [Date "1851.06.21"]
        [White "Anderssen, Adolf"]
        [Black "Kieseritzky, Lionel"]
        [Result "1-0"]
        [ECO "C33"]
        [Nickname "immortal"]

        1. e4 e5 2. f4 exf4 1-0

        [Event "Lodz"]
        [Date "1907.12.26"]
        [White "Rotlewi, Georg"]
        [Black "Rubinstein, Akiba"]
        [Result "0-1"]
        [ECO "D02"]

        1. d4 d5 2. Nf3 e6 0-1
    """.trimIndent()

    @Test fun `le recueil se decoupe et lit ses en-tetes`() {
        val games = MasterGameLibrary.parse(twoGames)
        assertEquals(2, games.size)
        assertEquals("immortal", games[0].nickname)
        assertEquals(1851, games[0].year)
        assertEquals(MasterGameLibrary.Era.romantic, games[0].era)
        assertEquals(MasterGameLibrary.EcoFamily.c, games[0].ecoFamily)
        assertEquals(4, games[0].plyCount)
        assertEquals(MasterGameLibrary.Era.classical, games[1].era)
    }

    @Test fun `les filtres se combinent`() {
        val games = MasterGameLibrary.parse(twoGames)
        assertEquals(listOf(1907), games.filter(MasterGameLibrary.Filter(query = "rubinstein lodz")::matches).map { it.year })
        assertEquals(1, games.filter(MasterGameLibrary.Filter(famousOnly = true)::matches).size)
        assertEquals("Anderssen, Adolf", games.filter(MasterGameLibrary.Filter(result = "1-0")::matches).first().white)
        val rubinstein = MasterGameLibrary.Filter(player = "Rubinstein, Akiba", family = MasterGameLibrary.EcoFamily.d)
        assertEquals(1, games.filter(rubinstein::matches).size)
        assertTrue(games.filter(rubinstein.copy(era = MasterGameLibrary.Era.romantic)::matches).isEmpty())
        // Miniatures : 25 coups au plus — l'immortelle de Rubinstein (25 coups) en est une, de justesse.
        val immortal = MasterGameLibrary.parse(rotlewiRubinstein).first()
        assertTrue(MasterGameLibrary.Filter(miniaturesOnly = true).matches(immortal))
        val longer = MasterGameLibrary.parse(rotlewiRubinstein.replace(" 0-1", " 26. Qf3 Kf8 0-1")).first()
        assertFalse(MasterGameLibrary.Filter(miniaturesOnly = true).matches(longer))
    }

    @Test fun `une partie celebre sans surnom est reconnue`() {
        val game = MasterGameLibrary.parse("[White \"Tal, Mikhail\"]\n[Black \"Botvinnik, Mikhail\"]\n[Famous \"1\"]\n\n1. e4 e6 1-0").first()
        assertTrue(game.isFamous)
        assertNull(game.nickname)
        assertTrue(MasterGameLibrary.Filter(famousOnly = true).matches(game))
    }

    @Test fun `noms affiches prenom d'abord`() {
        assertEquals("Akiba Rubinstein", MasterGameLibrary.displayName("Rubinstein, Akiba"))
        assertEquals("NN", MasterGameLibrary.displayName("NN"))
        assertEquals("Capablanca", MasterGameLibrary.surname("Capablanca, José Raúl"))
        assertEquals(4, MasterGameLibrary.players(MasterGameLibrary.parse(twoGames), minimumGames = 1).size)
    }

    /** Pendant de `featuredSkipsPlayedGames` (iOS) : la une ne repropose pas une partie jouée. */
    @Test fun `la une - celebre non jouee, puis les plus belles, puis le plus faible score`() {
        val games = MasterGameLibrary.parse(File("../../ChessLab/Resources/master_games.pgn").readText())
        assertEquals("la qualité mesurée au tri du recueil", 1_080, games.count { it.quality != null })
        val day = java.time.LocalDate.of(2026, 12, 1)
        fun key(game: MasterGame) = GuessScores.key(game.pgn)
        val half = GuessScores.Best(1, 5, 10)

        val first = MasterGameLibrary.featured(games, day = day)!!
        assertTrue(first.isFamous)
        val played = HashMap<String, GuessScores.Best>().apply { put(key(first), half) }
        val second = MasterGameLibrary.featured(games, played, day)!!
        assertTrue("jouée, elle cède la place le jour même", second.isFamous && second.id != first.id)

        games.filter { it.isFamous }.forEach { played[key(it)] = half }
        val third = MasterGameLibrary.featured(games, played, day)!!
        val finest = games.filter { !it.isFamous }
            .sortedWith(compareByDescending<MasterGame> { it.quality ?: -1 }.thenBy { it.id })
            .take(MasterGameLibrary.FEATURED_WINDOW)
        assertTrue("les célèbres jouées : l'une des plus belles", finest.any { it.id == third.id })

        games.forEach { played[key(it)] = GuessScores.Best(1, 8, 10) }
        val weakest = games[500]
        played[key(weakest)] = GuessScores.Best(2, 1, 10)
        assertEquals("tout joué : à refaire", weakest.id, MasterGameLibrary.featured(games, played, day)?.id)
    }

    /** « Une autre » (pendant de `MasterGameLibrary.suggestion`, 30/11/2026) : jamais jouée, jamais celle qu'on écarte. */
    @Test fun `une autre - celebres et plus belles non jouees, sinon toutes les non jouees`() {
        val games = MasterGameLibrary.parse(File("../../ChessLab/Resources/master_games.pgn").readText())
        fun key(game: MasterGame) = GuessScores.key(game.pgn)
        val finest = games.filter { !it.isFamous }
            .sortedWith(compareByDescending<MasterGame> { it.quality ?: -1 }.thenBy { it.id })
            .take(MasterGameLibrary.FEATURED_WINDOW)
        val pool = (games.filter { it.isFamous } + finest).map { it.id }.toSet()
        val excluded = games.first { it.isFamous }
        val played = mapOf(key(games.filter { it.isFamous }[1]) to GuessScores.Best(1, 5, 10))
        val random = kotlin.random.Random(7)
        repeat(200) {
            val pick = MasterGameLibrary.suggestion(games, played, excluded, random)!!
            assertTrue("parmi les célèbres et les plus belles", pick.id in pool)
            assertTrue("jamais celle qu'on écarte", pick.id != excluded.id)
            assertTrue("jamais une partie jouée", played[key(pick)] == null)
        }
        // Tout le vivier joué : une partie non jouée quelconque.
        val all = HashMap<String, GuessScores.Best>()
        games.filter { it.id in pool }.forEach { all[key(it)] = GuessScores.Best(1, 5, 10) }
        val rest = MasterGameLibrary.suggestion(games, all, null, random)!!
        assertTrue(rest.id !in pool && all[key(rest)] == null)
        // Tout joué : rien à proposer.
        games.forEach { all[key(it)] = GuessScores.Best(1, 5, 10) }
        assertEquals(null, MasterGameLibrary.suggestion(games, all, null, random))
    }

    /** Pendant de `gameEnding` (iOS) : mat et pat sur l'échiquier, sinon abandon, temps ou accord selon le résultat. */
    @Test fun `la fin de partie`() {
        fun outcome(result: String, moves: String, termination: String? = null): GuessTheMove.Ending? {
            val headers = "[Result \"$result\"]\n" + (termination?.let { "[Termination \"$it\"]\n" } ?: "")
            return GuessTheMove.Line.parse("$headers\n$moves $result")?.outcome
        }
        assertEquals(GuessTheMove.Ending(Piece.Color.black, EndReason.checkmate), outcome("0-1", "1. f3 e5 2. g4 Qh4#"))
        // Le pat en dix coups de Sam Loyd.
        assertEquals(GuessTheMove.Ending(null, EndReason.stalemate), outcome("1/2-1/2", "1. e3 a5 2. Qh5 Ra6 3. Qxa5 h5 4. h4 Rah6 " +
            "5. Qxc7 f6 6. Qxd7+ Kf7 7. Qxb7 Qd3 8. Qxb8 Qh7 9. Qxc8 Kg6 10. Qe6"))
        assertEquals(GuessTheMove.Ending(Piece.Color.white, EndReason.resignation), outcome("1-0", "1. e4 e5 2. Qh5 Nc6"))
        assertEquals(GuessTheMove.Ending(Piece.Color.black, EndReason.timeout), outcome("0-1", "1. e4 e5", "Time forfeit"))
        assertEquals(GuessTheMove.Ending(Piece.Color.white, EndReason.timeout), outcome("1-0", "1. e4 e5", "Carlsen won on time"))
        assertEquals(GuessTheMove.Ending(null, EndReason.agreement), outcome("1/2-1/2", "1. e4 e5"))
        assertEquals(GuessTheMove.Ending(null, EndReason.repetition), outcome("1/2-1/2", "1. e4 e5", "Game drawn by repetition"))
        assertNull("sans résultat, rien à dire", outcome("*", "1. e4 e5"))
        assertNull("une partie lue à moitié ne dit pas comment elle finit", outcome("1-0", "1. e4 e5 2. Ke3"))
        // Le recueil : chaque partie a sa fin ; les 28 mats de python-chess.
        val games = MasterGameLibrary.parse(File("../../ChessLab/Resources/master_games.pgn").readText())
        val endings = games.mapNotNull { GuessTheMove.Line.parse(it.pgn)?.outcome }
        assertEquals(games.size, endings.size)
        assertEquals(28, endings.count { it.reason == EndReason.checkmate })
        assertEquals(5, endings.count { it.winner == null })
    }

    /** Le recueil livré avec l'app (le même fichier qu'iOS) : chaque partie se rejoue jusqu'au bout. */
    @Test fun `le recueil livre se rejoue partie par partie`() {
        val file = File("../../ChessLab/Resources/master_games.pgn")
        assertTrue("recueil introuvable : ${file.absolutePath}", file.exists())
        val games = MasterGameLibrary.parse(file.readText())
        assertTrue(games.size >= 1_000)
        assertTrue(games.count { it.isFamous } >= 60)
        assertTrue(games.any { it.white == "Kasparov, Garry" || it.black == "Kasparov, Garry" })
        assertNotNull(games.firstOrNull { it.nickname == "rubinstein-immortal" })
        // Les parties d'élite depuis 2020 (retransmissions Lichess) : les maîtres d'aujourd'hui ont leur époque.
        val today = MasterGameLibrary.players(games).filter { it.era == MasterGameLibrary.Era.contemporary }.map { it.name }
        assertTrue("Carlsen et Gukesh depuis 2000", "Carlsen, Magnus" in today && "Gukesh, D" in today)
        assertTrue(games.any { it.isFamous && it.pgn.contains("FIDE World Championship Match 2024") })
        assertEquals(MasterGameLibrary.Era.modern, MasterGameLibrary.Era.of(1999))
        assertEquals(MasterGameLibrary.Era.contemporary, MasterGameLibrary.Era.of(2000))
        val seen = HashMap<String, Int>()
        for (game in games) {
            val line = GuessTheMove.Line.parse(game.pgn)
            assertNotNull("partie ${game.id} illisible", line)
            assertEquals("partie ${game.id}", game.plyCount, line!!.plies.size)
            // Pas de QUASI-doublon (revue du 28/11/2026) : même paire, même année, mêmes 30 premiers demi-coups.
            val key = "${game.white}|${game.black}|${game.year ?: 0}|" + line.plies.take(30).joinToString(" ") { it.lan }
            assertNull("parties ${seen[key]} et ${game.id} : la même partie deux fois", seen[key])
            seen[key] = game.id
        }
    }

    /**
     * L'explorateur refait sur le modèle iOS (29/11/2026) : la partie à la une est LA MÊME que sur l'iPhone le même
     * jour (l'iPhone compte 739 949 jours au 29/11/2026, mesuré), chaque maître a son portrait dessiné, et la
     * vignette calculée pour une partie importée suit la règle du script qui a écrit l'en-tête `Thumb` du recueil.
     */
    @Test fun `explorateur - partie a la une, portraits et vignettes comme sur l'iPhone`() {
        val games = MasterGameLibrary.parse(File("../../ChessLab/Resources/master_games.pgn").readText())
        val famous = games.filter { it.isFamous }
        assertEquals(famous[(739_949 % famous.size)], MasterGameLibrary.featured(games, day = java.time.LocalDate.of(2026, 11, 29)))
        assertEquals(famous[(739_950 % famous.size)], MasterGameLibrary.featured(games, day = java.time.LocalDate.of(2026, 11, 30)))

        assertEquals("AR", MasterGameLibrary.initials("Rubinstein, Akiba"))
        assertEquals("N", MasterGameLibrary.initials("NN"))
        assertEquals("vachier-lagrave", MasterPortraits.key("Vachier-Lagrave, Maxime"))
        assertEquals("reti", MasterPortraits.key("Réti, Richard"))
        val portraits = File("../../ChessLab/Resources/master_portraits")
        val missing = MasterGameLibrary.players(games).map { MasterPortraits.key(it.name) }
            .filterNot { File(portraits, "$it.jpg").exists() }
        assertTrue("maîtres sans portrait : $missing", missing.isEmpty())

        // Le placement des pièces (ce que la vignette dessine) ; python-chess n'écrit la case « en passant » que si
        // la prise est jouable, ChessKit toujours — sans effet sur le dessin.
        for (game in games.take(200)) {
            assertEquals("vignette de la partie ${game.id}", game.thumbFen?.substringBefore(' '),
                GuessTheMove.thumbnailFen(game.pgn)?.substringBefore(' '))
        }
    }

    /** Pendant de `openedListSaysClose` (iOS) : « Fermer » pour une liste ouverte, « Tout effacer » sinon. */
    @Test fun `une liste ouverte d'un geste se ferme`() {
        assertTrue(MasterGameLibrary.isOpenedList(MasterGameLibrary.Filter(famousOnly = true)))
        assertTrue(MasterGameLibrary.isOpenedList(MasterGameLibrary.Filter(player = "Tal, Mikhail")))
        assertFalse(MasterGameLibrary.isOpenedList(MasterGameLibrary.Filter(player = "Tal, Mikhail", family = MasterGameLibrary.EcoFamily.b)))
        assertFalse(MasterGameLibrary.isOpenedList(MasterGameLibrary.Filter(query = "tal")))
        assertFalse(MasterGameLibrary.isOpenedList(MasterGameLibrary.Filter(famousOnly = true, miniaturesOnly = true)))
        assertFalse(MasterGameLibrary.isOpenedList(MasterGameLibrary.Filter()))
    }

    /** Le MÊME vecteur que `GuessTheMoveTests.swift` : la clé ne dépend que des coups. */
    @Test fun `la cle d'une partie ne depend que de ses coups`() {
        val annotated = "[Event \"Test\"]\n[White \"A\"]\n\n1. e4 e5 2. Nf3 {bon} Nc6 (2... d6 3. d4) 3. Bb5 a6 \$1 4. O-O+ 0-1"
        val plain = "1.e4 e5 2.Nf3 Nc6 3.Bb5!? a6 4.0-0 *"
        assertEquals("cc45526d7f378f3b", GuessScores.key(annotated))
        assertEquals("cc45526d7f378f3b", GuessScores.key(plain))
        assertTrue(GuessScores.key("1. d4 d5 *") != GuessScores.key(plain))
    }

    @Test fun `le meilleur score par partie`() {
        val best = GuessScores.best(listOf(
            GuessAttempt("1", "a", 9, 18, 0), GuessAttempt("2", "a", 15, 18, 0), GuessAttempt("3", "a", 3, 3, 0),
            GuessAttempt("4", "b", 0, 6, 0), GuessAttempt("5", "c", 0, 0, 0),
        ))
        assertEquals(GuessScores.Best(3, 3, 3), best["a"])
        assertEquals(100, best["a"]!!.percent)
        assertEquals(0, best["b"]!!.percent)
        assertEquals(null, best["c"])
        assertTrue(GuessScores.isBetter(GuessScores.Best(1, 18, 18), GuessScores.Best(1, 3, 3)))
    }

    @Test fun `ligne info du moteur`() {
        val (rank, line) = GuessEngine.parseInfo("info depth 18 seldepth 25 multipv 2 score cp -35 nodes 900 pv e7e5 g1f3")!!
        assertEquals(2, rank)
        assertEquals("e7e5", line.lan)
        assertEquals(-35, line.cp)
        val (_, mate) = GuessEngine.parseInfo("info depth 9 score mate 3 pv d1h5 g7g6")!!
        assertEquals(10_000, mate.cp)
        assertEquals(3, mate.mate)
        assertNull(GuessEngine.parseInfo("info string NNUE evaluation"))
    }
}
