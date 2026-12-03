import Testing
@testable import ChessLab

/// Les tailles des tuiles de l'accueil selon la place (01/12/2026) : les cinq zones de la maquette validée.
struct HomeTileMetricsTests {

    @Test("iPhone 17 Pro : la zone d'accueil, tuiles de 148, « Plus » sur deux rangées de trois")
    func iPhone() {
        let m = HomeTileMetrics.make(width: 402, height: 780)
        #expect(m == HomeTileMetrics(tileHeight: 148, filmWidth: 92, miniHeight: 82, plusColumns: 3))
    }

    @Test("Écran extérieur du Duo (466 pt de large, 678 de haut) : tout doit tenir, tuiles de 118")
    func duoClosed() {
        let m = HomeTileMetrics.make(width: 466, height: 620)
        #expect(m.tileHeight == 118)
        #expect(m.filmWidth == 84)
        #expect(m.miniHeight == 60)
        #expect(m.plusColumns == 3)
    }

    @Test("Duo ouvert en portrait, à côté de la barre latérale (399 × 951) : zone étroite et haute")
    func duoOpenPortrait() {
        let m = HomeTileMetrics.make(width: 399, height: 951)
        #expect(m.tileHeight == 186)
        #expect(m.miniHeight == 88)
        #expect(m.plusColumns == 3)
    }

    @Test("Duo ouvert en paysage (631 × 640) : « Plus » sur une rangée de six, tuiles courtes mais larges")
    func duoOpenLandscape() {
        let m = HomeTileMetrics.make(width: 631, height: 640)
        #expect(m.plusColumns == 6)
        #expect(m.tileHeight == 124)
        #expect(m.filmWidth == 112)
        #expect(m.miniHeight == 68)
    }

    @Test("iPad en paysage (874 × 834) : grandes tuiles, « Plus » sur une rangée")
    func iPadLandscape() {
        let m = HomeTileMetrics.make(width: 874, height: 834)
        #expect(m.tileHeight == 196)
        #expect(m.filmWidth == 128)
        #expect(m.miniHeight == 100)
        #expect(m.plusColumns == 6)
    }

    @Test("Une zone encore inconnue (taille zéro) donne les mesures de base")
    func unknownSize() {
        #expect(HomeTileMetrics.make(width: 0, height: 0) == HomeTileMetrics())
    }
}
