package com.chesslab.play

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** L'écriture et la relecture des réglages d'une partie, qui servent aussi à la partie en cours (retour de Todd). */
class PlaySettingsStoreTest {

    private val noAids = PlayGameSettings(
        opponentId = null, level = 1500.0, hintsEnabled = false, showEvalBar = false,
        blunderAlertEnabled = false, engineResigns = false, bookEnabled = false,
        timeControlId = "custom", customMinutes = 7, customIncrementSeconds = 3,
        blindfold = BlindfoldLevel.entries.last(), blindfoldVoice = true, voiceMoves = true,
    )

    @Test fun toutFaitLAllerRetour() {
        val back = PlaySettingsStore.decode(JSONObject(PlaySettingsStore.encode(noAids).toString()), PlayGameSettings())
        assertEquals(noAids, back)
    }

    @Test fun unChampAbsentPrendCeluiDuRepliPasLaValeurDUsine() {
        // La forme d'une sauvegarde d'avant le 19/12/2026 : l'aveugle et la voix seulement.
        val old = JSONObject().put("blindfold", "off").put("blindfoldVoice", false).put("voiceMoves", false)
        val back = PlaySettingsStore.decode(old, noAids)
        assertFalse(back.hintsEnabled)
        assertFalse(back.showEvalBar)
        assertFalse(back.blunderAlertEnabled)
        assertEquals("la clé présente l'emporte sur le repli", BlindfoldLevel.off, back.blindfold)
        assertFalse(back.voiceMoves)
    }

    @Test fun sansRienOnRetrouveLeRepli() {
        val back = PlaySettingsStore.decode(JSONObject(), noAids.copy(hintsEnabled = true))
        assertTrue(back.hintsEnabled)
        assertEquals(noAids.blindfold, back.blindfold)
        assertEquals(7, back.customMinutes)
    }
}
