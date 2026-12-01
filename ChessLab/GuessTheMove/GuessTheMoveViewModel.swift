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
/// 4. Le verdict s'affiche avec des flèches (le coup du maître en vert, le vôtre, le meilleur du moteur). Le coup
///    du maître deviné : une roulette de 2 s, puis la partie avance d'elle-même. Tout autre coup : la partie reste
///    en pause sur les flèches jusqu'à « Continuer » (retour de l'utilisateur, 30/11/2026). Continuer joue le coup
///    du maître, puis la réponse adverse si on ne devine qu'un camp.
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
        /// Le verdict et ses flèches : un instant si c'était le coup du maître (``autoAdvancing``), sinon jusqu'à
        /// « Continuer » (30/11/2026).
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
    /// La position affichée (consultée comprise) — celle qu'emporte le menu « Modes » vers un autre module.
    var currentFEN: String { displayedBoard.position.fen }
    /// Le prochain demi-coup de la partie : la position affichée est celle d'AVANT `plies[plyIndex]`.
    private(set) var plyIndex = 0
    private(set) var lastMove: Move?
    private(set) var phase: Phase = .starting
    /// L'identité de la partie pour ses scores (``GuessScores/key(pgn:)``).
    let scoreKey: String
    /// L'essai enregistré à la fin de CETTE partie : une seule fois, même si l'écran du bilan réapparaît.
    var recordedAttemptID: UUID?
    /// Quitté en cours de partie (vers un autre module) : à reprendre au retour.
    private var suspended = false
    private(set) var answers: [GuessTheMove.Answer] = []
    /// Le DERNIER verdict : affiché pendant `.verdict`, puis gardé au-dessus de la question suivante jusqu'au coup
    /// d'après.
    private(set) var current: GuessTheMove.Answer?
    /// Le verdict en cours s'efface DE LUI-MÊME : seulement le coup du maître, qui n'a rien d'autre à montrer — la
    /// roulette tourne ``masterAdvanceNanoseconds``. Un autre coup (même aussi bon ou meilleur) met la partie en
    /// pause sur ses flèches jusqu'à « Continuer ». Le 29/11, tout verdict avançait seul ; à la réflexion, on ne
    /// voyait plus les possibilités (retour de l'utilisateur, 30/11/2026).
    private(set) var autoAdvancing = false
    /// La roulette du coup du maître.
    static let masterAdvanceNanoseconds: UInt64 = 2_000_000_000
    private(set) var engineUnavailable = false
    var selectedSquare: Square?
    var legalTargetSquares: [Square] = []

    /// Les flèches du verdict : coup du maître (vert), coup proposé, meilleur coup du moteur.
    private(set) var hintMoves: [HintMove] = []

    private let engine = GuessEngine()
    private struct Prefetch {
        var best: [Int: GuessEngine.Line]
        var master: GuessEngine.Line?
        /// Tiré du précalcul (``MasterEngineTable``) plutôt que calculé sur l'appareil.
        var fromTable = false

        /// Le précalcul d'une position du recueil : meilleur, deuxième et maître, d'une même recherche profonde.
        init(table entry: MasterEngineTable.Entry) {
            func line(_ lan: String, _ score: MasterEngineTable.Score) -> GuessEngine.Line {
                GuessEngine.Line(lan: lan, pv: lan.isEmpty ? [] : [lan], cp: score.cp, mate: score.mate)
            }
            var best: [Int: GuessEngine.Line] = [:]
            for (rank, candidate) in entry.top.enumerated() { best[rank + 1] = line(candidate.lan, candidate.score) }
            self.best = best
            master = line(entry.masterLAN, entry.masterScore)
            fromTable = true
        }

        init(best: [Int: GuessEngine.Line], master: GuessEngine.Line?) {
            self.best = best
            self.master = master
        }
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
    /// Pendant la consultation, le plateau ne prend aucun coup : on ne devine que sur la position de la partie.
    var acceptsMove: Bool { phase == .awaitingGuess && reviewIndex == nil }

    // MARK: Consultation (28/11/2026)

    /// Revoir les coups DÉJÀ joués : le nombre de demi-coups de la position consultée (0 = position initiale),
    /// toujours inférieur à `plyIndex` — avancer au-delà montrerait la réponse. `nil` = la partie, en direct.
    private(set) var reviewIndex: Int?
    var isReviewing: Bool { reviewIndex != nil }
    /// La position montrée : celle de la partie, ou celle qu'on consulte.
    var displayedBoard: Board {
        guard let reviewIndex else { return board }
        return Board(position: Position(fen: line.plies[reviewIndex].fenBefore) ?? .standard)
    }
    /// Le dernier coup de la position montrée, pour son surlignage.
    var displayedLastMove: Move? {
        guard let reviewIndex else { return lastMove }
        guard reviewIndex > 0 else { return nil }
        let ply = line.plies[reviewIndex - 1]
        var scratch = Board(position: Position(fen: ply.fenBefore) ?? .standard)
        return scratch.move(pieceAt: Square(String(ply.lan.prefix(2))), to: Square(String(ply.lan.dropFirst(2).prefix(2))))
    }
    /// Les flèches du verdict ne valent que pour la position de la partie.
    var displayedHintMoves: [HintMove] { reviewIndex == nil ? hintMoves : [] }

    /// Le coup du maître deviné : sa qualité sur l'échiquier quand elle se remarque (!!, !, ?!, ?, ??, coup manqué —
    /// ``GuessTheMove/isKeyMoment(_:)``), sur sa case d'arrivée — au bout de la flèche pendant le verdict, puis sur
    /// la pièce jouée jusqu'au coup suivant (retour de l'utilisateur, 30/11/2026). Sans pause : la roulette tourne.
    var masterQualityBadge: (square: Square, quality: MoveQuality)? {
        guard reviewIndex == nil, phase != .evaluating, let answer = current, answer.verdict == .master,
              let quality = answer.masterQuality, GuessTheMove.isKeyMoment(quality),
              line.plies.indices.contains(answer.plyIndex),
              plyIndex == answer.plyIndex || plyIndex == answer.plyIndex + 1
        else { return nil }
        return (Square(String(line.plies[answer.plyIndex].lan.dropFirst(2).prefix(2))), quality)
    }
    var canGoBack: Bool { (reviewIndex ?? plyIndex) > 0 && phase != .starting && phase != .finished }
    var canGoForward: Bool { reviewIndex != nil }

    func goBack() {
        guard canGoBack else { return }
        clearSelection()
        holdVerdict()
        reviewIndex = (reviewIndex ?? plyIndex) - 1
    }

    func goForward() {
        guard let reviewIndex else { return }
        self.reviewIndex = reviewIndex + 1 >= plyIndex ? nil : reviewIndex + 1
    }

    func goLive() { reviewIndex = nil }

    /// Toucher un coup du fil : la position juste APRÈS lui (le dernier coup joué = la partie en direct).
    func showPosition(afterPly index: Int) {
        guard index < plyIndex, phase != .starting, phase != .finished else { return }
        clearSelection()
        holdVerdict()
        reviewIndex = index + 1 >= plyIndex ? nil : index + 1
    }

    init?(pgn: String, settings: GuessTheMove.Settings) {
        guard let line = GuessTheMove.Line(pgn: pgn) else { return nil }
        self.line = line
        self.settings = settings
        self.pgn = pgn
        self.scoreKey = GuessScores.key(pgn: pgn)
        self.guessIndices = Self.guessIndices(line: line, settings: settings)
        self.theoryExitIndex = line.theoryExitIndex(book: EcoOpeningLoader.bookLines)
        // L'ouverture, d'office et sans animation.
        let firstGuess = guessIndices.first ?? line.plies.count
        while plyIndex < firstGuess { applyMasterPly() }
    }

    // MARK: Reprise (01/12/2026)

    /// Où ranger la partie après chaque coup deviné, pour la reprendre plus tard (``GuessProgressStore``). `nil` :
    /// rien n'est gardé (tests).
    var progressStore: GuessProgressStore?

    /// Une partie interrompue, reprise au premier coup à deviner APRÈS la dernière réponse ; le dernier verdict reste
    /// affiché au-dessus de la question. Toutes les réponses déjà données : la reprise mène au bilan.
    convenience init?(resuming progress: GuessProgress) {
        self.init(pgn: progress.pgn, settings: progress.settings)
        let restored = progress.answers.compactMap(\.answer)
        guard restored.count == progress.answers.count,
              restored.allSatisfy({ line.plies.indices.contains($0.plyIndex) })
        else { return nil }
        answers = restored
        current = restored.last
        guard let last = restored.last else { return }
        let target = guessIndices.first { $0 > last.plyIndex } ?? line.plies.count
        while plyIndex < target, currentPly != nil { applyMasterPly() }
    }

    /// Après chaque réponse : la partie telle qu'elle reprendra.
    private func saveProgress() {
        guard let progressStore, let last = answers.last else { return }
        let next = guessIndices.first { $0 > last.plyIndex }
        let summary = self.summary
        progressStore.save(GuessProgress(
            key: scoreKey, pgn: pgn, settings: settings,
            answers: answers.map(GuessProgress.StoredAnswer.init), savedAt: .now,
            nextMoveNumber: next.map { line.plies[$0].moveNumber },
            points: summary.points, maxPoints: summary.maxPoints
        ))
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

    /// Met la partie en pause TOUT DE SUITE : calculs annulés, Stockfish rendu. Le menu « Modes » mène à un autre
    /// module et en REVIENT (28/11/2026) : la partie en cours repart alors par ``resumeIfSuspended(startsEngine:)``.
    func handleDisappear() {
        work?.cancel()
        prefetch?.cancel()
        Task { [engine] in await engine.stop() }
        suspended = phase != .starting && phase != .finished
    }

    /// Combien d'écrans montrent ce modèle. Une RECONSTRUCTION de l'écran (iPhone Duo qu'on ouvre ou referme, iPad
    /// en écran partagé — voir ``SessionStore``) fait apparaître le nouvel écran et disparaître l'ancien dans un
    /// ordre que SwiftUI ne garantit pas (revue du 28/11/2026) : la pause n'a lieu que si, un instant plus tard,
    /// AUCUN écran ne montre plus la partie.
    private var visibleViews = 0
    static let disappearGraceNanoseconds: UInt64 = 300_000_000

    func viewDidAppear(startsEngine: Bool = true) {
        visibleViews += 1
        start(startsEngine: startsEngine)
        resumeIfSuspended(startsEngine: startsEngine)
    }

    func viewDidDisappear() {
        visibleViews = max(0, visibleViews - 1)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.disappearGraceNanoseconds)
            guard let self, self.visibleViews == 0 else { return }
            self.handleDisappear()
        }
    }

    /// Pour les tests : la partie attend-elle son retour ?
    var isSuspended: Bool { suspended }

    /// Le retour d'un autre module : Stockfish redémarre et l'étape interrompue reprend. Un coup en cours de
    /// jugement est rendu (on le rejoue) plutôt que jugé sur un calcul coupé.
    func resumeIfSuspended(startsEngine: Bool = true) {
        guard suspended else { return }
        suspended = false
        if phase == .evaluating {
            phase = .awaitingGuess
            proposedLAN = nil
        }
        let resumed = phase
        work = Task { [weak self] in
            guard let self else { return }
            if startsEngine {
                let ok = await self.engine.start()
                self.engineUnavailable = !ok
            }
            if Task.isCancelled { return }
            switch resumed {
            case .awaitingGuess: self.prefetchCurrentPly()
            case .replaying: await self.replayToNextGuess()
            // Le coup du maître (sa roulette a été coupée) repart ; une pause reste une pause.
            case .verdict: if self.autoAdvancing { self.continueAfterVerdict() }
            default: break
            }
        }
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

    /// Arrête la roulette du coup du maître : la partie reste sur le verdict et ses flèches, jusqu'à « Continuer ».
    /// Toucher le plateau ou le verdict, ou revoir un coup, pendant que la roulette tourne.
    func holdVerdict() {
        guard phase == .verdict, autoAdvancing else { return }
        autoAdvancing = false
    }

    /// Après le verdict : le coup du maître est joué, puis les réponses adverses jusqu'au coup suivant à deviner.
    /// « Continuer », ou la roulette du coup du maître au bout de ``masterAdvanceNanoseconds`` ; le verdict
    /// (`current`) reste affiché.
    func continueAfterVerdict() {
        guard phase == .verdict else { return }
        autoAdvancing = false
        hintMoves = []
        applyMasterPly()
        Haptics.move()
        phase = .replaying
        work = Task { [weak self] in await self?.replayToNextGuess() }
    }

    /// Les réponses adverses, jouées d'elles-mêmes jusqu'au prochain coup à deviner.
    private func replayToNextGuess() async {
        while plyIndex < line.plies.count, !guessIndices.contains(plyIndex) {
            try? await Task.sleep(nanoseconds: 450_000_000)
            if Task.isCancelled { return }
            applyMasterPly()
            Haptics.move()
        }
        if Task.isCancelled { return }
        beginGuessOrFinish()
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
        guard plyIndex < line.plies.count, guessIndices.contains(plyIndex), currentPly != nil else {
            phase = .finished
            reviewIndex = nil
            // Terminée : son essai est enregistré par l'écran, il n'y a plus rien à reprendre.
            progressStore?.remove(key: scoreKey)
            Haptics.gameEnded()
            Task { [engine] in await engine.stop() }
            return
        }
        phase = .awaitingGuess
        prefetchCurrentPly()
    }

    /// Le calcul en coulisse pendant qu'on réfléchit : les deux meilleurs coups, et le coup du maître. Pour une
    /// partie du recueil, il est déjà fait (``MasterEngineTable``) : le téléphone ne calcule rien ici.
    private func prefetchCurrentPly() {
        guard let ply = currentPly else { prefetch = nil; return }
        if let entry = MasterEngineTable.entry(fen: ply.fenBefore, masterLAN: ply.lan) {
            let precomputed = Prefetch(table: entry)
            prefetch = Task { precomputed }
            return
        }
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
        current = nil
        proposedLAN = userLAN
        let index = plyIndex
        let engine = self.engine
        let prefetchTask = prefetch
        let unavailable = engineUnavailable
        work = Task { [weak self] in
            let pre = await prefetchTask?.value
            var userLine: GuessEngine.Line?
            if let userLAN, userLAN != ply.lan {
                if let pre, pre.fromTable, let hit = pre.best.values.first(where: { $0.lan == userLAN }) {
                    // Un des six meilleurs coups du précalcul : sa valeur vient de la même recherche que celle du
                    // maître, le téléphone ne calcule rien.
                    userLine = hit
                } else if !unavailable {
                    userLine = await engine.search(fen: ply.fenBefore, searchmoves: [userLAN])[1]
                }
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
            // Les meilleurs coups de Stockfish, quand il y a quelque chose à comparer : le maître n'a pas joué le
            // meilleur, ou vous avez joué un autre coup que lui.
            var engineTop: [GuessTheMove.EngineMove] = []
            if let pre, let best, best.lan != ply.lan || (userLAN != nil && userLAN != ply.lan) {
                let board = Board(position: Position(fen: ply.fenBefore) ?? .standard)
                // Trois au plus à l'écran, même quand le précalcul en connaît six.
                engineTop = pre.best.keys.sorted().prefix(GuessTheMove.shownEngineMoves).compactMap { rank in
                    guard let line = pre.best[rank], !line.lan.isEmpty else { return nil }
                    return .init(san: Self.san(ofLAN: line.lan, in: board),
                                 eval: GuessTheMove.EngineMove.evalText(cp: line.cp, mate: line.mate))
                }
            }
            let answer = GuessTheMove.Answer(
                plyIndex: index, moveNumber: ply.moveNumber, mover: ply.mover,
                masterSAN: ply.san, userSAN: userSAN, verdict: verdict,
                masterQuality: self.masterQuality(at: index, prefetch: pre),
                engineTop: engineTop, explanation: explanation
            )
            self.answers.append(answer)
            self.current = answer
            self.saveProgress()
            self.hintMoves = self.verdictArrows(master: ply.lan, user: userLAN, best: bestSAN == nil ? nil : best?.lan)
            self.autoAdvancing = verdict == .master
            self.phase = .verdict
            if verdict.isRight { Haptics.move() } else { Haptics.illegal() }
            // Le coup du maître : la roulette, puis la partie avance d'elle-même. Tout autre coup : pause.
            guard verdict == .master else { return }
            let answered = self.answers.count
            try? await Task.sleep(nanoseconds: Self.masterAdvanceNanoseconds)
            guard !Task.isCancelled, self.phase == .verdict, self.autoAdvancing, self.answers.count == answered else { return }
            self.continueAfterVerdict()
        }
    }

    /// La qualité du coup du MAÎTRE, sur l'échelle de l'analyse (!!, !, ?!…). `nil` sans calcul du moteur.
    /// Les coups à deviner. En « moments clés », seulement ceux que le précalcul annote ; une partie sans moment
    /// clé dans la plage choisie (ou absente du précalcul) se devine en entier plutôt que de ne rien demander.
    static func guessIndices(line: GuessTheMove.Line, settings: GuessTheMove.Settings) -> [Int] {
        let all = line.guessIndices(settings)
        guard settings.keyMomentsOnly else { return all }
        let key = all.filter { index in
            let ply = line.plies[index]
            guard let entry = MasterEngineTable.entry(fen: ply.fenBefore, masterLAN: ply.lan) else { return false }
            return GuessTheMove.isKeyMoment(masterQuality(line: line, at: index, prefetch: Prefetch(table: entry)))
        }
        return key.isEmpty ? all : key
    }

    private func masterQuality(at index: Int, prefetch: Prefetch?) -> MoveQuality? {
        Self.masterQuality(line: line, at: index, prefetch: prefetch)
    }

    private static func masterQuality(line: GuessTheMove.Line, at index: Int, prefetch: Prefetch?) -> MoveQuality? {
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
