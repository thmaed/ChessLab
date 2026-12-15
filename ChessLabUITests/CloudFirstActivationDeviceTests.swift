import XCTest

/// La PREMIÈRE activation d'iCloud sur une installation neuve, sur un VRAI iPhone relié à un compte qui a déjà des
/// données ChessLab (14/12/2026). La 2.7 de l'App Store tombait là : quelques secondes après le changement de base,
/// la fusion des données reçues s'enregistrait et l'app plantait dans SwiftData.
///
/// Lancé à la main, sur appareil, APRÈS désinstallation de l'app : `TEST_RUNNER_CHESSLAB_DEVICE_SYNC=1`. Le simulateur
/// n'a pas de compte iCloud et ne voit rien. Aucune partie n'est jouée ; l'appareil s'inscrit dans « Vos appareils ».
@MainActor
final class CloudFirstActivationDeviceTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CHESSLAB_DEVICE_SYNC"] == "1",
                          "Lancé à la main, sur appareil, après désinstallation.")
    }

    func testFirstActivationSurvivesTheMergeOfReceivedData() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-discoveryTourSeen", "-AppleLanguages", "(fr)"]
        app.launch()

        // La bibliothèque de puzzles se charge au premier lancement ; tant qu'elle se charge, l'interrupteur demande de
        // relancer l'app au lieu de changer de base. On attend la fin (plusieurs minutes sur un iPhone 11).
        let banner = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Préparation de la bibliothèque")).firstMatch
        _ = banner.waitForExistence(timeout: 20)
        let seedingDeadline = Date().addingTimeInterval(15 * 60)
        while banner.exists, Date() < seedingDeadline { RunLoop.current.run(until: Date().addingTimeInterval(5)) }
        XCTAssertFalse(banner.exists, "la bibliothèque de puzzles doit être prête avant l'activation")

        let toolbarButton = app.buttons["openSettings"]
        if toolbarButton.waitForExistence(timeout: 10) { toolbarButton.tap() } else { app.staticTexts["Réglages"].firstMatch.tap() }
        let toggle = app.switches["syncToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        var tries = 0
        while !toggle.isHittable, tries < 12 { app.swipeUp(velocity: .slow); tries += 1 }
        XCTAssertTrue(app.staticTexts["Désactivée"].exists, "installation neuve : la synchro part éteinte")
        toggle.switches.firstMatch.tap()

        // Le changement de base, puis la réception et la fusion : 90 secondes sans rien toucher, l'app doit tenir.
        let deadline = Date().addingTimeInterval(90)
        while Date() < deadline {
            XCTAssertEqual(app.state, .runningForeground, "l'app est tombée après l'activation d'iCloud")
            RunLoop.current.run(until: Date().addingTimeInterval(2))
        }
        XCTAssertTrue(app.staticTexts["Cet appareil"].waitForExistence(timeout: 10), "les Réglages listent cet appareil")
    }
}
