package com.chesslab

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Board
import chesskit.Position
import chesskit.Square
import com.chesslab.courses.CourseRepository
import com.chesslab.dailysession.DailySessionBuilder
import com.chesslab.dailysession.DailySessionPlan
import com.chesslab.dailysession.DailySessionStep
import com.chesslab.library.LibraryDatabase
import com.chesslab.training.OpeningProgress
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Un chargement de la séance du jour ANNULÉ ne rend rien.
 *
 * L'écran relance son chargement à chaque retour (`LaunchedEffect(resumes, cap)`), donc dès son ouverture : le
 * premier est annulé, le second le remplace. Si le premier rend quand même un plan — des zéros, parce que chaque
 * lecture annulée était avalée et remplacée par « rien à faire » — il peut l'afficher APRÈS le bon, et l'écran
 * reste sur « rien de dû » jusqu'au retour suivant. Vu le 26/12/2026 dans les batteries complètes sur le Galaxy
 * (`DueOnVariationTest`, deux batteries sur quatre). iOS lit de façon synchrone : rien de tel à y craindre.
 */
@RunWith(AndroidJUnit4::class)
class DailySessionCancelledLoadTest {

    private val context get() = InstrumentationRegistry.getInstrumentation().targetContext
    private val dao by lazy { LibraryDatabase.get(context).training() }

    /** Une position d'ouverture due, et aucune révision comptée aujourd'hui : le plan doit en annoncer UNE. */
    @Before fun onePositionDue() {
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

    private fun openings(plan: DailySessionPlan?) = plan?.steps?.firstOrNull { it.kind == DailySessionStep.Kind.openings }?.remaining

    @Test fun unChargementNormalAnnonceLaPositionDue() = runBlocking {
        assertEquals(1, openings(DailySessionBuilder.load(context)))
    }

    @Test fun unChargementAnnuleNeRendPasDePlan() = runBlocking {
        var returned: DailySessionPlan? = null
        // Sans dispatch : le chargement court jusqu'à sa première lecture en base, et c'est là qu'on l'annule —
        // exactement ce que fait l'écran en changeant la clé de son `LaunchedEffect`.
        val job = launch(start = CoroutineStart.UNDISPATCHED) { returned = DailySessionBuilder.load(context) }
        job.cancel()
        job.join()
        assertNull(
            "un chargement annulé a rendu un plan (positions d'ouverture annoncées : ${openings(returned)}, une est due en base)",
            returned,
        )
    }
}
