package com.chesslab

import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Board
import chesskit.Position
import chesskit.Square
import com.chesslab.courses.CourseRepository
import com.chesslab.library.LibraryDatabase
import com.chesslab.training.OpeningProgress
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * Retour de Robert (08/12/2026) : « Positions dues » figé. Une position due SUR UNE VARIANTE de l'Italienne
 * (1.e4 e5 2.Nf3 d6, 3.d4 attendu ; la principale est 2…Nc6) doit être servie par la séance du jour, et le
 * compteur retomber une fois révisée. Pendant de `DailySessionUITests.testADuePositionOnAVariationIsServedAndTheCounterDrops`.
 */
@RunWith(AndroidJUnit4::class)
class DueOnVariationTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private val context get() = InstrumentationRegistry.getInstrumentation().targetContext
    private val dao by lazy { LibraryDatabase.get(context).training() }

    private fun awaitTag(tag: String, timeoutMs: Long = 60_000) =
        compose.waitUntil(timeoutMs) { compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty() }

    private fun play(from: String, to: String) {
        compose.onNodeWithTag("case-$from").performClick()
        compose.onNodeWithTag("case-$to").performClick()
    }

    @Before fun cleanSlate() {
        context.getSharedPreferences("training_days", android.content.Context.MODE_PRIVATE).edit().remove("openings_done").commit()
        val board = Board(Position.standard)
        for ((from, to) in listOf("e2" to "e4", "e7" to "e5", "g1" to "f3", "d7" to "d6")) board.move(pieceAt = Square(from), to = Square(to))
        val key = CourseRepository.key(board.position)
        val now = System.currentTimeMillis()
        runBlocking {
            dao.clearProgress(); dao.clearLogs()
            dao.put(OpeningProgress(fenKey = key, stability = 3.0, stateRaw = 2, reps = 1,
                lastReviewedAt = now - 4 * 86_400_000L, dueAt = now - 3_600_000L, updatedAt = now))
        }
    }

    @Test fun unePositionDueSurUneVarianteEstServieEtLeCompteurRetombe() {
        awaitTag("seance-du-jour", 20_000)
        compose.onNodeWithTag("seance-du-jour").performScrollTo().performClick()
        awaitTag("ecran-seance", 10_000)
        awaitTag("etape-openings", 10_000)
        compose.onNodeWithTag("etape-openings").assertTextContains("Positions dues : 1", substring = true)
        compose.onNodeWithTag("etape-openings").performScrollTo().performClick()

        awaitTag("case-e2")
        play("e2", "e4"); Thread.sleep(1500)
        play("g1", "f3"); Thread.sleep(1500)   // la riposte suit la VARIANTE (2…d6), pas la ligne principale (2…Nc6)
        play("d2", "d4"); Thread.sleep(1500)   // 3.d4 : le coup attendu à la position due

        runBlocking {
            val due = dao.allProgress().filter { (it.dueAt ?: 0L) <= System.currentTimeMillis() }
            assertTrue("la position due doit être replanifiée, encore dues : ${due.map { it.fenKey }}", due.isEmpty())
        }
        InstrumentationRegistry.getInstrumentation().runOnMainSync { compose.activity.onBackPressedDispatcher.onBackPressed() }
        awaitTag("ecran-seance", 10_000)
        compose.waitUntil(10_000) {
            runCatching { compose.onNodeWithTag("etape-openings").assertTextContains("Positions dues", substring = true) }.isFailure
        }
    }
}
