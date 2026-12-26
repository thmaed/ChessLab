package com.chesslab

import android.app.Application
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.analysis.OnlineGameParser
import com.chesslab.analysis.OnlineImportPhase
import com.chesslab.analysis.OnlineImportScreen
import com.chesslab.analysis.OnlineImportViewModel
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** L'écran « Importer en ligne » (02/12/2026), sans réseau : formulaire, liste, cases à cocher. Pendant de `OnlineImportViewModelTests` (iOS). */
@RunWith(AndroidJUnit4::class)
class OnlineImportScreenTest {

    @get:Rule val compose = createComposeRule()

    private val pgn = """
        [Event "Rated Blitz game"]
        [Site "https://lichess.org/AAAAAAAA"]
        [UTCDate "2026.11.30"]
        [White "Mohammed77"]
        [Black "Rival"]
        [Result "1-0"]
        [TimeControl "300+3"]
        [Variant "Standard"]

        1. e4 c5 2. Nf3 d6 1-0

        [Event "Rated Bullet game"]
        [Site "https://lichess.org/BBBBBBBB"]
        [UTCDate "2026.12.01"]
        [White "Autre"]
        [Black "Mohammed77"]
        [Result "1-0"]
        [TimeControl "60+0"]
        [Variant "Standard"]

        1. d4 d5 2. c4 e6 1-0
    """.trimIndent()

    private fun model(): OnlineImportViewModel {
        // Le pseudo retenu d'un essai précédent ne doit pas préremplir celui-ci.
        InstrumentationRegistry.getInstrumentation().targetContext
            .getSharedPreferences("online_import", android.content.Context.MODE_PRIVATE).edit().clear().commit()
        lateinit var model: OnlineImportViewModel
        InstrumentationRegistry.getInstrumentation().runOnMainSync {
            model = OnlineImportViewModel(InstrumentationRegistry.getInstrumentation().targetContext.applicationContext as Application)
        }
        return model
    }

    @Test fun leFormulaireDitQuiEstContacteEtRefuseUnPseudoInvalide() {
        val model = model()
        compose.setContent { OnlineImportScreen(onOpenLibrary = {}, onAnalyze = {}, model = model) }
        compose.onNodeWithTag("en-ligne-pseudo").assertIsDisplayed()
        compose.onNodeWithTag("en-ligne-chercher").assertIsDisplayed()
        // Les deux sites se choisissent d'un toucher ; le pseudo suit le site.
        compose.onNodeWithTag("en-ligne-chesscom").performClick()
        compose.onNodeWithTag("en-ligne-pseudo").performTextInput("ab")
        compose.waitForIdle()
        assertTrue("« ab » est trop court pour Chess.com", !model.canSearch)
        compose.onNodeWithTag("en-ligne-lichess").performClick()
        compose.waitForIdle()
        assertEquals("", model.username)
    }

