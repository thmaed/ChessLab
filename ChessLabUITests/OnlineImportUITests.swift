import XCTest

/// L'import en ligne (02/12/2026) : l'écran s'ouvre depuis Analyser, dit ce qu'il contacte, refuse un pseudo invalide.
/// AUCUN réseau : on ne touche pas « Chercher » avec un pseudo valide.
@MainActor
final class OnlineImportUITests: XCTestCase {

    override func setUpWithError() throws { continueAfterFailure = false }

    func testTheFormOpensFromAnalyseAndRefusesAnInvalidUsername() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_analysis", sidebarLabel: "Analyser", in: app), "l'entrée Analyser")

        let card = app.buttons["analysisOnlineImport"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "la carte d'import en ligne")
        card.tap()

        XCTAssertTrue(app.buttons["onlineProviderLichess"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["onlineProviderChessCom"].exists)
        let field = app.textFields["onlineUsername"]
        XCTAssertTrue(field.exists)
        // La promesse est dite avant le geste : le serveur contacté se nomme à l'écran.
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "lichess.org")).firstMatch.exists)
        app.buttons["onlineProviderChessCom"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "api.chess.com")).firstMatch.waitForExistence(timeout: 5))

        // Un pseudo trop court : le bouton reste inerte (aucune requête ne peut partir).
        field.tap()
        field.typeText("ab")
        XCTAssertFalse(app.buttons["onlineSearch"].isEnabled, "« ab » est trop court pour Chess.com")
        if let path = ProcessInfo.processInfo.environment["SCREENSHOT_PATH"] {
            try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: path))
        }
    }
}
