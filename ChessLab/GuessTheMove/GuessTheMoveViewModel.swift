import ChessKit
import Foundation
import Observation
import SwiftUI

/// L'écran de jeu de « Devinez le coup ».
///
/// ## L'enchaînement
///
/// 1. Les coups AVANT le premier coup à deviner sont joués d'office, sans animation (l'ouverture).
/// 2. À un coup à deviner, Stockfish calcule EN COULISSE, pendant qu'on réfléchit : le meilleur coup (et le
///    deuxième, pour savoir si le coup du maître était le seul bon) et la valeur du coup du maître.
/// 3. On joue son coup. Si c'est celui du maître, le verdict est immédiat ; sinon le moteur évalue le coup
///    proposé depuis la même position, au même budget, et on compare.
/// 4. Le verdict s'affiche avec des flèches (le coup du maître en vert, le vôtre, le meilleur du moteur) ;
///    « Continuer » joue le coup du maître, puis la réponse adverse si on ne devine qu'un camp.
///
/// Sans moteur (il n'a pas démarré), le jeu continue : seul le coup du maître est alors compté juste.
/// Pendant Android : `GuessTheMoveViewModel.kt`.
@Observable
@MainActor
final class GuessTheMoveViewModel {
    enum Phase: Equatable {
        case starting
        /// Des coups se jouent d'eux-mêmes (réponses adverses).
        case replaying
        case awaitingGuess
        /// Le coup est posé, le moteur le juge.
        case evaluating
        case verdict
        case finished
    }

    let line: GuessTheMove.Line
    let settings: GuessTheMove.Settings
    let pgn: String
    let guessIndices: [Int]
    /// Le premier demi-coup hors théorie, pour le bilan.
    let theoryExitIndex: Int?

    private(set) var board = Board(position: .standard)
    /// Le prochain demi-coup de la partie : la position affichée est celle d'AVANT `plies[plyIndex]`.
    private(set) var plyIndex = 0
    private(set) var lastMove: Move?
    private(set) var phase: Phase = .starting
    private(set) var answers: [GuessTheMove.Answer] = []
    /// Le verdict affiché (phase `.verdict`).
    private(set) var current: GuessTheMove.Answer?
    private(set) var engineUnavailable = false
    var selectedSquare: Square?
    var legalTargetSquares: [Square] = []

    /// Les flèches du verdict : coup du maître (vert), coup proposé, meilleur coup du moteur.
    private(set) var hintMoves: [HintMove] = []

    private let engine = GuessEngine()
    private struct Prefetch {
        var best: [Int: GuessEngine.Line]
        var master: GuessEngine.Line?
    }
    private var prefetch: Task<Prefetch, Never>?
    private var work: Task<Void, Never>?
    /// Le coup proposé, pour la flèche du verdict.
    private var proposedLAN: String?
    private var engineBestLAN: String?

    var orientation: Piece.Color { settings.side == .black ? .black : .white }
    var summary: GuessTheMove.Summary { GuessTheMove.Summary(answers) }
    /// Rang du coup à deviner en cours (1-based) et leur nombre.
    var progress: (current: Int, total: Int) {
        (min(answers.count + 1, guessIndices.count), guessIndices.count)
    }
    var currentPly: GuessTheMove.Ply? { line.plies.indices.contains(plyIndex) ? line.plies[plyIndex] : nil }
    /// Les coups déjà joués, pour le fil de la partie.
    var playedPlies: ArraySlice<GuessTheMove.Ply> { line.plies.prefix(plyIndex) }
    /// La réponse donnée à un demi-coup, s'il a été deviné.
    func answer(at plyIndex: Int) -> GuessTheMove.Answer? { answers.first { $0.plyIndex == plyIndex } }
    /// Le camp au trait dans la position affichée.
    var sideToMove: Piece.Color { board.position.sideToMove }
    var acceptsMove: Bool { phase == .awaitingGuess }

    init?(pgn: String, settings: GuessTheMove.Settings) {
        guard let line = GuessTheMove.Line(pgn: pgn) else { return nil }
        self.line = line
        self.settings = settings
        self.pgn = pgn
        self.guessIndices = line.guessIndices(settings)
        self.theoryExitIndex = line.theoryExitIndex(book: EcoOpeningLoader.bookLines)
        // L'ouverture, d'office et sans animation.
        let firstGuess = guessIndices.first ?? line.plies.count
        while plyIndex < firstGuess { applyMasterPly() }
    }

    // MARK: Cycle de vie

    func start(startsEngine: Bool = true) {
        guard phase == .starting else { return }
        work = Task { [weak self] in
            guard let self else { return }
            if startsEngine {
                let ok = await self.engine.start()
                self.engineUnavailable = !ok
            } else {
                self.engineUnavailable = true
            }
            self.beginGuessOrFinish()
        }
    }

    func handleDisappear() {
        work?.cancel()
        prefetch?.cancel()
        Task { [engine] in await engine.stop() }
    }

    // MARK: Saisie

