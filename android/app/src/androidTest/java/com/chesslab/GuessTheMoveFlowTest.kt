package com.chesslab

import androidx.compose.ui.test.assertIsDisplayed
import com.chesslab.guess.MASTER_ADVANCE_MS
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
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
        // ‹ : on revoit le coup d'avant (consultation, le plateau ne prend pas de coup), › ramène à la partie.
        compose.onNodeWithTag("deviner-precedent").performClick()
        awaitTag("deviner-consultation", 5_000)
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        compose.waitForIdle()
        // `assert` de Kotlin n'est pas actif sur l'appareil : une vraie assertion JUnit.
        org.junit.Assert.assertFalse("un coup en consultation est ignoré", present("deviner-calcul") || present("deviner-verdict-master"))
        compose.onNodeWithTag("deviner-consultation").assertIsDisplayed()
        compose.onNodeWithTag("deviner-suivant").performClick()
        awaitTag("deviner-question", 5_000)
        // Le plateau ne bouge pas quand le panneau change de hauteur (pendant iOS, 30/11/2026).
        fun boardCorner() = compose.onNodeWithTag("case-a1").fetchSemanticsNode().boundsInRoot
        val corner = boardCorner()
        // 22.Qf6+ : la dame f3 va en f6.
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        awaitTag("deviner-verdict-master", 90_000)
        org.junit.Assert.assertEquals("le verdict ne déplace pas le plateau", corner, boardCorner())
        // Le score en direct : 3 points sur 3 après le premier coup.
        compose.onNodeWithTag("deviner-points").assertTextContains("3/3", substring = true)
        compose.onNodeWithTag("deviner-gain").assertTextContains("+3")
        // Le coup du maître : une roulette, pas de « Continuer » ; la partie avance seule (pendant iOS, 30/11/2026).
        org.junit.Assert.assertFalse("pas de « Continuer » après le coup du maître", present("deviner-continuer"))

        // 22…Nxf6 se joue tout seul, puis 23.Be7# : on demande la réponse. Le verdict d'avant reste affiché.
        awaitTag("deviner-montrer-coup", 20_000)
        org.junit.Assert.assertTrue("le verdict d'avant reste au-dessus de la question", present("deviner-verdict-master"))
        compose.onNodeWithTag("deviner-montrer-coup").performClick()
        awaitTag("deviner-verdict-revealed", 90_000)
        // Coup montré : la partie attend, sur les flèches, qu'on la relance.
        awaitTag("deviner-continuer", 5_000)
        org.junit.Assert.assertEquals("le verdict détaillé non plus", corner, boardCorner())
        Thread.sleep(MASTER_ADVANCE_MS + 400)
        org.junit.Assert.assertTrue("toujours en pause", present("deviner-continuer"))
        compose.onNodeWithTag("deviner-continuer").performClick()

        awaitTag("deviner-bilan", 20_000)
        compose.onNodeWithTag("bilan-justes").assertIsDisplayed()
        compose.waitUntil(5_000) {
            compose.onAllNodesWithTag("bilan-justes").fetchSemanticsNodes().isNotEmpty()
        }
        // Les points du bilan, puis le meilleur score sur la carte de la partie, dans l'explorateur.
        compose.onNodeWithTag("bilan-points").assertTextContains("3/6", substring = true)
        compose.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        awaitTag("deviner-explorateur", 10_000)
        // Le badge est DANS la carte cliquable : il n'existe que dans l'arbre non fusionné.
        compose.waitUntil(10_000) {
            compose.onAllNodesWithTag("meilleur-score", useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()
        }
    }

    /** Menu « Modes » (28/11/2026, pendant iOS) : la position part dans l'Analyse, puis le retour retrouve la
     *  partie au même coup, et Stockfish juge toujours. */
    /** La petite aide du score (29/11/2026, pendant de `testScoringHelpFromTheGame`) : « ? », puis l'Aide. */
    @Test fun laPetiteAideDuScoreEtToutelAideDuMode() {
        openImmortalSetup()
        compose.onNodeWithTag("deviner-commencer").performClick()
        awaitTag("deviner-question", 20_000)
        compose.onNodeWithTag("deviner-aide").performClick()
        awaitTag("deviner-bareme", 5_000)
        compose.onNodeWithTag("aide-rapide-plus").performClick()
        awaitTag("aide-guess", 5_000)
        org.junit.Assert.assertTrue("la rubrique est dépliée, avec le barème", present("deviner-bareme"))
        org.junit.Assert.assertFalse("ouverte depuis le module : sans la visite", present("revoir-visite"))
        compose.onNodeWithTag("aide-rapide-retour").performClick()
        awaitTag("aide-rapide", 5_000)
    }

    /** Dans l'Aide, la rubrique Coup de maître est repliée, et montre le barème une fois dépliée. */
    @Test fun laRubriqueDeLAideMontreLeBareme() {
        compose.onNodeWithTag("aide").performClick()
        awaitTag("aide-guess", 10_000)
        org.junit.Assert.assertFalse("repliée par défaut", present("deviner-bareme"))
        compose.onNodeWithTag("aide-guess").performScrollTo().performClick()
        awaitTag("deviner-bareme", 5_000)
    }

    @Test fun leMenuModesEmporteLaPositionEtLaPartieReprend() {
        openImmortalSetup()
        compose.onNodeWithTag("camp-white").performClick()
        repeat(30) { compose.onNodeWithTag("coup-moins").performClick() }
        repeat(21) { compose.onNodeWithTag("coup-plus").performClick() }
        compose.onNodeWithTag("deviner-commencer").performClick()
        awaitTag("deviner-question", 20_000)

        compose.onNodeWithTag("changer-de-mode").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("Analyser", ignoreCase = true).performClick()
        compose.waitUntil(20_000) { !present("deviner-question") && present("case-f3") }
        compose.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }

        awaitTag("deviner-question", 10_000)
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        awaitTag("deviner-verdict-master", 90_000)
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
