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
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * « Mes parties » / « S'entraîner » ne sert que les puzzles DUS (14/12/2026, alignement sur iOS —
 * `PuzzleSessionDrawer.predicate`, `(dueDate ?? distantPast) <= now`). Avant : tous vos puzzles, en boucle.
 */
@RunWith(AndroidJUnit4::class)
class PuzzleDueSeriesTest {

    private val app: Application = ApplicationProvider.getApplicationContext()
    private val db by lazy { LibraryDatabase.get(app) }
    private val day = 86_400_000L

    /** Un puzzle en retard, un jamais vu (sans échéance), un dont l'échéance n'est pas venue. */
    @Before fun troisPuzzles(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.puzzleProgress().clear()
        listOf("du-retard", "du-jamais-vu", "du-plus-tard").forEachIndexed { index, uid ->
            db.ownPuzzles().insert(OwnPuzzle(
                uid = uid, fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 ${index + 1}",
                playedSan = "Ra2", solution = "a1a8", theme = "checkmate", rating = 0, createdAt = index.toLong(), sourcePgn = "",
            ))
        }
        val now = System.currentTimeMillis()
        db.puzzleProgress().put(PuzzleProgress(externalId = "du-retard", theme = "checkmate", repetitions = 1, dueAt = now - day))
        db.puzzleProgress().put(PuzzleProgress(externalId = "du-plus-tard", theme = "checkmate", repetitions = 1, dueAt = now + 30 * day))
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

    private val own = PuzzleFilter(source = PuzzleSource.ownGames)

    @Test fun leTirageNeGardeQueLesDus(): Unit = runBlocking {
        val all = db.ownPuzzles().all()
        assertEquals(setOf("du-retard", "du-jamais-vu"), PuzzleDraw.draw(app, own, all).map { it.id }.toSet())
        // Un programme Woodpecker et « Répéter » puisent dans tout, dus ou non.
        assertEquals(3, PuzzleDraw.draw(app, own, all, count = 10, ignoresSchedule = true).size)
        assertEquals(3, PuzzleDraw.draw(app, own.copy(drill = true), all).size)
    }

    @Test fun laSerieSeVideAMesureQuOnRepond() {
        lateinit var model: PuzzleViewModel
        onMain {
            model = PuzzleViewModel(app)
            model.setFilter(own)
        }
        waitFor { model.ui.puzzle != null && !model.ui.loading }

        val served = mutableListOf<String>()
        repeat(2) { round ->
            served += model.ui.puzzle!!.id
            onMain { model.onSquareTap(Square("a1")) }
            onMain { model.onSquareTap(Square("a8")) }
            assertEquals(PuzzleOutcome.solved, model.ui.outcome)
            // Après le premier, il en reste un ; après le second, plus rien de dû : plus de « Suivant ».
            assertEquals(round == 0, model.ui.hasNext)
            onMain { model.next() }
        }
        assertEquals(setOf("du-retard", "du-jamais-vu"), served.toSet())
        // Le dernier puzzle résolu reste à l'écran, la série ne reboucle pas.
        assertEquals(served.last(), model.ui.puzzle?.id)
        assertEquals(PuzzleOutcome.solved, model.ui.outcome)
    }
}
