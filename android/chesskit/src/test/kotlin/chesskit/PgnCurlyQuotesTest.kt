package chesskit

import kotlin.test.Test
import kotlin.test.assertEquals

/**
 * Des guillemets typographiques DANS une valeur de balise (retour d'Andrei, 13/12/2026) : un adversaire s'appelle
 * « Maia “Neutral” » en anglais, et toute partie jouée contre un personnage devenait illisible — le « ” » du surnom
 * était pris pour la fin de la valeur. Pendant de `PGNCurlyQuotesTests` (iOS).
 */
class PgnCurlyQuotesTest {

    private fun pgn(black: String) = "[Event \"Against the computer\"]\n[White \"You\"]\n[Black \"$black\"]\n[Result \"1-0\"]\n\n1. e4 e5 2. Nf3 Nc6 1-0"

    @Test fun unSurnomEntreGuillemetsTypographiquesResteDansLeNom() {
        val game = PgnParser.parse(pgn("Maia “Neutral”"))
        assertEquals("Maia “Neutral”", game.tags.black)
        assertEquals("1-0", game.tags.result)
        assertEquals(4, game.moves.indices.count())
    }

    /** Un PGN copié d'un traitement de texte délimite ses valeurs par “ ” : il se lit toujours. */
    @Test fun desDelimiteursTypographiquesRestentAcceptes() {
        val game = PgnParser.parse("[White “Ana”]\n[Black “Bo”]\n\n1. d4 d5")
        assertEquals("Ana", game.tags.white)
        assertEquals("Bo", game.tags.black)
    }
}
