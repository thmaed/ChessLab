package com.chesslab

import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * Aide, Progression, Réglages : les trois boutons de l'en-tête de l'accueil offrent chacun au doigt la case de
 * 48 × 48 dp que Material recommande, sans se chevaucher et sans sortir de l'écran.
 *
 * Retour de NauKlau (30/12/2026) : à 30 dp espacés de 2, on visait à côté. Pendant de
 * `HomeToolsTapTargetUITests` (iOS, 44 points). L'allemand est la langue au slogan le plus long, celle où
 * l'en-tête a le moins de place : c'est elle qu'on joue.
 */
@RunWith(AndroidJUnit4::class)
class HomeToolsTapTargetTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule("de")).around(compose)

    @Test fun lesTroisBoutonsOffrentUneCaseDe48Dp() {
        val tags = listOf("aide", "progression", "reglages")
        compose.waitUntil(20_000) { compose.onAllNodesWithTag(tags.first()).fetchSemanticsNodes().isNotEmpty() }
        compose.waitForIdle()

        val wanted = with(compose.density) { 48.dp.toPx() } - 1
        val screen = compose.onRoot().fetchSemanticsNode().boundsInRoot
        val bounds = tags.map { compose.onNodeWithTag(it).fetchSemanticsNode().boundsInRoot }

        tags.zip(bounds).forEach { (tag, box) ->
            assertTrue("$tag : largeur de la zone de toucher ${box.width} px < $wanted", box.width >= wanted)
            assertTrue("$tag : hauteur de la zone de toucher ${box.height} px < $wanted", box.height >= wanted)
            assertTrue("$tag sort de l'écran : $box", box.left >= screen.left && box.right <= screen.right + 0.5f)
        }
        bounds.zipWithNext().forEach { (left, right) ->
            assertTrue("deux boutons se chevauchent : $left et $right", left.right <= right.left + 0.5f)
        }
    }
}
