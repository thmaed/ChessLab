import ChessKit
import Foundation
import Observation
import SwiftData

/// Résout un puzzle : "Trouvez mieux que dans la partie", validation
/// coup par coup contre la séquence stockée, riposte adverse
/// automatique, échec une fois les essais épuisés (voir
/// ``AppSettings/puzzleAttempts``, un seul par défaut) → solution fléchée.
/// Met à jour la répétition espacée (SM-2) du puzzle sur résolution (succès
/// ou échec).
@Observable
@MainActor
final class PuzzleSolveViewModel {
    private(set) var puzzle: Puzzle
    private let modelContext: ModelContext
    /// Critères de la série en cours (niveau/phase/thème choisis dans
    /// ``PuzzleQueueView``) — chaque "Nouveau puzzle" retire le prochain
    /// puzzle dû correspondant, la série est ouverte (voir
    /// ``PuzzleSessionFilter``).
    private let filter: PuzzleSessionFilter
    /// Programme Woodpecker joué par cet écran, `nil` pour une série
    /// ordinaire. Ses puzzles viennent du lot figé du programme, dans l'ordre
    /// du cycle ; ses réponses vont au PROGRAMME, jamais à la répétition
    /// espacée de la bibliothèque (décision du 23/10/2026).
    private let program: WoodpeckerProgram?
    /// Copie de travail du plan du programme, réécrite à chaque réponse.
    private(set) var plan: WoodpeckerPlan?
    /// Chrono du puzzle courant (programme seulement) : temps ACTIF, mis en
    /// pause quand l'écran quitte le premier plan.
    private var clockStartedAt: Date?
    private var clockAccumulated: TimeInterval = 0
    /// Prétiré à la fin du puzzle courant (voir `finish`) : détermine si
    /// "Nouveau puzzle" est proposé, sans requête dans `body`.
    private var nextPuzzle: Puzzle?
    /// Numéro du puzzle courant dans la série (1-based).
    private(set) var sessionIndex = 1
    /// Les puzzles ratés de cette séance, qui reviendront quelques positions plus loin (01/12/2026) — voir
    /// ``PuzzleRetryQueue``. Jamais en programme Woodpecker (décision du 23/10/2026).
    private var retryQueue = PuzzleRetryQueue<Puzzle>()
    private var nextIsRetry = false
    /// Le puzzle courant est une REPRISE dans la séance : l'échéance SM-2 ne bouge pas, le premier échec l'a déjà fixée
    /// au lendemain.
    private(set) var isRetry = false
    /// Répétition libre (``PuzzleSessionFilter/drill``) : le tour en cours, dans son ordre tiré au sort.
    private var drillRound: [Puzzle] = []
    private var drillIndex = 0

    private(set) var board: Board
    private(set) var orientation: Piece.Color

    /// La position AFFICHÉE (pas forcément le FEN de départ du puzzle : un
    /// coup a pu être joué) — pour « Continuer ailleurs », voir ``PlayViewModel/displayedFEN``.
    var currentFEN: String { board.position.fen }

    var selectedSquare: Square?
    var legalTargetSquares: [Square] = []
    private(set) var lastMove: Move?
    var pendingPromotion: PendingPromotion?
    /// Coup faux en cours de rejeu visuel (aller-retour + flash rouge dans
    /// ``ChessBoardView``) — le plateau réel n'est PAS muté, on ne fait que
    /// montrer l'erreur puis l'annuler. `nil` hors animation.
    private(set) var rejectedMove: ChessBoardView.RejectedMove?
    private var rejectNonce = 0
    /// Tâche différée qui joue le coup révélé 0,5 s après le dernier échec (voir
    /// ``revealSolution()``) — suivie pour pouvoir l'ANNULER : « Nouveau
    /// puzzle » est déjà proposé pendant ce délai, et le coup révélé de
    /// l'ancien puzzle s'appliquait alors au plateau du SUIVANT (coup fantôme,
    /// puzzle rendu insoluble) dès qu'il s'y trouvait légal.
    private var revealTask: Task<Void, Never>?
    /// Riposte adverse différée — suivie pour pouvoir l'annuler au puzzle
    /// suivant, exactement comme ``revealTask``.
    private var forcedReplyTask: Task<Void, Never>?

