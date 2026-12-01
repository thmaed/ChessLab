import ChessKit
import Foundation

/// « Devinez le coup » (28/11/2026, idée de Ron d'après le *Solitaire Chess* de Pandolfini) : on rejoue une
/// partie de maître en cachant la suite et on devine, coup après coup, ce que le maître a joué. Stockfish dit
/// si un autre coup valait celui du maître.
///
/// Ce fichier est la partie PURE du module : la ligne de la partie, les coups à deviner, le verdict et le
/// barème. Ni moteur ni vue — tout se vérifie en test. Pendant Android : `GuessTheMove.kt`.
///
/// Décisions (réponses de Ron, 28/11/2026) :
/// - le camp à deviner se CHOISIT : Blancs, Noirs ou les deux ;
/// - on commence au coup 7 par défaut (les six premiers sont joués d'office), réglable ;
/// - pas d'estimation de niveau : le bilan compte les coups JUSTES et les coups FAUX, et dit pourquoi ;
/// - le barème vient du moteur, pas d'une table écrite à la main : il vaut pour n'importe quelle partie.
enum GuessTheMove {

    /// Quel camp devine-t-on ? `winner` : le camp qui a gagné (idée de Ron, 29/11/2026), les deux sur une nulle.
    enum Side: String, CaseIterable, Codable, Hashable {
        case white, black, both, winner

        /// Le camp réel, une fois le résultat connu.
        func resolved(result: String?) -> Side {
            guard self == .winner else { return self }
            switch result {
            case "1-0": return .white
            case "0-1": return .black
            default: return .both
            }
        }

        func includes(_ color: Piece.Color) -> Bool {
            switch self {
            case .white: color == .white
            case .black: color == .black
            case .both, .winner: true
            }
        }
    }

    /// Un MOMENT CLÉ (idée de Ron, 29/11/2026) : un coup du maître que Stockfish annote — « !! », « ! », « ?! »,
    /// « ? », « ?? » ou l'occasion manquée. Ron ne devine que ceux-là et suit les autres pour comprendre le plan.
    static func isKeyMoment(_ quality: MoveQuality?) -> Bool {
        switch quality {
        case .brilliant, .great, .inaccuracy, .mistake, .miss, .blunder: true
        default: false
        }
    }

    /// Les réglages d'une partie à deviner.
    struct Settings: Codable, Hashable {
        var side: Side = .both
        /// Le premier coup à deviner (numérotation des coups, pas des demi-coups) : 7 = les six premiers coups
        /// des deux camps sont joués d'office.
        var startMove: Int = Settings.defaultStartMove
        /// Ne deviner que les moments clés (``isKeyMoment(_:)``) ; les autres coups se jouent d'office. Parties du
        /// recueil seulement : il faut le précalcul (``MasterEngineTable``).
        var keyMomentsOnly = false

        static let defaultStartMove = 7

        init(side: Side = .both, startMove: Int = Settings.defaultStartMove, keyMomentsOnly: Bool = false) {
            self.side = side
            self.startMove = startMove
            self.keyMomentsOnly = keyMomentsOnly
        }

