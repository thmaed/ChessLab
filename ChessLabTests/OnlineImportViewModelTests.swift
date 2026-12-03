import Foundation
import Testing
@testable import ChessLab

/// La liste de l'import en ligne : sélection, filtres, parties déjà rangées (02/12/2026). Sans réseau ni base.
@MainActor
struct OnlineImportViewModelTests {

    private func model() -> (OnlineImportViewModel, UserDefaults) {
        let defaults = UserDefaults(suiteName: "OnlineImportVM-\(UUID().uuidString)")!
        let model = OnlineImportViewModel(service: OnlineGamesService { _ in throw URLError(.notConnectedToInternet) }, defaults: defaults)
        model.username = "Mohammed77"
        return (model, defaults)
    }

    @Test func everythingNewIsTickedAndAKnownGameIsNot() {
        let (model, _) = model()
        let games = OnlineGameParser.games(fromPGN: OnlineGamesTests.lichessText, username: "Mohammed77")
        // La signature de la première partie est déjà en bibliothèque.
        let known = GameLibraryService.signature(ofPGN: PGNSanitizer.sanitize(games[0].pgn))!
        model.receive(games, existing: [known])
        #expect(model.known == [games[0].id])
        #expect(model.selected == [games[1].id])
        #expect(model.selectedCount == 1)
        model.toggle(games[0])
        #expect(!model.selected.contains(games[0].id), "une partie déjà rangée ne se coche pas")
    }

    @Test func gamesAlreadyInTheLibraryAreHiddenFromTheStartAndOneTouchBringsThemBack() {
        let (model, _) = model()
        let games = OnlineGameParser.games(fromPGN: OnlineGamesTests.lichessText, username: "Mohammed77")
        let known = GameLibraryService.signature(ofPGN: PGNSanitizer.sanitize(games[0].pgn))!
        model.receive(games, existing: [known])
        #expect(model.hideKnown, "des parties déjà rangées : masquées d'emblée")
        #expect(model.visible.map(\.id) == [games[1].id])
        model.hideKnown = false
        #expect(model.visible.count == 2)
        // Rien de déjà rangé : rien à masquer.
        model.receive(games, existing: [])
        #expect(!model.hideKnown)
        // Tout est déjà rangé : on garde la liste visible (sinon l'écran serait vide sans explication).
        model.receive(games, existing: Set(games.compactMap { GameLibraryService.signature(ofPGN: PGNSanitizer.sanitize($0.pgn)) }))
        #expect(!model.hideKnown)
        #expect(model.visible.count == 2)
    }

    @Test func monthHeadersTickAndUntickWholeMonths() {
        let (model, _) = model()
        let games = OnlineGameParser.games(fromPGN: OnlineGamesTests.lichessText, username: "Mohammed77") // 30 nov. et 1er déc.
        model.receive(games, existing: [])
        let groups = model.visibleGroups
        #expect(groups.count == 2)
        #expect(model.selectedCount == 2)
        model.toggle(groups[0])
        #expect(model.selectedCount(in: groups[0]) == 0)
        #expect(model.selectedCount == 1)
        model.toggle(groups[0])
        #expect(model.selectedCount == 2)
    }

    @Test func dateFilterRetickWhatIsVisible() {
        let (model, _) = model()
        let games = OnlineGameParser.games(fromPGN: OnlineGamesTests.lichessText, username: "Mohammed77")
        model.receive(games, existing: [])
        let december = games[0].date!
        model.setDates(from: december, to: december)
        #expect(model.visible.map(\.id) == [games[0].id])
        #expect(model.selectedCount == 1)
        model.setDates(from: nil, to: nil)
        #expect(model.visible.count == 2)
        #expect(model.selectedCount == 2)
    }

    @Test func filteringReticksWhatIsVisible() {
        let (model, _) = model()
        let games = OnlineGameParser.games(fromPGN: OnlineGamesTests.lichessText, username: "Mohammed77")
        model.receive(games, existing: [])
        #expect(model.selectedCount == 2)
        model.setFilter(speed: .blitz)
        #expect(model.visible.count == 1)
        #expect(model.selectedCount == 1)
        model.selectAll(false)
        #expect(model.selectedCount == 0)
        model.selectAll(true)
        #expect(model.selectedCount == 1)
        model.setFilter(speed: nil)
        #expect(model.selectedCount == 2)
    }

    @Test func theUsernameIsRememberedPerSite() {
        let (model, defaults) = model()
        model.receive(OnlineGameParser.games(fromPGN: OnlineGamesTests.lichessText, username: "Mohammed77"), existing: [])
        #expect(OnlineImportViewModel.remembered(.lichess, defaults: defaults) == "Mohammed77")
        #expect(OnlineImportViewModel.remembered(.chessCom, defaults: defaults) == "")
        model.provider = .chessCom
        #expect(model.username == "")
    }

    @Test func searchButtonNeedsAValidUsername() {
        let (model, _) = model()
        #expect(model.canSearch)
        model.username = "a/b"
        #expect(!model.canSearch)
        model.provider = .chessCom
        model.username = "ab"
        #expect(!model.canSearch)
    }
}
