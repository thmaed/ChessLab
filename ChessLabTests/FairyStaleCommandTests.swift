import Foundation
import Testing
@testable import ChessLab

/// Une commande adressée à un moteur de variantes ARRÊTÉ ne doit pas attendre le moteur suivant.
///
/// Trouvé le 01/01/2027, deux suites complètes de suite plantées au même endroit (`SIGBUS`, pile
/// `UCI::loop → position → Position::set → piece_on`, 200 ms après un démarrage du moteur).
///
/// La file d'entrée du moteur est GLOBALE au process et survit à l'arrêt. Or
/// ``FairyEngineController/queryPosition(startFEN:uciLog:)`` y poussait sa commande `position` sans
/// vérifier que le moteur vivait encore : un écran de Barricades quitté pendant que son travail moteur
/// finissait (`handleViewDisappear` annule la file de travail, mais une tâche annulée continue) laissait
/// donc en file une position À MURS. Le moteur de la partie SUIVANTE — n'importe quelle variante — la lisait
/// dès son démarrage, avant tout `UCI_Variant`, donc aux échecs ordinaires, où la lettre du mur n'existe
/// pas : la rangée des Blancs ne se posait plus, la recherche de la tour du roque (`K`, `Q`) sortait de
/// l'échiquier et lisait la pile jusqu'à la page de garde. Pour le joueur : quitter une partie de
/// Barricades au mauvais moment, puis ouvrir une variante, faisait planter l'app.
///
/// Ce test échoue de la seule façon possible tant que la commande part : le process de test PLANTE, avec
/// cette signature. C'est brutal, et c'est voulu — aucune autre trace de la commande en trop n'est
/// observable de l'extérieur.
@Suite(.serialized)
@MainActor
struct FairyStaleCommandTests {

    private static let ordinaryStart = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"

    @Test("Une position demandée à un moteur arrêté n'attend pas le moteur suivant")
    func aQueryOnAStoppedEngineLeavesNothingBehind() async throws {
        try await EngineIntegrationGate.shared.withExclusiveAccess {
            // Un contrôleur jamais démarré est dans l'état d'un contrôleur arrêté : il ne tient pas le moteur.
            let stopped = FairyEngineController()
            let nothing = await stopped.queryPosition(startFEN: BarricadesConfiguration.startFEN, uciLog: [])
            #expect(nothing == nil, "un moteur arrêté ne rend aucune position")

            // Le moteur suivant, aux échecs ordinaires : il ne doit rien trouver en file à son démarrage.
            let engine = FairyEngineController()
            var started = await engine.start(variant: "chess")
            if !started { started = await engine.start(variant: "chess") }
            try #require(started, "le moteur n'a pas démarré, même au second essai")

            var query = await engine.queryPosition(startFEN: Self.ordinaryStart, uciLog: [])
            if query == nil { query = await engine.queryPosition(startFEN: Self.ordinaryStart, uciLog: []) }
            #expect(query?.legalMoves.count == 20, "le moteur suivant doit répondre normalement")
            await engine.stop()
        }
    }
}
