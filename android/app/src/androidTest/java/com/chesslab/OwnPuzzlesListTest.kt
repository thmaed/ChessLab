package com.chesslab

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Square
import com.chesslab.library.LibraryDatabase
import com.chesslab.puzzles.OwnPuzzle
import com.chesslab.puzzles.PuzzleDraw
import com.chesslab.puzzles.PuzzleFilter
import com.chesslab.puzzles.PuzzleOutcome
import com.chesslab.puzzles.PuzzleProgress
import com.chesslab.puzzles.PuzzleSource
import com.chesslab.puzzles.PuzzleViewModel
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * « Tous mes puzzles » (18/12/2026, demande de Mohammed) : l'étoile en base, « Répéter les marqués », Woodpecker
 * « Marqués seulement », et la suppression qui emporte la progression. Pendant de `OwnPuzzlesTests` (iOS).
 */
@RunWith(AndroidJUnit4::class)
class OwnPuzzlesListTest {

    private val app: Application = ApplicationProvider.getApplicationContext()
    private val db by lazy { LibraryDatabase.get(app) }
    private val uids = listOf("marque-1", "marque-2", "marque-3")
    private val later = System.currentTimeMillis() + 365L * 86_400_000

    /** Trois puzzles acquis (aucun dû), les deux premiers marqués. */
    @Before fun troisPuzzles(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.puzzleProgress().clear()
        uids.forEachIndexed { index, uid ->
            db.ownPuzzles().insert(OwnPuzzle(
                uid = uid, fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 ${index + 1}",
                playedSan = "Ra2", solution = "a1a8", theme = "checkmate", rating = 0, createdAt = index.toLong(), sourcePgn = "",
            ))
            db.puzzleProgress().put(PuzzleProgress(externalId = uid, theme = "checkmate", repetitions = 3, dueAt = later))
        }
        db.ownPuzzles().setStarred("marque-1", true, 0)
        db.ownPuzzles().setStarred("marque-2", true, 0)
    }

    @After fun efface(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.puzzleProgress().clear()
    }

    private fun onMain(block: () -> Unit) = InstrumentationRegistry.getInstrumentation().runOnMainSync(block)

    private fun waitFor(condition: () -> Boolean) {
        val end = System.currentTimeMillis() + 15_000
        while (!condition() && System.currentTimeMillis() < end) Thread.sleep(50)
        assertEquals(true, condition())
    }

    @Test fun repeterLesMarquesNeSertQueEux() {
        lateinit var model: PuzzleViewModel
        onMain {
            model = PuzzleViewModel(app)
            model.setFilter(PuzzleFilter(source = PuzzleSource.ownGames, drill = true, starredOnly = true))
        }
        waitFor { model.ui.drillProgress == (1 to 2) }
        val served = mutableSetOf<String>()
        repeat(6) {
            served += model.ui.puzzle!!.id
            onMain { model.onSquareTap(Square("a1")) }
            onMain { model.onSquareTap(Square("a8")) }
            assertEquals(PuzzleOutcome.solved, model.ui.outcome)
            onMain { model.next() }
        }
        assertEquals(setOf("marque-1", "marque-2"), served)
    }

    @Test fun woodpeckerPuiseDansLesMarques(): Unit = runBlocking {
        val own = db.ownPuzzles().all()
        val drawn = PuzzleDraw.draw(app, PuzzleFilter(source = PuzzleSource.ownGames, starredOnly = true), own, count = 25, ignoresSchedule = true)
        assertEquals(setOf("marque-1", "marque-2"), drawn.map { it.id }.toSet())
    }

    @Test fun supprimerEmporteLaProgression(): Unit = runBlocking {
        db.ownPuzzles().deleteAll(listOf("marque-1", "marque-3"))
        db.puzzleProgress().deleteAll(listOf("marque-1", "marque-3"))
        assertEquals(listOf("marque-2"), db.ownPuzzles().all().map { it.uid })
        assertNull(db.puzzleProgress().byId("marque-1"))
        assertEquals(true, db.ownPuzzles().all().single().starred)
    }
}
