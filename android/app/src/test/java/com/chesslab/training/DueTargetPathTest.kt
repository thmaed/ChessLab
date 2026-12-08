package com.chesslab.training

import com.chesslab.courses.Course
import com.chesslab.courses.CourseMove
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * La séance du jour doit conduire l'utilisateur jusqu'à une position DUE même sur une variante. Retour de Robert
 * (08/12/2026) : « Positions dues : 1 » ne baissait jamais, la séance ne marchant que la ligne principale. Pendant de
 * `OpeningTrainViewModelTests.dailySessionLeadsToADuePositionOnAVariation` côté iOS.
 */
class DueTargetPathTest {

    // Clés FEN à quatre champs ; seul le trait (2e champ) compte pour le test.
    private val root = "root w - -"
    private val afterE4 = "afterE4 b - -"
    private val afterD4 = "afterD4 b - -"
    private val afterD4D5 = "afterD4D5 w - -"
    private val afterC4 = "afterC4 b - -"
    private val afterD4D5C4 = "end b - -"

    private fun move(san: String, uci: String, to: String, main: Boolean = false) =
        CourseMove(san, uci, to, if (main) "mainLine" else "sideline", null, null, null)

    private val course = Course(
        id = "c", name = "C", summary = "", side = "white", rootFEN = root, chapters = emptyList(),
        positions = mapOf(
            root to listOf(move("e4", "e2e4", afterE4, main = true), move("d4", "d2d4", afterD4), move("c4", "c2c4", afterC4)),
            afterE4 to emptyList(),
            afterD4 to listOf(move("d5", "d7d5", afterD4D5, main = true)),
            afterD4D5 to listOf(move("c4", "c2c4", afterD4D5C4, main = true)),
            afterD4D5C4 to emptyList(),
            afterC4 to emptyList(),
        ),
    )

    @Test fun aDuePositionOnAVariationIsReachedByItsPath() {
        assertEquals(listOf("d2d4", "d7d5"), pathToNearestDue(course, "white", setOf(afterD4D5)))
    }

    @Test fun noDuePositionInTheCourseMeansNoPath() {
        assertNull(pathToNearestDue(course, "white", setOf("ailleurs w - -")))
        assertNull(pathToNearestDue(course, "white", emptySet()))
    }

    @Test fun aDueRootNeedsNoMoveToReach() {
        assertEquals(emptyList<String>(), pathToNearestDue(course, "white", setOf(root)))
    }

    @Test fun aPositionWhereTheOpponentIsToMoveIsNeverATarget() {
        // « afterD4 » est au trait des noirs : l'utilisateur (blanc) n'y joue pas.
        assertNull(pathToNearestDue(course, "white", setOf(afterD4)))
    }

    @Test fun theNearestOfSeveralDuePositionsWins() {
        assertEquals(emptyList<String>(), pathToNearestDue(course, "white", setOf(afterD4D5, root)))
    }
}
