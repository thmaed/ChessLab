import Foundation

/// Le détail coup par coup d'un essai (01/12/2026), rangé dans ``GuessAttemptRecord/detail`` : DEUX lettres par coup
/// deviné, le verdict puis la qualité du coup du maître (« - » quand le moteur n'a rien dit). Court, lisible, et le
/// même des deux côtés : Android écrit les mêmes lettres (`GuessDetail.kt`), le fichier `.clab` les emporte.
enum GuessDetail {
    struct Move: Equatable {
        var verdict: GuessTheMove.Verdict
        var masterQuality: MoveQuality?
    }

    static func verdictCode(_ verdict: GuessTheMove.Verdict) -> Character {
        switch verdict {
        case .master: "m"
        case .better: "b"
        case .equal: "e"
        case .close: "c"
        case .inaccurate: "i"
        case .wrong: "w"
        case .revealed: "r"
        }
    }

    static func qualityCode(_ quality: MoveQuality?) -> Character {
        switch quality {
        case .brilliant: "B"
        case .great: "G"
        case .best: "S"
        case .excellent: "E"
        case .good: "O"
        case .book: "K"
        case .inaccuracy: "I"
        case .mistake: "M"
        case .miss: "X"
        case .blunder: "U"
        case nil: "-"
        }
    }

    private static let verdicts: [Character: GuessTheMove.Verdict] = Dictionary(uniqueKeysWithValues:
        [GuessTheMove.Verdict.master, .better, .equal, .close, .inaccurate, .wrong, .revealed].map { (verdictCode($0), $0) })
    private static let qualities: [Character: MoveQuality] = Dictionary(uniqueKeysWithValues:
        MoveQuality.allCases.map { (qualityCode($0), $0) })

    static func encode(_ answers: [GuessTheMove.Answer]) -> String {
        String(answers.flatMap { [verdictCode($0.verdict), qualityCode($0.masterQuality)] })
    }

    /// Les coups d'un détail ; une paire illisible (version future, fichier abîmé) est sautée, pas fatale.
    static func decode(_ text: String) -> [Move] {
        let characters = Array(text)
        return stride(from: 0, to: characters.count - 1, by: 2).compactMap { index in
            guard let verdict = verdicts[characters[index]] else { return nil }
            return Move(verdict: verdict, masterQuality: qualities[characters[index + 1]])
        }
    }
}

/// Les statistiques détaillées de « Coup de maître » (01/12/2026) : la courbe, vos réponses, les moments clés, puis
/// par maître, par époque et par ouverture, et la collection. PUR (essais + recueil → bilan), testable ; même calcul
/// qu'Android (`GuessInsights.kt`).
struct GuessInsights: Equatable {
    /// Une partie jouée, dans l'ordre : sa part des points et la moyenne glissante des ``rollingWindow`` dernières.
    struct Point: Equatable {
        var index: Int
        var percent: Int
        var rolling: Int
    }

    /// Une ligne d'une répartition (maître, époque, ouverture) : points sur le maximum, coups devinés, parties.
    struct Share: Equatable {
        var points = 0
        var maxPoints = 0
        var games = 0
        var percent: Int { GuessStats.percent(points, maxPoints) }
        var moves: Int { maxPoints / GuessTheMove.maxPointsPerMove }
    }

    struct MasterShare: Equatable {
        var name: String
        var share: Share
    }

    struct EraShare: Equatable {
        var era: MasterGameLibrary.Era
        var share: Share
    }

    struct FamilyShare: Equatable {
        var family: MasterGameLibrary.EcoFamily
        var share: Share
    }

    var history: [Point]
    /// Coups au détail connu (essais depuis le 01/12/2026), et leur répartition par verdict.
    var detailedMoves: Int
    var verdicts: [GuessTheMove.Verdict: Int]
    /// Les coups « !! » et « ! » du maître, et ceux que vous avez trouvés (verdict juste).
    var brilliantTotal: Int
    var brilliantFound: Int
    /// Les erreurs du maître (« ?! », « ? », « ?? », occasion manquée), et celles que vous avez corrigées (un coup
    /// meilleur que le sien).
    var masterErrorsTotal: Int
    var masterErrorsImproved: Int
    /// Les maîtres du recueil sur lesquels vous avez deviné au moins ``minimumMovesPerMaster`` coups, du mieux lu au
    /// plus résistant.
    var masters: [MasterShare]
    var eras: [EraShare]
    var families: [FamilyShare]
    /// La collection : parties du recueil jouées (au moins une fois) et leur total, de même pour les célèbres et les
    /// maîtres ; les parties importées jouées.
    var libraryPlayed: Int
    var libraryTotal: Int
    var famousPlayed: Int
    var famousTotal: Int
    var mastersMet: Int
    var mastersTotal: Int
    var importedPlayed: Int

    static let rollingWindow = 5
    static let minimumMovesPerMaster = 15

