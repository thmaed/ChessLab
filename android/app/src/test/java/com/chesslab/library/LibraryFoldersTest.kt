package com.chesslab.library

import com.chesslab.analysis.OnlineOutcome
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** Les dossiers de la bibliothèque (02/12/2026) : source, compte, adversaire. Pendant de `LibraryFoldersTests` (iOS). */
class LibraryFoldersTest {
    private fun entry(mode: String = "imported", tags: List<String> = emptyList(), white: String? = null, black: String? = null, result: String? = null, day: Long = 0) =
        LibraryEntry(mode, tags, result, white, black, 1_790_000_000_000L + day * 86_400_000L)

    private val sample = listOf(
        entry(tags = listOf("Chess.com", "@madfly7"), white = "madfly7", black = "A", result = "1-0", day = 1),
        entry(tags = listOf("Chess.com", "@madfly7"), white = "B", black = "madfly7", result = "1-0", day = 2),
        entry(tags = listOf("Chess.com", "@friend"), white = "friend", black = "C", result = "1/2-1/2", day = 3),
        entry(tags = listOf("Chess.com"), white = "X", black = "Y", day = 4),
        entry(tags = listOf("Lichess", "@thierry"), white = "thierry", black = "Z", result = "0-1", day = 5),
        entry("engine", white = "Vous", black = "Maia", result = "0-1"),
        entry("twoPlayer", white = "a", black = "b"),
        entry(tags = listOf("à revoir"), white = "Club", black = "Club2"),
    )

    @Test fun `la racine ne liste que les dossiers qui contiennent des parties`() {
        val roots = LibraryFolders.roots(sample)
        assertEquals(
            listOf(LibraryScope.Source(GameSource.ChessCom), LibraryScope.Source(GameSource.Lichess), LibraryScope.Mode("engine"), LibraryScope.Mode("twoPlayer"), LibraryScope.Files),
            roots.map { it.scope },
        )
        assertEquals(4, roots[0].count)
        assertEquals(listOf<LibraryScope>(LibraryScope.Source(GameSource.ChessCom)), LibraryFolders.roots(sample.take(1)).map { it.scope })
        assertTrue(LibraryFolders.roots(emptyList()).isEmpty())
    }

    @Test fun `un dossier contient exactement ses parties`() {
        assertEquals(4, sample.count(LibraryScope.Source(GameSource.ChessCom)::contains))
        assertEquals("le nom du compte ne tient pas compte de la casse", 2, sample.count(LibraryScope.Account(GameSource.ChessCom, "MADFLY7")::contains))
        assertEquals("un fichier sans site : les parties de Lichess et Chess.com n'y sont pas", 1, sample.count(LibraryScope.Files::contains))
        assertEquals(1, sample.count(LibraryScope.Mode("engine")::contains))
        assertEquals(sample.size, sample.count(LibraryScope.All::contains))
    }

    @Test fun `les comptes se rangent et portent leur jauge`() {
        val (folders, orphans) = LibraryFolders.accounts(sample, GameSource.ChessCom)
        assertEquals(listOf<LibraryScope>(LibraryScope.Account(GameSource.ChessCom, "madfly7"), LibraryScope.Account(GameSource.ChessCom, "friend")), folders.map { it.scope })
        assertEquals("la partie sans compte connu est comptée à part", 1, orphans)
        val madfly = folders[0]
        assertEquals(2, madfly.count)
        assertEquals("madfly7 gagne avec les Blancs, perd avec les Noirs", Triple(1, 0, 1), Triple(madfly.wins, madfly.draws, madfly.losses))
    }

    @Test fun `le resultat se lit du compte et l'adversaire est l'autre joueur`() {
        val game = entry(white = "B", black = "madfly7", result = "1-0")
        assertEquals(OnlineOutcome.Loss, LibraryFolders.outcome(game, "madfly7"))
        assertNull(LibraryFolders.outcome(game, "Stranger"))
        assertEquals("B", LibraryFolders.opponent(game, "MadFly7"))
    }

    @Test fun `les etiquettes de compte et de source se cachent de l'edition`() {
        val (source, others) = GameSource.split(listOf("Chess.com", "@madfly7", "à revoir"))
        assertEquals(GameSource.ChessCom, source)
        assertEquals(listOf("à revoir"), others)
        assertEquals("madfly7", GameSource.account(listOf("Chess.com", "@madfly7")))
        assertEquals(listOf("Chess.com", "@madfly7"), GameSource.managedTags(listOf("Chess.com", "@madfly7", "à revoir")))
    }

    @Test fun `le compte vient de l'import ou d'un pseudo retenu`() {
        val pgn = "[Event \"Live Chess\"]\n[Site \"Chess.com\"]\n[White \"madfly7\"]\n[Black \"Rival\"]\n\n1. e4 e5"
        assertEquals(listOf("Chess.com", "@madfly7"), GameSource.autoTags(pgn, "MADFLY7"))
        assertEquals(listOf("Chess.com", "@madfly7"), GameSource.autoTags(pgn, null, listOf("Autre", "madfly7")))
        assertEquals(listOf("Chess.com"), GameSource.autoTags(pgn))
        assertTrue(GameSource.autoTags("[Event \"Club\"]\n\n1. d4 d5", "madfly7").isEmpty())
    }
}
