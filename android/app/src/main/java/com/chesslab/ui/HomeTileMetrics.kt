package com.chesslab.ui

/**
 * Les tailles des tuiles de l'accueil selon la PLACE de la zone d'accueil, pas selon l'appareil (01/12/2026). Pendant de
 * `HomeTileMetrics` (iOS, `HomeTileMetrics.swift`) : les mesures de la maquette validée. Les règles se superposent dans
 * l'ordre, la dernière qui s'applique l'emportant. Toutes les valeurs sont en dp.
 */
data class HomeTileMetrics(
    /** Hauteur d'une grande tuile (Ordinateur, Puzzles, Ouvertures, Analyser). */
    val tileHeight: Float = 148f,
    /** Largeur du petit film d'une grande tuile. */
    val filmWidth: Float = 92f,
    /** Hauteur d'une petite tuile de « Plus ». */
    val miniHeight: Float = 82f,
    /** Colonnes de « Plus » : trois, ou les six sur une rangée quand la place le permet. */
    val plusColumns: Int = 3,
) {
    companion object {
        /** Une zone plus basse que cela est « courte » : l'écran extérieur d'un pliant, un petit téléphone. */
        const val SHORT_HEIGHT = 700f

        fun make(width: Float, height: Float): HomeTileMetrics {
            var m = HomeTileMetrics()
            if (width <= 0f || height <= 0f) return m
            if (width >= 430f) m = m.copy(filmWidth = 108f)
            if (width >= 520f) m = m.copy(tileHeight = 172f, filmWidth = 128f)
            if (width >= 560f) m = m.copy(plusColumns = 6, miniHeight = 90f)
            // Une zone haute : on rend aux tuiles la place qu'on leur laisse.
            if (height >= 900f && width >= 380f) m = m.copy(tileHeight = 186f, miniHeight = 88f)
            if (height >= 780f && width >= 520f) m = m.copy(tileHeight = 196f, miniHeight = 100f)
            // Une zone courte : tout doit tenir sans défiler.
            if (height <= SHORT_HEIGHT) {
                m = m.copy(tileHeight = 118f, filmWidth = 84f, miniHeight = 60f)
                if (width >= 520f) m = m.copy(tileHeight = 124f, filmWidth = 112f, miniHeight = 68f)
            }
            return m
        }
    }
}
