import ChessKit
import Foundation
import Testing
@testable import ChessLab

/// La reprise d'une partie interrompue de « Coup de maître » (01/12/2026) : sauvegarde après chaque coup deviné,
/// reprise au coup suivant, oubli à la fin. Sans moteur : Rotlewi–Rubinstein est dans le précalcul.
/// Pendant Android : `GuessProgressTest.kt`.
@MainActor
struct GuessProgressTests {
    private static let pgn = GuessTheMoveTests.rotlewiRubinstein
    /// Les Noirs à partir du coup 24 : deux coups à deviner, 24…Fxe4+ et 25…Th3.
    private static let settings = GuessTheMove.Settings(side: .black, startMove: 24)

    private func waitFor(_ vm: GuessTheMoveViewModel, _ phase: GuessTheMoveViewModel.Phase) async {
        for _ in 0..<200 where vm.phase != phase {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    private static func answer(ply: Int, verdict: GuessTheMove.Verdict) -> GuessTheMove.Answer {
        GuessTheMove.Answer(plyIndex: ply, moveNumber: ply / 2 + 1, mover: ply % 2 == 0 ? .white : .black,
                            masterSAN: "Bxe4+", userSAN: verdict == .revealed ? nil : "Qxh2",
                            verdict: verdict, masterQuality: .brilliant,
                            engineTop: [.init(san: "Bxe4+", eval: "−#3")], explanation: "Pourquoi.")
    }

    @Test("Après chaque coup deviné, la partie est gardée ; la reprise repart au coup suivant ; la fin l'efface")
    func saveResumeAndForget() async throws {
        let store = GuessProgressStore(url: nil)
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.pgn, settings: Self.settings))
        vm.progressStore = store
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        #expect(store.entries.isEmpty, "rien avant la première réponse")
        vm.reveal()
        await waitFor(vm, .verdict)

        let saved = try #require(store.progress(for: GuessScores.key(pgn: Self.pgn)))
        #expect(saved.answers.count == 1)
        #expect(saved.nextMoveNumber == 25)
        #expect(saved.points == 0 && saved.maxPoints == 3)
        #expect(saved.settings == Self.settings)

        // L'app est fermée pendant le verdict : on reprend au coup suivant, le dernier verdict affiché.
        let resumed = try #require(GuessTheMoveViewModel(resuming: saved))
        resumed.progressStore = store
        #expect(resumed.currentPly?.san == "Rh3")
        #expect(resumed.answers.count == 1)
        #expect(resumed.current?.verdict == .revealed)
        resumed.start(startsEngine: false)
        await waitFor(resumed, .awaitingGuess)
        resumed.attemptMove(from: Square("c3"), to: Square("h3"))
        await waitFor(resumed, .finished)
        #expect(resumed.phase == .finished)
        #expect(resumed.summary.points == 3 && resumed.summary.maxPoints == 6, "le score d'avant est repris")
        #expect(store.entries.isEmpty, "terminée : plus rien à reprendre")
    }

    @Test("Tous les coups déjà devinés : la reprise mène au bilan")
    func resumingAFullyGuessedGameFinishes() async throws {
        let store = GuessProgressStore(url: nil)
        let line = try #require(GuessTheMove.Line(pgn: Self.pgn))
        let indices = line.guessIndices(Self.settings)
        let progress = GuessProgress(
            key: GuessScores.key(pgn: Self.pgn), pgn: Self.pgn, settings: Self.settings,
            answers: indices.map { .init(Self.answer(ply: $0, verdict: .master)) }, savedAt: .now,
            nextMoveNumber: nil, points: 6, maxPoints: 6)
        store.save(progress)
        let vm = try #require(GuessTheMoveViewModel(resuming: progress))
        vm.progressStore = store
        vm.start(startsEngine: false)
        await waitFor(vm, .finished)
        #expect(vm.phase == .finished)
        #expect(vm.summary.master == 2)
        #expect(store.entries.isEmpty)
    }