    private(set) var currentStep = 0
    /// Essais accordés à CE puzzle — figé à son ouverture d'après
    /// ``AppSettings/puzzleAttempts``, pour qu'un changement de réglage en
    /// cours de résolution ne modifie pas le puzzle sous les doigts.
    private(set) var allowedAttempts = AppSettings.shared.puzzleAttempts
    private(set) var attemptsRemaining = AppSettings.shared.puzzleAttempts
    private(set) var isSolved = false
    private(set) var isFailed = false
    /// Vrai pendant le court délai avant la riposte adverse automatique —
    /// empêche un coup de l'utilisateur de s'intercaler.
    private(set) var isAutoPlaying = false
    var hintMoves: [HintMove] = []
    /// L'indice a été demandé pendant CE puzzle (la flèche, elle, s'efface à chaque coup).
    private var hintUsed = false

    var isFinished: Bool { isSolved || isFailed }
    private var solutionMoves: [String] { puzzle.solutionLANs ?? [] }

    /// Tire le premier puzzle de la série — `nil` si plus aucun puzzle dû
    /// ne correspond au filtre (l'appelant n'affiche le bouton de
    /// lancement que si le compte est non nul, ce cas reste défensif).
    init?(filter: PuzzleSessionFilter, modelContext: ModelContext) {
        let round = filter.drill ? PuzzleSessionDrawer.all(matching: filter, in: modelContext).shuffled() : []
        guard let first = filter.drill ? round.first : PuzzleSessionDrawer.drawNext(matching: filter, in: modelContext)
        else { return nil }
        self.drillRound = round
        self.puzzle = first
        self.filter = filter
        self.modelContext = modelContext
        self.program = nil
        let position = Position(fen: first.fen ?? "") ?? .standard
        board = Board(position: position)
        orientation = position.sideToMove
        lastMove = Self.setupMove(of: first, on: board)
        if !filter.drill { markFirstOpenIfNeeded(first) }
    }

    /// Ouvre un programme Woodpecker sur son puzzle courant. Un cycle
    /// terminé et laissé là repart sur le suivant : revenir au programme,
    /// c'est vouloir continuer. `nil` si le plan est illisible.
    init?(woodpecker program: WoodpeckerProgram, modelContext: ModelContext) {
        guard var plan = program.plan else { return nil }
        if plan.currentCycle.isComplete {
            // Ordre de la graine : le même sur tous les appareils. Le plan est réécrit ici (début de cycle,
            // réponses du cycle passé comprises) — c'est rare ; les réponses, elles, voyagent une à une.
            plan.startNextCycle(programID: program.id)
            program.plan = plan
            PersistenceLog.save(modelContext)
        }
        guard let index = plan.currentItemIndex else { return nil }
        let first = plan.items[index].makePuzzle()
        self.puzzle = first
        self.filter = PuzzleSessionFilter()
        self.modelContext = modelContext
        self.program = program
        self.plan = plan
        let position = Position(fen: first.fen ?? "") ?? .standard
        board = Board(position: position)
        orientation = position.sideToMove
        lastMove = Self.setupMove(of: first, on: board)
        clockStartedAt = Date()
    }

    /// Le coup de PRÉPARATION d'un puzzle importé, tel que le plateau le montre
    /// (case de départ et d'arrivée surlignées) : « qu'est-ce qui a changé ? ».
    /// `nil` pour un puzzle sans préparation, ou si le coup ne se lit pas.
    static func setupMove(of puzzle: Puzzle, on board: Board) -> Move? {
        guard let lan = puzzle.setupLAN, lan.count >= 4 else { return nil }
        let start = Square(String(lan.prefix(2)))
        let end = Square(String(lan.dropFirst(2).prefix(2)))
        guard let piece = board.position.piece(at: end) else { return nil }
        return Move(result: .move, piece: piece, start: start, end: end)
    }

