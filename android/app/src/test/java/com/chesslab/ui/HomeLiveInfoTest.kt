package com.chesslab.ui

import com.chesslab.library.GameRecord
import com.chesslab.maia.OpponentGallery
import com.chesslab.progression.ProgressionSummary.GameResult
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Ce que la tuile « Contre l'ordinateur » dit de la dernière partie (01/12/2026) — les cas de `HomeLiveInfoTests`. */
class HomeLiveInfoTest {

    private fun engineGame(result: String, engineColor: String = "black", opponent: String? = null) =
        GameRecord(playedAt = 0, white = "Vous", black = "Ordinateur", result = result, source = "engine",
            moveCount = 10, pgn = "", opponentId = opponent, engineColor = engineColor)

    private fun twoPlayerGame() =
        GameRecord(playedAt = 0, white = "A", black = "B", result = "1-0", source = "twoPlayer", moveCount = 10, pgn = "")

    @Test fun `la plus recente partie contre l'ordinateur se dit du point de vue du joueur`() {
        val last = HomeLiveInfo.lastEngineGame(listOf(
            engineGame("1-0", engineColor = "white", opponent = OpponentGallery.maia.id),
            engineGame("1-0"),
        ))
        assertEquals(HomeLiveInfo.LastEngineGame(GameResult.loss, OpponentGallery.maia.firstName), last)
    }

    @Test fun `les parties a deux et les parties inachevees sont sautees`() {
        val last = HomeLiveInfo.lastEngineGame(listOf(twoPlayerGame(), engineGame("*"), engineGame("1/2-1/2")))
        assertEquals(GameResult.draw, last?.result)
    }

    @Test fun `le moteur bride s'appelle Stockfish`() {
        assertEquals("Stockfish", HomeLiveInfo.lastEngineGame(listOf(engineGame("1-0")))?.opponent)
        assertEquals("Stockfish", HomeLiveInfo.lastEngineGame(listOf(engineGame("1-0", opponent = "inconnu")))?.opponent)
    }

    @Test fun `sans partie contre l'ordinateur, rien a dire`() {
        assertNull(HomeLiveInfo.lastEngineGame(emptyList()))
        assertNull(HomeLiveInfo.lastEngineGame(listOf(twoPlayerGame())))
    }
}
