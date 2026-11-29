package com.chesslab

import android.util.Log
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.guess.MasterGameLibrary
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Le recueil de « Devinez le coup » se lit vite SUR L'APPAREIL (29/11/2026). Lu à l'ouverture du module, il figeait
 * l'écran du Galaxy A16 une douzaine de secondes, jusqu'au « ne répond pas » : `movetext` recompilait ses
 * expressions régulières à chaque appel, dont une par coup. L'écran le lit désormais hors du fil de l'interface ; ce
 * test garde la lecture elle-même sous un plafond large (l'émulateur et le Galaxy sont bien en dessous).
 */
@RunWith(AndroidJUnit4::class)
class GuessLibraryLoadTest {
    @Test fun leRecueilSeLitEnMoinsDeTroisSecondes() {
        val assets = InstrumentationRegistry.getInstrumentation().targetContext.assets
        val started = System.nanoTime()
        val games = MasterGameLibrary.parse(assets.open("master_games.pgn").bufferedReader().use { it.readText() })
        val ms = (System.nanoTime() - started) / 1_000_000
        Log.i("ChessLabDeviner", "recueil : ${games.size} parties lues en $ms ms")
        assertTrue("${games.size} parties", games.size >= 1_000)
        assertTrue("recueil lu en $ms ms", ms < 3_000)
    }
}
