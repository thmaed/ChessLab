package com.chesslab

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.analysis.importPgnText
import com.chesslab.library.LibraryDatabase
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

/** Réimporter une partie déjà rangée ne la double pas, même par des imports simultanés (02/12/2026). Pendant d'iOS (`GameLibraryImportTests`). */
@RunWith(AndroidJUnit4::class)
class ImportDuplicatesTest {

    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val game = "[Event \"Live Chess\"]\n[Site \"Chess.com\"]\n[White \"DoublonTest\"]\n[Black \"Rival\"]\n[Result \"1-0\"]\n\n" +
        "1. e4 {[%clk 0:03:00]} 1... e5 {[%clk 0:03:00]} 2. Nf3 {[%clk 0:02:58]} 2... Nc6 {[%clk 0:02:57]} 1-0"

    private fun cleanup() = runBlocking {
        val dao = LibraryDatabase.get(context).games()
        dao.deleteAll(dao.allOnce().filter { it.white == "DoublonTest" }.map { it.id })
    }

    @Test fun reimporterNeDoublePas() = runBlocking {
        cleanup()
        val dao = LibraryDatabase.get(context).games()
        try {
            val first = importPgnText(game, dao)!!
            val second = importPgnText(game + "\n\n\n" + game, dao)!!
            assertEquals(1, first.added)
            assertEquals(0, second.added)
            assertEquals(2, second.duplicates)
        } finally { cleanup() }
    }

    @Test fun desImportsSimultanesNeRangentQuUneFois() = runBlocking {
        cleanup()
        val dao = LibraryDatabase.get(context).games()
        try {
            val outcomes = (1..4).map { async(Dispatchers.IO) { importPgnText(game, dao)!! } }.awaitAll()
            assertEquals(1, outcomes.sumOf { it.added })
            assertEquals(3, outcomes.sumOf { it.duplicates })
            assertEquals(1, dao.allOnce().count { it.white == "DoublonTest" })
        } finally { cleanup() }
    }
}