    @Test fun laListeSeCocheEtSeFiltre() {
        val model = model()
        val games = OnlineGameParser.games(pgn, "Mohammed77")
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.username = "Mohammed77"; model.receive(games, emptySet()) }
        compose.setContent { OnlineImportScreen(onOpenLibrary = {}, onAnalyze = {}, model = model) }
        assertEquals(OnlineImportPhase.List, model.phase)
        compose.onAllNodesWithTag("en-ligne-partie").assertCountEquals(2)
        assertEquals(2, model.selectedCount)
        // Un toucher décoche une partie ; « tout » recoche.
        compose.onAllNodesWithTag("en-ligne-partie")[0].performClick()
        compose.waitForIdle()
        assertEquals(1, model.selectedCount)
        compose.onNodeWithTag("en-ligne-tout").performClick()
        compose.waitForIdle()
        assertEquals(2, model.selectedCount)
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.setSpeed(com.chesslab.analysis.OnlineSpeed.Blitz) }
        compose.waitForIdle()
        compose.onAllNodesWithTag("en-ligne-partie").assertCountEquals(1)
        assertEquals(1, model.selectedCount)
    }

    @Test fun unePartieDejaRangeeNeSeCochePas() {
        val model = model()
        val games = OnlineGameParser.games(pgn, "Mohammed77")
        val known = com.chesslab.library.GameSignature.of(com.chesslab.analysis.PgnSanitizer.sanitize(games[0].pgn))!!
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.username = "Mohammed77"; model.receive(games, setOf(known)) }
        assertEquals(setOf(games[0].id), model.known)
        assertTrue("des parties déjà rangées : masquées d'emblée", model.hideKnown)
        assertEquals(listOf(games[1].id), model.visible.map { it.id })
        assertEquals(1, model.selectedCount)
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.toggle(games[0]) }
        assertEquals(1, model.selectedCount)
    }

    @Test fun laListeSeRangeParMoisEtUnEnTeteCocheToutLeMois() {
        val model = model()
        val games = OnlineGameParser.games(pgn, "Mohammed77") // 30 nov. et 1er déc.
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.username = "Mohammed77"; model.receive(games, emptySet()) }
        compose.setContent { OnlineImportScreen(onOpenLibrary = {}, onAnalyze = {}, model = model) }
        compose.onAllNodesWithTag("en-ligne-mois").assertCountEquals(2)
        assertEquals(2, model.visibleGroups.size)
        assertEquals(2, model.selectedCount)
        // Un toucher sur le premier en-tête (décembre) décoche son mois ; un second le recoche.
        compose.onAllNodesWithTag("en-ligne-mois")[0].performClick()
        compose.waitForIdle()
        assertEquals(1, model.selectedCount)
        compose.onAllNodesWithTag("en-ligne-mois")[0].performClick()
        compose.waitForIdle()
        assertEquals(2, model.selectedCount)
    }

    @Test fun leFiltreDeDatesDeLaListeGardeLesBonsJours() {
        val model = model()
        val games = OnlineGameParser.games(pgn, "Mohammed77")
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.username = "Mohammed77"; model.receive(games, emptySet()) }
        compose.setContent { OnlineImportScreen(onOpenLibrary = {}, onAnalyze = {}, model = model) }
        val dec1 = games.first { it.id.contains("BBBBBBBB") }.dateMs!!
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.setDates(dec1, dec1) }
        compose.waitForIdle()
        compose.onAllNodesWithTag("en-ligne-partie").assertCountEquals(1)
        assertEquals(1, model.selectedCount)
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.setDates(null, null) }
        compose.waitForIdle()
        compose.onAllNodesWithTag("en-ligne-partie").assertCountEquals(2)
    }

    @Test fun lesDatesPreciseApparaissentDansLesCriteres() {
        val model = model()
        compose.setContent { OnlineImportScreen(onOpenLibrary = {}, onAnalyze = {}, model = model) }
        compose.onAllNodesWithTag("en-ligne-date-du").assertCountEquals(0)
        compose.onNodeWithTag("en-ligne-dates-precises").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals(com.chesslab.analysis.OnlinePeriod.Custom, model.query.period)
        compose.onNodeWithTag("en-ligne-date-du").assertIsDisplayed()
        compose.onNodeWithTag("en-ligne-date-au").assertIsDisplayed()
    }

    @Test fun leRetourRevientAuxCriteresSansQuitterLEcran() {
        val model = model()
        val games = OnlineGameParser.games(pgn, "Mohammed77")
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.username = "Mohammed77"; model.receive(games, emptySet()) }
        compose.setContent { OnlineImportScreen(onOpenLibrary = {}, onAnalyze = {}, model = model) }
        assertEquals(OnlineImportPhase.List, model.phase)
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.stepBack() }
        compose.waitForIdle()
        assertEquals(OnlineImportPhase.Form, model.phase)
        compose.onNodeWithTag("en-ligne-chercher").assertIsDisplayed()
        // Le site et le pseudo sont restés.
        assertEquals("Mohammed77", model.username)
    }

    @Test fun uneRechercheSAnnuleDepuisLeChargement() {
        val model = model()
        InstrumentationRegistry.getInstrumentation().runOnMainSync { model.showForTest(OnlineImportPhase.Loading) }
        compose.setContent { OnlineImportScreen(onOpenLibrary = {}, onAnalyze = {}, model = model) }
        compose.onNodeWithTag("en-ligne-annuler").assertIsDisplayed()
        compose.onNodeWithTag("en-ligne-annuler").performClick()
        compose.waitForIdle()
        assertEquals(OnlineImportPhase.Form, model.phase)
    }
}
