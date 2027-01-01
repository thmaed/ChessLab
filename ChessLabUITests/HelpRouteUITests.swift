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

    /// La recherche de l'Aide (31/12/2026) : une vingtaine de rubriques ne se parcouraient qu'en faisant défiler.
    /// Le champ ne garde que les rubriques et les questions qui portent les mots tapés — sans égard aux accents —
    /// et montre l'extrait qui répond quand le mot n'est que dans le corps d'une rubrique.
    @MainActor
    func testSearchFiltersTheHelp() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-AppleLanguages", "(fr)", "-openRoute", "help"]
        app.launch()

        let lab = app.buttons["help-lab"]
        XCTAssertTrue(lab.waitForExistence(timeout: 15), "l'Aide doit s'ouvrir sur toutes ses rubriques")
        XCTAssertTrue(app.buttons["replayDiscoveryTour"].exists)

        let field = app.searchFields.firstMatch
        // iPadOS replie la recherche en un bouton loupe dans la barre de navigation.
        if !field.waitForExistence(timeout: 5) {
            let searchButton = app.navigationBars.buttons
                .matching(NSPredicate(format: "label IN %@", ["Rechercher", "Search"])).firstMatch
            if searchButton.exists { searchButton.tap() }
        }
        XCTAssertTrue(field.waitForExistence(timeout: 5), "l'Aide doit porter un champ de recherche")
        field.tap()

        func snapshot(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func type(_ text: String, replacing previous: String = "") {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count) + text)
        }

        // Un mot du texte : seules restent les rubriques qui le portent ; la visite et les autres s'effacent.
        type("woodpecker")
        XCTAssertTrue(app.buttons["help-puzzles"].waitForExistence(timeout: 5), "« Puzzles » parle de Woodpecker")
        XCTAssertFalse(lab.exists, "le Laboratoire n'en parle pas")
        XCTAssertFalse(app.buttons["replayDiscoveryTour"].exists, "la visite n'est pas un résultat de recherche")
        XCTAssertFalse(app.buttons["faq-version"].exists, "une question sans le mot s'efface aussi")

        // Sans accent au clavier : « reglages » trouve « Réglages », rubrique ET question.
        type("reglages", replacing: "woodpecker")
        XCTAssertTrue(app.buttons["help-settings"].waitForExistence(timeout: 5), "les accents ne comptent pas")
        XCTAssertTrue(app.buttons["faq-version"].exists, "la question qui cite les Réglages répond aussi")
        snapshot("aide-recherche-reglages")

        // Le mot n'est QUE dans le corps de la rubrique Finales : la carte montre l'extrait qui le porte.
        type("saavedra", replacing: "reglages")
        let endgames = app.buttons["help-endgames"]
        XCTAssertTrue(endgames.waitForExistence(timeout: 5))
        XCTAssertTrue(endgames.label.contains("Saavedra"), "la carte doit montrer l'extrait trouvé — elle dit : \(endgames.label)")
        XCTAssertFalse(app.buttons["help-settings"].exists)
        snapshot("aide-recherche-extrait")

        // Rien ne répond : on le dit, plutôt qu'un écran vide.
        type("zzzz", replacing: "saavedra")
        XCTAssertTrue(app.descendants(matching: .any)["helpNoResults"].firstMatch.waitForExistence(timeout: 5),
                      "une recherche sans résultat doit le dire")
        snapshot("aide-recherche-vide")
        XCTAssertFalse(endgames.exists)

        // Saisie vidée : l'Aide revient en entier.
        type("", replacing: "zzzz")
        XCTAssertTrue(lab.waitForExistence(timeout: 5), "champ vide : toutes les rubriques reviennent")
        XCTAssertTrue(app.buttons["replayDiscoveryTour"].exists)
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
