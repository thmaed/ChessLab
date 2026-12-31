package com.chesslab

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Settings
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.click
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.chesslab.ui.CircleIconButton
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Un PETIT bouton de l'app (un rond de 30 dp) répond-il au doigt autour de son dessin ?
 *
 * Côté iOS, le relevé du 31/12/2026 (`TapTargetAuditUITests`) a trouvé une vingtaine de boutons qui ne répondaient
 * que sur leur dessin, et chacun a reçu une zone de toucher de 44 points (`tapTargetInset` / `tapTargetOutset`).
 * Côté Android, Compose étend DE LUI-MÊME la zone de toucher d'un `clickable` plus petit que 48 dp : aucun de ces
 * boutons n'a donc besoin d'être repris un par un. Ce test en est la preuve, sur le composant de l'app et sur le
 * téléphone : un toucher 7 dp À CÔTÉ du rond l'active, un toucher 14 dp à côté ne l'active pas.
 *
 * Écart mineur assumé : iOS agrandit bouton par bouton, Android s'en remet à cette règle du système.
 */
@RunWith(AndroidJUnit4::class)
class SmallTargetTouchBoundsTest {

    @get:Rule val compose = createComposeRule()

    @Test fun unRondDe30DpRepondJusquA48Dp() {
        var clicks = 0
        compose.setContent {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CircleIconButton(Icons.Default.Settings, "petit", null, "petit", size = 30.dp) { clicks++ }
            }
        }
        compose.waitForIdle()

        val node = compose.onNodeWithTag("petit").fetchSemanticsNode()
        val (drawn, wanted) = with(compose.density) { 30.dp.toPx() to 48.dp.toPx() }
        assertEquals("le rond dessiné fait 30 dp", drawn, node.boundsInRoot.width, 1.5f)
        assertTrue(
            "la zone de toucher fait ${node.touchBoundsInRoot.width} px, attendu au moins $wanted",
            node.touchBoundsInRoot.width >= wanted - 1 && node.touchBoundsInRoot.height >= wanted - 1,
        )

        // 7 dp à gauche du rond : hors du dessin, dans la zone de 48 dp (elle déborde de 9 dp de chaque côté).
        compose.onNodeWithTag("petit").performTouchInput { click(Offset(-7.dp.toPx(), height / 2f)) }
        compose.waitForIdle()
        assertEquals("un toucher 7 dp à côté du rond l'active", 1, clicks)

        // 14 dp à gauche : hors de la zone.
        compose.onNodeWithTag("petit").performTouchInput { click(Offset(-14.dp.toPx(), height / 2f)) }
        compose.waitForIdle()
        assertEquals("un toucher 14 dp à côté ne l'active pas", 1, clicks)
    }
}
