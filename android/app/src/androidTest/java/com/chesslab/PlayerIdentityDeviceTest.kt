package com.chesslab

import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import chesskit.Piece
import com.chesslab.analysis.ColorQuestion
import com.chesslab.analysis.ColorQuestionSheet
import com.chesslab.analysis.PlayerIdentity
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** Qui êtes-vous dans une partie importée ? Pendant de `PlayerIdentityTests` (iOS) : mémoire locale et question posée. */
@RunWith(AndroidJUnit4::class)
class PlayerIdentityDeviceTest {

    @get:Rule val compose = createComposeRule()
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    private fun reset() = context.getSharedPreferences("player_identity", android.content.Context.MODE_PRIVATE).edit().clear().commit()

    @Test fun laReponseEtLesPseudosSeRetiennent() {
        reset()
        PlayerIdentity.addName(context, "Moi")
        PlayerIdentity.addName(context, " moi")
        PlayerIdentity.addName(context, "")
        assertEquals(listOf("Moi"), PlayerIdentity.names(context))
        assertEquals(Piece.Color.white, PlayerIdentity.userColor(context, "k1", "Moi", "Autre"))
        PlayerIdentity.remember(context, PlayerIdentity.Choice.Black, "k1")
        assertEquals(Piece.Color.black, PlayerIdentity.userColor(context, "k1", "Moi", "Autre"))
        PlayerIdentity.remember(context, PlayerIdentity.Choice.Neither, "k2")
        assertNull(PlayerIdentity.userColor(context, "k2", "Moi", "Autre"))
        assertNull(PlayerIdentity.choice(context, "inconnue"))
        PlayerIdentity.removeName(context, "MOI")
        assertEquals(emptyList<String>(), PlayerIdentity.names(context))
        reset()
    }

    @Test fun laQuestionRendLeCampEtLePseudo() {
        var answer: Pair<PlayerIdentity.Choice, String?>? = null
        compose.setContent {
            ColorQuestionSheet(ColorQuestion("k", "Blanc77", "Noir88"), onAnswer = { c, n -> answer = c to n }, onDismiss = {})
        }
        compose.onNodeWithTag("question-camp-noirs").performClick()
        compose.waitForIdle()
        assertEquals(PlayerIdentity.Choice.Black to "Noir88", answer)
    }

    /** À l'ouverture, « Ce n'est pas moi » est entier et au-dessus des boutons du système (Galaxy A16, 31/12/2026). */
    @Test fun laDerniereReponseEstAuDessusDeLaBarreDuSysteme() {
        compose.setContent {
            ColorQuestionSheet(ColorQuestion("k", "Blanc77", "Noir88"), onAnswer = { _, _ -> }, onDismiss = {})
        }
        compose.waitUntil(10_000) {
            compose.onAllNodes(androidx.compose.ui.test.hasTestTag("question-camp-aucun")).fetchSemanticsNodes().isNotEmpty()
        }
        compose.waitForIdle()
        compose.onNodeWithTag("question-camp-aucun").assertWhollyAboveSystemBar("La dernière réponse")
    }

    @Test fun cePasMoiFermeLaQuestionSansPseudo() {
        var answer: Pair<PlayerIdentity.Choice, String?>? = null
        compose.setContent {
            ColorQuestionSheet(ColorQuestion("k", "A", "B"), onAnswer = { c, n -> answer = c to n }, onDismiss = {})
        }
        compose.onNodeWithTag("question-camp-aucun").performClick()
        compose.waitForIdle()
        assertEquals(PlayerIdentity.Choice.Neither to null, answer)
    }
}
