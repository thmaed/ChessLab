package com.chesslab

import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * L'arabe, de droite à gauche : les flèches « précédent / suivant » du fil des coups gardent leur sens, comme
 * l'échiquier (07/12/2026). Elles s'inversaient avec le sens de lecture : « suivant » pointait vers le début.
 */
@RunWith(AndroidJUnit4::class)
class ArabicTimelineTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule("ar")).around(compose)

    private fun awaitTag(tag: String, timeoutMs: Long = 120_000) =
        compose.waitUntil(timeoutMs) { compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty() }

    @Test fun theMoveArrowsKeepTheirDirection() {
        compose.onNodeWithTag("mode-analysis").performScrollTo().performClick()
        awaitTag("entree-autres")
        awaitTag("entree-coller")
        compose.onNodeWithTag("entree-coller").performScrollTo().performClick()
        awaitTag("saisie")
        compose.onNodeWithTag("saisie").performTextInput("1. e4 e5 2. Bc4 Nc6 3. Qh5 Nf6 4. Nf3 Nxh5")
        compose.onNodeWithTag("charger").performClick()
        awaitTag("coup-0")
        awaitTag("precedent")
        val previous = compose.onNodeWithTag("precedent").fetchSemanticsNode().boundsInRoot
        val next = compose.onNodeWithTag("suivant").fetchSemanticsNode().boundsInRoot
        assertTrue(
            "« précédent » doit rester à GAUCHE de « suivant », même en arabe (${previous.left} / ${next.left})",
            previous.left < next.left,
        )
    }
}
