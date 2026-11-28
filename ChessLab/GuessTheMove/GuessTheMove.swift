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

    /// Quel camp devine-t-on ?
    enum Side: String, CaseIterable, Codable, Hashable {
        case white, black, both

        func includes(_ color: Piece.Color) -> Bool {
            switch self {
            case .white: color == .white
            case .black: color == .black
            case .both: true
            }
        }
    }

    /// Les réglages d'une partie à deviner.
    struct Settings: Codable, Hashable {
        var side: Side = .both
        /// Le premier coup à deviner (numérotation des coups, pas des demi-coups) : 7 = les six premiers coups
        /// des deux camps sont joués d'office.
        var startMove: Int = Settings.defaultStartMove

        static let defaultStartMove = 7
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
        }

        /// Les demi-coups à deviner, selon les réglages. Le dernier coup d'une partie se devine aussi : c'est
        /// souvent le plus beau.
        func guessIndices(_ settings: Settings) -> [Int] {
            plies.indices.filter {
                plies[$0].moveNumber >= settings.startMove && settings.side.includes(plies[$0].mover)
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

        var points: Int {
            switch self {
            case .master, .better, .equal: 3
            case .close: 2
            case .inaccurate: 1
            case .wrong, .revealed: 0
            }
        }
    }

    static let maxPointsPerMove = 3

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
        /// Le meilleur coup du moteur, quand ce n'est ni celui du maître ni le vôtre.
        var engineBestSAN: String?
        /// Pourquoi votre coup était moins bon : la phrase de l'explicateur de l'analyse, quand il en trouve une.
        var explanation: String?
    }

    struct Summary: Equatable {
        var right: Int
        var wrong: Int
        var points: Int
        var maxPoints: Int

        init(_ answers: [Answer]) {
            right = answers.filter(\.verdict.isRight).count
            wrong = answers.count - right
            points = answers.reduce(0) { $0 + $1.verdict.points }
            maxPoints = answers.count * GuessTheMove.maxPointsPerMove
        }

        /// Part des points obtenus, 0...100.
        var percent: Int { maxPoints == 0 ? 0 : Int((Double(points) / Double(maxPoints) * 100).rounded()) }
    }
}
