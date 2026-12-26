package com.chesslab

import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.chesslab.library.GameRecord
import com.chesslab.library.LibraryDatabase
import kotlinx.coroutines.runBlocking
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/** « Parties récentes » sur l'accueil. Pendant de `recentGamesSection` (`HomeView.swift`). */
@RunWith(AndroidJUnit4::class)
class HomeRecentGamesTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    /** La section ne s'affiche que s'il y a au moins une partie rangée. */
    @Before fun rangeUnePartie() {
        runBlocking {
            LibraryDatabase.get(ApplicationProvider.getApplicationContext()).games().insert(
                GameRecord(
                    playedAt = System.currentTimeMillis(), white = "Vous", black = "Maia", result = "1-0",
                    source = "engine", moveCount = 4, pgn = "1. e4 e5 2. Nf3 Nc6", engineColor = "black",
                )
            )
        }
    }

    private fun awaitTag(tag: String) = compose.waitUntil(30_000) {
        compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty()
    }

    /** Jusqu'au 13/12/2026, « Voir tout » ouvrait l'échiquier d'analyse, avec la dernière position chargée. */
    @Test fun voirToutOuvreLaBibliotheque() {
        awaitTag("voir-tout")
        compose.onNodeWithTag("voir-tout").performScrollTo().performClick()
        awaitTag("dossier-toutes")
    }
}
