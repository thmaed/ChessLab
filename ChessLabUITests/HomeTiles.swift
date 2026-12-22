import XCTest

/// Les tuiles de l'accueil rangées sous « Plus » (Deux joueurs, Finales, Visualisation, Variantes, Laboratoire)
/// vivent dans une grille PARESSEUSE : depuis le passage à trois colonnes (18/11/2026), elles n'existent qu'une fois
/// l'accueil défilé jusqu'à elles. Un `waitForExistence` suivi d'un `tap` ne suffit plus — sept tests en sont
/// tombés. Sur iPad et Mac, les modes sont aussi des lignes de la barre latérale, sans cet identifiant : on se replie
/// alors sur leur libellé (`sidebarLabel`).
@MainActor
enum HomeTiles {

    /// Ouvre la tuile `id` en faisant défiler l'accueil ; rend `false` si ni tuile ni ligne latérale n'est trouvée.
    @discardableResult
    static func open(_ id: String, sidebarLabel: String? = nil, in app: XCUIApplication) -> Bool {
        let tile = app.buttons[id]
        // L'accueil d'abord : sa première tuile, ou celle qu'on cherche si elle est déjà là.
        _ = app.buttons["mode_play"].waitForExistence(timeout: 20) || tile.waitForExistence(timeout: 2)
        let sidebar: [XCUIElement] = sidebarLabel.map {
            [app.buttons[$0], app.cells[$0], app.staticTexts[$0]]
        } ?? []
        for _ in 0..<8 {
            if tile.exists, tile.isHittable {
                tile.tap()
                return true
            }
            if let row = sidebar.first(where: { $0.exists && $0.isHittable }) {
                row.tap()
                return true
            }
            app.swipeUp(velocity: .slow)
        }
        return false
    }
}

/// Une LIGNE de liste (un cours de finales, une ouverture) à toucher après défilement.
///
/// `exists` et même `isHittable` ne suffisent pas : la ligne peut s'arrêter sous la barre de recherche FLOTTANTE du bas
/// (iOS 26), à un ou deux points près — le toucher part alors dans le champ de recherche et le lecteur ne s'ouvre jamais.
/// Relevé le 11/12/2026 sur « ChessLab Max » : « Lucena » centrée à 927 pt sous une barre posée de 880 à 928, la
/// « Scandinave » à 882. On amène donc le CENTRE de la ligne dans la zone libre, par petits glissés, avant de toucher
/// (même parade que `OpeningTrainVariationUITests`, 08/12/2026).
@MainActor
enum ListRows {

    /// Fait défiler jusqu'à `row`, puis la cale dans la zone libre de l'écran. Rend `false` si elle n'apparaît pas.
    @discardableResult
    static func bringIntoReach(_ row: XCUIElement, in app: XCUIApplication, coarseSwipes: Int = 15) -> Bool {
        // La liste peut encore se charger quand on arrive (22/12/2026 : « opening_scandinavian » cherchée 0,2 s après
        // le toucher de la tuile, puis quinze défilements qui l'ont DÉPASSÉE — une liste paresseuse ne rend pas une
        // ligne qu'on a laissée au-dessus). On lui laisse donc le temps d'apparaître avant de défiler.
        _ = row.waitForExistence(timeout: 4)
        var swipes = 0
        while !row.exists, swipes < coarseSwipes {
            app.swipeUp()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            swipes += 1
        }
        // Dépassée quand même : on remonte la chercher.
        var back = 0
        while !row.exists, back < swipes {
            app.swipeDown()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            back += 1
        }
        guard row.waitForExistence(timeout: 10) else { return false }
        let height = app.windows.firstMatch.frame.height
        // Barre de navigation en haut, barre de recherche flottante (86 pt) en bas : 130 pt de garde des deux côtés.
        let top: CGFloat = 130, bottom = height - 130
        let low = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62))
        let high = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        for _ in 0..<40 {
            let middle = row.frame.midY
            if middle >= top, middle <= bottom { return true }
            if middle < top { high.press(forDuration: 0.05, thenDragTo: low) }   // la ligne est trop haut
            else { low.press(forDuration: 0.05, thenDragTo: high) }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        let middle = row.frame.midY
        return middle >= top && middle <= bottom
    }
}
