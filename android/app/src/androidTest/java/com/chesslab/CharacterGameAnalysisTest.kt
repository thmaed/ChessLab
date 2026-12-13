package com.chesslab

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Board
import chesskit.Square
import com.chesslab.analysis.AnalysisViewModel
import com.chesslab.library.GameRecorder
import com.chesslab.library.LibraryDatabase
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.rules.ExternalResource
import org.junit.runner.RunWith

/**
 * Une partie contre un PERSONNAGE, enregistrée par l'app, doit se relire dans chaque langue (retour d'Andrei,
 * 13/12/2026 : « This PGN could not be read » sur ses deux parties contre Maia). En anglais le nom est « Maia “Neutral” ».
 */
@RunWith(AndroidJUnit4::class)
class CharacterGameAnalysisTest {

    private val app: Application = ApplicationProvider.getApplicationContext()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule("en")).around(object : ExternalResource() {})

    private fun onMain(block: () -> Unit) = InstrumentationRegistry.getInstrumentation().runOnMainSync(block)

    private fun savedGameAgainst(name: String): String {
        val recorder = GameRecorder()
        val board = Board()
        listOf("e2" to "e4", "e7" to "e5").forEach { (from, to) ->
            recorder.record(board.move(pieceAt = Square(from), to = Square(to))!!)
        }
        val games = LibraryDatabase.get(app).games()
        val before = runBlocking { games.all().first().size }
        recorder.save(app, white = "You", black = name, source = "engine", state = board.state, forcedResult = "0-1")
        val end = System.currentTimeMillis() + 10_000
        while (runBlocking { games.all().first().size } == before && System.currentTimeMillis() < end) Thread.sleep(50)
        return runBlocking { games.all().first() }.first { it.black == name }.pgn
    }

    @Test fun chaqueLangueRelitSaPropreSauvegarde() {
        // Le nom ANGLAIS en toutes lettres (`opponent_display_name`, « %1$s “%2$s” ») : le demander au contexte rendrait
        // la forme de la langue de l'APPAREIL — « Maia « Neutre » » sur un téléphone français, qui n'a jamais posé de problème.
        val pgn = savedGameAgainst("Maia “Neutral”")
        assertTrue(pgn, pgn.contains("[Black \"Maia “Neutral”\"]"))
        lateinit var model: AnalysisViewModel
        onMain {
            model = AnalysisViewModel(app)
            model.onInputChange(pgn)
            model.load()
        }
        assertNull(model.ui.error)
        assertEquals(listOf("e4", "e5"), model.ui.sanMoves)
    }

    /** Un texte illisible ne laisse pas la partie précédente à l'écran. */
    @Test fun unePartieIllisibleVideLePlateau() {
        lateinit var model: AnalysisViewModel
        onMain {
            model = AnalysisViewModel(app)
            model.onInputChange("1. d4 d5 2. c4")
            model.load()
        }
        assertEquals(3, model.ui.sanMoves.size)
        onMain {
            model.onInputChange("[White \"a\" ???\n\n1. zz")
            model.load()
        }
        assertEquals(app.getString(R.string.analysis_pgn_unreadable), model.ui.error)
        assertEquals(emptyList<String>(), model.ui.sanMoves)
        assertEquals(chesskit.Position.standard.fen, model.ui.position.fen)
    }
}
