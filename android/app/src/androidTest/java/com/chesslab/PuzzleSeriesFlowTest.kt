package com.chesslab

import android.app.Application
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Square
import com.chesslab.library.LibraryDatabase
import com.chesslab.puzzles.GamePhase
import com.chesslab.puzzles.ImportedPuzzle
import com.chesslab.puzzles.OwnPuzzle
import com.chesslab.puzzles.PuzzleDraw
import com.chesslab.puzzles.PuzzleFilter
import com.chesslab.puzzles.PuzzleOutcome
import com.chesslab.puzzles.PuzzleProgress
import com.chesslab.puzzles.PuzzleRepository
import com.chesslab.puzzles.PuzzleSeries
import com.chesslab.puzzles.PuzzleSource
import com.chesslab.puzzles.PuzzleThemeKind
import com.chesslab.puzzles.PuzzleViewModel
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * La série de puzzles, alignée sur iOS le 23/12/2026 (`PuzzleSessionDrawer`, fin de `PuzzleSolveViewModel.finish`) :
 * - la bibliothèque et les collections ne servent que ce qui est DÛ, les jamais joués d'abord ;
 * - le lot de la bibliothèque passé, un AUTRE lot — plus les quarante mêmes en boucle ;
 * - un puzzle raté revient quatre positions plus loin ou avant la fin, jamais aussitôt ; retrouvé, il n'est plus « raté ».
 */
@RunWith(AndroidJUnit4::class)
class PuzzleSeriesFlowTest {

    private val app: Application = ApplicationProvider.getApplicationContext()
    private val db by lazy { LibraryDatabase.get(app) }
    private val day = 86_400_000L

    @Before fun basePropre(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.puzzleProgress().clear()
        db.importedPuzzles().delete(COLLECTION)
    }

    @After fun efface(): Unit = runBlocking {
        db.ownPuzzles().clear()
        db.puzzleProgress().clear()
        db.importedPuzzles().delete(COLLECTION)
    }

    private fun onMain(block: () -> Unit) = InstrumentationRegistry.getInstrumentation().runOnMainSync(block)

    private fun waitFor(what: String, seen: () -> String = { "" }, condition: () -> Boolean) {
        val end = System.currentTimeMillis() + 30_000
        while (!condition() && System.currentTimeMillis() < end) Thread.sleep(50)
        assertTrue("$what ${seen()}", condition())
    }

    private fun seen(model: PuzzleViewModel): String =
        model.ui.let { "(puzzle=${it.puzzle?.id}, chargement=${it.loading}, message=« ${it.status} »)" }

    /**
     * Une série chargée. « Chargée » se lit sur le PUZZLE posé, pas sur la fin du chargement : le view model publie
     * `loading = false` un instant avant le premier puzzle, et le fil du test peut tomber entre les deux quand
     * l'appareil est chargé (vu deux fois le 23/12/2026, dont une dans la batterie complète). Une série attendue VIDE
     * se lit, elle, sur la fin du chargement.
     */
    private fun model(filter: PuzzleFilter, empty: Boolean = false): PuzzleViewModel {
        lateinit var model: PuzzleViewModel
        onMain {
            model = PuzzleViewModel(app)
            model.setFilter(filter)
        }
        waitFor("la série se charge", { seen(model) }) {
            model.ui.filter == filter && !model.ui.loading && (empty || model.ui.puzzle != null)
        }
        return model
    }

    /**
     * Le suivant SANS répondre, puis l'attente d'un AUTRE puzzle : le lot suivant, tiré à part, arrive après la fin
     * du chargement. L'écran n'offre plus ce geste (bouton « Passer » retiré le 24/12/2026) ; le test s'en sert
     * pour parcourir un lot sans jouer quarante solutions.
     */
    private fun skip(model: PuzzleViewModel): String {
        val before = model.ui.puzzle!!.id
        onMain { model.next() }
        waitFor("le puzzle suivant s'affiche", { seen(model) }) { !model.ui.loading && model.ui.puzzle?.id.let { it != null && it != before } }
        return before
    }

    // MARK: Le tirage

    /** Un filtre étroit de la bibliothèque : 300 enfilades d'ouverture, assez peu pour tout tirer. */
    private val narrow = PuzzleFilter(source = PuzzleSource.lichess, theme = PuzzleThemeKind.skewer, phase = GamePhase.opening)

