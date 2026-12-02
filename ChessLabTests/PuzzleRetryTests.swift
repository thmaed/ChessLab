import Foundation
import Testing
@testable import ChessLab

/// Le retour d'un puzzle raté dans la séance, et la maîtrise d'un puzzle de vos parties (01/12/2026).
struct PuzzleRetryTests {

    @Test("Raté au n° 5, revu au n° 9 : quatre positions plus loin")
    func comesBackAfterAFewPositions() {
        var queue = PuzzleRetryQueue<String>()
        let id = UUID()
        let added = queue.missed("a", id: id, atIndex: 5)
        let at6 = queue.take(forIndex: 6), at8 = queue.take(forIndex: 8), at9 = queue.take(forIndex: 9)
        #expect(added)
        #expect(at6 == nil)
        #expect(at8 == nil)
        #expect(at9 == "a")
        #expect(queue.isEmpty)
    }

    @Test("Une seule reprise par puzzle et par séance")
    func onlyOnePerSession() {
        var queue = PuzzleRetryQueue<String>()
        let id = UUID()
        queue.missed("a", id: id, atIndex: 1)
        _ = queue.take(forIndex: 5)
        // Raté de nouveau à la reprise : pas de seconde reprise, le lendemain suffit.
        let again = queue.missed("a", id: id, atIndex: 5)
        #expect(!again)
        #expect(queue.isEmpty)
    }

    @Test("La série touche à sa fin : ce qui attend est rendu avant l'échéance, dans l'ordre")
    func flushReturnsWhatWaits() {
        var queue = PuzzleRetryQueue<String>()
        queue.missed("a", id: UUID(), atIndex: 2)
        queue.missed("b", id: UUID(), atIndex: 3)
        let early = queue.take(forIndex: 4)
        let first = queue.take(forIndex: 4, flush: true)
        let second = queue.take(forIndex: 4, flush: true)
        let third = queue.take(forIndex: 4, flush: true)
        #expect(early == nil)
        #expect(first == "a")
        #expect(second == "b")
        #expect(third == nil)
    }

    @Test("La maîtrise : trois réussites d'affilée, jauge bornée")
    func masteryGauge() {
        #expect(PuzzleMastery.count(repetitions: nil) == 0)
        #expect(PuzzleMastery.count(repetitions: 2) == 2)
        #expect(PuzzleMastery.count(repetitions: 9) == 3)
        #expect(!PuzzleMastery.isAcquired(repetitions: 2))
        #expect(PuzzleMastery.isAcquired(repetitions: 3))
    }

    @Test("Acquis, un puzzle de vos parties sort de la séance ; un puzzle de la bibliothèque, jamais")
    func acquiredPuzzleIsRetired() {
        let now = Date(timeIntervalSince1970: 1_796_000_000)
        let ordinary = now.addingTimeInterval(15 * 86_400)
        #expect(PuzzleMastery.dueDate(ordinary: ordinary, repetitionsAfter: 2, isOwnGame: true, now: now) == ordinary)
        let retired = PuzzleMastery.dueDate(ordinary: ordinary, repetitionsAfter: 3, isOwnGame: true, now: now)
        #expect(retired > now.addingTimeInterval(4 * 365 * 86_400))
        #expect(PuzzleMastery.dueDate(ordinary: ordinary, repetitionsAfter: 3, isOwnGame: false, now: now) == ordinary)
    }
}
