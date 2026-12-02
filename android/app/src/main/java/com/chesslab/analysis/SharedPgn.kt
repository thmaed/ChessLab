package com.chesslab.analysis

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.IntentCompat
import com.chesslab.library.LibraryDatabase
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Une PARTIE (PGN) qu'une autre app envoie à ChessLab (01/12/2026, demande d'un utilisateur : partager une partie de
 * Lichess ou de Chess.com sans copier-coller) : « Partager › ChessLab » avec du texte, ou l'ouverture d'un fichier
 * .pgn. Pendant de `SharedPGNInbox` (iOS), qui passe par la boîte aux lettres de l'extension de partage.
 *
 * Rien ne sort de l'appareil : l'app d'origine accorde un droit de lecture, le texte est lu tout de suite.
 */
data class SharedPgn(val text: String?, val uri: Uri?) {

    /** Le texte de la partie : celui reçu, ou le contenu du fichier. `null` s'il est illisible ou vide. */
    suspend fun read(context: Context): String? {
        text?.takeIf { it.isNotBlank() }?.let { return it }
        val source = uri ?: return null
        return withContext(Dispatchers.IO) {
            runCatching { context.contentResolver.openInputStream(source)?.bufferedReader()?.use { it.readText() } }
                .getOrNull()?.takeIf { it.isNotBlank() }
        }
    }

    companion object {
        const val PGN_MIME = "application/x-chess-pgn"

        /** Le partage porté par l'intent, ou `null` (lancement ordinaire, image partagée…). */
        fun from(intent: Intent?): SharedPgn? {
            intent ?: return null
            return when (intent.action) {
                Intent.ACTION_SEND -> {
                    val type = intent.type ?: return null
                    if (type.startsWith("image/")) return null
                    val text = intent.getStringExtra(Intent.EXTRA_TEXT)
                    val stream = IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
                    if (text == null && stream == null) null else SharedPgn(text, stream)
                }
                Intent.ACTION_VIEW -> intent.data?.let { SharedPgn(null, it) }
                else -> null
            }
        }

        /** Les parties du texte (une ou plusieurs), déjà nettoyées ; vide si rien n'est lisible comme une partie. */
        fun games(text: String): List<String> = PgnSanitizer.cleanGames(text).filter { pgn ->
            runCatching { chesskit.PgnParser.parse(pgn) }.getOrNull()
                ?.let { parsed -> parsed.moves.indices.any { it.variation == chesskit.MoveTree.Index.MAIN_VARIATION } } == true
        }

        /** Range TOUT le texte dans la bibliothèque (les doublons sont écartés), en fond. */
        suspend fun store(context: Context, text: String) {
            runCatching { importPgnText(text, LibraryDatabase.get(context).games()) }
        }
    }
}