    @Test fun laBibliothequeNeSertQueLesDusEtLesJamaisJouesDAbord(): Unit = runBlocking {
        val total = PuzzleRepository.count(app.assets, narrow.ratings, narrow.theme?.raw, narrow.phase?.raw)
        assertTrue("le filtre étroit doit rester petit ($total)", total in 20..2_000)
        val everything = PuzzleDraw.draw(app, narrow, own = emptyList(), count = total).map { it.id }
        assertEquals(total, everything.toSet().size)

        val now = System.currentTimeMillis()
        val later = everything.take(3)                  // joués, échéance pas venue
        val replayed = everything.drop(3).take(2)       // joués, de nouveau dus
        later.forEach { db.puzzleProgress().put(PuzzleProgress(externalId = it, theme = "skewer", repetitions = 1, dueAt = now + 30 * day)) }
        replayed.forEach { db.puzzleProgress().put(PuzzleProgress(externalId = it, theme = "skewer", repetitions = 1, dueAt = now - day)) }

        val drawn = PuzzleDraw.draw(app, narrow, own = emptyList(), count = total).map { it.id }
        assertEquals("ceux qui ne sont pas dus sont écartés", total - 3, drawn.size)
        assertTrue(drawn.none { it in later })
        assertEquals("les déjà joués viennent après tous les autres", replayed.toSet(), drawn.takeLast(2).toSet())
        // Un programme Woodpecker puise dans tout, dus ou non.
        assertEquals(total, PuzzleDraw.draw(app, narrow, emptyList(), count = total, ignoresSchedule = true).size)
        // Ce que la séance tient déjà n'est pas resservi par le lot suivant.
        val held = drawn.take(5).toSet()
        assertTrue(PuzzleDraw.draw(app, narrow, emptyList(), count = total, excluding = held).none { it.id in held })
    }

    @Test fun uneCollectionNeSertQueSesPuzzlesDus(): Unit = runBlocking {
        db.importedPuzzles().insertAll(listOf("imp-serie-1", "imp-serie-2", "imp-serie-3").mapIndexed { index, uid ->
            ImportedPuzzle(
                uid = uid, collection = COLLECTION, fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 ${index + 1}", solution = "a1a8",
                theme = "checkmate", phase = "endgame", setup = null, position = index, createdAt = index.toLong(),
            )
        })
        val now = System.currentTimeMillis()
        db.puzzleProgress().put(PuzzleProgress(externalId = "imp-serie-1", theme = "checkmate", repetitions = 1, dueAt = now + 30 * day))
        db.puzzleProgress().put(PuzzleProgress(externalId = "imp-serie-2", theme = "checkmate", repetitions = 1, dueAt = now - day))
        val filter = PuzzleFilter(collection = COLLECTION)
        // Le jamais joué d'abord, puis celui qui est de nouveau dû ; celui dont l'échéance n'est pas venue attend.
        assertEquals(listOf("imp-serie-3", "imp-serie-2"), PuzzleDraw.draw(app, filter, emptyList()).map { it.id })
        // Un programme Woodpecker prend TOUTE la collection.
        assertEquals(3, PuzzleDraw.draw(app, filter, emptyList(), count = 10, ignoresSchedule = true).size)

        // Tout est joué : la série dit « Aucun puzzle dû », elle ne reboucle pas.
        db.puzzleProgress().put(PuzzleProgress(externalId = "imp-serie-2", theme = "checkmate", repetitions = 2, dueAt = now + 6 * day))
        db.puzzleProgress().put(PuzzleProgress(externalId = "imp-serie-3", theme = "checkmate", repetitions = 1, dueAt = now + day))
        val model = model(filter, empty = true)
        assertEquals(null, model.ui.puzzle)
        assertEquals(app.getString(R.string.puzzle_no_due), model.ui.status)
    }

    // MARK: L'enchaînement

