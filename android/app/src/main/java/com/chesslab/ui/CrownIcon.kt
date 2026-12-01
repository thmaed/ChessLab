package com.chesslab.ui

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.unit.dp

/**
 * La couronne des Finales (01/12/2026) : pendant du symbole SF `crown.fill` d'iOS (tuile, séance du jour, visite
 * guidée, liste des cours de finales). Material n'a pas de couronne — Android montrait un trophée. Trois pointes
 * perlées, un bandeau ; teintée comme n'importe quelle icône (`Icon(tint = …)`).
 */
val CrownIcon: ImageVector by lazy {
    ImageVector.Builder(
        name = "Crown", defaultWidth = 24.dp, defaultHeight = 24.dp, viewportWidth = 24f, viewportHeight = 24f,
    ).addPath(pathData = addPathNodes(CROWN_PATH), fill = SolidColor(Color.Black)).build()
}

private const val CROWN_PATH =
    // Le corps : trois pointes, la plus haute au milieu.
    "M3.4,9.6 L7.6,13 L12,6.9 L16.4,13 L20.6,9.6 L18.9,17.4 L5.1,17.4 Z " +
        // Les trois perles au bout des pointes.
        "M1.8,8.2 a1.6,1.6 0 1,0 3.2,0 a1.6,1.6 0 1,0 -3.2,0 Z " +
        "M10.3,5.3 a1.7,1.7 0 1,0 3.4,0 a1.7,1.7 0 1,0 -3.4,0 Z " +
        "M19,8.2 a1.6,1.6 0 1,0 3.2,0 a1.6,1.6 0 1,0 -3.2,0 Z " +
        // Le bandeau.
        "M5.1,18.7 L18.9,18.7 L18.9,20.6 L5.1,20.6 Z"
