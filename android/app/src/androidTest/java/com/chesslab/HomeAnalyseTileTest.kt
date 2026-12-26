package com.chesslab

import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performScrollTo
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/** La petite tuile « Analyser » alterne avec « Importer » (02/12/2026). Pendant du visage alterné de `CompactModeCard` (iOS). */
@RunWith(AndroidJUnit4::class)
class HomeAnalyseTileTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private fun tileShows(text: String) = compose.onAllNodes(
        hasText(text, ignoreCase = true) and hasAnyAncestor(hasTestTag("mode-analysis")),
        useUnmergedTree = true,
    ).fetchSemanticsNodes().isNotEmpty()

    @Test fun lAnalyseEtLImportSeSuccedentSurLaTuile() {
        compose.waitUntil(30_000) { compose.onAllNodesWithTag("mode-analysis").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithTag("mode-analysis").performScrollTo()
        compose.waitUntil(15_000) { tileShows("Importer") }
        compose.waitUntil(15_000) { tileShows("Analyser") }
    }
}
