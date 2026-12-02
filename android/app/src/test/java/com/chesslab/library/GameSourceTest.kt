package com.chesslab.library

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** La source d'une partie importée, lue dans son PGN (02/12/2026). Pendant de `GameSourceTests` (iOS). */
class GameSourceTest {
    @Test fun `Lichess se reconnaît à son site`() {
        assertEquals(GameSource.Lichess, GameSource.of("[Event \"Rated Blitz game\"]\n[Site \"https://lichess.org/AAAAAAAA\"]\n[White \"a\"]\n\n1. e4 e5"))
    }

    @Test fun `Chess_com se reconnaît à son site ou à son lien`() {
        assertEquals(GameSource.ChessCom, GameSource.of("[Event \"Live Chess\"]\n[Site \"Chess.com\"]\n[White \"a\"]\n\n1. e4 e5"))
        assertEquals(GameSource.ChessCom, GameSource.of("[Event \"x\"]\n[Link \"https://www.chess.com/game/live/123\"]\n\n1. e4 e5"))
    }

    @Test fun `un fichier ou un collage n'a pas de source`() {
        assertNull(GameSource.of("[Event \"Club\"]\n[Site \"Paris\"]\n\n1. d4 d5"))
        assertNull(GameSource.of("1. e4 e5"))
    }

    @Test fun `la détection d'étiquette ignore la casse`() {
        assertTrue(GameSource.isTagged(listOf("chess.com", "à revoir")))
        assertFalse(GameSource.isTagged(listOf("à revoir")))
    }
}