    @Test fun leLotDeLaBibliothequePasseUnAutreLotArrive() {
        val model = model(narrow)
        val first = mutableListOf<String>()
        repeat(PuzzleSeries.BATCH) { first += skip(model) }     // le suivant, sans réponse
        assertEquals("quarante puzzles distincts dans le premier lot", PuzzleSeries.BATCH, first.toSet().size)
        // Le quarante et unième n'est PAS le premier du lot (la boucle d'avant) : c'est un autre puzzle.
        val second = mutableListOf<String>()
        repeat(PuzzleSeries.BATCH) { second += skip(model) }
        assertTrue("le second lot ne reprend rien du premier", second.none { it in first })
    }

    /** Trois mats du couloir de vos parties, tous dus. La solution enregistrée est Ta8#. */
    private fun troisPuzzlesDus(): Unit = runBlocking {
        listOf("serie-a", "serie-b", "serie-c").forEachIndexed { index, uid ->
            db.ownPuzzles().insert(OwnPuzzle(
                uid = uid, fen = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 ${index + 1}",
                playedSan = "Ra2", solution = "a1a8", theme = "checkmate", rating = 0, createdAt = index.toLong(), sourcePgn = "",
            ))
        }
    }

    private fun solve(model: PuzzleViewModel) {
        onMain { model.onSquareTap(Square("a1")) }
        onMain { model.onSquareTap(Square("a8")) }
        assertEquals(PuzzleOutcome.solved, model.ui.outcome)
    }

    /** Un coup légal qui ne mate pas, autant de fois que le réglage accorde d'essais. */
    private fun fail(model: PuzzleViewModel) {
        repeat(model.ui.allowedAttempts) {
            onMain { model.onSquareTap(Square("g1")) }
            onMain { model.onSquareTap(Square("f1")) }
        }
        assertEquals(PuzzleOutcome.failed, model.ui.outcome)
    }

    @Test fun unPuzzleRateRevientAvantLaFinPasAussitotEtNEstPlusRateUneFoisRetrouve() {
        troisPuzzlesDus()
        val model = model(PuzzleFilter(source = PuzzleSource.ownGames))
        val missed = model.ui.puzzle!!.id
        fail(model)
        assertTrue(model.ui.hasNext)
        waitFor("l'échec est enregistré") { runBlocking { missed in db.puzzleProgress().missedIds() } }

        // Le suivant est un AUTRE puzzle : avant le 23/12/2026, le raté revenait aussitôt.
        onMain { model.next() }
        assertNotEquals(missed, model.ui.puzzle!!.id)
        assertFalse(model.ui.isRetry)
        solve(model)
        assertTrue(model.ui.hasNext)
        onMain { model.next() }
        assertNotEquals(missed, model.ui.puzzle!!.id)
        assertFalse(model.ui.isRetry)
        solve(model)
        // Plus rien de dû, mais une reprise attend : « Suivant » reste là, et rend le puzzle raté.
        assertTrue(model.ui.hasNext)
        onMain { model.next() }
        assertEquals(missed, model.ui.puzzle!!.id)
        assertTrue(model.ui.isRetry)
        solve(model)
        assertFalse("la reprise jouée, la série est finie", model.ui.hasNext)
        // Retrouvé à la reprise : il quitte « Puzzles ratés à rejouer » (retour d'Olivier, 10/12/2026) et passe « À revoir ».
        waitFor("le puzzle retrouvé n'est plus raté") { runBlocking { missed !in db.puzzleProgress().missedIds() } }
        assertTrue(runBlocking { missed in db.puzzleProgress().reviewIds() })
        // Rien ne reboucle.
        onMain { model.next() }
        assertEquals(missed, model.ui.puzzle!!.id)
    }

    @Test fun laLimiteDeLaSeanceDuJourCompteLesReprises() {
        troisPuzzlesDus()
        val model = model(PuzzleFilter(source = PuzzleSource.ownGames, limit = 2))
        val missed = model.ui.puzzle!!.id
        fail(model)
        onMain { model.next() }
        assertNotEquals(missed, model.ui.puzzle!!.id)
        solve(model)
        // Deuxième puzzle d'une série bornée à deux : la limite est atteinte, la reprise passe, puis c'est fini.
        assertTrue(model.ui.hasNext)
        onMain { model.next() }
        assertEquals(missed, model.ui.puzzle!!.id)
        assertTrue(model.ui.isRetry)
        solve(model)
        assertFalse(model.ui.hasNext)
    }

    private companion object {
        const val COLLECTION = "Essai-serie"
    }
}
