import XCTest

/// « Médailles » (2.8) : la carte « Régularité » de Progression et la ligne de la séance du jour mènent à l'écran, qui
/// montre ce que les jours d'entraînement ont gagné. Les jours sont posés par argument de lancement (`-trainingDays.v1`,
/// lu par `UserDefaults` avant le domaine de l'app) : aucune donnée de l'appareil n'est touchée.
@MainActor
final class MedalsUITests: XCTestCase {

    override func setUpWithError() throws { continueAfterFailure = false }

    /// Une série passée de 8 jours (bronze + argent), puis la série en cours : 12 jours, aujourd'hui compris.
    private func seededDays() -> String {
        let calendar = Calendar.current
        func key(_ offset: Int) -> String {
            let parts = calendar.dateComponents([.year, .month, .day], from: calendar.date(byAdding: .day, value: -offset, to: Date())!)
            return String(format: "\"%04d-%02d-%02d\"", parts.year!, parts.month!, parts.day!)
        }
        let past = (60..<68).map(key), current = (0..<12).map(key)
        return "(" + (past + current).joined(separator: ",") + ")"
    }

    private func launch(route: String, language: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-trainingDays.v1", seededDays(), "-openRoute", route]
        if let language { app.launchArguments += ["-settings.appLanguage", language] }
        app.launch()
        return app
    }

    private func save(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testTheRegularityCardLeadsToTheMedals() throws {
        let app = launch(route: "progression")
        let card = element(app, "regularityCard")
        XCTAssertTrue(card.waitForExistence(timeout: 20), "la carte « Régularité » ouvre Progression")
        save(app, "medailles-1-progression")
        card.tap()

        XCTAssertTrue(element(app, "medalsScreen").waitForExistence(timeout: 10), "la carte mène à « Médailles »")
        let hero = element(app, "medalsHero")
        XCTAssertTrue(hero.waitForExistence(timeout: 5))
        XCTAssertTrue(hero.label.contains("12 / 30"), "la prochaine médaille (or) et la série en cours : \(hero.label)")
        let bronze = element(app, "medalRow_3"), gold = element(app, "medalRow_30"), platinum = element(app, "medalRow_100")
        XCTAssertTrue(bronze.label.contains("2 fois"), "deux séries ont atteint le bronze : \(bronze.label)")
        XCTAssertTrue(gold.label.contains("Encore 18 jours"), "l'or est le premier palier jamais atteint : \(gold.label)")
        XCTAssertTrue(platinum.label.contains("Pas encore obtenue"), platinum.label)
        XCTAssertEqual(element(app, "medalsBest").label, "12 j")
        XCTAssertEqual(element(app, "medalsTotal").label, "20")
        save(app, "medailles-2-ecran")
    }

    func testTheDailySessionMedalLineLeadsToTheMedals() throws {
        let app = launch(route: "dailySession")
        let line = element(app, "dailySessionMedal")
        XCTAssertTrue(line.waitForExistence(timeout: 20), "la ligne de médaille de la séance du jour")
        XCTAssertTrue(line.label.contains("argent"), "12 jours de suite : médaille d'argent — \(line.label)")
        save(app, "medailles-3-seance")
        line.tap()
        XCTAssertTrue(element(app, "medalsScreen").waitForExistence(timeout: 10), "la ligne mène à « Médailles »")
    }

    /// L'arabe : l'écran se retourne, les nombres restent lisibles.
    func testCaptureTheMedalsInArabic() throws {
        let app = launch(route: "medals", language: "arabic")
        XCTAssertTrue(element(app, "medalsScreen").waitForExistence(timeout: 20))
        save(app, "medailles-4-arabe")
    }
}
