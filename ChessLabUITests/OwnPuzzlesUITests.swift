import XCTest

/// « Tous mes puzzles » (18/12/2026, demande de Mohammed) : l'étoile filtre la liste, la sélection supprime. Pendant
/// d'`OwnPuzzlesScreenTest` (Android). Deux puzzles déposés par `-seedOwnPuzzles`, trouvés par leur FEN.
///
/// - important: PAS de `-resetPlaySettings` : les éléments sont trouvés par identifiant, quelle que soit la langue.
@MainActor
final class OwnPuzzlesUITests: XCTestCase {

    private let first = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 91"
    private let second = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 92"

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    func testTheStarFiltersAndTheSelectionDeletes() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-discoveryTourSeen", "-seedOwnPuzzles", "-openRoute", "ownPuzzles"]
        app.launch()

        let firstRow = element(app, "ownPuzzle-\(first)")
        let secondRow = element(app, "ownPuzzle-\(second)")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 20), "le puzzle déposé doit apparaître")
        XCTAssertTrue(secondRow.exists)

        element(app, "ownPuzzleStar-\(first)").tap()
        element(app, "ownPuzzlesStarredOnly").tap()
        XCTAssertTrue(secondRow.waitForNonExistence(timeout: 5), "sans étoile, il quitte la liste « Marqués seulement »")
        XCTAssertTrue(firstRow.exists, "le puzzle marqué reste")
        element(app, "ownPuzzlesStarredOnly").tap()
        XCTAssertTrue(secondRow.waitForExistence(timeout: 5))

        element(app, "ownPuzzlesSelect").tap()
        secondRow.tap()
        element(app, "ownPuzzlesDelete").tap()
        let confirm = element(app, "ownPuzzlesDeleteConfirm")
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(secondRow.waitForNonExistence(timeout: 5), "le puzzle supprimé disparaît")
        XCTAssertTrue(firstRow.exists, "l'autre reste")
    }

    /// Toucher une ligne rejoue ce puzzle (22/12/2026) ; le retour ramène à la liste, et un second toucher repart
    /// d'un puzzle NEUF, pas du résultat de la fois précédente.
    func testTappingARowReplaysThatPuzzle() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-discoveryTourSeen", "-seedOwnPuzzles", "-openRoute", "ownPuzzles"]
        app.launch()

        let firstRow = element(app, "ownPuzzle-\(first)")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 20), "le puzzle déposé doit apparaître")
        firstRow.tap()

        let board = element(app, "square_a1")
        XCTAssertTrue(board.waitForExistence(timeout: 10), "le puzzle touché s'ouvre sur son plateau")
        XCTAssertFalse(firstRow.exists, "la liste a laissé la place au puzzle")
        // Ta8# : la solution du puzzle déposé.
        board.tap()
        element(app, "square_a8").tap()
        let again = element(app, "puzzleNext")
        XCTAssertTrue(again.waitForExistence(timeout: 10), "résolu : le bouton propose de le rejouer")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10), "le retour ramène à la liste")
        firstRow.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 10))
        XCTAssertFalse(again.waitForExistence(timeout: 3), "un second toucher repart d'un puzzle neuf")
    }
}
