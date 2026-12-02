import ChessKit
import Foundation
import Testing
@testable import ChessLab

/// Qui êtes-vous dans une partie importée ? (01/12/2026)
struct PlayerIdentityTests {

    private func defaults() -> (UserDefaults, () -> Void) {
        let suite = "PlayerIdentityTests-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        return (d, { d.removePersistentDomain(forName: suite) })
    }

    @Test("Le pseudo retenu dit le camp, sans tenir compte de la casse ni des espaces")
    func nameSaysTheSide() {
        #expect(PlayerIdentity.color(white: "Mohammed77", black: "DrNykterstein", knownNames: ["mohammed77 "]) == .white)
        #expect(PlayerIdentity.color(white: "Budanov", black: " MOHAMMED77", knownNames: ["Mohammed77"]) == .black)
    }

    @Test("Les deux camps ou aucun : on ne sait pas")
    func ambiguousOrUnknown() {
        #expect(PlayerIdentity.color(white: "Moi", black: "Moi", knownNames: ["Moi"]) == nil)
        #expect(PlayerIdentity.color(white: "A", black: "B", knownNames: ["C"]) == nil)
        #expect(PlayerIdentity.color(white: nil, black: nil, knownNames: ["C"]) == nil)
        #expect(PlayerIdentity.color(white: "", black: "", knownNames: [""]) == nil)
    }

    @Test("Sa réponse prime sur le pseudo ; « ce n'est pas moi » ferme la question sans camp")
    func choiceWins() {
        let (d, cleanup) = defaults(); defer { cleanup() }
        PlayerIdentity.addName("Moi", defaults: d)
        #expect(PlayerIdentity.userColor(key: "k1", white: "Moi", black: "Autre", defaults: d) == .white)
        PlayerIdentity.remember(.black, forKey: "k1", defaults: d)
        #expect(PlayerIdentity.userColor(key: "k1", white: "Moi", black: "Autre", defaults: d) == .black)
        PlayerIdentity.remember(.neither, forKey: "k2", defaults: d)
        #expect(PlayerIdentity.userColor(key: "k2", white: "Moi", black: "Autre", defaults: d) == nil)
        #expect(PlayerIdentity.choice(forKey: "k2", defaults: d) == .neither)
        #expect(PlayerIdentity.choice(forKey: "inconnue", defaults: d) == nil)
    }

    @Test("Un pseudo ne s'ajoute qu'une fois et peut s'oublier")
    func namesAreUniqueAndForgettable() {
        let (d, cleanup) = defaults(); defer { cleanup() }
        PlayerIdentity.addName("Moi", defaults: d)
        PlayerIdentity.addName(" moi", defaults: d)
        PlayerIdentity.addName("", defaults: d)
        #expect(PlayerIdentity.names(defaults: d) == ["Moi"])
        PlayerIdentity.removeName("MOI", defaults: d)
        #expect(PlayerIdentity.names(defaults: d).isEmpty)
    }
}
