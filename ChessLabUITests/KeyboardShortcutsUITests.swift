import XCTest

/// Raccourcis clavier (Lot 4.A) : le prompt demande ← → pour naviguer sur
/// iPad.
///
/// Passe aussi sur iPhone : `typeKey` s'appuie sur le clavier matériel du
/// simulateur, et les raccourcis sont posés sur les boutons de transport,
/// partagés par les deux dispositions. Un iPhone avec clavier branché en
/// profite donc — ce n'est pas voulu, mais ce n'est pas gênant.
///
/// ## Pourquoi ce test avait cessé de passer
///
/// Il attendait un `StaticText` commençant par « Consultation ». Ce bandeau a
/// été **retiré de l'écran Jouer** par la refonte « contrôles simplifiés — une
/// seule rangée » : c'est désormais le bouton « Reprendre ici » qui signale
/// qu'on n'est plus sur la position vive (il n'existe qu'en consultation), et
/// le libellé « Consultation — coup X/Y » ne subsiste que dans *Deux joueurs*.
/// Le test n'avait pas suivi — défaut du test, pas de l'app.
///
/// Il assère maintenant le **comportement** plutôt que le chrome : après deux
/// ←, le plateau doit être revenu à la position de départ. Une refonte
/// d'habillage ne le cassera plus ; une flèche qui cesse de naviguer, si.
@MainActor
final class KeyboardShortcutsUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testArrowKeysDriveTheReviewTransport() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-settings.appLanguage", "french"]
        app.launch()

        XCTAssertTrue(app.buttons["Contre l'ordinateur"].waitForExistence(timeout: 10))
        app.buttons["Contre l'ordinateur"].tap()
        XCTAssertTrue(app.buttons["Commencer"].waitForExistence(timeout: 10))
        app.buttons["Commencer"].tap()

        let e2 = app.otherElements["square_e2"]
        XCTAssertTrue(e2.waitForExistence(timeout: 20))
        e2.tap()
        app.otherElements["square_e4"].tap()

        // Attendre que le coup soit RÉELLEMENT posé avant de reculer : sans
        // ça, on mesurerait une course entre le tap et la flèche.
        let e4 = app.otherElements["square_e4"]
        XCTAssertTrue(
            waitForLabel(e4, "Case e4, pion blanc", timeout: 10),
            "le pion doit d'abord être en e4 (lu : \(e4.label))"
        )

        // ← recule d'un COUP COMPLET, jusqu'à la position précédente où c'est
        // au joueur de jouer (``ReviewStepper``). Deux pressions ramènent au
        // départ, que le moteur ait déjà répondu ou non — reculer au-delà du
        // coup 0 est sans effet.
        app.typeKey(.leftArrow, modifierFlags: [])
        app.typeKey(.leftArrow, modifierFlags: [])

        XCTAssertTrue(
            waitForLabel(e4, "Case e4, vide", timeout: 10),
            "← doit reculer : e4 doit être vide (lu : \(e4.label))"
        )
        XCTAssertEqual(
            e2.label, "Case e2, pion blanc",
            "le pion doit être revenu à sa case de départ"
        )

        // → ramène en avant : le transport marche dans les deux sens.
        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(
            waitForLabel(e4, "Case e4, pion blanc", timeout: 10),
            "→ doit avancer d'un coup (lu : \(e4.label))"
        )
    }

    /// En ARABE, le fil de la partie reste de gauche à droite (`gameTimeline()`), comme l'échiquier : ← doit donc
    /// toujours RECULER. Le 07/12/2026, pour le garantir, les raccourcis avaient reçu `localization: .withoutMirroring`
    /// — qui les rendait INOPÉRANTS dans toutes les langues (relevé le 11/12/2026 : la 2.7 est partie ainsi, le test
    /// français ci-dessus n'avait pas été relancé). Ce test tient le sens en arabe sans dépendre des libellés.
    @MainActor
    func testArrowKeysKeepTheirDirectionInArabic() throws {
        let app = XCUIApplication()
        // L'iPhone LUI-MÊME en arabe (et pas seulement la langue choisie dans l'app) : c'est là que le système
        // pourrait retourner ← et → de son propre chef.
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-settings.appLanguage", "arabic",
                                "-AppleLanguages", "(ar)", "-AppleLocale", "ar_SA"]
        app.launch()

        XCTAssertTrue(HomeTiles.open("mode_play", in: app), "la tuile « Contre l'ordinateur » doit s'ouvrir")
        let start = app.buttons["newGame_start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        start.tap()

        let e2 = app.otherElements["square_e2"]
        let e4 = app.otherElements["square_e4"]
        XCTAssertTrue(e2.waitForExistence(timeout: 20))
        let empty = e4.label
        e2.tap()
        e4.tap()
        var occupied = empty
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline, occupied == empty {
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            occupied = e4.label
        }
        XCTAssertNotEqual(occupied, empty, "le pion doit d'abord être en e4")

        app.typeKey(.leftArrow, modifierFlags: [])
        app.typeKey(.leftArrow, modifierFlags: [])
        XCTAssertTrue(waitForLabel(e4, empty, timeout: 10), "← doit RECULER en arabe aussi (lu : \(e4.label))")

        app.typeKey(.rightArrow, modifierFlags: [])
        XCTAssertTrue(waitForLabel(e4, occupied, timeout: 10), "→ doit AVANCER en arabe aussi (lu : \(e4.label))")
    }

    /// L'écran d'ANALYSE porte les mêmes raccourcis sur ses propres flèches (`analysisPrevious` / `analysisNext`) :
    /// eux aussi étaient morts depuis le 07/12/2026. On lit l'état des boutons, pas les libellés.
    @MainActor
    func testArrowKeysDriveTheAnalysisTransport() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-seedLibrarySample",
                                "-settings.appLanguage", "french"]
        app.launch()
        XCTAssertTrue(app.buttons["mode_analysis"].waitForExistence(timeout: 20))
        app.buttons["mode_analysis"].tap()
        XCTAssertTrue(app.buttons["lastGameAnalyze"].waitForExistence(timeout: 10))
        app.buttons["lastGameAnalyze"].tap()
        let previous = app.buttons["analysisPrevious"], next = app.buttons["analysisNext"]
        XCTAssertTrue(previous.waitForExistence(timeout: 25), "la barre de navigation s'affiche")
        XCTAssertTrue(next.exists)

        if !previous.isEnabled {
            // Ouverte au DÉBUT de la partie : → avance (« précédent » s'allume), ← revient (il s'éteint).
            app.typeKey(.rightArrow, modifierFlags: [])
            XCTAssertTrue(waitForEnabled(previous, true), "→ doit avancer d'un coup")
            app.typeKey(.leftArrow, modifierFlags: [])
            XCTAssertTrue(waitForEnabled(previous, false), "← doit revenir au début")
        } else {
            // Ouverte plus loin : ← recule (« suivant » s'allume s'il était éteint), → revient.
            let nextWasEnabled = next.isEnabled
            app.typeKey(.leftArrow, modifierFlags: [])
            XCTAssertTrue(waitForEnabled(next, true), "← doit reculer d'un coup")
            if !nextWasEnabled {
                app.typeKey(.rightArrow, modifierFlags: [])
                XCTAssertTrue(waitForEnabled(next, false), "→ doit revenir à la fin")
            }
        }
    }

    @MainActor
    private func waitForEnabled(_ element: XCUIElement, _ expected: Bool, timeout: TimeInterval = 8) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element.isEnabled == expected { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return element.isEnabled == expected
    }

    @MainActor
    private func waitForLabel(_ element: XCUIElement, _ expected: String, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element.label == expected { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return element.label == expected
    }
}
