import XCTest

/// A5 / C7 : la « Séance du jour » en tête de l'accueil ouvre l'écran des
/// étapes, qui propose toujours la finale du jour.
@MainActor
final class DailySessionUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testTheHomeCardOpensTheDailySession() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen"]
        app.launch()

        let card = app.buttons["dailySessionCard"]
        XCTAssertTrue(card.waitForExistence(timeout: 15), "la carte « Séance du jour » doit être en tête de l'accueil")
        card.tap()

        XCTAssertTrue(app.otherElements["dailySessionScreen"].waitForExistence(timeout: 10)
            || app.staticTexts["Séance du jour"].waitForExistence(timeout: 5),
            "l'écran de la séance doit s'ouvrir")
        XCTAssertTrue(
            app.buttons["dailyStep_endgame"].waitForExistence(timeout: 10),
            "la finale du jour est toujours proposée")
        XCTAssertTrue(app.buttons["dailyStep_openings"].exists)
    }

    // MARK: Retour de Robert (08/12/2026) : « Positions dues » figé

    private func square(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let other = app.otherElements["square_\(name)"]
        return other.exists ? other : app.buttons["square_\(name)"]
    }

    private func play(_ app: XCUIApplication, _ from: String, _ to: String) {
        square(app, from).tap()
        square(app, to).tap()
    }

    private func awaitTrail(_ app: XCUIApplication, _ index: Int, _ expected: String,
                            file: StaticString = #filePath, line: UInt = #line) {
        let chip = app.staticTexts["train_move_\(index)"]
        XCTAssertTrue(chip.waitForExistence(timeout: 15), "pastille \(index) absente", file: file, line: line)
        let result = XCTWaiter.wait(for: [expectation(for: NSPredicate(format: "label == %@", expected), evaluatedWith: chip)], timeout: 15)
        XCTAssertEqual(result, .completed, "pastille \(index) : « \(chip.label) » au lieu de « \(expected) »", file: file, line: line)
    }

    /// Une position due SUR UNE VARIANTE de l'Italienne (1.e4 e5 2.Nf3 d6, 3.d4 attendu ; la principale est 2…Nc6) :
    /// la séance doit y conduire — les riposes adverses suivent la variante, pas la ligne principale — et, la position
    /// révisée, le compteur « Positions dues » doit retomber. Avant le correctif, la séance marchait la ligne principale
    /// (2…Nc6), n'atteignait jamais la position due, et le compteur restait à 1 quoi qu'on joue.
    @MainActor
    func testADuePositionOnAVariationIsServedAndTheCounterDrops() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-seedDueOnVariation", "-openRoute", "dailySession"]
        app.launch()

        let row = app.buttons["dailyStep_openings"]
        XCTAssertTrue(row.waitForExistence(timeout: 20), "l'étape Ouvertures doit être proposée")
        XCTAssertTrue(row.label.contains("Positions dues : 1"), "une position due au départ : « \(row.label) »")
        row.tap()

        XCTAssertTrue(app.otherElements["square_e2"].waitForExistence(timeout: 15)
                      || app.buttons["square_e2"].waitForExistence(timeout: 5), "le plateau d'entraînement doit s'afficher")
        play(app, "e2", "e4"); awaitTrail(app, 1, "e5")
        play(app, "g1", "f3"); awaitTrail(app, 3, "d6")      // la riposte suit la VARIANTE vers la position due
        play(app, "d2", "d4")
        XCTAssertTrue(app.staticTexts["train_move_4"].waitForExistence(timeout: 10), "3.d4 doit être accepté comme coup attendu")

        // Retour à la séance du jour : plus rien à revoir.
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        back.tap()
        let after = app.buttons["dailyStep_openings"]
        XCTAssertTrue(after.waitForExistence(timeout: 15))
        let dropped = XCTWaiter.wait(
            for: [expectation(for: NSPredicate(format: "NOT (label CONTAINS 'Positions dues')"), evaluatedWith: after)], timeout: 10)
        XCTAssertEqual(dropped, .completed, "le compteur doit être retombé : « \(after.label) »")
    }
}
