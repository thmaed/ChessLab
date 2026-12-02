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
