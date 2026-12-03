package com.chesslab.guess

import com.chesslab.analysis.MoveQuality
import chesskit.Piece
import com.chesslab.guess.GuessTheMove.Verdict
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Les statistiques détaillées de « Coup de maître » (01/12/2026). Mêmes cas qu'iOS (`GuessInsightsTests.swift`). */
class GuessInsightsTest {
    private fun answer(verdict: Verdict, quality: MoveQuality?) =
        GuessTheMove.Answer(0, 1, Piece.Color.white, "e4", null, verdict, quality)

    private fun game(id: Int, white: String, black: String, year: Int, eco: String, famous: Boolean = false) =
        MasterGame(id, white, black, null, null, year, "1-0", eco, null, null, 40, "$id", famous = famous)

    @Test fun `le detail - deux lettres par coup, verdict puis qualite du coup du maitre`() {
        val text = GuessDetail.encode(listOf(
            answer(Verdict.master, MoveQuality.brilliant), answer(Verdict.better, MoveQuality.blunder),
            answer(Verdict.revealed, null), answer(Verdict.close, MoveQuality.best),
        ))
        assertEquals("le même texte qu'iOS", "mBbUr-cS", text)
        assertEquals(listOf(
            GuessDetail.Move(Verdict.master, MoveQuality.brilliant), GuessDetail.Move(Verdict.better, MoveQuality.blunder),
            GuessDetail.Move(Verdict.revealed, null), GuessDetail.Move(Verdict.close, MoveQuality.best),
        ), GuessDetail.decode(text))
        assertEquals(emptyList<GuessDetail.Move>(), GuessDetail.decode(""))
        assertEquals("une paire illisible est sautée, une lettre seule ignorée", emptyList<GuessDetail.Move>(), GuessDetail.decode("zBm"))
        for (quality in MoveQuality.entries) {
            assertEquals(quality, GuessDetail.decode(GuessDetail.encode(listOf(answer(Verdict.wrong, quality)))).first().masterQuality)
        }
    }

    @Test fun `le bilan detaille`() {
        val tal = "Tal, Mikhail"; val fischer = "Fischer, Robert James"; val other = "Smith, John"
        val games = listOf(
            game(0, tal, other, 1960, "B20", famous = true),
            game(1, fischer, tal, 1970, "E60"),
            game(2, fischer, other, 1895, "C50"),
        )
        val keys = listOf("k0", "k1", "k2")
        val masters = listOf(tal, fischer).map { MasterGameLibrary.Player(it, 10, null, null) }
        val start = 1_000_000_000L
        val attempts = listOf(
            GuessAttempt("1", "k0", 30, 30, start),
            GuessAttempt("2", "k1", 15, 30, start + 10_000, detail = "mBbMmUwSwScEcEiOrOr-"),
            GuessAttempt("3", "importée", 6, 15, start + 20_000),
            GuessAttempt("4", "k0", 0, 30, start + 30_000),
            GuessAttempt("5", "k2", 0, 0, start + 40_000),
        )
        val insights = GuessInsights.compute(attempts, games, keys, masters)!!

        assertEquals(listOf(100, 50, 40, 0), insights.history.map { it.percent })
        assertEquals(listOf(100, 75, 63, 48), insights.history.map { it.rolling })

        assertEquals(10, insights.detailedMoves)
        assertEquals(mapOf(Verdict.master to 2, Verdict.better to 1, Verdict.wrong to 2, Verdict.close to 2, Verdict.inaccurate to 1, Verdict.revealed to 2), insights.verdicts)
        assertEquals(1, insights.brilliantTotal); assertEquals(1, insights.brilliantFound)
        assertEquals(2, insights.masterErrorsTotal); assertEquals(1, insights.masterErrorsImproved)

        assertEquals(listOf(tal), insights.masters.map { it.name })
        assertEquals(GuessInsights.Share(45, 90, 2), insights.masters.first().share)
        assertEquals(50, insights.masters.first().share.percent)
        assertEquals(2, insights.mastersMet); assertEquals(2, insights.mastersTotal)

        assertEquals(listOf(MasterGameLibrary.Era.modern), insights.eras.map { it.era })
        assertEquals(2, insights.eras.first().share.games)
        assertEquals(listOf(MasterGameLibrary.EcoFamily.b, MasterGameLibrary.EcoFamily.e), insights.families.map { it.family })
        assertEquals(50, insights.families.first().share.percent)

        assertEquals(2, insights.libraryPlayed); assertEquals(3, insights.libraryTotal)
        assertEquals(1, insights.famousPlayed); assertEquals(1, insights.famousTotal)
        assertEquals(1, insights.importedPlayed)

        assertNull(GuessInsights.compute(emptyList(), games, keys, masters))
    }

    @Test fun `les mieux lus et les plus resistants, sans doublon`() {
        fun share(name: String, percent: Int) = GuessInsights.MasterShare(name, GuessInsights.Share(percent, 100, 1))
        val base = GuessInsights(emptyList(), 0, emptyMap(), 0, 0, 0, 0, emptyList(), emptyList(), emptyList(), 0, 0, 0, 0, 0, 0, 0)
        val four = base.copy(masters = listOf(share("A", 90), share("B", 80), share("C", 70), share("D", 60))).masterExtremes()
        assertEquals(listOf("A", "B", "C"), four.first.map { it.name })
        assertEquals(listOf("D"), four.second.map { it.name })
        val two = base.copy(masters = listOf(share("A", 90), share("B", 80))).masterExtremes()
        assertEquals(listOf("A", "B"), two.first.map { it.name })
        assertTrue(two.second.isEmpty())
    }

    /** L'échelle du graphique (03/12/2026), mêmes cas qu'iOS (`chartRangeTightens`). */
    @Test fun `l'echelle du graphique se resserre sur ce qui est joue, avec au moins 40 points d'amplitude`() {
        fun points(vararg values: Int) = values.mapIndexed { i, v -> GuessInsights.Point(i + 1, v, v) }
        assertEquals(0..100, GuessInsights.chartRange(points(50, 60, 70)))
        assertEquals(30..100, GuessInsights.chartRange(points(48, 62, 71, 83)))
        val flat = GuessInsights.chartRange(points(60, 61, 60, 62))
        assertTrue("$flat", flat.last - flat.first >= 40 && 60 in flat && flat.first >= 0 && flat.last <= 100)
        assertEquals(0..100, GuessInsights.chartRange(points(5, 95, 40, 50)))
        assertEquals(100, GuessInsights.chartRange(points(90, 95, 100, 98)).last)
    }
}
