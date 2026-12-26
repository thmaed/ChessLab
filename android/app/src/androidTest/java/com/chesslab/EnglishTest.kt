package com.chesslab

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.rules.RuleChain
import org.junit.Test
import org.junit.runner.RunWith

/**
 * L'app en ANGLAIS — la langue par défaut, celle que verra tout téléphone
 * qu'on ne traduit pas.
 *
 * Le reste de la suite tourne en français ; ce test-ci existe pour qu'une
 * clé oubliée dans `values/` se voie, plutôt que de n'apparaître qu'aux
 * utilisateurs anglophones.
 */
@RunWith(AndroidJUnit4::class)
class EnglishTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule("en")).around(compose)

    /** L'accueil défile : on fait venir la tuile avant de la toucher. */
    private fun openMode(tag: String) {
        compose.onNodeWithTag("mode-$tag").performScrollTo().performClick()
    }

    private fun awaitText(text: String, timeoutMs: Long = 60_000) =
        compose.waitUntil(timeoutMs) {
            compose.onAllNodesWithText(text, substring = true, ignoreCase = true)
                .fetchSemanticsNodes().isNotEmpty()
        }

    /**
     * Le bouton de retour se NOMME dans la langue de l'app, sur les deux barres du haut (titre simple, grand titre) :
     * TalkBack le lisait « Retour » dans toutes les langues (vu en portugais sur le Galaxy, 26/12/2026).
     */
    @Test fun theBackButtonIsNamedInEnglish() {
        compose.onNodeWithTag("reglages").performClick()          // barre à titre simple
        compose.onNodeWithTag("retour").assert(hasContentDescription("Back"))
        compose.onNodeWithTag("retour").performClick()
        openMode("endgames")                                      // barre à grand titre
        compose.waitUntil(20_000) { compose.onAllNodesWithTag("changer-de-mode").fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithTag("retour").assert(hasContentDescription("Back"))
    }

    @Test fun theHomeSpeaksEnglish() {
        // Le slogan, ou — dès qu'il y a une série ou une cote (01/12/2026) — la ligne qui les dit, en anglais.
        val tagline = compose.onAllNodesWithText("Play, analyze, improve.").fetchSemanticsNodes().isNotEmpty()
        val stats = compose.onAllNodesWithTag("entete-stats").fetchSemanticsNodes().isNotEmpty()
        assertTrue("l'en-tête doit montrer le slogan ou la série et la cote", tagline || stats)
        compose.onNodeWithText("Computer").assertIsDisplayed()
        compose.onNodeWithText("2 players").assertIsDisplayed()
        // La grille est paresseuse : les tuiles du bas se font venir. Sous « Plus », trois colonnes : la tuile ne
        // porte que son NOM (plus de sous-titre depuis le 18/11/2026).
        compose.onNodeWithTag("mode-endgames").performScrollTo().assertIsDisplayed()
        compose.onNode(hasTestTag("mode-endgames") and hasText("Endgames")).assertExists()
        compose.onNodeWithTag("mode-visualization").performScrollTo().assertIsDisplayed()
        compose.onNode(hasTestTag("mode-visualization") and hasText("Visualization")).assertExists()
    }

    @Test fun theCharactersSpeakEnglish() {
        openMode("play")
        awaitText("Start", 120_000)
        // Le surnom et la phrase viennent du module maia : s'ils sont en français ici, c'est que ses ressources
        // manquent. Les jauges (18/11/2026) parlent aussi anglais.
        compose.chooseOpponent("lea")
        awaitText("Tornado")
        // Les jauges se lisent d'un bloc au lecteur d'écran : « Attack, 5 out of 5 ».
        compose.waitUntil(10_000) {
            compose.onAllNodesWithContentDescription("Attack, 5 out of 5").fetchSemanticsNodes().isNotEmpty()
        }
        compose.onNodeWithContentDescription("Unpredictable", substring = true).assertExists()
        // L'en-tête des aides en capitales ne doit pas se lire « AIDS ».
        awaitText("Assists")
        compose.onNodeWithTag("info-adversaire").performClick()
        awaitText("Castles on the opposite wing")
    }

    @Test fun theCoursesSpeakEnglish() {
        openMode("openings")
        awaitText("Today's review")
        compose.onNodeWithText("Hard positions").assertIsDisplayed()
        // Les menus Camp / Niveau de la liste, en anglais (le bloc d'introduction n'y est plus).
        awaitText("All levels")
        // Et le CONTENU des cours suit la langue, pas seulement le décor :
        // les fichiers portent les deux, et n'en lire qu'un serait pire que
        // de ne rien traduire. Une ouverture BLANCHE : la liste groupe par
        // camp, et le groupe noir est sous la ligne de flottaison.
        awaitText("a Dutch with White")
    }

    @Test fun theHelpSpeaksEnglish() {
        compose.onNodeWithTag("aide").performClick()
        awaitText("The nine characters")
        // Les sections du bas ne sont pas à l'écran : on les fait venir.
        compose.onNodeWithText("Spaced repetition").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("What stays offline").performScrollTo().assertIsDisplayed()
    }

    @Test fun theVariantsSpeakEnglish() {
        openMode("variants")
        // Les noms COURTS, comme iOS sur un iPhone : une tuile étroite affiche
        // « King Hill » et non « King of the Hill ». Celles dont le nom tient
        // déjà gardent le leur.
        awaitText("King Hill")
        // La grille est plus courte que l'écran depuis la refonte du 04/12 : on fait venir les tuiles du bas.
        compose.onNodeWithText("Racing Kings").performScrollTo().assertIsDisplayed()
        compose.onNodeWithText("Antichess").performScrollTo().assertIsDisplayed()
        // Et le titre de l'écran, qui n'est pas celui de la tuile d'accueil.
        compose.onNodeWithText("Chess variants").assertIsDisplayed()
    }
}
