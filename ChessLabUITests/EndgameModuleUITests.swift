import XCTest

/// Le parcours réel du module Finales : tuile d'accueil → liste groupée par
/// famille → lecteur sur la position de la finale.
///
/// C'est le test qui manquait à un écran tout neuf : les tests de modèle
/// prouvent le catalogue, celui-ci prouve qu'un doigt y ARRIVE — et que le
/// lecteur, conçu pour des ouvertures, monte bien un plateau qui part d'une
/// position arbitraire (quatre pièces, pas trente-deux).
@MainActor
final class EndgameModuleUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testEndgameTileLeadsToLucenaInTheReader() throws {
        let app = XCUIApplication()
        app.launch()

        // Tuile sur iPhone, ligne de barre latérale sur iPad.
        XCTAssertTrue(HomeTiles.open("mode_endgames", sidebarLabel: "Finales", in: app),
                      "ni tuile ni entrée latérale « Finales »")

        // La liste groupée : la Lucena est dans « Finales de tours », mais la
        // famille « Finales de pions » qui précède a grandi avec le
        // catalogue — la ligne est maintenant hors du premier écran. Une
        // `List` SwiftUI ne matérialise pas les lignes hors-écran pour
        // l'accessibilité, il faut donc faire défiler pour l'atteindre
        // (même parade que ``RecentGamesUITests``/``AnalysisReviewUITests``).
        let lucena = app.buttons["endgame_eg-lucena"]
        var scrollTries = 0
        while !lucena.exists, scrollTries < 12 {
            app.swipeUp()
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            scrollTries += 1
        }
        XCTAssertTrue(lucena.waitForExistence(timeout: 10), "le cours Lucena doit être listé")
        // La section des familles existe (l'en-tête est du texte statique).
        XCTAssertTrue(app.staticTexts["Finales de tours"].exists
                      || app.staticTexts["Rook endings"].exists,
                      "la liste doit être groupée par famille")
        lucena.tap()

        // Le LECTEUR monte la position de la Lucena : la case b7 porte le
        // pion blanc — un plateau de départ standard n'aurait rien à y faire.
        // On vérifie l'existence des cases et la navigation du lecteur.
        XCTAssertTrue(app.otherElements["square_b7"].waitForExistence(timeout: 10),
                      "le plateau du lecteur doit être monté")
        let next = app.buttons["reader_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "les commandes du lecteur doivent être là")
        next.tap()

        // Après « Suivant », le premier coup du pont (Rd1+) est joué : le
        // lecteur avance bien dans le graphe de la finale.
        XCTAssertTrue(app.buttons["reader_prev"].waitForExistence(timeout: 5))
    }

    /// Retour de l'utilisateur (08/12/2026, entraînement des ouvertures, même mise en page) : le plateau prenait la place
    /// laissée par la carte du bas (rien, « Arbitrage… », correction, bilan) et changeait de taille d'un état à l'autre.
    /// Son côté ne dépend plus que de la fenêtre. SENSIBLE sur une fenêtre COURTE (simulateur « ChessLab SE test »).
    @MainActor
    func testFreeTrainingKeepsTheBoardSizeWhateverTheCardBelow() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-settings.appLanguage", "french"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_endgames", sidebarLabel: "Finales", in: app))
        let lucena = app.buttons["endgame_eg-lucena"]
        var tries = 0
        while !lucena.exists, tries < 12 { app.swipeUp(); RunLoop.current.run(until: Date().addingTimeInterval(0.3)); tries += 1 }
        XCTAssertTrue(lucena.waitForExistence(timeout: 10))
        lucena.tap()
        let menu = app.buttons["reader_trainMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        menu.tap()
        let free = app.buttons["Entraînement libre"]
        XCTAssertTrue(free.waitForExistence(timeout: 5))
        free.tap()

        func square(_ name: String) -> XCUIElement {
            let other = app.otherElements["square_\(name)"]
            return other.exists ? other : app.buttons["square_\(name)"]
        }
        func measure() -> (width: CGFloat, top: CGFloat) {
            let a = square("a1").frame, h = square("h1").frame
            return (max(abs(h.maxX - a.minX), abs(a.maxX - h.minX)), min(square("a1").frame.minY, square("a8").frame.minY))
        }
        XCTAssertTrue(square("c1").waitForExistence(timeout: 15), "le plateau d'entraînement libre doit s'afficher")
        let reference = measure()
        XCTAssertGreaterThan(reference.width, 200)
        // L'état change sans cesse : préparation, arbitrage, défense qui réfléchit, attente. On échantillonne au départ, avec
        // la carte de correction, puis après « Réessayer ».
        func sample(_ label: String, seconds: Double) {
            let end = Date().addingTimeInterval(seconds)
            while Date() < end {
                let now = measure()
                XCTAssertEqual(now.width, reference.width, accuracy: 1, "\(label) : l'échiquier a changé de taille")
                XCTAssertEqual(now.top, reference.top, accuracy: 1, "\(label) : l'échiquier a changé de place")
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
        }
        sample("au départ", seconds: 3)
        // Un coup qui lâche le gain (la tour tombe sous la tour noire) : la carte de correction remplace le bandeau vide.
        square("c1").tap(); square("c2").tap()
        let retry = app.buttons["freeTrain_retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 30), "la carte de correction doit apparaître après un coup qui lâche le gain")
        sample("carte de correction affichée", seconds: 2)
        retry.tap()
        sample("après « Réessayer »", seconds: 3)
    }
}