    var isWoodpecker: Bool { program != nil }

    var isDrill: Bool { filter.drill }

    /// Un puzzle rejoué seul depuis « Tous mes puzzles » : pas de rang « 1/1 », et le bouton de suite le RELANCE.
    var isSinglePuzzleDrill: Bool { filter.drill && drillRound.count == 1 }

    /// Le cycle courant est bouclé : l'écran montre son bilan.
    var isCycleComplete: Bool { isFinished && plan?.currentCycle.isComplete == true }

    /// Série ouverte : pas de total connu à l'avance, seulement le rang
    /// du puzzle courant. Programme : le cycle et la place dans le lot.
    var sessionProgressText: String? {
        if let plan {
            let cycle = plan.currentCycle
            let rank = min(cycle.order.count, cycle.attempts.count + (isFinished ? 0 : 1))
            return LocalizationController.string("Cycle %lld · %lld/%lld", cycle.number, rank, cycle.order.count)
        }
        if isSinglePuzzleDrill { return nil }
        if isDrill {
            return LocalizationController.string("Répétition %lld/%lld", drillIndex + 1, drillRound.count)
        }
        return LocalizationController.string("Puzzle n°%lld", sessionIndex)
    }

    // MARK: Chrono (programme Woodpecker)

    func pauseClock() {
        guard let started = clockStartedAt else { return }
        clockAccumulated += Date().timeIntervalSince(started)
        clockStartedAt = nil
    }

    func resumeClock() {
        guard isWoodpecker, !isFinished, clockStartedAt == nil else { return }
        clockStartedAt = Date()
    }

    private func elapsedOnPuzzle(at now: Date = Date()) -> TimeInterval {
        clockAccumulated + (clockStartedAt.map { now.timeIntervalSince($0) } ?? 0)
    }

    /// Temps actif du cycle courant, puzzle en cours compris — l'affichage
    /// en direct du chrono.
    func cycleElapsed(at now: Date) -> TimeInterval {
        (plan?.currentCycle.activeSeconds ?? 0) + (isFinished ? 0 : elapsedOnPuzzle(at: now))
    }

    /// Lance le cycle suivant sur le même lot, dans un nouvel ordre.
    func startNextCycle() {
        guard var plan, plan.currentCycle.isComplete else { return }
        if let program { plan.startNextCycle(programID: program.id) } else { plan.startNextCycle() }
        self.plan = plan
        program?.plan = plan
        PersistenceLog.save(modelContext)
        nextPuzzle = plan.currentItemIndex.map { plan.items[$0].makePuzzle() }
        loadNextPuzzle()
    }

    var hasNextPuzzle: Bool { nextPuzzle != nil }

    private func markFirstOpenIfNeeded(_ puzzle: Puzzle) {
        // Marque la toute première présentation réelle (pas seulement
        // listée dans la file) — voir `PuzzleQueueView`, qui priorise
        // les puzzles jamais ouverts avant de répéter celui-ci.
        if puzzle.firstOpenedAt == nil {
            puzzle.firstOpenedAt = Date()
            PersistenceLog.save(modelContext)
        }
    }

