package com.chesslab

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.chesslab.ui.MoveNarration
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith

/**
 * La verbalisation d'un coup, telle qu'un lecteur d'écran l'entendra. Elle
 * vit ici et non sur la JVM parce qu'elle lit de vraies ressources : c'est
 * précisément ce qu'on veut vérifier — que rien n'est écrit en dur.
 */
@RunWith(AndroidJUnit4::class)
class MoveNarrationTest {

    private val context = InstrumentationRegistry.getInstrumentation().targetContext
        .createConfigurationContext(
            android.content.res.Configuration(
                InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
            ).apply { setLocale(java.util.Locale.FRENCH) }
        )

    private fun say(san: String) = MoveNarration.describe(context, san)

    @Test fun unPionSeDitPion() {
        assertEquals("pion en e 4", say("e4"))
    }

    @Test fun unePieceSeNommeEtLaCaseSEpelle() {
        assertEquals("cavalier en f 3", say("Nf3"))
    }

    @Test fun unePriseSeDit() {
        assertEquals("fou prend en f 7, échec", say("Bxf7+"))
    }

    @Test fun laColonneDuPionSeDitDansUnePrise() {
        // 22/11/2026 : « pion e prend en d 5 », comme « tour h prend en e 1 » (retour de Nils).
        assertEquals("pion e prend en d 5", say("exd5"))
        assertEquals("pion b prend en a 8, promotion en dame, échec", say("bxa8=Q+"))
        assertEquals("pion en e 4", say("e4"))
    }

    @Test fun lesRoquesOntLeurNom() {
        assertEquals("petit roque", say("O-O"))
        assertEquals("grand roque", say("O-O-O"))
    }

    @Test fun laPromotionSAnnonce() {
        assertEquals("pion en e 8, promotion en dame", say("e8=Q"))
    }

    @Test fun leMatSeDitEnDernier() {
        assertEquals("dame prend en f 7, échec et mat", say("Qxf7#"))
    }

    @Test fun lAnnonceDitQuiJoue() {
        assertEquals(
            "Blancs : pion en e 4",
            MoveNarration.announcement(context, "Blancs", "e4"),
        )
    }

    @Test fun laCaseDeDepartSeDitQuandDeuxPiecesPouvaientYAller() {
        // Retour de Nils (21/11/2026) : « tour en e 1 » ne dit pas laquelle des deux tours a bougé.
        assertEquals("tour h en e 1", say("Rhe1"))
        assertEquals("cavalier b en d 7", say("Nbd7"))
        assertEquals("tour 1 en a 3", say("R1a3"))
        assertEquals("tour h prend en e 1, échec", say("Rhxe1+"))
        assertEquals("dame h 4 en e 1", say("Qh4e1"))
    }
}
