import CoreGraphics

/// Les tailles des tuiles de l'accueil selon la PLACE de la zone d'accueil — pas selon l'appareil (01/12/2026).
///
/// Une zone de 390 × 760 pt (iPhone), de 466 × 600 pt (écran extérieur du Duo), de 399 × 950 pt (Duo ouvert en
/// portrait, à côté de la barre latérale) ou de 874 × 834 pt (iPad en paysage) reçoit la même règle : les mesures de
/// la maquette validée, relevées sur ces cinq appareils. Les règles se superposent dans l'ordre, la dernière qui
/// s'applique l'emportant. Pendant Android : `HomeTileMetrics` (`HomeLiveInfo.kt`).
struct HomeTileMetrics: Equatable {
    /// Hauteur d'une grande tuile (Ordinateur, Puzzles, Ouvertures, Analyser).
    var tileHeight: CGFloat = 148
    /// Largeur du petit film d'une grande tuile.
    var filmWidth: CGFloat = 92
    /// Hauteur d'une petite tuile de « Plus ».
    var miniHeight: CGFloat = 82
    /// Colonnes de « Plus » : trois, ou les six sur une rangée quand la place le permet.
    var plusColumns = 3

    /// Une zone plus basse que cela est « courte » : l'écran extérieur du Duo, l'iPhone SE.
    static let shortHeight: CGFloat = 700

    static func make(width: CGFloat, height: CGFloat) -> HomeTileMetrics {
        var m = HomeTileMetrics()
        guard width > 0, height > 0 else { return m }
        if width >= 430 { m.filmWidth = 108 }
        if width >= 520 { m.tileHeight = 172; m.filmWidth = 128 }
        if width >= 560 { m.plusColumns = 6; m.miniHeight = 90 }
        // Une zone haute : on rend aux tuiles la place qu'on leur laisse.
        if height >= 900, width >= 380 { m.tileHeight = 186; m.miniHeight = 88 }
        if height >= 780, width >= 520 { m.tileHeight = 196; m.miniHeight = 100 }
        // Une zone courte : tout doit tenir sans défiler.
        if height <= shortHeight {
            m.tileHeight = 118; m.filmWidth = 84; m.miniHeight = 60
            if width >= 520 { m.tileHeight = 124; m.filmWidth = 112; m.miniHeight = 68 }
        }
        return m
    }
}