        /// Une session enregistrée AVANT les moments clés se relit (le champ manque).
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            side = try c.decodeIfPresent(Side.self, forKey: .side) ?? .both
            startMove = try c.decodeIfPresent(Int.self, forKey: .startMove) ?? Settings.defaultStartMove
            keyMomentsOnly = try c.decodeIfPresent(Bool.self, forKey: .keyMomentsOnly) ?? false
        }
    }

    /// Un demi-coup de la partie du maître.
    struct Ply: Equatable, Hashable {
        /// La position AVANT le coup.
        var fenBefore: String
        var san: String
        var lan: String
        var mover: Piece.Color
        /// Numéro du coup (1. e4 e5 : tous deux au coup 1).
        var moveNumber: Int
    }

    /// La ligne principale d'une partie, prête à rejouer. `nil` si le PGN ne se lit pas ou commence ailleurs
    /// qu'à la position initiale (une partie à avantage ou une finale n'a rien d'une partie de maître).
    struct Line: Equatable, Hashable {
        var plies: [Ply]
        var white: String
        var black: String
        var event: String?
        var year: Int?
        var result: String?
        /// Comment la partie s'est terminée (29/11/2026) : voir ``GuessTheMove/outcome(state:result:termination:)``.
        /// `nil` si le résultat manque ou si la partie n'a pas pu être lue jusqu'au bout.
        var outcome: GameOutcome?

        init?(pgn: String) {
            let tags = PGNLoader.tags(of: pgn)
            if !tags.fen.isEmpty { return nil }
            let tokens = PGNLoader.movetext(of: pgn)
            var board = Board(position: .standard)
            var plies: [Ply] = []
            for token in tokens {
                let position = board.position
                guard let move = SAN.move(token, in: position) else { break }
                let fen = position.fen
                let mover = position.sideToMove
                let number = position.clock.fullmoves
                guard var made = board.move(pieceAt: move.start, to: move.end) else { break }
                if case .promotion = board.state {
                    made = board.completePromotion(of: made, to: move.promotedPiece?.kind ?? .queen)
                }
                plies.append(Ply(fenBefore: fen, san: made.san, lan: made.lan, mover: mover, moveNumber: number))
            }
            guard !plies.isEmpty else { return nil }
            self.plies = plies
            self.white = tags.white.isEmpty ? "?" : tags.white
            self.black = tags.black.isEmpty ? "?" : tags.black
            self.event = tags.event.isEmpty ? nil : tags.event
            self.year = Int(tags.date.prefix(4))
            self.result = tags.result.isEmpty ? nil : tags.result
            self.outcome = plies.count == tokens.count
                ? GuessTheMove.outcome(state: board.state, result: tags.result,
                                       termination: GuessTheMove.tag("Termination", in: pgn))
                : nil
        }

        /// Les demi-coups à deviner, selon les réglages. Le dernier coup d'une partie se devine aussi : c'est
        /// souvent le plus beau.
        func guessIndices(_ settings: Settings) -> [Int] {
            let side = settings.side.resolved(result: result)
            return plies.indices.filter {
                plies[$0].moveNumber >= settings.startMove && side.includes(plies[$0].mover)
            }
        }

        /// Le premier demi-coup HORS théorie (table d'ouvertures de l'app), `nil` si toute la partie y reste.
        func theoryExitIndex(book: [EcoOpening]) -> Int? {
            var path: [String] = []
            for (index, ply) in plies.enumerated() {
                path.append(ply.san)
                if !EcoOpeningLookup.isInBook(path, in: book) { return index }
            }
            return nil
        }
    }

    /// Comment une partie s'est terminée (29/11/2026, demande de l'utilisateur) : mat, pat, répétition, matériel
    /// insuffisant ou 50 coups se lisent sur l'échiquier final. Sinon, le résultat décide : une partie gagnée sans
    /// mat est un ABANDON du perdant (au temps si l'en-tête `Termination` le dit : « Time forfeit » de Lichess,
    /// « won on time » de Chess.com), une nulle sans motif sur l'échiquier un ACCORD MUTUEL (sauf motif écrit dans
    /// `Termination`). `nil` sans résultat. Pendant de `GuessTheMove.outcome` (Android).
    static func outcome(state: Board.State, result: String, termination: String) -> GameOutcome? {
        if let outcome = GameOutcome.fromBoardState(state) { return outcome }
        let reason = termination.lowercased()
        switch result {
        case "1-0", "0-1":
            let onTime = reason.contains("time") || reason.contains("temps")
            return GameOutcome(winner: result == "1-0" ? .white : .black, reason: onTime ? .timeout : .resignation)
        case "1/2-1/2":
            if reason.contains("repetition") { return GameOutcome(winner: nil, reason: .draw(.repetition)) }
            if reason.contains("insufficient") { return GameOutcome(winner: nil, reason: .draw(.insufficientMaterial)) }
            if reason.contains("stalemate") { return GameOutcome(winner: nil, reason: .draw(.stalemate)) }
            if reason.contains("50") || reason.contains("fifty") { return GameOutcome(winner: nil, reason: .draw(.fiftyMoves)) }
            return GameOutcome(winner: nil, reason: .drawByAgreement)
        default:
            return nil
        }
    }

    /// La valeur d'un en-tête PGN que ``PGNLoader/tags(of:)`` ne lit pas (`Termination`), "" s'il manque.
    static func tag(_ name: String, in pgn: String) -> String {
        let prefix = "[\(name) \""
        guard let line = pgn.split(separator: "\n").first(where: { $0.hasPrefix(prefix) }),
              let close = line.lastIndex(of: "\""), close >= line.index(line.startIndex, offsetBy: prefix.count)
        else { return "" }
        return String(line[line.index(line.startIndex, offsetBy: prefix.count)..<close])
    }

    /// La position de la vignette d'une partie importée (le recueil l'a déjà, dans son en-tête `Thumb`) : celle
    /// du 12e coup, ou la dernière d'une partie plus courte. Même règle que `build_collection.py`.
    static let thumbnailPlies = 22

    static func thumbnailFEN(pgn: String) -> String? {
        guard PGNLoader.tags(of: pgn).fen.isEmpty else { return nil }
        var board = Board(position: .standard)
        for token in PGNLoader.movetext(of: pgn).prefix(thumbnailPlies) {
            guard let move = SAN.move(token, in: board.position),
                  var made = board.move(pieceAt: move.start, to: move.end) else { break }
            if case .promotion = board.state {
                made = board.completePromotion(of: made, to: move.promotedPiece?.kind ?? .queen)
            }
            _ = made
        }
        return board.position.fen
    }

    // MARK: Le verdict

    /// Ce que vaut le coup deviné, comparé à celui du maître.
    enum Verdict: String, Codable, Hashable {
        /// Le coup du maître.
        case master
        /// Un autre coup, nettement MEILLEUR que celui du maître (selon Stockfish).
        case better
        /// Un autre coup, aussi bon que celui du maître.
        case equal
        /// Un peu moins bon.
        case close
        /// Une imprécision par rapport au coup du maître.
        case inaccurate
        /// Nettement moins bon.
        case wrong
        /// On a demandé la réponse.
        case revealed

        /// Juste ou faux — le compte que fait Ron. « Aussi bon que le maître » est juste.
        var isRight: Bool {
            switch self {
            case .master, .better, .equal: true
            case .close, .inaccurate, .wrong, .revealed: false
            }
        }

        /// Le barème (29/11/2026, mesuré sur 1 868 coups avec Maia-3 et Stockfish) : le coup du maître et un coup
        /// MEILLEUR valent 3 ; « aussi bon » reste juste mais vaut 2, pour que deviner le maître paie davantage ;
        /// « presque » 1 ; une imprécision ne rapporte plus rien. L'ancien barème (3/3/3/2/1/0) donnait 31 % des
        /// points à un joueur tirant ses coups au hasard, et 68 % à un joueur de 1100.
        var points: Int {
            switch self {
            case .master, .better: 3
            case .equal: 2
            case .close: 1
            case .inaccurate, .wrong, .revealed: 0
            }
        }
    }

    static let maxPointsPerMove = 3

    /// Les meilleurs coups de Stockfish montrés dans le verdict. Le précalcul en connaît six (01/12/2026), qui
    /// servent tous à juger le coup joué sans calcul ; l'écran n'en garde que trois, comme avant.
    static let shownEngineMoves = 3

    /// Le verdict d'un coup deviné. Les probabilités de gain sont celles du JOUEUR AU TRAIT (0...100), après
    /// le coup deviné et après celui du maître, dans la même position. Mêmes seuils que la classification des
    /// coups de l'analyse (``MoveClassifier``) : moins de 2 points d'écart, c'est le même coup.
    static func verdict(userLAN: String, masterLAN: String, userWin: Double?, masterWin: Double?) -> Verdict {
        if userLAN == masterLAN { return .master }
        guard let userWin, let masterWin else { return .wrong }
        let loss = masterWin - userWin
        if loss <= -MoveClassifier.excellentThreshold { return .better }
        if loss < MoveClassifier.excellentThreshold { return .equal }
        if loss < MoveClassifier.inaccuracyThreshold { return .close }
        if loss < MoveClassifier.mistakeThreshold { return .inaccurate }
        return .wrong
    }

    /// Le score d'un moteur (centipions ou mat, POV du joueur au trait) en probabilité de gain du même joueur.
    static func winPercent(cp: Int, mate: Int?) -> Double {
        if let mate { return EvalConversion.winPercentage(mate: mate) }
        return EvalConversion.winPercentage(cp: cp)
    }

    // MARK: Le bilan

    /// Une réponse, telle que le bilan la raconte.
    struct Answer: Equatable, Hashable {
        var plyIndex: Int
        var moveNumber: Int
        var mover: Piece.Color
        var masterSAN: String
        var userSAN: String?
        var verdict: Verdict
        /// La qualité du coup du MAÎTRE (« !! », « ! », « ?! »…) selon Stockfish, quand le calcul a abouti.
        var masterQuality: MoveQuality?
        /// Les meilleurs coups de Stockfish (trois pour une partie du recueil, idée de Ron ; deux sinon), quand le
        /// maître n'a pas joué le meilleur ou que vous avez joué un autre coup. Vide sinon.
        var engineTop: [EngineMove] = []
        /// Pourquoi votre coup était moins bon : la phrase de l'explicateur de l'analyse, quand il en trouve une.
        var explanation: String?
    }

    /// Un coup de Stockfish et sa valeur, du point de vue du joueur au trait (« +1,2 », « #3 »).
    struct EngineMove: Equatable, Hashable {
        var san: String
        var eval: String

        static func evalText(cp: Int, mate: Int?) -> String {
            if let mate { return mate > 0 ? "#\(mate)" : "\u{2212}#\(-mate)" }
            let pawns = Double(cp) / 100
            let text = abs(pawns).formatted(.number.precision(.fractionLength(1)))
            if pawns >= 0.05 { return "+\(text)" }
            if pawns <= -0.05 { return "\u{2212}\(text)" }
            return 0.0.formatted(.number.precision(.fractionLength(1)))
        }
    }

    struct Summary: Equatable {
        var right: Int
        var wrong: Int
        /// Les coups du maître trouvés tels quels (comptés aussi dans `right`).
        var master: Int
        var points: Int
        var maxPoints: Int

        init(_ answers: [Answer]) {
            right = answers.filter(\.verdict.isRight).count
            master = answers.filter { $0.verdict == .master }.count
            wrong = answers.count - right
            points = answers.reduce(0) { $0 + $1.verdict.points }
            maxPoints = answers.count * GuessTheMove.maxPointsPerMove
        }

        /// Part des points obtenus, 0...100.
        var percent: Int { maxPoints == 0 ? 0 : Int((Double(points) / Double(maxPoints) * 100).rounded()) }
    }
}
