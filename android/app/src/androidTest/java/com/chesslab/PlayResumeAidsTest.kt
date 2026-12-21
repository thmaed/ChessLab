package com.chesslab

import android.app.Application
import android.content.Context
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Square
import com.chesslab.library.Autosave
import com.chesslab.library.LibraryDatabase
import com.chesslab.play.BookWidth
import com.chesslab.play.PlayGameSettings
import com.chesslab.play.PlaySettingsStore
import com.chesslab.play.PlayViewModel
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Une partie REPRISE garde ses aides (retour de Todd, 19/12/2026) : il jouait aides coupées, fermait l'app, et la
 * partie reprise rallumait indice, barre d'évaluation et alerte de gaffe, sans moyen de les recouper. La sauvegarde
 * Android ne gardait que la cadence et l'adversaire ; côté iOS, `PlayGameAutosave.settings` garde tout.
 */
@RunWith(AndroidJUnit4::class)
class PlayResumeAidsTest {
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val app = instrumentation.targetContext.applicationContext as Application
    private val prefs get() = app.getSharedPreferences("play", Context.MODE_PRIVATE)
    private var rememberedBefore: String? = null

    private fun <T> main(block: () -> T): T {
        var result: T? = null
        instrumentation.runOnMainSync { result = block() }
        @Suppress("UNCHECKED_CAST") return result as T
    }

    @Before fun keepTheUsersChoice() {
        rememberedBefore = prefs.getString("lastPlayGameSettings", null)
    }

    @After fun noGameLeft() {
        Thread.sleep(300)
        runBlocking { LibraryDatabase.get(app).autosaves().clear("engine") }
        prefs.edit().putString("lastPlayGameSettings", rememberedBefore).commit()
    }

    /** La sauvegarde part en arrière-plan : on l'attend, comme l'app relancée la trouverait. */
    private fun savedGame(): Autosave? {
        repeat(50) {
            runBlocking { LibraryDatabase.get(app).autosaves().byMode("engine") }?.let { return it }
            Thread.sleep(100)
        }
        return null
    }

    private val noAids = PlayGameSettings(
        opponentId = null, level = 1500.0,
        hintsEnabled = false, showEvalBar = false, blunderAlertEnabled = false,
        engineResigns = false, bookEnabled = false, bookWidth = BookWidth.entries.last(),
        timeControlId = "custom", customMinutes = 7, customIncrementSeconds = 3,
    )

    @Test fun lesAidesCoupeesLeRestentALaReprise() {
        val model = main { PlayViewModel(app).also { it.start(noAids) } }
        main { model.onSquareTap(Square("e2")); model.onSquareTap(Square("e4")) }

        val saved = savedGame()
        assertNotNull("la partie entamée est sauvegardée", saved)

        val resumed = main { PlayViewModel(app).also { it.resume(saved!!) } }
        val s = main { resumed.ui.settings }
        assertFalse("indice", s.hintsEnabled)
        assertFalse("barre d'évaluation", s.showEvalBar)
        assertFalse("alerte de gaffe", s.blunderAlertEnabled)
        assertFalse("abandon du moteur", s.engineResigns)
        assertFalse("livre d'ouvertures", s.bookEnabled)
        assertEquals(noAids.bookWidth, s.bookWidth)
        assertEquals("cadence personnalisée : les minutes", 7, s.customMinutes)
        assertEquals("cadence personnalisée : l'incrément", 3, s.customIncrementSeconds)
        assertEquals(1500.0, s.level, 0.0)
    }

    /** Une partie sauvegardée par l'app d'avant le correctif n'a pas les aides : le dernier choix fait foi. */
    @Test fun uneSauvegardeDAvantReprendLeDernierChoix() {
        PlaySettingsStore.save(app, noAids)
        val old = Autosave(
            mode = "engine", savedAt = 0, moves = "e2e4 e7e5", label = "test", userColor = "white",
            opponentId = null, level = 1500.0, timeControlId = "none", settingsJson = null,
        )
        val resumed = main { PlayViewModel(app).also { it.resume(old) } }
        val s = main { resumed.ui.settings }
        assertFalse("indice", s.hintsEnabled)
        assertFalse("barre d'évaluation", s.showEvalBar)
        assertFalse("alerte de gaffe", s.blunderAlertEnabled)
        assertEquals("la cadence de la sauvegarde l'emporte", "none", s.timeControlId)
        assertFalse("sans réglage enregistré, pas de partie à l'aveugle", s.isBlindfold)
        assertFalse("ni de coups à la voix", s.voiceMoves)
    }

    /** Les aides allumées restent allumées : le correctif ne coupe rien de lui-même. */
    @Test fun lesAidesAllumeesLeRestentAussi() {
        PlaySettingsStore.save(app, noAids)
        val withAids = PlayGameSettings(opponentId = null, hintsEnabled = true, showEvalBar = true, blunderAlertEnabled = true)
        val model = main { PlayViewModel(app).also { it.start(withAids) } }
        main { model.onSquareTap(Square("d2")); model.onSquareTap(Square("d4")) }
        val saved = savedGame()
        assertNotNull("la partie entamée est sauvegardée", saved)
        val resumed = main { PlayViewModel(app).also { it.resume(saved!!) } }
        val s = main { resumed.ui.settings }
        assertTrue(s.hintsEnabled); assertTrue(s.showEvalBar); assertTrue(s.blunderAlertEnabled)
    }
}
