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

    /// Budget d'une question : trois fois celui de la classification des coups de l'analyse — on pose bien
    /// moins de questions qu'une revue de partie, et le verdict doit tenir.
    private var nodes: Int {
        max(1, Int(Double(DevicePerformance.classificationNodeBudget * 3) * ThermalMonitor.shared.nodeFactor))
    }
    private var capMs: Int { DevicePerformance.classificationCapMs * 2 }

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
        await engine.synchronize()
        await engine.send(.setoption(id: "MultiPV", value: "\(multipv)"))
        await engine.send(.position(.fen(fen)))
        let responses = await engine.responseStream
        await engine.send(.go(nodes: nodes, movetime: capMs, searchmoves: searchmoves))

        let outcome = await EngineWatchdog.run(deadlineMs: capMs + EngineWatchdog.graceMs) {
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