    func selectSquare(_ square: Square) {
        guard acceptsMove else { return }
        if let selected = selectedSquare {
            if legalTargetSquares.contains(square) {
                attemptMove(from: selected, to: square)
                return
            }
            clearSelection()
        }
        if let piece = board.position.piece(at: square), piece.color == board.position.sideToMove {
            selectedSquare = square
            legalTargetSquares = board.legalMoves(forPieceAt: square)
        }
    }

    func clearSelection() {
        selectedSquare = nil
        legalTargetSquares = []
    }

    /// Un coup proposé. La promotion prend la pièce du maître s'il a promu sur la même case, une dame sinon :
    /// on ne fait pas choisir une pièce pour un coup qu'on devine.
    func attemptMove(from start: Square, to end: Square) {
        guard acceptsMove, let ply = currentPly,
              board.position.piece(at: start)?.color == board.position.sideToMove,
              board.canMove(pieceAt: start, to: end)
        else {
            Haptics.illegal()
            clearSelection()
            return
        }
        clearSelection()
        var scratch = board
        guard var made = scratch.move(pieceAt: start, to: end) else { return }
        if case .promotion = scratch.state {
            let masterPromotion = ply.lan.count == 5 && ply.lan.hasPrefix(start.notation + end.notation)
                ? Piece.Kind(promotionLetter: ply.lan.last!) : nil
            made = scratch.completePromotion(of: made, to: masterPromotion ?? .queen)
        }
        Haptics.move()
        judge(userLAN: made.lan, userSAN: made.san, boardAfterUser: scratch)
    }

    /// « Montrer le coup » : la réponse, comptée fausse.
    func reveal() {
        guard acceptsMove else { return }
        clearSelection()
        judge(userLAN: nil, userSAN: nil, boardAfterUser: nil)
    }

    /// Après le verdict : le coup du maître est joué, puis les réponses adverses jusqu'au coup suivant à deviner.
    func continueAfterVerdict() {
        guard phase == .verdict else { return }
        current = nil
        hintMoves = []
        applyMasterPly()
        Haptics.move()
        phase = .replaying
        work = Task { [weak self] in
            guard let self else { return }
            while self.plyIndex < self.line.plies.count, !self.guessIndices.contains(self.plyIndex) {
                try? await Task.sleep(nanoseconds: 450_000_000)
                if Task.isCancelled { return }
                self.applyMasterPly()
                Haptics.move()
            }
            self.beginGuessOrFinish()
        }
    }

    // MARK: Interne

    private func applyMasterPly() {
        guard let ply = currentPly, ply.lan.count >= 4 else { return }
        let from = Square(String(ply.lan.prefix(2)))
        let to = Square(String(ply.lan.dropFirst(2).prefix(2)))
        guard var made = board.move(pieceAt: from, to: to) else { return }
        if case .promotion = board.state {
            made = board.completePromotion(of: made, to: ply.lan.count == 5 ? Piece.Kind(promotionLetter: ply.lan.last!) ?? .queen : .queen)
        }
        lastMove = made
        plyIndex += 1
    }

    private func beginGuessOrFinish() {
        guard plyIndex < line.plies.count, guessIndices.contains(plyIndex), let ply = currentPly else {
            phase = .finished
            Haptics.gameEnded()
            Task { [engine] in await engine.stop() }
            return
        }
        phase = .awaitingGuess
        guard !engineUnavailable else { prefetch = nil; return }
        let engine = self.engine
        let fen = ply.fenBefore
        let masterLAN = ply.lan
        prefetch = Task {
            let best = await engine.search(fen: fen, multipv: 2)
            if best[1]?.lan == masterLAN { return Prefetch(best: best, master: best[1]) }
            let master = await engine.search(fen: fen, searchmoves: [masterLAN])[1]
            return Prefetch(best: best, master: master)
        }
    }

    private func judge(userLAN: String?, userSAN: String?, boardAfterUser: Board?) {
        guard let ply = currentPly else { return }
        phase = .evaluating
        proposedLAN = userLAN
        let index = plyIndex
        let engine = self.engine
        let prefetchTask = prefetch
        let unavailable = engineUnavailable
        work = Task { [weak self] in
            let pre = await prefetchTask?.value
            var userLine: GuessEngine.Line?
            if let userLAN, userLAN != ply.lan, !unavailable {
                userLine = await engine.search(fen: ply.fenBefore, searchmoves: [userLAN])[1]
            }
            guard let self, !Task.isCancelled else { return }

            let verdict: GuessTheMove.Verdict
            if let userLAN {
                verdict = GuessTheMove.verdict(
                    userLAN: userLAN, masterLAN: ply.lan,
                    userWin: userLine?.winPercent, masterWin: pre?.master?.winPercent
                )
            } else {
                verdict = .revealed
            }

            let best = pre?.best[1]
            self.engineBestLAN = best?.lan
            var explanation: String?
            if !verdict.isRight, verdict != .revealed, let boardAfterUser, let userLine {
                explanation = MoveExplainer.explain(.init(
                    positionAfterMove: boardAfterUser.position,
                    refutationLANs: Array(userLine.pv.dropFirst())
                ))?.sentence
            }
            let bestSAN: String? = {
                guard let best, best.lan != ply.lan, best.lan != userLAN else { return nil }
                return Self.san(ofLAN: best.lan, in: Board(position: Position(fen: ply.fenBefore) ?? .standard))
            }()
            let answer = GuessTheMove.Answer(
                plyIndex: index, moveNumber: ply.moveNumber, mover: ply.mover,
                masterSAN: ply.san, userSAN: userSAN, verdict: verdict,
                masterQuality: self.masterQuality(at: index, prefetch: pre),
                engineBestSAN: bestSAN, explanation: explanation
            )
            self.answers.append(answer)
            self.current = answer
            self.hintMoves = self.verdictArrows(master: ply.lan, user: userLAN, best: bestSAN == nil ? nil : best?.lan)
            self.phase = .verdict
            if verdict.isRight { Haptics.move() } else { Haptics.illegal() }
        }
    }

