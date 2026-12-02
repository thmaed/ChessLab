package com.chesslab

import android.content.Intent
import android.net.Uri
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.analysis.SharedPgn
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File

/**
 * « Partager › ChessLab » pour une PARTIE (01/12/2026). Pendant de `SharedPGNInboxTests` (iOS, boîte aux lettres de
 * l'extension de partage) : un texte PGN ou un fichier .pgn ouvre l'analyse, tout le reste se refuse.
 */
@RunWith(AndroidJUnit4::class)
class SharedPgnTest {

    private val context = InstrumentationRegistry.getInstrumentation().targetContext
    private val game = "[Event \"Blitz\"]\n[White \"Moi\"]\n[Black \"Lui\"]\n\n1. e4 e5 2. Nf3 Nc6 1-0"

    private fun send(type: String?, text: String? = null, stream: Uri? = null) = Intent(Intent.ACTION_SEND).apply {
        this.type = type
        text?.let { putExtra(Intent.EXTRA_TEXT, it) }
        stream?.let { putExtra(Intent.EXTRA_STREAM, it) }
    }

    @Test fun unTextePartageSeLit() {
        val shared = SharedPgn.from(send("text/plain", text = game))
        assertNotNull(shared)
        assertEquals(game, runBlocking { shared!!.read(context) })
    }

    @Test fun unFichierPgnSeLit() {
        val file = File(context.cacheDir, "partie.pgn").apply { writeText(game) }
        val view = Intent(Intent.ACTION_VIEW).apply { data = Uri.fromFile(file) }
        assertEquals(game, runBlocking { SharedPgn.from(view)!!.read(context) })
        val sent = SharedPgn.from(send(SharedPgn.PGN_MIME, stream = Uri.fromFile(file)))
        assertEquals(game, runBlocking { sent!!.read(context) })
    }

    @Test fun toutLeResteSeRefuse() {
        assertNull("un lancement ordinaire", SharedPgn.from(Intent(Intent.ACTION_MAIN)))
        assertNull("aucun intent", SharedPgn.from(null))
        assertNull("une image : c'est le scanner", SharedPgn.from(send("image/png", stream = Uri.parse("content://media/1"))))
        assertNull("rien à lire", SharedPgn.from(send("text/plain")))
    }

    @Test fun seulesLesPartiesLisiblesSontRetenues() {
        assertEquals(1, SharedPgn.games(game).size)
        assertEquals(2, SharedPgn.games("$game\n\n[Event \"Autre\"]\n\n1. d4 d5 2. c4 e6 *").size)
        assertEquals(0, SharedPgn.games("Rendez-vous demain à 14 h").size)
        assertEquals(0, SharedPgn.games("https://lichess.org/abcdefgh").size)
    }
}
