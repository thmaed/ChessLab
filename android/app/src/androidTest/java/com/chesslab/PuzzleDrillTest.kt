package com.chesslab

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Square
import com.chesslab.library.LibraryDatabase
import com.chesslab.puzzles.OwnPuzzle
import com.chesslab.puzzles.PuzzleFilter
import com.chesslab.puzzles.PuzzleOutcome
import com.chesslab.puzzles.PuzzleProgress
import com.chesslab.puzzles.PuzzleSource
import com.chesslab.puzzles.PuzzleViewModel
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/** « Répéter » (« Mes erreurs », 13/12/2026) : en boucle, sans toucher à la répétition espacée. Pendant de `PuzzleDrillTests` (iOS). */
@RunWith(AndroidJUnit4::class)
class PuzzleDrillTest {

    private val app: Application = ApplicationProvider.getApplicationContext()
    private val db by lazy { LibraryDatabase.get(app) }
    private val uids = listOf("repeter-1", "repeter-2", "repeter-3")
    private val later = System.currentTimeMillis() + 365L * 86_400_000

    /** Base propre, comme `PuzzleDeviceFlowTest` : la version debug n'a pas de données à garder. */
    @Before fun troisPuzzlesAcquis(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.puzzleProgress().clear()
        uids.forEachIndexed { index, uid ->
            db.ownPuzzles().insert(OwnPuzzle(
                uid = uid, fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 ${index + 1}",
                playedSan = "Ra2", solution = "a1a8", theme = "checkmate", rating = 0, createdAt = index.toLong(), sourcePgn = "",
            ))
            db.puzzleProgress().put(PuzzleProgress(externalId = uid, theme = "checkmate", repetitions = 3, dueAt = later))
        }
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

    @Test fun laRepetitionBoucleSansToucherALEcheance() {
        lateinit var model: PuzzleViewModel
        onMain {
            model = PuzzleViewModel(app)
            model.setFilter(PuzzleFilter(source = PuzzleSource.ownGames, drill = true))
        }
        waitFor { model.ui.drillProgress == (1 to 3) }

        val served = mutableListOf<String>()
        repeat(7) {
            served += model.ui.puzzle!!.id
            onMain { model.onSquareTap(Square("a1")) }
            onMain { model.onSquareTap(Square("a8")) }
            assertEquals(PuzzleOutcome.solved, model.ui.outcome)
            onMain { model.next() }
        }

        // Deux tours complets, et jamais deux fois de suite le même.
        assertEquals(3, served.subList(0, 3).toSet().size)
        assertEquals(3, served.subList(3, 6).toSet().size)
        assertEquals(true, served.zipWithNext().all { it.first != it.second })
        Thread.sleep(500)
        runBlocking {
            uids.forEach { uid ->
                val progress = db.puzzleProgress().byId(uid)!!
                assertEquals(later, progress.dueAt)
                assertEquals(3, progress.repetitions)
            }
        }
    }

    /** « Tous mes puzzles » : un puzzle touché se rejoue SEUL, sans rang, et le bouton de suite le relance. */
    @Test fun unPuzzleSeulSeRejoueSansToucherALEcheance() {
        lateinit var model: PuzzleViewModel
        val fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 2"
        onMain {
            model = PuzzleViewModel(app)
            model.setFilter(PuzzleFilter(source = PuzzleSource.ownGames, drill = true, onlyFen = fen, attempt = 1))
        }
        waitFor { model.ui.puzzle?.fen == fen && model.ui.singleReplay }
        assertEquals(null, model.ui.drillProgress)
        repeat(3) {
            assertEquals(uids[1], model.ui.puzzle!!.id)
            onMain { model.onSquareTap(Square("a1")) }
            onMain { model.onSquareTap(Square("a8")) }
            assertEquals(PuzzleOutcome.solved, model.ui.outcome)
            onMain { model.next() }
            assertEquals(PuzzleOutcome.solving, model.ui.outcome)
        }
        // Un second toucher (autre jeton) repart d'un puzzle neuf, même après l'avoir résolu.
        onMain { model.onSquareTap(Square("a1")) }
        onMain { model.onSquareTap(Square("a8")) }
        assertEquals(PuzzleOutcome.solved, model.ui.outcome)
        onMain { model.setFilter(PuzzleFilter(source = PuzzleSource.ownGames, drill = true, onlyFen = fen, attempt = 2)) }
        waitFor { model.ui.outcome == PuzzleOutcome.solving && model.ui.puzzle?.fen == fen }
        Thread.sleep(500)
        runBlocking {
            uids.forEach { uid ->
                val progress = db.puzzleProgress().byId(uid)!!
                assertEquals(later, progress.dueAt)
                assertEquals(3, progress.repetitions)
            }
        }
    }
}