    /// Charge le puzzle suivant de la série dans cette même vue (sans
    /// navigation), pour le bouton "Nouveau puzzle" affiché sous le
    /// résultat — no-op si plus rien de dû ne correspond au filtre
    /// (voir `hasNextPuzzle`, alimenté par le prétirage de `finish`).
    func loadNextPuzzle() {
        guard let next = nextPuzzle else { return }
        // Avant toute chose : une révélation de solution encore en attente
        // jouerait son coup sur le plateau du puzzle qu'on charge ici.
        revealTask?.cancel()
        forcedReplyTask?.cancel()
        revealTask = nil
        nextPuzzle = nil
        sessionIndex += 1
        isRetry = nextIsRetry
        nextIsRetry = false

        puzzle = next
        let position = Position(fen: next.fen ?? "") ?? .standard
        board = Board(position: position)
        orientation = position.sideToMove

        selectedSquare = nil
        legalTargetSquares = []
        lastMove = Self.setupMove(of: next, on: board)
        pendingPromotion = nil
        currentStep = 0
        allowedAttempts = AppSettings.shared.puzzleAttempts
        attemptsRemaining = allowedAttempts
        isSolved = false
        isFailed = false
        outcome = .mastered
        isAutoPlaying = false
        hintMoves = []
        hintUsed = false
        rejectedMove = nil

        if isWoodpecker {
            clockAccumulated = 0
            clockStartedAt = Date()
        } else if isDrill {
            // Le tour n'avance qu'ici : le compteur reste celui du puzzle affiché tant qu'on en regarde le résultat.
            drillIndex = (drillIndex + 1) % drillRound.count
        } else {
            markFirstOpenIfNeeded(next)
        }
    }

    // MARK: Interaction utilisateur

