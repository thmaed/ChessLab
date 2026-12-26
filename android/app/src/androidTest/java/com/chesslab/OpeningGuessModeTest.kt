package com.chesslab

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.settings.SettingsStore
import org.junit.After
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * Le mode « deviner » du lecteur d'ouvertures (retour de Ron, 24/11/2026) — pendant de
 * `OpeningReaderViewModelTests` (iOS). Ce qui se vérifie : rien ne dévoile la réponse, un coup faux ne
 * bouge rien, un coup juste se joue, et « Montrer les coups » rend les suites visibles.
 */
@RunWith(AndroidJUnit4::class)
class OpeningGuessModeTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    /** Le réglage persiste (DataStore) : on le remet à zéro pour ne pas contaminer les autres tests. */
    @After fun reset() {
        SettingsStore.setOpeningGuessMode(InstrumentationRegistry.getInstrumentation().targetContext, false)
    }

    private fun present(tag: String) = compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty()

    private fun awaitTag(tag: String, timeoutMs: Long = 60_000) = compose.waitUntil(timeoutMs) { present(tag) }

    private fun openItalianGame() {
        compose.onNodeWithTag("mode-openings").performScrollTo().performClick()
        awaitTag("compte")
        compose.onNodeWithTag("recherche").performTextInput("Italian")
        awaitTag("cours-italian-game", 10_000)
        compose.onNodeWithTag("cours-italian-game").performClick()
        awaitTag("racine")
    }

    @Test fun devinerCacheLaReponseEtJoueLeCoupJuste() {
        openItalianGame()
        // Hors du mode, tout est montré.
        awaitTag("coup-e2e4", 10_000)

        compose.onNodeWithTag("deviner").performClick()
        awaitTag("carte-deviner", 10_000)
        compose.waitUntil(10_000) { !present("coup-e2e4") }
        check(!present("moteur-e2e4")) { "le moteur donnerait la réponse" }
        check(!present("maitre-e2e4")) { "les maîtres donneraient la réponse" }

        // Un coup légal mais hors répertoire : rien ne bouge, rien n'est dévoilé.
        compose.onNodeWithTag("case-d2").performClick()
        compose.onNodeWithTag("case-d4").performClick()
        awaitTag("deviner-faux", 10_000)
        check(!present("fil-0")) { "un coup faux ne doit rien jouer" }
        check(!present("coup-e2e4"))

        // Le coup juste se joue, et la réponse suivante reste cachée.
        compose.onNodeWithTag("case-e2").performClick()
        compose.onNodeWithTag("case-e4").performClick()
        awaitTag("fil-0", 10_000)
        compose.onNodeWithTag("deviner-juste").assertIsDisplayed()
        check(!present("moteur-e7e5")) { "la position suivante doit rester cachée" }
    }

    @Test fun montrerLesCoupsRendLesSuitesVisibles() {
        openItalianGame()
        compose.onNodeWithTag("deviner").performClick()
        awaitTag("deviner-montrer", 10_000)
        compose.onNodeWithTag("deviner-montrer").performClick()
        awaitTag("coup-e2e4", 10_000)
        check(!present("deviner-montrer")) { "une fois la réponse vue, il n'y a plus rien à demander" }
        // Et on peut continuer en jouant la ligne : « Suivant » avance, la position suivante est de nouveau cachée.
        compose.onNodeWithTag("suivant").performClick()
        awaitTag("fil-0", 10_000)
        awaitTag("deviner-montrer", 10_000)
        check(!present("coup-e7e5"))
    }
}
