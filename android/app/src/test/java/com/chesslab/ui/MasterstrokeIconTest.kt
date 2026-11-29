package com.chesslab.ui

import androidx.compose.ui.graphics.vector.VectorPath
import org.junit.Assert.assertTrue
import org.junit.Test

/** L'icône de « Coup de maître » est un long tracé généré : il doit se lire en entier, sans repli silencieux. */
class MasterstrokeIconTest {
    @Test fun `le trace du cavalier laure se lit`() {
        val path = MasterstrokeIcon.root.iterator().next() as VectorPath
        assertTrue("des centaines de points attendus, ${path.pathData.size} lus", path.pathData.size > 500)
    }
}
