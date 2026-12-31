import XCTest

/// Relevé des zones de toucher : chaque écran principal est ouvert par `-openRoute`, et tout ce qui se touche
/// (boutons, menus, interrupteurs, liens) y est MESURÉ. Apple recommande 44 × 44 points ; le 30/12/2026, NauKlau
/// signalait les trois boutons de l'en-tête de l'accueil, à 30 points — le relevé du lendemain en a trouvé d'autres.
///
/// Un écran à la fois, par un seul instantané de la hiérarchie (un aller-retour, au lieu d'un par élément).
@MainActor
final class TapTargetAuditUITests: XCTestCase {

    /// Les écrans relevés : le nom de route de `HomeView.debugRoute(named:)`, `nil` pour l'accueil.
    private static let routes: [String?] = [
        nil, "newGame", "gameInProgress", "twoPlayerSetup", "twoPlayerGame", "analysisEntry", "analysisLibrary",
        "analysis", "analysisCoach", "myMistakes", "ownPuzzles", "puzzles", "puzzleSession", "openings",
        "openingReader", "openingTrain", "endgames", "endgameReader", "endgameTrain", "lab", "variants",
        "chess960", "chess960Analysis", "crazyhouse", "duck", "progression", "medals", "visualization",
        "guessTheMove", "guessStats", "guessImmortal", "onlineImport",
    ]

    /// Ce qui se touche. Les cases de l'échiquier sont des boutons elles aussi : elles passent le seuil d'elles-mêmes.
    /// L'interrupteur du système (51 × 31) n'y figure pas : c'est un contrôle d'Apple, qu'on ne redimensionne pas.
    private static let tappable: Set<XCUIElement.ElementType> = [
        .button, .popUpButton, .menuButton, .link, .checkBox, .radioButton, .disclosureTriangle,
    ]

    struct Finding: Hashable {
        let screen: String
        let identifier: String
        let label: String
        let width: Int
        let height: Int
    }

    /// Ce que le SYSTÈME dessine et dimensionne lui-même : les boutons d'une barre de navigation ou d'outils (36 points
    /// de haut sous iOS 26, zone de toucher gérée par la barre), et les segments d'un sélecteur segmenté.
    private static let systemChrome: Set<XCUIElement.ElementType> = [.navigationBar, .toolbar, .tabBar, .segmentedControl]

    private func smallTargets(on screen: String, in app: XCUIApplication) throws -> [Finding] {
        let window = app.windows.firstMatch.frame
        var found: [Finding] = []
        func walk(_ node: XCUIElementSnapshot, inChrome: Bool = false) {
            let frame = node.frame
            let inChrome = inChrome || Self.systemChrome.contains(node.elementType)
            if !inChrome, Self.tappable.contains(node.elementType), node.isEnabled, !frame.isEmpty,
               window.insetBy(dx: -1, dy: -1).contains(frame),
               min(frame.width, frame.height) < 43.5 {
                found.append(Finding(
                    screen: screen, identifier: node.identifier, label: String(node.label.prefix(40)),
                    width: Int(frame.width.rounded()), height: Int(frame.height.rounded())
                ))
            }
            node.children.forEach { walk($0, inChrome: inChrome) }
        }
        walk(try app.snapshot())
        return found
    }

