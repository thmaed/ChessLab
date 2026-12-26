package com.chesslab

import android.content.Context
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Rule
import org.junit.Test
import org.junit.rules.ExternalResource
import org.junit.rules.RuleChain
import org.junit.runner.RunWith
import java.time.LocalDate

/**
 * Les médailles (2.8) : dix jours de suite jusqu'à aujourd'hui donnent le bronze et l'argent ; la carte « Régularité » de
 * Progression et la ligne de médaille de la séance du jour mènent à l'écran « Médailles ». Pendant de `MedalsUITests`.
 */
@RunWith(AndroidJUnit4::class)
class MedalsTest {

    /** Les jours d'entraînement sont posés AVANT que l'activité démarre, et rendus tels quels après. */
    private val tenDays = object : ExternalResource() {
        private var saved: String? = null
        private fun prefs() = InstrumentationRegistry.getInstrumentation().targetContext
            .getSharedPreferences("training_days", Context.MODE_PRIVATE)
        override fun before() {
            saved = prefs().getString("days", null)
            val today = LocalDate.now()
            prefs().edit().putString("days", (0L..9L).joinToString(",") { today.minusDays(9 - it).toString() }).commit()
        }
        override fun after() {
            prefs().edit().apply { if (saved == null) remove("days") else putString("days", saved) }.commit()
        }
    }

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(tenDays).around(compose)

    private fun awaitTag(tag: String, millis: Long = 15_000) =
        compose.waitUntil(millis) { compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty() }

    @Test fun laCarteRegulariteOuvreLesMedailles() {
        awaitTag("progression", 20_000)
        // Le bouton de l'en-tête n'est pas dans un conteneur défilant : pas de performScrollTo.
        compose.onNodeWithTag("progression").performClick()
        awaitTag("carte-regularite", 30_000)
        compose.onNodeWithTag("regularite-serie", useUnmergedTree = true).assertTextEquals("10 j")
        compose.onNodeWithTag("regularite-record", useUnmergedTree = true).assertTextEquals("10 j")
        compose.onNodeWithTag("regularite-jours", useUnmergedTree = true).assertTextEquals("10")
        compose.onNodeWithTag("carte-regularite").performScrollTo().performClick()

        awaitTag("medailles-ecran")
        // La prochaine : l'or, à 30 jours ; le bronze et l'argent sont datés, le platine attend.
        compose.waitUntil(5_000) { compose.onAllNodesWithText("10 / 30 jours").fetchSemanticsNodes().isNotEmpty() }
        compose.waitUntil(5_000) { compose.onAllNodesWithText("Obtenue le", substring = true).fetchSemanticsNodes().size == 2 }
        compose.waitUntil(5_000) { compose.onAllNodesWithText("Encore 20 jours").fetchSemanticsNodes().isNotEmpty() }
        compose.waitUntil(5_000) { compose.onAllNodesWithText("Pas encore obtenue").fetchSemanticsNodes().size == 2 }
        compose.onNodeWithTag("medailles-record", useUnmergedTree = true).assertTextEquals("10 j")
        compose.onNodeWithTag("medailles-total", useUnmergedTree = true).assertTextEquals("10")
    }

    @Test fun laLigneDeMedailleDeLaSeanceOuvreLesMedailles() {
        awaitTag("seance-du-jour", 20_000)
        compose.onNodeWithTag("seance-du-jour").performScrollTo().performClick()
        awaitTag("seance-medaille")
        compose.onNodeWithTag("seance-medaille").performClick()
        awaitTag("medailles-ecran")
        compose.onNodeWithTag("medaille-365").performScrollTo().assertExists()
    }
}
