import XCTest

/// L'arabe, droite à gauche (06/12/2026) : le plateau ne se retourne JAMAIS (a1 en bas à gauche, pièces sur leurs
/// cases) tandis que le reste de l'écran se met à l'envers. Les captures vont dans `SCREENSHOT_DIR` si elle est posée.
@MainActor
final class ArabicLayoutUITests: XCTestCase {

    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        // Langue choisie DANS l'app (réglage), pas celle du système : c'est le chemin que prend un utilisateur.
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-seedLibrarySample",
                                "-settings.appLanguage", "arabic"]
        app.launch()
        return app
    }

    private func save(_ app: XCUIApplication, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }

    func testTheBoardKeepsItsOrientationInRightToLeft() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["mode_analysis"].waitForExistence(timeout: 20))
        app.buttons["mode_analysis"].tap()
        XCTAssertTrue(app.buttons["lastGameAnalyze"].waitForExistence(timeout: 10))
        save(app, "02-analyse-entree")
        app.buttons["lastGameAnalyze"].tap()
        let a1 = app.otherElements["square_a1"], h1 = app.otherElements["square_h1"]
        XCTAssertTrue(a1.waitForExistence(timeout: 25), "le plateau d'analyse s'ouvre")
        XCTAssertTrue(h1.exists)
        XCTAssertLessThan(a1.frame.midX, h1.frame.midX, "a1 reste à GAUCHE de h1, même en arabe")
        XCTAssertGreaterThan(a1.frame.midY, app.otherElements["square_a8"].frame.midY, "les Blancs restent en bas")
        save(app, "03-analyse-plateau")
    }

    /// Les flèches « précédent / suivant » du fil des coups gardent leur sens, comme le plateau : « précédent » à
    /// GAUCHE de « suivant », en arabe aussi (07/12/2026 — elles s'inversaient avec le sens de lecture).
    func testMoveArrowsKeepTheirDirectionInRightToLeft() throws {
        let app = launch()
        XCTAssertTrue(app.buttons["mode_analysis"].waitForExistence(timeout: 20))
        app.buttons["mode_analysis"].tap()
        XCTAssertTrue(app.buttons["lastGameAnalyze"].waitForExistence(timeout: 10))
        app.buttons["lastGameAnalyze"].tap()
        let previous = app.buttons["analysisPrevious"], next = app.buttons["analysisNext"]
        XCTAssertTrue(previous.waitForExistence(timeout: 25), "la barre de navigation s'affiche")
        XCTAssertTrue(next.exists)
        XCTAssertLessThan(previous.frame.midX, next.frame.midX, "« précédent » reste à GAUCHE de « suivant », même en arabe")
        save(app, "04-analyse-fleches")
    }

    /// Captures des autres écrans (réglage d'une partie, ouvertures, finales, variantes) pour les relire à l'œil.
    func testCaptureTheMainScreens() throws {
        for (id, name) in [("mode_play", "10-jouer"), ("mode_openings", "11-ouvertures"),
                           ("mode_endgames", "12-finales"), ("mode_variants", "13-variantes"),
                           ("mode_visualization", "14-visualisation")] {
            let app = launch()
            XCTAssertTrue(HomeTiles.open(id, in: app), id)
            RunLoop.current.run(until: Date().addingTimeInterval(1.5))
            save(app, name)
            app.terminate()
        }
    }

    /// Les écrans profonds, ouverts directement par `-openRoute` (aucune navigation à la main) : une capture chacun.
    func testCaptureDeepRoutes() throws {
        let routes = ["newGame", "game", "analysis", "analysisCoach", "analysisLibrary", "puzzles", "puzzleSession",
                      "openingReader", "endgameReader", "settings", "help", "progression", "dailySession",
                      "guessTheMove", "visualization", "myMistakes", "onlineImport", "crazyhouse"]
        for route in routes {
            let app = XCUIApplication()
            app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-seedLibrarySample",
                                    "-settings.appLanguage", "arabic", "-openRoute", route, "-analysisPly", "10"]
            app.launch()
            RunLoop.current.run(until: Date().addingTimeInterval(4))
            save(app, "route-\(route)")
            app.terminate()
        }
    }
}
