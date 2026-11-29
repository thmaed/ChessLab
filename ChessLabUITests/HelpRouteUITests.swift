import XCTest

/// L'aide doit être atteignable depuis les Réglages, et décrire les modules.
@MainActor
final class HelpRouteUITests: XCTestCase {

    /// Depuis la 1.4, l'aide a aussi un bouton coloré sur l'accueil — c'est le
    /// chemin que prendra quiconque cherche comment importer ou partager un
    /// répertoire, et personne ne va chercher un mode d'emploi dans les
    /// Réglages.
    @MainActor
    func testHelpIsReachableFromHomeToolbar() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen"]
        app.launch()

        let help = app.buttons["openHelpFromHome"]
        XCTAssertTrue(help.waitForExistence(timeout: 10), "l'accueil doit porter un bouton d'aide")
        help.tap()

        // Les rubriques sont REPLIÉES (29/11/2026) : la carte existe, son texte se déplie au toucher.
        let repertoires = app.buttons["help-repertoires"]
        XCTAssertTrue(repertoires.waitForExistence(timeout: 10), "l'aide doit expliquer l'import et le partage des répertoires")
        XCTAssertFalse(app.staticTexts["AJOUTER LE VÔTRE"].exists, "repliée par défaut")
        while !repertoires.isHittable { app.swipeUp() }
        repertoires.tap()
        XCTAssertTrue(app.staticTexts["AJOUTER LE VÔTRE"].waitForExistence(timeout: 3), "dépliée, avec ses intertitres")
    }

    /// La rubrique « Coup de maître » montre le barème — la même vue que la petite aide du module.
    @MainActor
    func testGuessEntryShowsTheScoringTable() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen"]
        app.launch()

        let help = app.buttons["openHelpFromHome"]
        XCTAssertTrue(help.waitForExistence(timeout: 10))
        help.tap()
        let guess = app.buttons["help-guess"]
        XCTAssertTrue(guess.waitForExistence(timeout: 10))
        while !guess.isHittable { app.swipeUp() }
        guess.tap()
        XCTAssertTrue(app.descendants(matching: .any)["guess_scoringTable"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testHelpIsReachableFromSettings() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen"]
        app.launch()

        XCTAssertTrue(app.buttons["openSettings"].waitForExistence(timeout: 5))
        app.buttons["openSettings"].tap()

        // L'entrée est en bas des Réglages.
        let help = app.buttons["openHelp"]
        while !help.isHittable {
            app.swipeUp()
            if !app.staticTexts["Comment ça marche"].exists && !help.exists { break }
        }
        XCTAssertTrue(help.waitForExistence(timeout: 3))
        help.tap()

        // Une carte de module apparaît.
        XCTAssertTrue(app.buttons["help-engine"].waitForExistence(timeout: 5), "l'aide doit décrire les modules")
    }
}