    func selectSquare(_ square: Square) {
        guard !isFinished, !isAutoPlaying else { return }

        if let selected = selectedSquare {
            if legalTargetSquares.contains(square) {
                attemptMove(from: selected, to: square)
                return
            }
            selectedSquare = nil
            legalTargetSquares = []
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

    /// Flèche le prochain coup attendu SANS le jouer ni terminer le
    /// puzzle — contrairement à `revealSolution` (déclenchée après 3
    /// échecs), qui elle joue le coup et clôt la carte. Un indice reste
    /// une aide facultative pendant l'apprentissage, pas un abandon.
    func showHint() {
        guard !isFinished, !isAutoPlaying, currentStep < solutionMoves.count else { return }
        let lan = solutionMoves[currentStep]
        guard lan.count >= 4 else { return }
        let start = Square(String(lan.prefix(2)))
        let end = Square(String(lan.dropFirst(2).prefix(2)))
        hintMoves = [HintMove(rank: 1, from: start, to: end, strength: 1)]
        hintUsed = true
    }

    /// - important: Le garde de COULEUR évite qu'un drag manifestement
    /// accidentel (une pièce du camp adverse, légale au sens de ChessKit qui
    /// ne consulte pas le trait) ne soit décompté comme un essai raté — voir
    /// ``PlayViewModel/attemptUserMove(from:to:)``.
    func attemptMove(from start: Square, to end: Square) {
        guard
            !isFinished, !isAutoPlaying,
            board.position.piece(at: start)?.color == board.position.sideToMove,
            board.canMove(pieceAt: start, to: end)
        else {
            Haptics.illegal()
            clearSelection()
            return
        }

        var scratch = board
        guard let move = scratch.move(pieceAt: start, to: end) else {
            clearSelection()
            return
        }
        clearSelection()

        if case .promotion = scratch.state {
            pendingPromotion = PendingPromotion(scratch: scratch, move: move)
            return
        }

        validate(scratch: scratch, move: move)
    }

    func completePromotion(to kind: Piece.Kind) {
        guard let pending = pendingPromotion else { return }
        pendingPromotion = nil
        var scratch = pending.scratch
        let move = scratch.completePromotion(of: pending.move, to: kind)
        validate(scratch: scratch, move: move)
    }

    func cancelPromotion() {
        pendingPromotion = nil
    }

    // MARK: Validation / progression

    /// Un coup qui MATE est toujours juste, même s'il n'est pas celui de la
    /// solution enregistrée : beaucoup de positions offrent deux mats au
    /// dernier coup (Lichess accepte d'ailleurs n'importe lequel), et la
    /// solution d'un puzzle maison n'est qu'UNE variante du moteur. Le
    /// compter faux punissait une bonne réponse. Un mat clôt le puzzle même
    /// s'il restait des coups à la séquence — la partie est finie.
    private func validate(scratch: Board, move: Move) {
        guard currentStep < solutionMoves.count else { return }

        let deliversMate: Bool
        if case .checkmate = scratch.state { deliversMate = true } else { deliversMate = false }

        guard move.lan == solutionMoves[currentStep] || deliversMate else {
            rejectWrongMove(move)
            return
        }

        board = scratch
        lastMove = move
        hintMoves = []
        Haptics.move()
        currentStep += 1

        if currentStep >= solutionMoves.count || deliversMate {
            finish(success: true)
        } else {
            playForcedReply()
        }
    }

    /// Essai raté : le plateau ne bouge pas (on ne joue pas le coup faux) —
    /// ``ChessBoardView`` anime l'aller-retour + le flash rouge, puis
    /// rappelle ``finishRejectedAttempt()``. L'interaction est bloquée
    /// pendant l'animation via `isAutoPlaying`, comme pour la riposte auto.
    private func rejectWrongMove(_ move: Move) {
        Haptics.illegal()
        isAutoPlaying = true
        rejectNonce += 1
        rejectedMove = ChessBoardView.RejectedMove(id: rejectNonce, from: move.start, to: move.end)
    }

    /// Appelé par ``ChessBoardView`` à la fin de l'animation de rejet.
    func finishRejectedAttempt() {
        rejectedMove = nil
        isAutoPlaying = false
        registerWrongAttempt()
    }

    private func registerWrongAttempt() {
        attemptsRemaining -= 1
        if attemptsRemaining <= 0 {
            revealSolution()
        }
    }

    /// Joue la riposte adverse forcée de la séquence après un court délai
    /// (rythme naturel, même idée que
    /// `PlayViewModel.bookMoveIfAvailable`), pas instantanément.
    private func playForcedReply() {
        guard currentStep < solutionMoves.count else { return }
        let lan = solutionMoves[currentStep]
        isAutoPlaying = true
        // Tâche SUIVIE, comme `revealTask` : sans ça, la riposte différée de
        // l'ancien puzzle se jouait sur le plateau du nouveau dès que
        // l'enchaînement changerait. Latent aujourd'hui (« Nouveau puzzle »
        // n'apparaît qu'après `finish`), mais le même piège a déjà été corrigé
        // une fois à côté — autant ne pas le laisser en embuscade.
        forcedReplyTask?.cancel()
        forcedReplyTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64.random(in: 400_000_000...700_000_000))
            guard !Task.isCancelled else { return }
            self?.applyForcedMove(lan: lan)
        }
    }

    private func applyForcedMove(lan: String) {
        defer { isAutoPlaying = false }
        guard lan.count >= 4 else { return }
        let start = Square(String(lan.prefix(2)))
        let end = Square(String(lan.dropFirst(2).prefix(2)))

        var scratch = board
        guard let applied = scratch.move(pieceAt: start, to: end) else { return }
        var finalMove = applied

        if case .promotion = scratch.state {
            let kind: Piece.Kind = lan.count == 5
                ? (Piece.Kind(rawValue: String(lan.suffix(1)).uppercased()) ?? .queen)
                : .queen
            finalMove = scratch.completePromotion(of: applied, to: kind)
        }

        board = scratch
        lastMove = finalMove
        Haptics.move()
        currentStep += 1

        if currentStep >= solutionMoves.count {
            finish(success: true)
        }
    }