    @Test("Abandonner : une partie en cours, ou toutes d'un coup (02/12/2026)")
    func abandoningOneOrAll() {
        let store = GuessProgressStore(url: nil)
        func progress(_ key: String) -> GuessProgress {
            GuessProgress(key: key, pgn: Self.pgn, settings: Self.settings, answers: [], savedAt: .now, nextMoveNumber: 4, points: 0, maxPoints: 0)
        }
        for key in ["a", "b", "c"] { store.save(progress(key)) }
        #expect(store.entries.count == 3)
        store.remove(key: "b")
        #expect(store.entries.map(\.key).sorted() == ["a", "c"])
        store.removeAll()
        #expect(store.entries.isEmpty)
        store.removeAll() // sans effet sur un magasin vide
        #expect(store.entries.isEmpty)
    }

    @Test("Une réponse se relit à l'identique")
    func storedAnswerRoundTrip() throws {
        let original = Self.answer(ply: 47, verdict: .close)
        let data = try JSONEncoder().encode(GuessProgress.StoredAnswer(original))
        let decoded = try JSONDecoder().decode(GuessProgress.StoredAnswer.self, from: data)
        #expect(decoded.answer == original)
    }

    @Test("Le fichier : relu au lancement, dix parties au plus, la plus récente d'abord, un verdict inconnu écarté")
    func fileStore() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("guess_progress_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = GuessProgressStore(url: url)
        for i in 0..<12 {
            store.save(GuessProgress(key: "k\(i)", pgn: Self.pgn, settings: Self.settings,
                                     answers: [.init(Self.answer(ply: 47, verdict: .equal))], savedAt: .now,
                                     nextMoveNumber: 25, points: 2, maxPoints: 3))
        }
        #expect(store.entries.count == GuessProgressStore.capacity)
        #expect(store.entries.first?.key == "k11")
        #expect(store.progress(for: "k0") == nil && store.progress(for: "k1") == nil, "les plus anciennes oubliées")
        // La même partie, sauvée à nouveau, remonte en tête sans doublon.
        store.save(GuessProgress(key: "k5", pgn: Self.pgn, settings: Self.settings, answers: [], savedAt: .now,
                                 nextMoveNumber: 30, points: 0, maxPoints: 0))
        #expect(store.entries.first?.key == "k5" && store.entries.count == GuessProgressStore.capacity)
        store.remove(key: "k11")

        let reread = GuessProgressStore(url: url)
        #expect(reread.entries == store.entries)

        // Une version future (verdict inconnu) : la sauvegarde est ignorée, les autres restent.
        var json = try #require(String(data: Data(contentsOf: url), encoding: .utf8))
        json = json.replacingOccurrences(of: "\"equal\"", with: "\"futur\"")
        try Data(json.utf8).write(to: url)
        let future = GuessProgressStore(url: url)
        #expect(future.entries.map(\.key) == ["k5"], "seule la partie sans réponse se relit")
    }

    @Test("L'hôte reprend aux mêmes réglages seulement ; sinon une partie neuve")
    func hostResumesOnlyWithTheSameSettings() async throws {
        let store = GuessProgressStore(url: nil)
        let vm = try #require(GuessTheMoveViewModel(pgn: Self.pgn, settings: Self.settings))
        vm.progressStore = store
        vm.start(startsEngine: false)
        await waitFor(vm, .awaitingGuess)
        vm.reveal()
        await waitFor(vm, .verdict)

        let same = try #require(GuessTheMoveHost.makeModel(pgn: Self.pgn, settings: Self.settings, store: store))
        #expect(same.answers.count == 1 && same.currentPly?.san == "Rh3")
        #expect(same.progressStore === store)
        let other = try #require(GuessTheMoveHost.makeModel(pgn: Self.pgn, settings: .init(side: .black, startMove: 20), store: store))
        #expect(other.answers.isEmpty)
    }
}
