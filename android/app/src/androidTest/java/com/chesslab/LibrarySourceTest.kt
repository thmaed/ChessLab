package com.chesslab

import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.analysis.AnalysisLibraryScreen
import com.chesslab.library.GameRecord
import com.chesslab.library.GameSource
import com.chesslab.library.LibraryDatabase
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/** La bibliothèque s'organise par source d'import (02/12/2026) : étiquette posée, rattrapage, puce de filtre. Pendant d'iOS (`GameSourceTests`). */
@RunWith(AndroidJUnit4::class)
class LibrarySourceTest {

    @get:Rule val compose = createComposeRule()
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    private val chessCom = "[Event \"Live Chess\"]\n[Site \"Chess.com\"]\n[White \"SourceTestA\"]\n[Black \"Rival\"]\n\n1. e4 e5 2. Nf3 Nc6"
    private val lichess = "[Event \"Rated Blitz game\"]\n[Site \"https://lichess.org/ZZZZZZZZ\"]\n[White \"SourceTestB\"]\n[Black \"Rival\"]\n\n1. d4 d5 2. c4 e6"

    private fun insert(white: String, pgn: String) = runBlocking {
        LibraryDatabase.get(context).games().insert(
            GameRecord(playedAt = 1_700_000_000_000, white = white, black = "Rival", result = "1-0", source = "imported", moveCount = 4, pgn = pgn)
        )
    }

    private fun cleanup() = runBlocking {
        val dao = LibraryDatabase.get(context).games()
        dao.deleteAll(dao.allOnce().filter { it.white.startsWith("SourceTest") }.map { it.id })
    }

    @Test fun lesDossiersMontrentLeSiteEtLeCompteDesPartiesImportees() {
        cleanup()
        context.getSharedPreferences("library_source", android.content.Context.MODE_PRIVATE).edit().clear().commit()
        context.getSharedPreferences("player_identity", android.content.Context.MODE_PRIVATE).edit().clear().commit()
        // Deux parties du même compte : le titulaire se reconnaît à ce qu'il revient dans les deux.
        insert("SourceTestA", chessCom)
        insert("SourceTestA", chessCom.replace("1. e4 e5 2. Nf3 Nc6", "1. d4 d5 2. c4 e6").replace("[Black \"Rival\"]", "[Black \"Autre\"]"))
        try {
            var opened: com.chesslab.library.LibraryScope? = null
            compose.setContent { com.chesslab.analysis.LibraryHomeScreen(onOpenFolder = { opened = it }, onOpenOnlineImport = {}) }
            compose.waitUntil(15_000) { compose.onAllNodes(androidx.compose.ui.test.hasTestTag("dossier-Chess.com")).fetchSemanticsNodes().isNotEmpty() }
            val records = runBlocking { LibraryDatabase.get(context).games().allOnce() }.filter { it.white == "SourceTestA" }
            compose.waitUntil(10_000) {
                runBlocking { LibraryDatabase.get(context).games().allOnce() }.filter { it.white == "SourceTestA" }.all { GameSource.account(it.tagList) == "SourceTestA" }
            }
            assertEquals(2, records.size)
            compose.onNodeWithTag("dossier-Chess.com").performClick()
            compose.waitForIdle()
            assertEquals(com.chesslab.library.LibraryScope.Source(GameSource.ChessCom), opened)
        } finally {
            cleanup()
        }
    }

    @Test fun lesPartiesDejaImporteesRecoiventLeurSourceEtUnePuceFiltre() {
        cleanup()
        context.getSharedPreferences("library_source", android.content.Context.MODE_PRIVATE).edit().clear().commit()
        val a = insert("SourceTestA", chessCom)
        insert("SourceTestB", lichess)
        try {
            runBlocking { GameSource.backfill(context, LibraryDatabase.get(context).games()) }
            val records = runBlocking { LibraryDatabase.get(context).games().allOnce() }.filter { it.white.startsWith("SourceTest") }
            assertEquals(listOf("Chess.com"), records.first { it.white == "SourceTestA" }.tagList)
            assertEquals(listOf("Lichess"), records.first { it.white == "SourceTestB" }.tagList)
            assertTrue(a > 0)

            compose.setContent { AnalysisLibraryScreen(onOpen = {}) }
            compose.waitUntil(15_000) { compose.onAllNodes(androidx.compose.ui.test.hasTestTag("filtre-source")).fetchSemanticsNodes().isNotEmpty() }
            compose.onNodeWithTag("filtre-source").assertIsDisplayed().performClick()
            compose.onNodeWithTag("source-ChessCom").assertIsDisplayed().performClick()
            compose.waitForIdle()
            compose.onAllNodesWithText("SourceTestA", substring = true)[0].assertIsDisplayed()
            assertTrue("la partie Lichess est masquée", compose.onAllNodesWithText("SourceTestB", substring = true).fetchSemanticsNodes().isEmpty())
        } finally {
            cleanup()
        }
    }
}
