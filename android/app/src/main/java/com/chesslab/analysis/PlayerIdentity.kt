package com.chesslab.analysis

import android.content.Context
import chesskit.Piece

/**
 * Qui êtes-vous dans une partie IMPORTÉE ? (01/12/2026, demande d'un utilisateur : des exercices tirés de ses erreurs
 * aussi pour les parties venues de Chess.com ou Lichess.) Pour une partie contre l'ordinateur, l'app le sait ; pour un
 * PGN importé, elle ne le sait pas — elle le demande une fois, ou le reconnaît à votre pseudo.
 *
 * Rien ne quitte l'appareil : pseudos et choix vivent dans des préférences locales. Pendant de `PlayerIdentity.swift`.
 */
object PlayerIdentity {
    /** Votre réponse pour UNE partie. */
    enum class Choice(val raw: String) {
        White("w"), Black("b"), Neither("-");

        companion object {
            fun of(raw: String?): Choice? = entries.firstOrNull { it.raw == raw }
        }
    }

    private const val PREFS = "player_identity"
    private const val NAMES = "names"
    private const val CHOICES = "choices"
    private const val RETAINED = 400

    fun normalized(name: String?): String = (name ?: "").trim().lowercase()

    /** Le camp d'après les pseudos retenus : celui dont le nom correspond — jamais si les deux ou aucun. */
    fun color(white: String?, black: String?, knownNames: List<String>): Piece.Color? {
        val known = knownNames.map(::normalized).filter { it.isNotEmpty() }.toSet()
        val isWhite = normalized(white) in known
        val isBlack = normalized(black) in known
        if (isWhite == isBlack) return null
        return if (isWhite) Piece.Color.white else Piece.Color.black
    }

    /** Le camp de l'utilisateur dans une partie importée : sa réponse, sinon son pseudo, sinon on ne sait pas. */
    fun userColor(choice: Choice?, white: String?, black: String?, knownNames: List<String>): Piece.Color? =
        when (choice) {
            Choice.White -> Piece.Color.white
            Choice.Black -> Piece.Color.black
            Choice.Neither -> null
            null -> color(white, black, knownNames)
        }

    // ---- Les préférences locales

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun names(context: Context): List<String> =
        prefs(context).getString(NAMES, "")!!.split("\n").filter { it.isNotEmpty() }

    fun addName(context: Context, name: String) {
        val trimmed = name.trim()
        val current = names(context)
        if (trimmed.isEmpty() || current.any { normalized(it) == normalized(trimmed) }) return
        prefs(context).edit().putString(NAMES, (current + trimmed).joinToString("\n")).apply()
    }

    fun removeName(context: Context, name: String) {
        val kept = names(context).filter { normalized(it) != normalized(name) }
        prefs(context).edit().putString(NAMES, kept.joinToString("\n")).apply()
    }

    private fun choices(context: Context): LinkedHashMap<String, String> {
        val map = LinkedHashMap<String, String>()
        prefs(context).getString(CHOICES, "")!!.split("\n").forEach { line ->
            val cut = line.lastIndexOf('\t')
            if (cut > 0) map[line.substring(0, cut)] = line.substring(cut + 1)
        }
        return map
    }

    fun choice(context: Context, key: String): Choice? = Choice.of(choices(context)[key])

    fun remember(context: Context, choice: Choice, key: String) {
        val all = choices(context)
        all.remove(key)
        all[key] = choice.raw
        // Au-delà, les plus anciens s'oublient (la question serait reposée une fois).
        val kept = all.entries.toList().takeLast(RETAINED)
        prefs(context).edit().putString(CHOICES, kept.joinToString("\n") { "${it.key}\t${it.value}" }).apply()
    }

    fun userColor(context: Context, key: String, white: String?, black: String?): Piece.Color? =
        userColor(choice(context, key), white, black, names(context))
}
