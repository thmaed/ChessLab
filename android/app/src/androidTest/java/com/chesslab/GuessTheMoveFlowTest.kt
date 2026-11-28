package com.chesslab

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * « Devinez le coup » de bout en bout, sur l'appareil — pendant de `GuessTheMoveUITests` (iOS). La partie
 * immortelle, côté Blancs, à partir du coup 22 : 22.Qf6+ deviné (le coup du maître), 23.Be7# demandé (coup
 * montré), puis le bilan — un juste, un faux. Stockfish tourne pour de vrai (calcul en coulisse).
 */
@RunWith(AndroidJUnit4::class)
class GuessTheMoveFlowTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private fun present(tag: String) = compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty()
    private fun awaitTag(tag: String, timeoutMs: Long = 60_000) = compose.waitUntil(timeoutMs) { present(tag) }

    private fun openImmortalSetup() {
        compose.onNodeWithTag("mode-guessTheMove").performScrollTo().performClick()
        awaitTag("deviner-explorateur")
        awaitTag("celebre-immortal", 10_000)
        compose.onNodeWithTag("celebre-immortal").performClick()
        awaitTag("deviner-commencer", 10_000)
    }

    @Test fun devinerLeCoupDuMaitrePuisLeBilan() {
        openImmortalSetup()
        compose.onNodeWithTag("camp-white").performClick()
        // Le coup de départ est retenu d'une partie à l'autre : on le ramène à 1, puis on monte à 22.
        repeat(30) { compose.onNodeWithTag("coup-moins").performClick() }
        repeat(21) { compose.onNodeWithTag("coup-plus").performClick() }
        compose.onNodeWithTag("deviner-commencer").performClick()

        awaitTag("deviner-question", 20_000)
        // 22.Qf6+ : la dame f3 va en f6.
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        awaitTag("deviner-verdict-master", 90_000)
        compose.onNodeWithTag("deviner-continuer").performClick()

        // 22…Nxf6 se joue tout seul, puis 23.Be7# : on demande la réponse.
        awaitTag("deviner-montrer-coup", 20_000)
        compose.onNodeWithTag("deviner-montrer-coup").performClick()
        awaitTag("deviner-verdict-revealed", 90_000)
        compose.onNodeWithTag("deviner-continuer").performClick()

        awaitTag("deviner-bilan", 20_000)
        compose.onNodeWithTag("bilan-justes").assertIsDisplayed()
        compose.waitUntil(5_000) {
            compose.onAllNodesWithTag("bilan-justes").fetchSemanticsNodes().isNotEmpty()
        }
    }

    @Test fun lExplorateurFiltreParJoueur() {
        compose.onNodeWithTag("mode-guessTheMove").performScrollTo().performClick()
        awaitTag("deviner-explorateur")
        compose.onNodeWithTag("deviner-recherche").performTextInput("Rubinstein")
        awaitTag("deviner-nombre", 10_000)
        // Ron étudie Rubinstein : ses parties sont là.
        check(compose.onAllNodesWithTag("deviner-nombre").fetchSemanticsNodes().isNotEmpty())
    }
}
