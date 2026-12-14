import XCTest

/// « Devinez le coup » de bout en bout — pendant de `GuessTheMoveFlowTest` (Android). La partie immortelle, côté
/// Blancs, à partir du coup 22 : 22.Qf6+ deviné (le coup du maître), 23.Be7# demandé (coup montré), puis le
/// bilan. Stockfish tourne pour de vrai (calcul en coulisse pendant qu'on réfléchit).
@MainActor
final class GuessTheMoveUITests: XCTestCase {

    override func setUp() {
        continueAfterFailure = false
    }

    private func any(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// Le curseur du coup de départ (la partie immortelle compte 23 coups) : de 1 à 23, au coup demandé.
    private func setStartMove(_ app: XCUIApplication, to move: Int, of count: Int = 23) {
        let slider = app.sliders["guess_startMove"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5), "le curseur du coup de départ")
        slider.adjust(toNormalizedSliderPosition: CGFloat(move - 1) / CGFloat(count - 1))
    }

    func testGuessTheMastersMoveThenSeeTheSummary() {
        let app = XCUIApplication()
        // L'immortelle, jouée par un test, reste dans la liste du suivant (les parties jouées sont masquées sinon).
        app.launchArguments += ["-guessShowPlayed"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Coup de maître", in: app), "la tuile Coup de maître")

        let famousTab = app.buttons["guess_tab_famous"]
        if famousTab.waitForExistence(timeout: 10) { famousTab.tap() }
        let immortal = app.buttons["guess_famous_immortal"]
        XCTAssertTrue(immortal.waitForExistence(timeout: 10), "la partie immortelle est dans les parties célèbres")
        immortal.tap()

        let start = app.buttons["guess_start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        app.segmentedControls["guess_side"].buttons["Blancs"].tap()
        // Le coup de départ est retenu d'une partie à l'autre : le curseur l'amène au coup 22.
        setStartMove(app, to: 22)
        start.tap()

        XCTAssertTrue(any(app, "guess_prompt").waitForExistence(timeout: 20), "à vous de jouer")
        // ‹ : on revoit le coup d'avant (consultation), › ramène à la partie — jamais au-delà.
        XCTAssertFalse(app.buttons["guess_next"].isEnabled, "rien au-delà de la partie")
        app.buttons["guess_prev"].tap()
        XCTAssertTrue(any(app, "guess_reviewing").waitForExistence(timeout: 5), "la consultation")
        app.buttons["guess_next"].tap()
        XCTAssertTrue(any(app, "guess_prompt").waitForExistence(timeout: 5), "de retour à la question")
        // Le plateau ne bouge pas quand le panneau change de hauteur (retour de l'utilisateur, 30/11/2026).
        let corner = app.otherElements["square_a1"]
        let boardFrame = corner.frame
        // 22.Qf6+ : la dame f3 va en f6.
        app.otherElements["square_f3"].tap()
        app.otherElements["square_f6"].tap()
        XCTAssertTrue(any(app, "guess_verdict_master").waitForExistence(timeout: 90), "le coup du maître")
        XCTAssertEqual(corner.frame, boardFrame, "le verdict ne déplace pas le plateau")
        // Le score en direct : 3 points sur 3 après le premier coup.
        XCTAssertTrue(any(app, "guess_points").label.contains("3/3"), "score en direct : \(any(app, "guess_points").label)")
        // Le coup du maître : une roulette, pas de « Continuer » ; la partie avance seule (30/11/2026).
        XCTAssertFalse(app.buttons["guess_continue"].exists, "pas de « Continuer » après le coup du maître")

        // 22…Nxf6 se joue tout seul, puis 23.Be7# : on demande la réponse. Le verdict d'avant reste affiché.
        let reveal = app.buttons["guess_reveal"]
        XCTAssertTrue(reveal.waitForExistence(timeout: 20))
        reveal.tap()
        XCTAssertTrue(any(app, "guess_verdict_revealed").waitForExistence(timeout: 90), "coup montré")
        // Coup montré : la partie attend, sur les flèches, qu'on la relance.
        let continueButton = app.buttons["guess_continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5), "« Continuer » après un autre coup")
        XCTAssertEqual(corner.frame, boardFrame, "le verdict détaillé non plus")
        continueButton.tap()

        XCTAssertTrue(any(app, "guess_summary").waitForExistence(timeout: 20), "le bilan")
        XCTAssertTrue(app.buttons["guess_analyze"].exists, "le bilan mène à l'analyse")
        // Les points sous l'anneau, puis le meilleur score sur la carte de la partie, dans l'explorateur.
        XCTAssertTrue(any(app, "guess_summary_points").label.contains("3/6"), "\(any(app, "guess_summary_points").label)")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(immortal.waitForExistence(timeout: 10))
        XCTAssertTrue(immortal.descendants(matching: .any)["guess_bestScore"].exists || any(app, "guess_bestScore").exists,
                      "le meilleur score s'affiche sur la carte")
    }

    /// Menu « Modes » (28/11/2026) : la position part dans l'Analyse ; au retour, la partie reprend et Stockfish
    /// juge toujours (il avait été arrêté en quittant l'écran).
    /// La petite aide du score (29/11/2026) : le « ? » de la barre et le compteur de points l'ouvrent ; « Toute l'aide
    /// du mode » mène à la rubrique de l'Aide, dépliée, avec le même barème.
    func testScoringHelpFromTheGame() {
        let app = XCUIApplication()
        app.launchArguments += ["-discoveryTourSeen", "-openRoute", "guessImmortal"]
        app.launch()

        let help = app.buttons["guess_help"]
        XCTAssertTrue(help.waitForExistence(timeout: 20), "le bouton « ? » de la barre")
        help.tap()
        XCTAssertTrue(any(app, "guess_scoringTable").waitForExistence(timeout: 5), "le barème")
        app.buttons["quickHelp_more"].tap()
        XCTAssertTrue(app.buttons["help-guess"].waitForExistence(timeout: 5), "la rubrique de l'Aide")
        XCTAssertTrue(any(app, "guess_scoringTable").exists, "dépliée, avec le barème")
        XCTAssertFalse(app.buttons["replayDiscoveryTour"].exists, "ouverte depuis le module : sans la visite")
        // L'Aide est POUSSÉE dans la feuille : retour à la fiche, puis « Fermer ».
        app.navigationBars["Aide"].buttons.element(boundBy: 0).tap()
        let close = app.buttons["quickHelp_close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()

        let points = any(app, "guess_points")
        XCTAssertTrue(points.waitForExistence(timeout: 5))
        points.tap()
        XCTAssertTrue(any(app, "guess_scoringTable").waitForExistence(timeout: 5), "le compteur ouvre aussi le barème")
    }

    /// La reprise (01/12/2026) : un coup deviné, on quitte la partie ; l'écran de choix la propose « En cours », et
    /// sa feuille de réglages offre « Reprendre ». La reprise retrouve le score et le coup suivant ; finie, la partie
    /// ne figure plus parmi les parties en cours.
    func testAnInterruptedGameResumesFromTheExplorer() {
        let app = XCUIApplication()
        app.launchArguments += ["-guessShowPlayed", "-resetPlaySettings"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Coup de maître", in: app))
        XCTAssertFalse(any(app, "guess_inProgress").exists, "aucune partie en cours au départ")
        let famousTab = app.buttons["guess_tab_famous"]
        if famousTab.waitForExistence(timeout: 10) { famousTab.tap() }
        let immortal = app.buttons["guess_famous_immortal"]
        XCTAssertTrue(immortal.waitForExistence(timeout: 10))
        immortal.tap()
        let start = app.buttons["guess_start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["guess_resume"].exists, "rien à reprendre encore")
        app.segmentedControls["guess_side"].buttons["Blancs"].tap()
        setStartMove(app, to: 22)
        start.tap()

        XCTAssertTrue(any(app, "guess_prompt").waitForExistence(timeout: 20))
        app.otherElements["square_f3"].tap()
        app.otherElements["square_f6"].tap()
        XCTAssertTrue(any(app, "guess_verdict_master").waitForExistence(timeout: 90), "22.Qf6+ deviné")
        XCTAssertTrue(app.buttons["guess_reveal"].waitForExistence(timeout: 20), "la question suivante")
        // On quitte en pleine partie.
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let resumeRow = any(app, "guess_inProgress")
        XCTAssertTrue(resumeRow.waitForExistence(timeout: 10), "la partie est « En cours »")
        // La croix d'abandon est à DEUX temps : un toucher l'arme (rouge plein), sans menu ; seule, elle se désarme.
        let cross = app.buttons["guess_abandon"]
        XCTAssertTrue(cross.waitForExistence(timeout: 5), "la croix rouge")
        cross.tap()
        XCTAssertTrue(app.buttons["guess_abandon_confirm"].waitForExistence(timeout: 3), "armée après un toucher")
        XCTAssertFalse(app.sheets.firstMatch.exists, "aucun menu de confirmation")
        XCTAssertTrue(app.buttons["guess_abandon"].waitForExistence(timeout: 8), "désarmée au bout de quelques secondes")
        XCTAssertTrue(resumeRow.exists, "la partie est toujours là")
        // La feuille de réglages de la même partie propose aussi de la reprendre.
        XCTAssertTrue(immortal.waitForExistence(timeout: 5))
        immortal.tap()
        let resume = app.buttons["guess_resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5), "« Reprendre » dans la feuille")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "feuille-reprendre"
        attachment.lifetime = .keepAlways
        add(attachment)
        resume.tap()

        XCTAssertTrue(app.buttons["guess_reveal"].waitForExistence(timeout: 20), "reprise au coup suivant")
        XCTAssertTrue(any(app, "guess_points").label.contains("3/3"), "le score repris : \(any(app, "guess_points").label)")
        app.buttons["guess_reveal"].tap()
        let continueButton = app.buttons["guess_continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 30))
        continueButton.tap()
        XCTAssertTrue(any(app, "guess_summary").waitForExistence(timeout: 20), "le bilan")
        XCTAssertTrue(any(app, "guess_summary_points").label.contains("3/6"), "\(any(app, "guess_summary_points").label)")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(immortal.waitForExistence(timeout: 10))
        XCTAssertFalse(any(app, "guess_inProgress").exists, "finie : plus en cours")
    }

    func testModesMenuOpensTheAnalysisAndTheGameResumes() {
        let app = XCUIApplication()
        // L'immortelle, jouée par un test, reste dans la liste du suivant (les parties jouées sont masquées sinon).
        app.launchArguments += ["-guessShowPlayed"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Coup de maître", in: app))
        let famousTab = app.buttons["guess_tab_famous"]
        if famousTab.waitForExistence(timeout: 10) { famousTab.tap() }
        let immortal = app.buttons["guess_famous_immortal"]
        XCTAssertTrue(immortal.waitForExistence(timeout: 10))
        immortal.tap()
        let start = app.buttons["guess_start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        app.segmentedControls["guess_side"].buttons["Blancs"].tap()
        setStartMove(app, to: 22)
        start.tap()
        XCTAssertTrue(any(app, "guess_prompt").waitForExistence(timeout: 20))

        let modes = any(app, "quickSwitchMenu")
        XCTAssertTrue(modes.waitForExistence(timeout: 5), "le menu Modes est dans la barre")
        modes.tap()
        let analyze = app.buttons["Analyser"]
        XCTAssertTrue(analyze.waitForExistence(timeout: 5))
        analyze.tap()
        XCTAssertTrue(any(app, "analysisMoveCount").waitForExistence(timeout: 15), "la position est dans l'Analyse")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        XCTAssertTrue(any(app, "guess_prompt").waitForExistence(timeout: 10), "retour à la partie, au même coup")
        app.otherElements["square_f3"].tap()
        app.otherElements["square_f6"].tap()
        XCTAssertTrue(any(app, "guess_verdict_master").waitForExistence(timeout: 90), "Stockfish juge toujours")
    }

    func testTheExplorerFiltersByPlayer() {
        let app = XCUIApplication()
        // L'immortelle, jouée par un test, reste dans la liste du suivant (les parties jouées sont masquées sinon).
        app.launchArguments += ["-guessShowPlayed"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Coup de maître", in: app))
        let search = app.textFields["guess_search"]
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("Rubinstein")
        XCTAssertTrue(any(app, "guess_resultCount").waitForExistence(timeout: 5), "les parties de Rubinstein sont listées")
    }

    /// Retour de l'utilisateur (28/11/2026) : depuis les parties d'un maître, la flèche ramène à l'accueil de
    /// « Devinez le coup », pas à celui de l'app.
    func testBackFromAMasterReturnsToTheExplorer() {
        let app = XCUIApplication()
        // L'immortelle, jouée par un test, reste dans la liste du suivant (les parties jouées sont masquées sinon).
        app.launchArguments += ["-guessShowPlayed"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Coup de maître", in: app))
        XCTAssertTrue(app.buttons["guess_featured"].waitForExistence(timeout: 10))
        app.buttons["guess_tab_masters"].tap()
        let master = app.buttons["guess_player_Capablanca"]
        for _ in 0..<6 where !master.isHittable { app.swipeUp(velocity: .slow) }
        master.tap()
        XCTAssertTrue(app.descendants(matching: .any)["guess_resultCount"].waitForExistence(timeout: 5), "les parties du maître")
        // Un maître appartient à une époque : pas de menu « Époque » avec lui (retour du 28/11/2026).
        XCTAssertFalse(any(app, "filter_menu_guess_era_all").exists, "pas de filtre d'époque pour un maître")
        XCTAssertTrue(any(app, "filter_menu_guess_eco_all").exists, "les autres filtres restent")
        app.buttons["guess_back"].tap()
        XCTAssertTrue(app.buttons["guess_featured"].waitForExistence(timeout: 5), "retour à l'accueil du module")
        XCTAssertFalse(app.buttons["mode_play"].exists, "pas à l'accueil de l'app")
    }

    /// Retour de l'utilisateur (14/12/2026, iPhone 11) : toucher Carlsen — tout en bas de la grille des maîtres —
    /// donnait un écran NOIR. La liste du maître doit être VISIBLE (à portée de doigt), pas seulement exister.
    func testAMasterAtTheBottomOfTheGridShowsHisGames() {
        let app = XCUIApplication()
        app.launchArguments += ["-guessShowPlayed", "-discoveryTourSeen"]
        app.launch()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Coup de maître", in: app))
        XCTAssertTrue(app.buttons["guess_featured"].waitForExistence(timeout: 10))
        app.buttons["guess_tab_masters"].tap()
        let master = app.buttons["guess_player_Carlsen"]
        for _ in 0..<12 where !(master.exists && master.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(master.isHittable, "le médaillon de Carlsen")
        master.tap()
        let count = app.descendants(matching: .any)["guess_resultCount"]
        XCTAssertTrue(count.waitForExistence(timeout: 5), "les parties du maître")
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        add(XCTAttachment(screenshot: app.screenshot()).keepingAlways("carlsen"))
        XCTAssertTrue(count.isHittable, "le compteur des parties doit être À L'ÉCRAN : \(count.frame)")
        let window = app.windows.firstMatch.frame
        XCTAssertTrue(window.contains(count.frame), "compteur hors de l'écran : \(count.frame)")
    }

    /// Les statistiques détaillées (01/12/2026) : les chiffres en tête de l'écran de choix les ouvrent, et l'écran
    /// va jusqu'à la collection. Des essais d'exemple (`-seedGuessStats`) remplissent toutes les cartes. Pendant de
    /// `lesStatistiquesDetailleesSOuvrentDepuisLEcranDeChoix` (Android).
    func testTheDetailedStatisticsOpenFromTheExplorer() {
        let app = XCUIApplication()
        app.launchArguments += ["-discoveryTourSeen", "-openRoute", "guessStats", "-seedGuessStats"]
        app.launch()
        XCTAssertTrue(any(app, "guess_stats_answers").waitForExistence(timeout: 15), "vos réponses")
        add(XCTAttachment(screenshot: app.screenshot()).keepingAlways("statistiques-haut"))
        // Les essais d'exemple sont posés : revenir à l'écran de choix, puis rouvrir par ses chiffres.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(HomeTiles.open("mode_guessTheMove", sidebarLabel: "Coup de maître", in: app), "la tuile Coup de maître")
        let strip = any(app, "guess_stats")
        XCTAssertTrue(strip.waitForExistence(timeout: 10), "les chiffres de l'en-tête")
        strip.tap()
        XCTAssertTrue(any(app, "guess_stats_answers").waitForExistence(timeout: 10), "rouvert depuis l'écran de choix")
        let collection = any(app, "guess_stats_collection")
        for _ in 0..<8 where !(collection.exists && collection.isHittable) { app.swipeUp() }
        XCTAssertTrue(any(app, "guess_stats_masters").exists, "par maître")
        XCTAssertTrue(collection.exists, "la collection, en bas de l'écran")
        add(XCTAttachment(screenshot: app.screenshot()).keepingAlways("statistiques-bas"))
    }
}

private extension XCTAttachment {
    func keepingAlways(_ name: String) -> XCTAttachment {
        self.name = name
        lifetime = .keepAlways
        return self
    }
}
