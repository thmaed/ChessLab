package com.chesslab

import android.view.WindowInsets
import androidx.compose.ui.platform.ViewRootForTest
import androidx.compose.ui.test.SemanticsNodeInteraction
import org.junit.Assert.assertTrue

/**
 * Le nœud est ENTIER à l'écran et au-dessus de la barre de navigation du système — tel que l'écran s'ouvre, sans
 * que l'utilisateur ait rien tiré ni fait défiler.
 *
 * Écrit pour les feuilles modales (31/12/2026) : ouvertes à mi-hauteur, plus courtes que leur contenu, elles
 * laissaient leur dernier bouton sous les trois boutons du système, où un toucher sort de l'app. Un clic par la
 * sémantique (`performClick`) ne voit rien de tout cela : il faut MESURER.
 */
fun SemanticsNodeInteraction.assertWhollyAboveSystemBar(what: String) {
    val node = fetchSemanticsNode()
    val visible = node.boundsInWindow
    assertTrue(
        "$what doit être entier à l'ouverture : ${visible.height} px visibles sur ${node.size.height}",
        visible.height >= node.size.height - 1f,
    )
    // La feuille vit dans SA fenêtre : c'est elle qui dit si elle passe sous la barre du système, et de combien.
    var root = node
    while (root.parent != null) root = root.parent!!
    val navigationBar = (node.root as? ViewRootForTest)?.view?.rootWindowInsets
        ?.getInsets(WindowInsets.Type.navigationBars())?.bottom ?: 0
    val limit = root.size.height - navigationBar
    assertTrue(
        "$what doit rester au-dessus de la barre du système : bas à ${visible.bottom} px, barre à partir de $limit px",
        visible.bottom <= limit + 1f,
    )
}
