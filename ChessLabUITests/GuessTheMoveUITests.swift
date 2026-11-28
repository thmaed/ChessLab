import XCTest

/// « Devinez le coup » de bout en bout — pendant de `GuessTheMoveFlowTest` (Android). La partie immortelle, côté
/// Blancs, à partir du coup 22 : 22.Qf6+ deviné (le coup du maître), 23.Be7# demandé (coup montré), puis le
/// bilan. Stockfish tourne pour de vrai (calcul en coulisse pendant qu'on réfléchit).
@MainActor
final class GuessTheMoveUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    func testGuessTheMastersMoveThenSeeTheSummary() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Devinez le coup", in: app), "la tuile Devinez le coup")

        let immortal = app.buttons["guess_famous_immortal"]
        XCTAssertTrue(immortal.waitForExistence(timeout: 10), "la partie immortelle est dans les parties célèbres")
        immortal.tap()

        let start = app.buttons["guess_start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        app.segmentedControls["guess_side"].buttons["Blancs"].tap()
        // Le coup de départ est retenu d'une partie à l'autre : ramené à 1, puis monté à 22.
        let stepper = app.steppers["guess_startMove"]
        for _ in 0..<30 { stepper.buttons.element(boundBy: 0).tap() }
        for _ in 0..<21 { stepper.buttons.element(boundBy: 1).tap() }
        start.tap()

        XCTAssertTrue(any(app, "guess_prompt").waitForExistence(timeout: 20), "à vous de jouer")
        // 22.Qf6+ : la dame f3 va en f6.
        app.otherElements["square_f3"].tap()
        app.otherElements["square_f6"].tap()
        XCTAssertTrue(any(app, "guess_verdict_master").waitForExistence(timeout: 90), "le coup du maître")
        app.buttons["guess_continue"].tap()

        // 22…Nxf6 se joue tout seul, puis 23.Be7# : on demande la réponse.
        let reveal = app.buttons["guess_reveal"]
        XCTAssertTrue(reveal.waitForExistence(timeout: 20))
        reveal.tap()
        XCTAssertTrue(any(app, "guess_verdict_revealed").waitForExistence(timeout: 90), "coup montré")
        app.buttons["guess_continue"].tap()

        XCTAssertTrue(any(app, "guess_summary").waitForExistence(timeout: 20), "le bilan")
        XCTAssertTrue(app.buttons["guess_analyze"].exists, "le bilan mène à l'analyse")
    }

    func testTheExplorerFiltersByPlayer() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Devinez le coup", in: app))
        let search = app.textFields["guess_search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("Rubinstein")
        XCTAssertTrue(any(app, "guess_resultCount").waitForExistence(timeout: 5), "les parties de Rubinstein sont listées")
    }
}