    private func revealSolution() {
        guard currentStep < solutionMoves.count else {
            finish(success: false)
            return
        }
        let lan = solutionMoves[currentStep]
        guard lan.count >= 4 else {
            finish(success: false)
            return
        }
        let start = Square(String(lan.prefix(2)))
        let end = Square(String(lan.dropFirst(2).prefix(2)))
        hintMoves = [HintMove(rank: 1, from: start, to: end, strength: 1)]
        finish(success: false)
        // Ancre la solution : après un court délai, joue le coup révélé sur
        // le plateau (comme la révision de répertoire), la flèche restant
        // visible — voir « le jouer sur le plateau après 0,5 s » (§G7).
        revealTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            // `try?` avale l'annulation du sleep : sans ce contrôle, un
            // « Nouveau puzzle » pendant le délai jouerait quand même le coup.
            guard !Task.isCancelled else { return }
            self?.playRevealedMove(lan: lan)
        }
    }

    private func playRevealedMove(lan: String) {
        guard lan.count >= 4 else { return }
        let start = Square(String(lan.prefix(2)))
        let end = Square(String(lan.dropFirst(2).prefix(2)))
        var scratch = board
        guard let applied = scratch.move(pieceAt: start, to: end) else { return }
        var finalMove = applied
        if case .promotion = scratch.state {
            let kind: Piece.Kind = lan.count == 5
                ? (Piece.Kind(rawValue: String(lan.suffix(1)).uppercased()) ?? .queen)
                : .queen
            finalMove = scratch.completePromotion(of: applied, to: kind)
        }
        board = scratch
        lastMove = finalMove
        Haptics.move()
    }

    /// Issue de cette tentative — voir ``PuzzleOutcome``. `currentStep` compte
    /// coups du joueur ET ripostes : le joueur joue aux pas pairs.
    private(set) var outcome: PuzzleOutcome = .mastered

    private func finish(success: Bool) {
        outcome = PuzzleOutcome.classify(
            solved: success,
            hadWrongAttempt: attemptsRemaining < allowedAttempts,
            playerMovesFound: (currentStep + 1) / 2
        )
        if success {
            isSolved = true
        } else {
            isFailed = true
        }
        Haptics.gameEnded()
        if isWoodpecker {
            recordWoodpeckerAnswer(success: success)
            return
        }
        if isDrill {
            prepareNextDrillPuzzle()
            return
        }
        if isRetry {
            // Une reprise : l'échéance reste celle du premier échec (demain), la maîtrise ne compte pas.
            TrainingDays.markToday()
            // Mais un puzzle RETROUVÉ n'est plus « raté » : sans cela il restait dans « Puzzles ratés à rejouer » de la séance
            // du jour malgré la réussite, sans issue (retour d'Olivier, 10/12/2026). « Partiel » = revu, à confirmer demain.
            if success, puzzle.lastOutcomeRaw == PuzzleOutcome.missed.rawValue {
                puzzle.lastOutcomeRaw = PuzzleOutcome.partial.rawValue
                PersistenceLog.save(modelContext)
                PuzzleProgressSync.mirror(puzzle, in: modelContext)
            }
        } else {
            updateSchedule(success: success, outcome: outcome)
            // Raté : il reviendra quelques positions plus loin, une fois (01/12/2026).
            if outcome == .missed { retryQueue.missed(puzzle, id: puzzle.id, atIndex: sessionIndex) }
        }
        // Prétire le puzzle suivant APRÈS la mise à jour SM-2 : le puzzle courant n'est alors plus dû (son `dueDate` vient
        // d'avancer) et ne peut pas être retiré ; l'exclusion explicite reste par sécurité. Une reprise échue passe
        // d'abord ; la série qui touche à sa fin rend tout ce qui attend.
        let limitReached = filter.limit.map { sessionIndex >= $0 } ?? false
        if let retry = retryQueue.take(forIndex: sessionIndex + 1, flush: limitReached) {
            nextPuzzle = retry
            nextIsRetry = true
        } else if limitReached {
            nextPuzzle = nil
        } else if let drawn = PuzzleSessionDrawer.drawNext(matching: filter, excluding: puzzle.id, in: modelContext) {
            nextPuzzle = drawn
        } else if let waiting = retryQueue.take(forIndex: sessionIndex + 1, flush: true) {
            // Plus rien de dû : ce qui a été raté et attend encore passe avant la fin.
            nextPuzzle = waiting
            nextIsRetry = true
        } else {
            nextPuzzle = nil
        }
    }

    /// Répétition libre : la journée compte comme travaillée, mais ni échéance, ni maîtrise, ni compteurs ne bougent.
    /// Au bout du tour, on rebat les cartes sans resservir d'emblée celui qu'on vient de jouer.
    private func prepareNextDrillPuzzle() {
        TrainingDays.markToday()
        if drillIndex + 1 < drillRound.count {
            nextPuzzle = drillRound[drillIndex + 1]
            return
        }
        drillRound.shuffle()
        if drillRound.count > 1, drillRound[0].id == puzzle.id { drillRound.swapAt(0, drillRound.count - 1) }
        nextPuzzle = drillRound.first
    }

    /// La réponse va au programme (temps actif compris), puis le puzzle
    /// suivant du cycle est prétiré — `nil` en fin de cycle, ce qui fait
    /// apparaître le bilan.
    private func recordWoodpeckerAnswer(success: Bool) {
        TrainingDays.markToday()
        TrainingDays.markWoodpeckerPracticed()
        let seconds = elapsedOnPuzzle()
        clockStartedAt = nil
        clockAccumulated = 0
        guard var plan else { return }
        let cycle = plan.currentCycle.number, step = plan.currentCycle.attempts.count
        plan.record(solved: success, seconds: seconds)
        self.plan = plan
        // UNE réponse, un petit enregistrement : le plan entier ne repart plus vers iCloud à chaque puzzle
        // (voir ``WoodpeckerProgram``).
        program?.logAttempt(cycle: cycle, step: step, solved: success, seconds: seconds)
        PersistenceLog.save(modelContext)
        nextPuzzle = plan.currentItemIndex.map { plan.items[$0].makePuzzle() }
    }

    private func updateSchedule(success: Bool, outcome: PuzzleOutcome) {
        TrainingDays.markToday()
        // La cote personnelle : seuls les puzzles COTÉS de la bibliothèque
        // comptent (ceux de vos parties n'ont pas de cote).
        if let puzzleRating = puzzle.rating, puzzleRating > 0 {
            PuzzleRatingStore.record(solved: success, usedHint: hintUsed, againstPuzzleRated: puzzleRating)
        }
        let schedule = SpacedRepetition.Schedule(
            easinessFactor: puzzle.easinessFactor ?? 2.5,
            intervalDays: puzzle.intervalDays ?? 0,
            repetitions: puzzle.repetitions ?? 0
        )
        let next = SpacedRepetition.next(after: schedule, outcome: outcome)
        puzzle.lastOutcomeRaw = outcome.rawValue
        puzzle.easinessFactor = next.easinessFactor
        puzzle.intervalDays = next.intervalDays
        puzzle.repetitions = next.repetitions
        // Acquis (trois réussites d'affilée) : un puzzle de vos parties sort de la séance — voir ``PuzzleMastery``.
        puzzle.dueDate = PuzzleMastery.dueDate(
            ordinary: SpacedRepetition.dueDate(for: next), repetitionsAfter: next.repetitions,
            isOwnGame: puzzle.source == .ownGames)
        puzzle.successCount = (puzzle.successCount ?? 0) + (success ? 1 : 0)
        puzzle.failureCount = (puzzle.failureCount ?? 0) + (success ? 0 : 1)
        PersistenceLog.save(modelContext)
        // Recopie la progression vers son miroir SYNCHRONISÉ (iCloud) : la
        // bibliothèque reste locale, seule cette progression personnelle suit
        // les appareils (voir ``PuzzleProgressSync``).
        PuzzleProgressSync.mirror(puzzle, in: modelContext)
    }
}
