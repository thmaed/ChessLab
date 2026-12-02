package com.chesslab.analysis

import chesskit.Piece
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/** Qui êtes-vous dans une partie importée ? Pendant de `PlayerIdentityTests` (iOS) — la partie pure. */
class PlayerIdentityTest {

    @Test fun `le pseudo retenu dit le camp, sans tenir compte de la casse ni des espaces`() {
        assertEquals(Piece.Color.white, PlayerIdentity.color("Mohammed77", "DrNykterstein", listOf("mohammed77 ")))
        assertEquals(Piece.Color.black, PlayerIdentity.color("Budanov", " MOHAMMED77", listOf("Mohammed77")))
    }

    @Test fun `les deux camps ou aucun - on ne sait pas`() {
        assertNull(PlayerIdentity.color("Moi", "Moi", listOf("Moi")))
        assertNull(PlayerIdentity.color("A", "B", listOf("C")))
        assertNull(PlayerIdentity.color(null, null, listOf("C")))
        assertNull(PlayerIdentity.color("", "", listOf("")))
    }

    @Test fun `sa reponse prime sur le pseudo - ce n'est pas moi ferme la question sans camp`() {
        val names = listOf("Moi")
        assertEquals(Piece.Color.white, PlayerIdentity.userColor(null, "Moi", "Autre", names))
        assertEquals(Piece.Color.black, PlayerIdentity.userColor(PlayerIdentity.Choice.Black, "Moi", "Autre", names))
        assertNull(PlayerIdentity.userColor(PlayerIdentity.Choice.Neither, "Moi", "Autre", names))
        assertEquals(PlayerIdentity.Choice.Neither, PlayerIdentity.Choice.of("-"))
        assertNull(PlayerIdentity.Choice.of("x"))
    }
}