    /// `nil` tant qu'aucune partie n'a été jouée. `keys` : la clé de score de chaque partie de `games`, dans le même
    /// ordre (``MasterGameLibrary/scoreKeys`` pour le recueil).
    static func compute(_ records: [GuessAttemptRecord], games: [MasterGame], keys: [String],
                        masters: [MasterGameLibrary.Player]) -> GuessInsights? {
        let played = records.filter { $0.maxPoints > 0 }.sorted { $0.playedAt < $1.playedAt }
        guard !played.isEmpty else { return nil }

        // La courbe.
        let percents = played.map { GuessStats.percent($0.points, $0.maxPoints) }
        let history = percents.indices.map { index in
            let window = percents[max(0, index - rollingWindow + 1)...index]
            let rolling = Int((Double(window.reduce(0, +)) / Double(window.count)).rounded())
            return Point(index: index + 1, percent: percents[index], rolling: rolling)
        }

        // Vos réponses et les moments clés : seulement les essais au détail connu.
        var verdicts: [GuessTheMove.Verdict: Int] = [:]
        var detailed = 0, brilliant = 0, brilliantFound = 0, errors = 0, improved = 0
        for record in played {
            for move in GuessDetail.decode(record.detail) {
                detailed += 1
                verdicts[move.verdict, default: 0] += 1
                switch move.masterQuality {
                case .brilliant, .great:
                    brilliant += 1
                    if move.verdict.isRight { brilliantFound += 1 }
                case .inaccuracy, .mistake, .miss, .blunder:
                    errors += 1
                    if move.verdict == .better { improved += 1 }
                default:
                    break
                }
            }
        }

        // Par partie du recueil.
        var byKey: [String: MasterGame] = [:]
        for (game, key) in zip(games, keys) where byKey[key] == nil { byKey[key] = game }
        let masterNames = Set(masters.map(\.name))
        var perMaster: [String: Share] = [:]
        var perEra: [MasterGameLibrary.Era: Share] = [:]
        var perFamily: [MasterGameLibrary.EcoFamily: Share] = [:]
        var playedKeys = Set<String>()
        var importedKeys = Set<String>()
        func add(_ record: GuessAttemptRecord, to share: inout Share, newGame: Bool) {
            share.points += record.points
            share.maxPoints += record.maxPoints
            if newGame { share.games += 1 }
        }
        for record in played {
            guard let game = byKey[record.gameKey] else { importedKeys.insert(record.gameKey); continue }
            let newGame = playedKeys.insert(record.gameKey).inserted
            for name in Set([game.white, game.black]) where masterNames.contains(name) {
                add(record, to: &perMaster[name, default: Share()], newGame: newGame)
            }
            if let era = game.era { add(record, to: &perEra[era, default: Share()], newGame: newGame) }
            if let family = game.ecoFamily { add(record, to: &perFamily[family, default: Share()], newGame: newGame) }
        }

        let ranked = perMaster
            .filter { $0.value.moves >= minimumMovesPerMaster }
            .map { MasterShare(name: $0.key, share: $0.value) }
            .sorted { ($0.share.percent, $0.share.moves, $1.name) > ($1.share.percent, $1.share.moves, $0.name) }
        let libraryKeys = Set(keys)
        let famousKeys = Set(zip(games, keys).filter { $0.0.isFamous }.map(\.1))
        return GuessInsights(
            history: history,
            detailedMoves: detailed,
            verdicts: verdicts,
            brilliantTotal: brilliant,
            brilliantFound: brilliantFound,
            masterErrorsTotal: errors,
            masterErrorsImproved: improved,
            masters: ranked,
            eras: MasterGameLibrary.Era.allCases.compactMap { era in perEra[era].map { EraShare(era: era, share: $0) } },
            families: MasterGameLibrary.EcoFamily.allCases.compactMap { family in
                perFamily[family].map { FamilyShare(family: family, share: $0) }
            },
            libraryPlayed: playedKeys.count,
            libraryTotal: libraryKeys.count,
            famousPlayed: playedKeys.intersection(famousKeys).count,
            famousTotal: famousKeys.count,
            mastersMet: perMaster.count,
            mastersTotal: masters.count,
            importedPlayed: importedKeys.count
        )
    }

    /// Les mieux lus et les plus résistants, sans doublon : jusqu'à `count` de chaque côté.
    func masterExtremes(count: Int = 3) -> (best: [MasterShare], toughest: [MasterShare]) {
        guard masters.count > count else { return (masters, []) }
        let best = Array(masters.prefix(count))
        let toughest = Array(masters.suffix(min(count, masters.count - count)).reversed())
        return (best, toughest)
    }
}

extension GuessInsights {
    /// L'échelle du graphique de progression : de 0 à 100 % tant que peu de parties sont jouées ; sinon resserrée de dix
    /// points autour des extrêmes (points et moyenne), par paliers de dix, avec au moins 40 points d'amplitude.
    var chartRange: ClosedRange<Double> { Self.chartRange(history: history) }

    static func chartRange(history: [Point]) -> ClosedRange<Double> {
        guard history.count >= 4 else { return 0...100 }
        let values = history.flatMap { [$0.percent, $0.rolling] }
        var low = Double(((values.min() ?? 0) / 10) * 10) - 10
        var high = Double((((values.max() ?? 100) + 9) / 10) * 10) + 10
        low = max(0, low); high = min(100, high)
        if high - low < 40 {
            let missing = 40 - (high - low)
            low = max(0, low - missing / 2); high = min(100, low + 40)
            low = max(0, high - 40)
        }
        return low...high
    }
}

extension ClosedRange where Bound == Double {
    /// Trois repères : le bas, le milieu, le haut.
    var axisValues: [Double] { [lowerBound, (lowerBound + upperBound) / 2, upperBound] }
}
