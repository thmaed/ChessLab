package com.chesslab

import android.app.Application
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.settings.PieceNotation
import com.chesslab.settings.SettingsStore
import org.junit.After
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * Réglages › Notation des coups : chaque tuile porte son exemple, et celui d'« Automatique » est l'exemple de la
 * notation que donnerait « Automatique » — celle de la langue de l'app — même quand une AUTRE notation est choisie.
 *
 * Vu sur le Galaxy le 26/12/2026 : en français, « Allemande » choisie, la tuile « Automatique » affichait
 * « Sf3, Dxd5, O-O » (l'exemple du choix en cours) au lieu de « Cf3, Dxd5, O-O ». Propre à Android : iOS n'a
 * qu'UNE ligne d'exemple sous les pastilles, celle de la notation en vigueur.
 */
@RunWith(AndroidJUnit4::class)
class NotationTilesTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private val app get() = InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application

    /** Part d'« Automatique », quel que soit le réglage laissé sur l'appareil. */
    @Before fun automatique() {
        SettingsStore.setPieceNotation(app, null)
        compose.waitUntil(10_000) { SettingsStore.state.value.pieceNotationAuto }
    }

    @After fun reglageRestaure() {
        SettingsStore.setPieceNotation(app, null)
    }

    @Test fun laTuileAutomatiqueGardeLExempleDeLaLangue() {
        compose.onNodeWithTag("reglages").performClick()
        compose.onNodeWithTag("notation-auto").performScrollTo().assertTextContains("Cf3, Dxd5, O-O")

        compose.onNodeWithTag("notation-german").performScrollTo().performClick()
        compose.waitUntil(10_000) {
            SettingsStore.state.value.let { !it.pieceNotationAuto && it.pieceNotation == PieceNotation.german }
        }
        compose.onNodeWithTag("notation-german").assertTextContains("Sf3, Dxd5, O-O")
        // L'app est en français : « Automatique » donnerait toujours la notation française.
        compose.onNodeWithTag("notation-auto").performScrollTo().assertTextContains("Cf3, Dxd5, O-O")
    }
}
