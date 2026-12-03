package com.chesslab.ui

import org.junit.Assert.assertEquals
import org.junit.Test

/** Les tailles des tuiles selon la place (01/12/2026) : les mêmes cinq zones que `HomeTileMetricsTests` (iOS). */
class HomeTileMetricsTest {
    @Test fun `un telephone, tuiles de 148 et Plus sur deux rangees de trois`() {
        assertEquals(HomeTileMetrics(148f, 92f, 82f, 3), HomeTileMetrics.make(402f, 780f))
    }

    @Test fun `l'ecran exterieur d'un pliant, tout doit tenir`() {
        val m = HomeTileMetrics.make(466f, 620f)
        assertEquals(118f, m.tileHeight); assertEquals(84f, m.filmWidth); assertEquals(60f, m.miniHeight); assertEquals(3, m.plusColumns)
    }

    @Test fun `une zone etroite et haute`() {
        val m = HomeTileMetrics.make(399f, 951f)
        assertEquals(186f, m.tileHeight); assertEquals(88f, m.miniHeight); assertEquals(3, m.plusColumns)
    }

    @Test fun `une zone large et courte, Plus sur une rangee de six`() {
        val m = HomeTileMetrics.make(631f, 640f)
        assertEquals(6, m.plusColumns); assertEquals(124f, m.tileHeight); assertEquals(112f, m.filmWidth); assertEquals(68f, m.miniHeight)
    }

    @Test fun `une tablette en paysage, grandes tuiles`() {
        val m = HomeTileMetrics.make(874f, 834f)
        assertEquals(196f, m.tileHeight); assertEquals(128f, m.filmWidth); assertEquals(100f, m.miniHeight); assertEquals(6, m.plusColumns)
    }

    @Test fun `une zone encore inconnue donne les mesures de base`() {
        assertEquals(HomeTileMetrics(), HomeTileMetrics.make(0f, 0f))
    }
}
