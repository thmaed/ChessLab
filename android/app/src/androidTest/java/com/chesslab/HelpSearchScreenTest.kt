package com.chesslab

import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextReplacement
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * La recherche de l'Aide (31/12/2026) : une vingtaine de rubriques ne se parcouraient qu'en faisant défiler. Le
 * champ ne garde que les rubriques et les questions qui portent les mots tapés — sans égard aux accents — et
 * montre l'extrait qui répond quand le mot n'est que dans le corps d'une rubrique.
 *
 * Pendant de `HelpRouteUITests.testSearchFiltersTheHelp` (iOS). Les mots cherchés diffèrent : le contenu de l'Aide
 * Android est plus court et découpé autrement (écart assumé, voir PARITE.md).
 */
@RunWith(AndroidJUnit4::class)
class HelpSearchScreenTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private fun present(tag: String) = compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty()
    private fun awaitTag(tag: String) = compose.waitUntil(10_000) { present(tag) }
    private fun awaitGone(tag: String) = compose.waitUntil(10_000) { !present(tag) }

    @Test fun laRechercheFiltreLAide() {
        compose.onNodeWithTag("aide").performClick()
        awaitTag("aide-lab")
        assertTrue("l'Aide s'ouvre avec la visite en tête", present("revoir-visite"))
        assertTrue("l'Aide doit porter un champ de recherche", present("aide-recherche"))

        // Un mot du texte : seules restent les rubriques qui le portent ; la visite et les autres s'effacent.
        compose.onNodeWithTag("aide-recherche").performTextInput("woodpecker")
        awaitGone("aide-lab")
        assertTrue("« Puzzles » parle de Woodpecker", present("aide-puzzles"))
        assertFalse("la visite n'est pas un résultat de recherche", present("revoir-visite"))
        assertFalse("une question sans le mot s'efface aussi", present("faq-version"))

        // Sans accent au clavier : « reglages » trouve « Réglages », rubrique ET question.
        compose.onNodeWithTag("aide-recherche").performTextReplacement("reglages")
        awaitTag("aide-lab")
        assertTrue("la question qui cite les Réglages répond aussi", present("faq-version"))
        assertFalse(present("aide-voice"))

        // Le mot n'est QUE dans le corps de la rubrique « voix » : la carte montre l'extrait qui le porte.
        compose.onNodeWithTag("aide-recherche").performTextReplacement("micro")
        awaitTag("aide-voice")
        compose.onNodeWithTag("aide-voice").assertTextContains("micro", substring = true, ignoreCase = true)
        assertFalse(present("aide-lab"))

        // Rien ne répond : on le dit, plutôt qu'un écran vide.
        compose.onNodeWithTag("aide-recherche").performTextReplacement("zzzz")
        awaitTag("aide-aucun-resultat")
        assertFalse(present("aide-voice"))

        // La croix vide la saisie : l'Aide revient en entier.
        compose.onNodeWithTag("aide-recherche-effacer").performClick()
        awaitTag("aide-lab")
        assertTrue(present("revoir-visite"))
        assertFalse("la croix s'efface avec la saisie", present("aide-recherche-effacer"))
    }
}
