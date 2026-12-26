package com.chesslab

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.library.LibraryDatabase
import com.chesslab.puzzles.MyMistakesScreen
import com.chesslab.puzzles.OwnPuzzle
import com.chesslab.puzzles.PuzzleFilter
import com.chesslab.puzzles.PuzzleSource
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** « Mes erreurs » (02/12/2026) : l'écran lit les puzzles de vos parties et lance la série touchée. Pendant de `MyMistakesView` (iOS). */
@RunWith(AndroidJUnit4::class)
class MyMistakesScreenTest {

    @get:Rule val compose = createComposeRule()
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    @Test fun unePuzzleDeVosPartiesApparaitEtLanceLaSerie() {
        val dao = LibraryDatabase.get(context).ownPuzzles()
        val wasEmpty = runBlocking { dao.count() } == 0
        runBlocking {
            dao.insert(OwnPuzzle(
                uid = "test-mes-erreurs", fen = "r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R b KQkq - 3 3",
                playedSan = "Nf6", solution = "g8f6", theme = "fork", rating = 0, createdAt = System.currentTimeMillis(), sourcePgn = "",
            ))
        }
        try {
            var started: PuzzleFilter? = null
            compose.setContent { MyMistakesScreen(onStart = { started = it }) }
            compose.waitUntil(10_000) {
                compose.onAllNodesWithTagCount("erreurs-dues") > 0
            }
            compose.onNodeWithTag("erreurs-dues").assertIsDisplayed()
            compose.onNodeWithTag("erreurs-entrainer").performClick()
            compose.waitForIdle()
            assertEquals(PuzzleSource.ownGames, started?.source)
            assertEquals(false, started?.drill)
            compose.onNodeWithTag("erreurs-repeter").performClick()
            compose.waitForIdle()
            assertEquals(true, started?.drill)
        } finally {
            if (wasEmpty) runBlocking { dao.clear() }
        }
    }

    private fun androidx.compose.ui.test.junit4.ComposeContentTestRule.onAllNodesWithTagCount(tag: String) =
        onAllNodes(androidx.compose.ui.test.hasTestTag(tag)).fetchSemanticsNodes().size
}
