package com.chesslab.guess

import chesskit.Piece
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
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
        assertEquals(2, summary.wrong)
        assertEquals(8, summary.points)
        assertEquals(12, summary.maxPoints)
        assertEquals(67, summary.percent)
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
        for (game in games) {
            val line = GuessTheMove.Line.parse(game.pgn)
            assertNotNull("partie ${game.id} illisible", line)
            assertEquals("partie ${game.id}", game.plyCount, line!!.plies.size)
        }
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
