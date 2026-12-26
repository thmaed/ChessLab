package com.chesslab

import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.library.LibraryDatabase
import com.chesslab.puzzles.MyMistakesScreen
import com.chesslab.puzzles.OwnPuzzle
import com.chesslab.puzzles.OwnPuzzlesScreen
import com.chesslab.puzzles.PuzzleFilter
import com.chesslab.puzzles.PuzzleProgress
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * « Tous mes puzzles » (18/12/2026, demande de Mohammed) : l'écran marque, filtre et supprime ; « Mes erreurs » y mène et
 * offre « Répéter les marqués ». Pendant de `OwnPuzzlesUITests` (iOS).
 */
@RunWith(AndroidJUnit4::class)
class OwnPuzzlesScreenTest {

    @get:Rule val compose = createComposeRule()
    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val db by lazy { LibraryDatabase.get(context) }

    @Before fun deuxPuzzles(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.ownPuzzles().clearRemovals()
        db.puzzleProgress().clear()
        listOf("liste-1", "liste-2").forEachIndexed { index, uid ->
            db.ownPuzzles().insert(OwnPuzzle(
                uid = uid, fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 ${index + 1}", playedSan = "Ra2", solution = "a1a8",
                theme = "checkmate", rating = 0, createdAt = 1_000L + index, sourcePgn = "[White \"Mohammed\"]\n[Black \"Maia\"]\n\n1. e4 *",
            ))
            db.puzzleProgress().put(PuzzleProgress(externalId = uid, theme = "checkmate", failureCount = 2))
        }
    }

    @After fun efface(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.ownPuzzles().clearRemovals()
        db.puzzleProgress().clear()
    }

    private fun count(tag: String) = compose.onAllNodes(hasTestTag(tag)).fetchSemanticsNodes().size

    @Test fun lEtoileSeGardeEtFiltreLaListe() {
        compose.setContent { OwnPuzzlesScreen() }
        compose.waitUntil(10_000) { count("mon-puzzle-liste-1") > 0 }
        compose.onNodeWithTag("etoile-liste-1").performClick()
        compose.waitUntil(5_000) { runBlocking { db.ownPuzzles().all() }.single { it.uid == "liste-1" }.starred }
        compose.onNodeWithTag("marques-seulement").performClick()
        compose.waitUntil(5_000) { count("mon-puzzle-liste-2") == 0 }
        assertEquals(1, count("mon-puzzle-liste-1"))
    }

    @Test fun laSelectionSupprimeLePuzzleEtSaProgression() {
        compose.setContent { OwnPuzzlesScreen() }
        compose.waitUntil(10_000) { count("mon-puzzle-liste-2") > 0 }
        compose.onNodeWithTag("mes-puzzles-selectionner").performClick()
        compose.onNodeWithTag("mon-puzzle-liste-2").performClick()
        compose.onNodeWithTag("mes-puzzles-supprimer").performClick()
        compose.onNodeWithTag("mes-puzzles-supprimer-lot-oui").performClick()
        compose.waitUntil(5_000) { runBlocking { db.ownPuzzles().all() }.none { it.uid == "liste-2" } }
        assertEquals(0, count("mon-puzzle-liste-2"))
        assertEquals(1, count("mon-puzzle-liste-1"))
        assertNull(runBlocking { db.puzzleProgress().byId("liste-2") })
        // La trace de la suppression, pour que le `.clab` ne ramène pas ce puzzle (22/12/2026).
        assertEquals(listOf("7k/6pp/8/8/8/8/8/RR4K1 w - - 0 2"), runBlocking { db.ownPuzzles().removals() }.map { it.fen })
    }

    /** Toucher une ligne rejoue CE puzzle, seul et en répétition libre (22/12/2026). */
    @Test fun toucherUneLigneRejoueCePuzzle() {
        var opened: PuzzleFilter? = null
        compose.setContent { OwnPuzzlesScreen(onOpenPuzzle = { opened = it }) }
        compose.waitUntil(10_000) { count("mon-puzzle-liste-1") > 0 }
        compose.onNodeWithTag("mon-puzzle-liste-1").performClick()
        compose.waitUntil(5_000) { opened != null }
        assertEquals("7k/6pp/8/8/8/8/8/RR4K1 w - - 0 1", opened!!.onlyFen)
        assertEquals(true, opened!!.drill)
        assertEquals(com.chesslab.puzzles.PuzzleSource.ownGames, opened!!.source)
        // En sélection, le toucher coche : il n'ouvre rien.
        opened = null
        compose.onNodeWithTag("mes-puzzles-selectionner").performClick()
        compose.onNodeWithTag("mon-puzzle-liste-1").performClick()
        compose.waitForIdle()
        assertNull(opened)
    }

    @Test fun mesErreursMeneALaListeEtRepeteLesMarques() {
        runBlocking { db.ownPuzzles().setStarred("liste-2", true, 0) }
        var started: PuzzleFilter? = null
        var opened = false
        compose.setContent { MyMistakesScreen(onStart = { started = it }, onOpenList = { opened = true }) }
        compose.waitUntil(10_000) { count("erreurs-repeter-marques") > 0 }
        compose.onNodeWithTag("erreurs-repeter-marques").performClick()
        compose.waitForIdle()
        assertEquals(true, started?.drill)
        assertEquals(true, started?.starredOnly)
        compose.onNodeWithTag("erreurs-tous-mes-puzzles").performClick()
        compose.waitForIdle()
        assertEquals(true, opened)
    }
}
