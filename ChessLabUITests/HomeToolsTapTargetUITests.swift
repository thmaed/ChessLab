import XCTest

/// Aide, Progression, Réglages : les trois boutons de l'en-tête de l'accueil offrent chacun au doigt la case de
/// 44 × 44 points qu'Apple recommande, sans se chevaucher et sans sortir de l'écran (30/12/2026, retour de NauKlau :
/// à 30 points espacés de 2, on visait à côté). L'allemand est joué aussi : c'est la langue au slogan le plus long,
/// celle où l'en-tête a le moins de place.
@MainActor
final class HomeToolsTapTargetUITests: XCTestCase {

    func testHeaderToolsOfferA44PointTapTarget() throws {
        for language in ["fr", "de"] {
            let app = XCUIApplication()
            app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-AppleLanguages", "(\(language))"]
            app.launch()

            let identifiers = ["openHelpFromHome", "openProgression", "openSettings"]
            XCTAssertTrue(app.buttons[identifiers[0]].waitForExistence(timeout: 15), "[\(language)] l'accueil doit s'afficher")
            let frames = identifiers.map { app.buttons[$0].frame }
            let screen = app.windows.firstMatch.frame

            for (identifier, frame) in zip(identifiers, frames) {
                XCTAssertGreaterThanOrEqual(frame.width, 43.5, "[\(language)] \(identifier) : largeur de la zone de toucher")
                XCTAssertGreaterThanOrEqual(frame.height, 43.5, "[\(language)] \(identifier) : hauteur de la zone de toucher")
                XCTAssertTrue(screen.insetBy(dx: -0.5, dy: -0.5).contains(frame), "[\(language)] \(identifier) sort de l'écran : \(frame)")
            }
            for (left, right) in zip(frames, frames.dropFirst()) {
                let overlap = left.intersection(right)
                XCTAssertTrue(overlap.isNull || overlap.width < 0.5, "[\(language)] deux boutons se chevauchent : \(left) et \(right)")
            }
            app.terminate()
        }
    }
}
