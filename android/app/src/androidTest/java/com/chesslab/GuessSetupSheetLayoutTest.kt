package com.chesslab

import android.content.Context
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.text.TextLayoutResult
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.guess.GuessExplorerPrefs
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * La feuille de réglage de « Coup de maître », telle qu'elle S'OUVRE — sans que l'utilisateur ait à la tirer.
 *
 * Vu sur le Galaxy A16 le 31/12/2026 : la feuille s'ouvrait à mi-hauteur (l'état « partiellement déployé » de
 * Material), plus courte que son contenu. « Commencer » dépassait de l'écran, à moitié caché sous les trois boutons
 * du système — un toucher en son centre tombait sur « Accueil » et sortait de l'app. Et la puce « Vainqueur »,
 * dans une case d'un quart de la largeur, s'écrivait « Vainque ». Les tests de parcours ne le voyaient pas : ils
 * cliquent par la sémantique, pas à l'endroit où le doigt se pose.
 *
 * Côté iOS la feuille a une hauteur calculée sur son contenu (`presentationDetents([.height(…)])`) et un sélecteur
 * segmenté qui ajuste son texte : pas de pendant à ce test.
 */
@RunWith(AndroidJUnit4::class)
class GuessSetupSheetLayoutTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private fun present(tag: String) = compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty()
    private fun awaitTag(tag: String, timeoutMs: Long = 60_000) = compose.waitUntil(timeoutMs) { present(tag) }

    private fun openImmortalSetup() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        context.getSharedPreferences(GuessExplorerPrefs.FILE, Context.MODE_PRIVATE).edit()
            .putBoolean(GuessExplorerPrefs.HIDE_PLAYED, false).putString(GuessExplorerPrefs.TAB, "famous").commit()
        compose.onNodeWithTag("mode-guessTheMove").performScrollTo().performClick()
        awaitTag("deviner-explorateur")
        awaitTag("onglet-famous", 10_000)
        compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("celebre-immortal"))
        compose.onNodeWithTag("celebre-immortal").performClick()
        awaitTag("deviner-commencer", 10_000)
        compose.waitForIdle()
    }

    @Test fun commencerEstEntierEtAuDessusDeLaBarreDuSysteme() {
        openImmortalSetup()
        compose.onNodeWithTag("deviner-commencer").assertWhollyAboveSystemBar("« Commencer »")
    }

    @Test fun lesQuatreCampsSEcriventEnEntier() {
        openImmortalSetup()
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        listOf(R.string.guess_side_white, R.string.guess_side_black, R.string.guess_side_both, R.string.guess_side_winner)
            .map { context.getString(it) }
            .forEach { label ->
                val node = compose.onNodeWithText(label, useUnmergedTree = true).fetchSemanticsNode()
                val layouts = mutableListOf<TextLayoutResult>()
                node.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?.invoke(layouts)
                assertTrue("mise en page du texte « $label » introuvable", layouts.isNotEmpty())
                // `maxLines = 1` : un mot trop long pour sa case se coupe (« Vainque » / « ur ») et sa seconde ligne
                // disparaît. La première ligne doit donc porter le mot ENTIER. (`hasVisualOverflow` ne convient pas :
                // il se déclare aussi pour un mot plus court que sa case.)
                val layout = layouts.first()
                val firstLine = label.substring(0, layout.getLineEnd(0))
                assertTrue(
                    "« $label » ne doit pas être rogné : on lit « $firstLine » (case de ${layout.size.width} px)",
                    firstLine == label && !layout.multiParagraph.didExceedMaxLines,
                )
            }
    }
}
