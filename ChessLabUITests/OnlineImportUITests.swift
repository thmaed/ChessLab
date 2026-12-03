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
        // Un pseudo retenu d'un essai précédent (réglages locaux) ne doit pas fausser le test : on repart d'un champ vide.
        if let current = field.value as? String, !current.isEmpty, !current.hasPrefix("Votre") {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        field.typeText("ab")
        XCTAssertFalse(app.buttons["onlineSearch"].isEnabled, "« ab » est trop court pour Chess.com")
        if let path = ProcessInfo.processInfo.environment["SCREENSHOT_PATH"] {
            try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: path))
        }
    }

    /// Les dates précises s'ouvrent dans les critères — les mêmes pour Lichess et Chess.com.
    func testExactDatesAppearInTheCriteriaForBothSites() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_analysis", sidebarLabel: "Analyser", in: app))
        let card = app.buttons["analysisOnlineImport"]
        XCTAssertTrue(card.waitForExistence(timeout: 10)); card.tap()
        for provider in ["onlineProviderLichess", "onlineProviderChessCom"] {
            XCTAssertTrue(app.buttons[provider].waitForExistence(timeout: 10))
            app.buttons[provider].tap()
            let custom = app.buttons["onlinePeriodCustom"]
            XCTAssertTrue(custom.waitForExistence(timeout: 5), "« Dates précises » pour \(provider)")
            if !app.buttons["onlineDateFrom"].exists { custom.tap() }
            // Deux tuiles : « Du » et « Au » ; un toucher déplie le calendrier, choisir un jour enchaîne sur l'autre tuile.
            XCTAssertTrue(app.buttons["onlineDateFrom"].waitForExistence(timeout: 5), "la tuile « Du » pour \(provider)")
            XCTAssertTrue(app.buttons["onlineDateTo"].exists, "la tuile « Au » pour \(provider)")
            app.buttons["onlineDateFrom"].tap()
            XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 5), "le calendrier se déplie pour \(provider)")
            app.buttons["onlineDateFrom"].tap()
            XCTAssertFalse(app.datePickers.firstMatch.waitForExistence(timeout: 2), "un second toucher le referme")
        }
    }

    /// La flèche REVIENT D'UNE ÉTAPE : de la liste aux critères (pas au menu d'origine) ; le formulaire seul quitte l'écran.
    /// Liste d'exemple (Debug), sans réseau.
    func testTheBackArrowReturnsFromTheListToTheCriteriaThenLeaves() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-openRoute", "onlineImport", "-onlineImportSample"]
        app.launch()
        XCTAssertTrue(app.buttons["onlineGameRow"].firstMatch.waitForExistence(timeout: 20), "la liste d'exemple")
        XCTAssertTrue(app.buttons["onlineMonthHeader"].firstMatch.exists, "rangée par mois")
        // Un toucher sur l'en-tête du mois décoche ses parties.
        let importButton = app.buttons["onlineImport"]
        XCTAssertTrue(importButton.label.contains("6"), importButton.label)
        app.buttons["onlineMonthHeader"].firstMatch.tap()
        XCTAssertTrue(importButton.label.contains("0"), importButton.label)
        // Le filtre de dates de la liste ouvre sa feuille.
        let dates = app.buttons["onlineDatesFilter"]
        XCTAssertTrue(dates.waitForExistence(timeout: 5)); dates.tap()
        XCTAssertTrue(app.buttons["onlineSheetApply"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["onlineDateFrom"].exists, "les mêmes tuiles Du / Au")
        app.buttons["onlineSheetClear"].tap()
        // Retour : les critères, avec le bouton de recherche.
        app.buttons["onlineBack"].tap()
        XCTAssertTrue(app.buttons["onlineSearch"].waitForExistence(timeout: 5), "retour aux critères")
        XCTAssertFalse(app.buttons["onlineBack"].exists, "au formulaire, la flèche du système prend le relais")
        // Un second retour quitte l'écran.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertFalse(app.buttons["onlineSearch"].waitForExistence(timeout: 3), "l'écran est quitté")
    }
}
