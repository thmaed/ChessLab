package com.chesslab

import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * La barre du haut : un titre LONG se coupe (« … »), il ne rogne pas les boutons à sa droite.
 *
 * Vu sur le Galaxy le 26/12/2026 : dans le cours « Cavalier contre deux pions séparés », le bouton « Modes » se
 * lisait « Mod », coupé au bord de l'écran — le titre prenait toute la largeur avant que les boutons soient mesurés.
 * iOS tronque le titre de sa barre de navigation et garde ses boutons entiers.
 */
@RunWith(AndroidJUnit4::class)
class TopBarLongTitleTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private val longTitle = "Cavalier contre deux pions séparés"

    private fun awaitTag(tag: String) =
        compose.waitUntil(20_000) { compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty() }

    /** La carte du cours, reconnue à son étiquette `cours-…` et à son titre. */
    private fun course() = compose.onAllNodes(
        SemanticsMatcher("carte de cours") {
            SemanticsProperties.TestTag in it.config && it.config[SemanticsProperties.TestTag].startsWith("cours-")
        } and hasText(longTitle, substring = true),
    )

    private fun modesWidth(): Int = compose.onNodeWithTag("changer-de-mode").fetchSemanticsNode().size.width

    @Test fun unTitreLongNeRognePasLeBoutonModes() {
        awaitTag("mode-endgames")
        compose.onNodeWithTag("mode-endgames").performScrollTo().performClick()
        // La liste des finales n'a pas de titre dans la barre : le bouton y a toute sa largeur.
        awaitTag("changer-de-mode")
        val whole = modesWidth()

        compose.waitUntil(20_000) { course().fetchSemanticsNodes().isNotEmpty() }
        course()[0].performScrollTo().performClick()
        // Le cours est ouvert quand ses boutons de lecture sont là.
        awaitTag("suivant")
        compose.waitForIdle()

        assertEquals("le bouton « Modes » garde sa largeur sous un titre long", whole, modesWidth())
    }
}
