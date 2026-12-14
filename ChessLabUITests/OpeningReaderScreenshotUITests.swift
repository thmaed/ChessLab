import XCTest

/// Capture d'écrans du flux d'ouvertures EN ANGLAIS, pour vérifier la
/// localisation (aucune chaîne française résiduelle) : liste, lecteur au
/// départ, et fin de ligne (« End of the line »).
@MainActor
final class OpeningReaderScreenshotUITests: XCTestCase {

    func testOpeningReaderInEnglish() {
        let app = XCUIApplication()
        app.launchArguments += ["-settings.appLanguage", "english"]
        app.launch()

        // Accueil → Ouvertures (identifiant, indépendant de la langue)
        let openings = app.buttons["mode_openings"]
        XCTAssertTrue(openings.waitForExistence(timeout: 10))
        openings.tap()
        capture(app, "01-list-en")

        // Ouvre la Partie italienne. La liste est triée alphabétiquement, donc
        // l'entrée peut être sous la ligne de flottaison : on défile jusqu'à elle.
        //
        // On défile AVANT d'exiger son existence : la liste est paresseuse, et
        // sur un écran court (iPhone 11 et plus petits) la cellule n'est même
        // pas construite au départ — `waitForExistence` échouait donc avant
        // que la moindre boucle de défilement n'ait eu lieu.
        //
        // Et on la CALE dans la zone libre : `isHittable` est vrai même quand la ligne s'arrête sous la barre de
        // recherche flottante, et le toucher partait dans le champ de recherche (13/12/2026, iPhone 17 Pro).
        let italian = app.buttons["opening_italian-game"]
        XCTAssertTrue(ListRows.bringIntoReach(italian, in: app), "la Partie italienne doit être amenée à portée de doigt")
        italian.tap()

        // L'index des lignes s'ouvre de lui-même en entrant dans une
        // ouverture (c'est l'écran d'entrée du module depuis le 23/08) : on
        // le capture, puis on le referme pour atteindre le lecteur.
        let closeIndex = app.buttons["openingIndex_close"]
        XCTAssertTrue(closeIndex.waitForExistence(timeout: 10))
        capture(app, "02-index-en")
        closeIndex.tap()
        capture(app, "03-reader-start-en")

        // Avance jusqu'à la fin de la ligne principale
        let next = app.buttons["reader_next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        var guardCount = 0
        while next.isEnabled && guardCount < 40 {
            next.tap()
            guardCount += 1
        }
        capture(app, "04-reader-end-en")
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
