package com.chesslab.library

import com.chesslab.analysis.OnlineOutcome

/**
 * Les DOSSIERS de la bibliothèque (02/12/2026) : au lieu d'une liste unique, on entre par l'origine des parties — Chess.com,
 * Lichess, l'ordinateur, deux joueurs, les fichiers — puis, pour un site, par COMPTE (le pseudo avec lequel on a joué).
 * Rien n'est stocké : un dossier est un tri des parties d'après leurs étiquettes de source et de compte ([GameSource]).
 * Pure : testable sans base. Pendant de `LibraryFolders.swift`.
 */
sealed interface LibraryScope {
    data object All : LibraryScope
    /** [mode] : « engine » ou « twoPlayer » (la colonne `source` de la partie). */
    data class Mode(val mode: String) : LibraryScope
    /** Importées sans site connu : un fichier PGN, un collage, une base. */
    data object Files : LibraryScope
    /** Le hub d'un site : ses comptes (ou directement ses parties s'il n'y en a qu'un). */
    data class Source(val source: GameSource) : LibraryScope
    /** Toutes les parties d'un site, comptes confondus. */
    data class SourceGames(val source: GameSource) : LibraryScope
    data class Account(val source: GameSource, val name: String) : LibraryScope

    /** La partie appartient-elle à ce dossier ? */
    fun contains(entry: LibraryEntry): Boolean {
        val site = GameSource.split(entry.tags).first
        return when (this) {
            All -> true
            is Mode -> entry.mode == mode && site == null
            Files -> entry.mode == "imported" && site == null
            is Source -> site == source
            is SourceGames -> site == source
            is Account -> site == source && GameSource.account(entry.tags)?.lowercase() == name.lowercase()
        }
    }

    /** Un nom pour tri ; l'écran, lui, le localise. */
    val title: String
        get() = when (this) {
            All -> "Toutes les parties"
            is Mode -> if (mode == "engine") "Ordinateur" else "Deux joueurs"
            Files -> "Fichiers et collages"
            is Source -> source.tag
            is SourceGames -> source.tag
            is Account -> name
        }
}

/** Ce que la bibliothèque sait d'une partie pour la ranger : pas le PGN, rien de lourd. */
data class LibraryEntry(
    val mode: String,
    val tags: List<String>,
    val result: String?,
    val white: String?,
    val black: String?,
    val playedAt: Long?,
)

fun GameRecord.toEntry() = LibraryEntry(source, tagList, result, white, black, playedAt)

data class LibraryFolder(
    val scope: LibraryScope,
    val count: Int = 0,
    val lastPlayed: Long? = null,
    val wins: Int = 0,
    val draws: Int = 0,
    val losses: Int = 0,
)

object LibraryFolders {
    /** Le résultat vu du COMPTE : gagnée, nulle, perdue ; `null` si la partie est sans résultat ou si le compte n'y joue pas. */
    fun outcome(entry: LibraryEntry, account: String): OnlineOutcome? {
        val name = account.lowercase()
        val isWhite = entry.white?.lowercase() == name
        if (!isWhite && entry.black?.lowercase() != name) return null
        return when (entry.result) {
            "1-0" -> if (isWhite) OnlineOutcome.Win else OnlineOutcome.Loss
            "0-1" -> if (isWhite) OnlineOutcome.Loss else OnlineOutcome.Win
            "1/2-1/2" -> OnlineOutcome.Draw
            else -> null
        }
    }

    private fun summarise(scope: LibraryScope, entries: List<LibraryEntry>, account: String? = null): LibraryFolder {
        var wins = 0; var draws = 0; var losses = 0
        if (account != null) entries.forEach {
            when (outcome(it, account)) {
                OnlineOutcome.Win -> wins++
                OnlineOutcome.Draw -> draws++
                OnlineOutcome.Loss -> losses++
                null -> {}
            }
        }
        return LibraryFolder(scope, entries.size, entries.mapNotNull { it.playedAt }.maxOrNull(), wins, draws, losses)
    }

    /** Les dossiers de la racine : les sites d'abord (le plus fourni en tête), puis l'ordinateur, deux joueurs, les fichiers. */
    fun roots(entries: List<LibraryEntry>): List<LibraryFolder> {
        fun folder(scope: LibraryScope): LibraryFolder? =
            entries.filter(scope::contains).takeIf { it.isNotEmpty() }?.let { summarise(scope, it) }
        val sites = GameSource.entries.mapNotNull { folder(LibraryScope.Source(it)) }.sortedByDescending { it.count }
        val others = listOf(LibraryScope.Mode("engine"), LibraryScope.Mode("twoPlayer"), LibraryScope.Files).mapNotNull(::folder)
        return sites + others
    }

    /** Les comptes d'un site, le plus fourni d'abord ; [withoutAccount] compte les parties dont le compte est inconnu. */
    fun accounts(entries: List<LibraryEntry>, source: GameSource): Pair<List<LibraryFolder>, Int> {
        val mine = entries.filter { GameSource.split(it.tags).first == source }
        val groups = linkedMapOf<String, MutableList<LibraryEntry>>()
        val display = hashMapOf<String, String>()
        var orphans = 0
        for (entry in mine) {
            val name = GameSource.account(entry.tags)
            if (name == null) { orphans++; continue }
            groups.getOrPut(name.lowercase()) { mutableListOf() } += entry
            display[name.lowercase()] = name
        }
        val folders = groups.map { (key, inside) ->
            val name = display[key] ?: key
            summarise(LibraryScope.Account(source, name), inside, name)
        }.sortedWith(compareByDescending<LibraryFolder> { it.count }.thenBy { it.scope.title })
        return folders to orphans
    }

    /** L'adversaire d'une partie vue du compte : l'autre joueur. */
    fun opponent(entry: LibraryEntry, account: String): String? {
        val name = account.lowercase()
        return when {
            entry.white?.lowercase() == name -> entry.black
            entry.black?.lowercase() == name -> entry.white
            else -> null
        }
    }
}
