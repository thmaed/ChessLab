package com.chesslab.guess

import chesskit.Piece
import com.chesslab.analysis.MoveQuality
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * La reprise d'une partie interrompue de « Coup de maître » (01/12/2026) : le fichier et sa relecture. Pendant de
 * `GuessProgressTests` (iOS) ; l'enchaînement (sauvegarde après chaque coup, reprise, oubli à la fin) est éprouvé
 * sur l'appareil par `GuessTheMoveFlowTest`.
 */
class GuessProgressTest {

    private val settings = GuessTheMove.Settings(GuessTheMove.Side.black, 24)

    private fun answer(ply: Int, verdict: GuessTheMove.Verdict) = GuessTheMove.Answer(
        plyIndex = ply, moveNumber = ply / 2 + 1, mover = if (ply % 2 == 0) Piece.Color.white else Piece.Color.black,
        masterSan = "Bxe4+", userSan = if (verdict == GuessTheMove.Verdict.revealed) null else "Qxh2", verdict = verdict,
        masterQuality = MoveQuality.brilliant, engineTop = listOf(GuessTheMove.EngineMove("Bxe4+", "−#3")),
        explanation = "Pourquoi.",
    )

    private fun progress(key: String, vararg answers: GuessTheMove.Answer) = GuessProgress(
        key, "1. e4 e5", settings, answers.toList(), 1_700_000_000_000L, 25, 2, 3,
    )

    @Test fun `une reponse et une partie se relisent a l'identique`() {
        val original = answer(47, GuessTheMove.Verdict.close)
        assertEquals(original, GuessProgress.answerFromJson(GuessProgress.answerToJson(original)))
        val revealed = answer(47, GuessTheMove.Verdict.revealed).copy(masterQuality = null, explanation = null, engineTop = emptyList())
        assertEquals(revealed, GuessProgress.answerFromJson(GuessProgress.answerToJson(revealed)))
        val p = progress("k", original, revealed).copy(nextMoveNumber = null)
        assertEquals(p, GuessProgress.fromJson(org.json.JSONObject(GuessProgress.toJson(p).toString())))
    }

    @Test fun `le fichier dix parties au plus la plus recente d'abord`() {
        val file = File.createTempFile("guess_progress", ".json")
        file.delete()
        try {
            val store = GuessProgressStore(file)
            repeat(12) { store.save(progress("k$it", answer(47, GuessTheMove.Verdict.equal))) }
            assertEquals(GuessProgressStore.CAPACITY, store.entries.size)
            assertEquals("k11", store.entries.first().key)
            assertNull("les plus anciennes oubliées", store.progress("k0"))
            assertNull(store.progress("k1"))
            // La même partie, sauvée à nouveau, remonte en tête sans doublon.
            store.save(progress("k5"))
            assertEquals("k5", store.entries.first().key)
            assertEquals(GuessProgressStore.CAPACITY, store.entries.size)
            store.remove("k11")
            assertEquals(store.entries, GuessProgressStore(file).entries)

            // Une version future (verdict inconnu) : la sauvegarde est ignorée, les autres restent.
            file.writeText(file.readText().replace("\"equal\"", "\"futur\""))
            assertEquals(listOf("k5"), GuessProgressStore(file).entries.map { it.key })
            // Un fichier abîmé ne fait rien échouer.
            file.writeText("{pas du json")
            assertTrue(GuessProgressStore(file).entries.isEmpty())
        } finally {
            file.delete()
        }
    }
}