    /// La qualité du coup du MAÎTRE, sur l'échelle de l'analyse (!!, !, ?!…). `nil` sans calcul du moteur.
    private func masterQuality(at index: Int, prefetch: Prefetch?) -> MoveQuality? {
        guard let prefetch, let best = prefetch.best[1], let master = prefetch.master else { return nil }
        let ply = line.plies[index]
        let sanPath = line.plies[...index].map(\.san)
        var scratch = Board(position: Position(fen: ply.fenBefore) ?? .standard)
        let forced = Self.legalMoveCount(scratch.position) == 1
        let from = Square(String(ply.lan.prefix(2)))
        let to = Square(String(ply.lan.dropFirst(2).prefix(2)))
        guard var move = scratch.move(pieceAt: from, to: to) else { return nil }
        if case .promotion = scratch.state {
            move = scratch.completePromotion(of: move, to: ply.lan.count == 5 ? Piece.Kind(promotionLetter: ply.lan.last!) ?? .queen : .queen)
        }
        var nextMove: Move?
        if line.plies.indices.contains(index + 1) {
            let next = line.plies[index + 1]
            var after = scratch
            nextMove = after.move(pieceAt: Square(String(next.lan.prefix(2))), to: Square(String(next.lan.dropFirst(2).prefix(2))))
        }
        return MoveClassifier.classify(.init(
            winPercentBefore: best.winPercent,
            winPercentAfter: master.winPercent,
            isBestMove: best.lan == ply.lan,
            gapToSecondBest: prefetch.best[2].map { best.winPercent - $0.winPercent },
            isBook: EcoOpeningLookup.isInBook(Array(sanPath), in: EcoOpeningLoader.bookLines),
            isSacrifice: MoveClassifier.involvesSacrifice(move: move, boardAfterMove: scratch),
            sacrificeImmediatelyRecaptured: MoveClassifier.isImmediatelyRecaptured(move, byNext: nextMove),
            isForced: forced
        ))
    }

    private func verdictArrows(master: String, user: String?, best: String?) -> [HintMove] {
        func arrow(_ lan: String, rank: Int, strength: Double, tint: Color) -> HintMove? {
            guard lan.count >= 4 else { return nil }
            return HintMove(rank: rank, from: Square(String(lan.prefix(2))), to: Square(String(lan.dropFirst(2).prefix(2))),
                            strength: strength, tint: tint)
        }
        var arrows: [HintMove] = []
        if let user, user != master, let a = arrow(user, rank: 3, strength: 0.6, tint: Theme.danger) { arrows.append(a) }
        if let best, best != master, best != user, let a = arrow(best, rank: 2, strength: 0.6, tint: Theme.info) { arrows.append(a) }
        if let a = arrow(master, rank: 1, strength: 1.0, tint: Theme.accent) { arrows.append(a) }
        return arrows
    }

    static func san(ofLAN lan: String, in board: Board) -> String {
        guard lan.count >= 4 else { return lan }
        var scratch = board
        guard var made = scratch.move(pieceAt: Square(String(lan.prefix(2))), to: Square(String(lan.dropFirst(2).prefix(2))))
        else { return lan }
        if case .promotion = scratch.state {
            made = scratch.completePromotion(of: made, to: lan.count == 5 ? Piece.Kind(promotionLetter: lan.last!) ?? .queen : .queen)
        }
        return made.san
    }

    static func legalMoveCount(_ position: Position) -> Int {
        let board = Board(position: position)
        return position.pieces
            .filter { $0.color == position.sideToMove }
            .reduce(0) { $0 + board.legalMoves(forPieceAt: $1.square).count }
    }
}

extension Piece.Kind {
    /// La lettre de promotion d'un coup UCI (« e7e8q » → dame).
    init?(promotionLetter letter: Character) {
        switch letter {
        case "q": self = .queen
        case "r": self = .rook
        case "b": self = .bishop
        case "n": self = .knight
        default: return nil
        }
    }
}
