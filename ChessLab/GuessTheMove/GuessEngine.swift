import Foundation

/// Stockfish pour « Devinez le coup » : une recherche par question, éventuellement RESTREINTE à un coup
/// (`searchmoves`) — c'est ainsi qu'on obtient la valeur du coup du maître et celle du coup deviné, depuis la
/// même position et au même budget. Même discipline que l'analyse (``AnalysisViewModel`` `rankedEval`) :
/// barrière avant la recherche, abonnement AVANT le `go`, chien de garde.
///
/// Les scores sont du point de vue du JOUEUR AU TRAIT dans la position cherchée (convention UCI).
@MainActor
final class GuessEngine {
    struct Line: Equatable {
        var lan: String
        var pv: [String]
        /// Centipions POV du trait ; un mat vaut ±10 000.
        var cp: Int
        var mate: Int?
        var winPercent: Double { GuessTheMove.winPercent(cp: cp, mate: mate) }
    }

    private let engine = EngineController()
    private(set) var isRunning = false

    /// Budget d'une recherche, le MÊME sur tous les appareils et sans freinage thermique (29/11/2026) : avec un
    /// seul cœur (``start()``) et la mémoire vidée avant chaque recherche, le même coup reçoit le même verdict à
    /// chaque fois, sur iPhone comme sur Android (vérifié sur 214 coups, études moteur du 29/11). 600 000 nœuds :
    /// aussi juste que 900 000 face à une référence profonde, et ~1 s sur un iPhone 11.
    static let nodes = 600_000
    /// Filet de sécurité seulement : un plafond atteint rend le résultat non reproductible, il doit rester rare.
    static let capMs = 5_000

    func start() async -> Bool {
        isRunning = await engine.start()
        return isRunning
    }

    func stop() async {
        await engine.stop()
        isRunning = false
    }

    /// Les `multipv` meilleures lignes (rang → ligne), limitées à `searchmoves` s'il est donné. Vide si le
    /// moteur n'a rien rendu à temps.
    func search(fen: String, searchmoves: [String]? = nil, multipv: Int = 1) async -> [Int: Line] {
        guard isRunning else { return [:] }
        let engine = self.engine
        await engine.send(.ucinewgame)   // mémoire vidée : le résultat ne dépend pas des recherches d'avant
        await engine.synchronize()
        await engine.send(.setoption(id: "MultiPV", value: "\(multipv)"))
        await engine.send(.position(.fen(fen)))
        let responses = await engine.responseStream
        await engine.send(.go(nodes: Self.nodes, movetime: Self.capMs, searchmoves: searchmoves))

        let outcome = await EngineWatchdog.run(deadlineMs: Self.capMs + EngineWatchdog.graceMs) {
            _ = engine  // capture de MAINTIEN, comme dans l'analyse
            var lines: [Int: Line] = [:]
            for await response in responses {
                switch response {
                case let .info(info):
                    guard let pv = info.pv, let first = pv.first else { break }
                    let rank = info.multipv ?? 1
                    let cp: Int
                    if let mate = info.score?.mate {
                        cp = mate > 0 ? 10_000 : -10_000
                    } else if let scoreCp = info.score?.cp {
                        cp = Int(scoreCp)
                    } else {
                        break
                    }
                    lines[rank] = Line(lan: first, pv: pv, cp: cp, mate: info.score?.mate.map { Int($0) })
                case .bestmove:
                    return lines
                default:
                    break
                }
            }
            return lines
        }
        if case let .finished(lines) = outcome { return lines }
        return [:]
    }
}