    /// Ce qu'on laisse petit EXPRÈS, écran par écran : identifiant ou libellé. Les cases de l'échiquier, les lettres
    /// d'un clavier et les éléments de la barre d'état ne sont pas des boutons de l'app.
    private static func isTolerated(_ finding: Finding) -> Bool {
        // Les cases de l'échiquier : nommées par leur coordonnée (« e4 », « square_e4 »).
        if finding.identifier.range(of: #"^(square_)?[a-h][1-8]$"#, options: .regularExpression) != nil { return true }
        // Les COUPS d'une feuille de partie ou d'un index d'ouverture : une liste dense par nature, comme dans toute
        // app d'échecs — à 44 points par coup, une partie de quarante coups ne tiendrait plus à l'écran. Reconnus à leur
        // identifiant, ou à leur libellé en notation française (« Cc3, Erreur », « 5… Fb6 », « O-O »).
        if finding.identifier.hasPrefix("openingIndex_move_") || finding.identifier.hasPrefix("guess_move_") { return true }
        let san = #"^(\d+[.…]+ ?)?([RDTFC]?[a-h]?[1-8]?x?[a-h][1-8](=[DTFC])?|O-O(-O)?)[+#]?(, .*)?$"#
        if finding.label.range(of: san, options: .regularExpression) != nil { return true }
        return false
    }

    func testEveryDailyScreenOffersA44PointTapTarget() throws {
        var report: [String] = []
        var failures: [Finding] = []
        for route in Self.routes {
            let screen = route ?? "accueil"
            let app = XCUIApplication()
            app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-AppleLanguages", "(fr)",
                                    "-seedLibrarySample", "-seedOwnPuzzles"]
            if let route { app.launchArguments += ["-openRoute", route] }
            app.launch()
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 20), "[\(screen)] l'écran doit s'afficher")
            // L'écran poussé par la route arrive après l'accueil : on laisse la transition finir.
            _ = app.staticTexts["__jamais__"].waitForExistence(timeout: 2.5)

            let findings = try smallTargets(on: screen, in: app).filter { !Self.isTolerated($0) }
            for finding in Set(findings).sorted(by: { ($0.identifier, $0.label) < ($1.identifier, $1.label) }) {
                let line = "AUDIT\t\(screen)\t\(finding.identifier)\t\(finding.label)\t\(finding.width)x\(finding.height)"
                report.append(line)
                print(line)
                failures.append(finding)
            }
            app.terminate()
        }
        let attachment = XCTAttachment(string: report.joined(separator: "\n"))
        attachment.name = "zones-de-toucher"
        attachment.lifetime = .keepAlways
        add(attachment)

        XCTAssertTrue(failures.isEmpty, "zones de toucher sous 44 points : " + failures.map {
            "[\($0.screen)] \($0.identifier.isEmpty ? $0.label : $0.identifier) \($0.width)x\($0.height)"
        }.joined(separator: ", "))
    }

    /// La mesure ne suffit pas : la zone agrandie doit RÉPONDRE. On touche À CÔTÉ du dessin, dans la marge ajoutée.
    ///
    /// Deux montages différents, sur « Nouvelle partie » : un bouton au style « pressable » (la pastille de couleur,
    /// dessin de 32 points dans une zone de 44) et un menu (la cadence, libellé de 18 points dans une zone de 46).
    /// « Indice » servait de premier montage jusqu'au 31/12/2026 : c'est désormais un bouton large de 48 points en
    /// bas de l'écran de puzzle, sans marge ajoutée.
    func testTheEnlargedZoneReallyAnswers() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-resetPlaySettings", "-discoveryTourSeen", "-AppleLanguages", "(fr)", "-openRoute", "newGame"]
        app.launch()

        // La pastille « Noirs » : 3 points sous le haut de la zone, soit 3 points AU-DESSUS du dessin.
        let black = app.buttons["Noirs"]
        XCTAssertTrue(black.waitForExistence(timeout: 20), "« Nouvelle partie » doit s'afficher")
        XCTAssertGreaterThanOrEqual(black.frame.height, 43.5, "la zone de la pastille de couleur")
        XCTAssertFalse(black.isSelected, "au départ, « Noirs » n'est pas choisi")
        black.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.07)).tap()
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline, !black.isSelected { RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
        XCTAssertTrue(black.isSelected, "un toucher 3 points au-dessus de la pastille doit la choisir")

        // La cadence : 3 points sous le haut de la zone, soit 11 points AU-DESSUS du libellé.
        let cadence = app.buttons["cadenceMenu"]
        XCTAssertTrue(cadence.waitForExistence(timeout: 20), "le menu de cadence doit s'afficher")
        XCTAssertGreaterThanOrEqual(cadence.frame.height, 43.5, "la zone du menu de cadence")
        cadence.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.065)).tap()
        XCTAssertTrue(app.buttons["Personnalisé…"].waitForExistence(timeout: 5),
                      "un toucher 11 points au-dessus du libellé doit ouvrir le menu")
    }
}
