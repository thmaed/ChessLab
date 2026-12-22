package com.chesslab.puzzles

import android.app.Application
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Inbox
import androidx.compose.material.icons.filled.LibraryBooks
import androidx.compose.material.icons.filled.Person
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import chesskit.Board
import chesskit.Move
import chesskit.Piece
import chesskit.Position
import chesskit.Square
import com.chesslab.library.LibraryDatabase
import com.chesslab.settings.SettingsStore
import com.chesslab.settings.StatsStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import com.chesslab.R
import com.chesslab.ui.q
import com.chesslab.ui.s

enum class PuzzleOutcome { solving, solved, failed }

/**
 * D'où viennent les puzzles proposés. Pendant de `PuzzleSource` sur iOS, dans
 * le même ordre que ses puces.
 *
 * « Mes parties » regroupe ceux que l'analyse a tirés de vos propres fautes :
 * la position est déjà arrivée sur votre échiquier, et l'erreur est la vôtre.
 */
enum class PuzzleSource(val labelRes: Int) {
    ownGames(R.string.puzzle_source_own),
    lichess(R.string.puzzle_source_lichess),
    /**
     * Une collection importée d'un fichier PGN ([ImportedPuzzle]) : hors du tirage
     * général, on la travaille à part — voir [PuzzleFilter.collection].
     */
    imported(R.string.puzzle_source_imported);

    /** Les mêmes symboles qu'iOS (`person.fill`, `books.vertical.fill`). */
    val icon: ImageVector
        get() = when (this) {
            ownGames -> Icons.Default.Person
            lichess -> Icons.Default.LibraryBooks
            imported -> Icons.Default.Inbox
        }

    /** Seuls les puzzles de la bibliothèque sont cotés : un niveau n'a de sens que pour eux. */
    val isRated: Boolean get() = this == lichess
}

data class PuzzleUiState(
    val position: Position = Position.standard,
    val puzzle: Puzzle? = null,
    val orientation: Piece.Color = Piece.Color.white,
    val selected: Square? = null,
    val legalTargets: Set<Square> = emptySet(),
    val lastMove: Pair<Square, Square>? = null,
    val checkedKing: Square? = null,
    val status: String = "",
    val outcome: PuzzleOutcome = PuzzleOutcome.solving,
    /** L'issue fine de la tentative terminée ; `null` tant qu'on résout. */
    val result: PuzzleResult? = null,
    val solvedCount: Int = 0,
    val attemptedCount: Int = 0,
    val pendingPromotion: Move? = null,
    val loading: Boolean = true,
    val busy: Boolean = false,
    /** Essais restants sur le puzzle courant (réglage : un ou trois). */
    val attemptsLeft: Int = 1,
    /** Essais permis : ce que le réglage accorde, pour dessiner les pastilles. */
    val allowedAttempts: Int = 1,
    /** Les deux cases du coup soufflé, quand l'utilisateur l'a demandé. */
    val hint: Pair<Square, Square>? = null,
    val filter: PuzzleFilter = PuzzleFilter(),
    /** Le bilan : réussite et thèmes à travailler. `null` tant que rien n'est tenté. */
    val stats: com.chesslab.progression.PuzzleStats? = null,
    /** Combien de puzzles attendent d'être revus. */
    val dueCount: Int = 0,
    /** Le plan du programme Woodpecker joué, `null` pour une série ordinaire. */
    val woodpeckerPlan: WoodpeckerPlan? = null,
    /** Le puzzle courant est une REPRISE dans la séance (01/12/2026) : un puzzle raté qui revient. */
    val isRetry: Boolean = false,
    /** Les réussites d'affilée du puzzle courant (sa jauge de maîtrise), s'il vient de vos parties. */
    val masteryRepetitions: Int = 0,
    /** Répétition libre : le rang du puzzle courant dans le tour, et la taille du tour. `null` hors répétition. */
    val drillProgress: Pair<Int, Int>? = null,
    /** Un puzzle rejoué seul depuis « Tous mes puzzles » : le bouton de suite le RELANCE. */
    val singleReplay: Boolean = false,
    /**
     * Faux quand la série « Mes parties » n'a plus rien de DÛ à servir : le bouton « Suivant » disparaît, comme sur iOS
     * (`hasNextPuzzle`). Vrai partout ailleurs.
     */
    val hasNext: Boolean = true,
)

/**
 * Compose une file de puzzles pour un filtre — la série ordinaire, ou le lot
 * d'un programme Woodpecker ([count]). Pendant de `PuzzleSessionDrawer` (iOS).
 */
object PuzzleDraw {
    suspend fun draw(
        app: Application,
        filter: PuzzleFilter,
        own: List<OwnPuzzle>,
        /** `null` : la série ordinaire (40 de la bibliothèque, vos puzzles DUS). */
        count: Int? = null,
        /**
         * Un programme Woodpecker puise dans vos puzzles dus OU NON (`PuzzleSessionDrawer.sample`, iOS). La série
         * ordinaire, elle, ne sert que ceux dont l'échéance est venue — ou qui n'en ont pas encore (14/12/2026 :
         * Android les servait tous, en boucle ; iOS fait foi). « Répéter », « Ratés » et « À revoir » l'ignorent aussi.
         */
        ignoresSchedule: Boolean = false,
    ): List<Puzzle> = withContext(Dispatchers.IO) {
        val db = LibraryDatabase.get(app)
        val fromCollection = filter.collection != null || filter.source == PuzzleSource.imported
        val everyOwn = if (filter.source == PuzzleSource.lichess || fromCollection) emptyList()
            else own.filter { (!filter.starredOnly || it.starred) && (filter.onlyFen == null || it.fen == filter.onlyFen) }
                .map { it.toPuzzle() }.filter { PuzzleAnswer.accepts(it, filter, isOwn = true) }
        val followsSchedule = !ignoresSchedule && !filter.drill && !filter.missedOnly && !filter.reviewOnly
        val mine = if (!followsSchedule || everyOwn.isEmpty()) everyOwn else {
            val now = System.currentTimeMillis()
            val notDue = runCatching { db.puzzleProgress().all() }.getOrDefault(emptyList())
                .filter { progress -> progress.dueAt?.let { it > now } ?: false }.map { it.externalId }.toSet()
            everyOwn.filter { it.id !in notDue }
        }
        runCatching {
            when {
                // Une collection importée (ou toutes) : jamais mêlée au tirage général.
                fromCollection -> {
                    val collection = if (filter.collection != null) db.importedPuzzles().inCollection(filter.collection)
                        else db.importedPuzzles().all()
                    val pool = collection.map { it.toPuzzle() }.filter { PuzzleAnswer.accepts(it, filter, isOwn = true) }
                    val kept = when {
                        filter.missedOnly -> db.puzzleProgress().missedImportedIds().toSet().let { ids -> pool.filter { it.id in ids } }
                        filter.reviewOnly -> db.puzzleProgress().reviewImportedIds().toSet().let { ids -> pool.filter { it.id in ids } }
                        else -> pool
                    }.shuffled()
                    if (count != null) kept.take(count) else kept
                }
                // Les ratés, dus ou non : la progression dit lesquels, la
                // bibliothèque et vos puzzles maison disent ce qu'ils sont.
                filter.missedOnly || filter.reviewOnly -> {
                    val missed = (if (filter.reviewOnly) db.puzzleProgress().reviewIds() else db.puzzleProgress().missedIds()).toSet()
                    val library = if (filter.source == PuzzleSource.ownGames) emptyList()
                        else PuzzleRepository.byIds(app.assets, missed)
                            .filter { PuzzleAnswer.accepts(it, filter, isOwn = false) }
                    val all = (mine.filter { it.id in missed } + library).shuffled()
                    if (count != null) all.take(count) else all
                }
                filter.drill -> mine.shuffled()
                // Les marqués n'existent que parmi vos puzzles : jamais de bibliothèque avec eux.
                filter.source == PuzzleSource.ownGames || filter.starredOnly ->
                    if (count != null) mine.shuffled().take(count) else mine
                else -> PuzzleRepository.sample(
                    app.assets,
                    count = count ?: 40,
                    ratings = filter.ratings,
                    theme = filter.theme?.raw,
                    phase = filter.phase?.raw,
                    extra = mine,
                )
            }
        }.getOrDefault(emptyList())
    }
}

/**
 * Résoudre des puzzles. Pendant réduit de `PuzzleSolveViewModel.swift`.
 *
 * Convention de la bibliothèque : la FEN est DÉJÀ au trait du résolveur, et
 * `solutionLANs` commence par SON coup. L'app joue donc les coups d'index
 * impair (les ripostes) et attend ceux d'index pair.
 */
class PuzzleViewModel(app: Application) : AndroidViewModel(app) {

    private var queue: List<Puzzle> = emptyList()
    private var cursor = 0
    /** Les puzzles ratés de cette séance, qui reviendront quelques positions plus loin (jamais en Woodpecker). */
    private var retryQueue = PuzzleRetryQueue<Puzzle>()
    /** Combien de puzzles la séance a montrés (reprises comprises) : le rang du puzzle courant, à partir de 1. */
    private var sessionIndex = 0
    /** Où la série reprend une fois la reprise jouée. */
    private var resumeIndex: Int? = null
    private var board = Board()
    private var step = 0
    /** L'indice a été demandé pendant CE puzzle (la flèche, elle, s'efface à chaque coup). */
    private var hintUsed = false

    var ui by mutableStateOf(PuzzleUiState(status = s(R.string.puzzle_loading)))
        private set

    init { load(PuzzleFilter()) }

    /**
     * Une série sur UN thème — l'entrée depuis la progression (« à travailler »).
     * Toutes provenances, comme iOS (`PuzzleSessionFilter(theme:)`).
     */
    fun trainTheme(raw: String) {
        val kind = PuzzleThemeKind.entries.firstOrNull { it.raw == raw } ?: return
        setFilter(PuzzleFilter(theme = kind))
    }

    /** Change de filtre : la file se reconstitue autour de ce qu'on demande. */
    fun setFilter(filter: PuzzleFilter) {
        // Ce view model vit autant que l'activité : sortir d'un programme
        // Woodpecker pour une série ordinaire doit recharger, même à filtre égal.
        if (filter == ui.filter && program == null) return
        load(filter)
    }

    // MARK: Woodpecker

    /** Le programme joué, `null` pour une série ordinaire. Pendant du mode programme d'iOS. */
    private var program: WoodpeckerProgram? = null
    /** Chrono du puzzle courant : temps ACTIF, en pause hors du premier plan. */
    private var clockStartedAt: Long? = null
    private var clockAccumulatedMs = 0L

    /**
     * Ouvre un programme sur son puzzle courant. Un cycle bouclé et laissé là
     * repart sur le suivant : revenir au programme, c'est vouloir continuer.
     */
    fun openWoodpecker(id: String) {
        if (program?.id == id && ui.woodpeckerPlan != null) return
        loading?.cancel()
        loading = viewModelScope.launch {
            val dao = LibraryDatabase.get(getApplication()).woodpecker()
            val stored = withContext(Dispatchers.IO) { dao.byId(id) }
            var plan = stored?.plan
            if (stored == null || plan == null) {
                ui = ui.copy(loading = false, puzzle = null, woodpeckerPlan = null, status = s(R.string.woodpecker_missing))
                return@launch
            }
            program = stored
            if (plan.currentCycle.isComplete) {
                plan = plan.startNextCycle()
                persist(plan)
            }
            ui = ui.copy(loading = false, woodpeckerPlan = plan, hint = null)
            presentWoodpecker()
        }
    }

    private fun presentWoodpecker() {
        val plan = ui.woodpeckerPlan ?: return
        val index = plan.currentItemIndex ?: return
        queue = listOf(plan.items[index].toPuzzle(index))
        present(0)
        clockAccumulatedMs = 0
        clockStartedAt = System.currentTimeMillis()
    }

    /** La réponse va au PROGRAMME — jamais à la répétition espacée, ni aux stats. */
    private fun recordWoodpecker(solved: Boolean) {
        val plan = ui.woodpeckerPlan ?: return
        com.chesslab.dailysession.TrainingDays.markToday(getApplication())
        com.chesslab.dailysession.TrainingDays.markWoodpeckerPracticed(getApplication())
        val seconds = elapsedOnPuzzleMs() / 1000.0
        clockStartedAt = null
        clockAccumulatedMs = 0
        val next = plan.record(solved, seconds)
        ui = ui.copy(woodpeckerPlan = next)
        persist(next)
    }

    private fun persist(plan: WoodpeckerPlan) {
        val current = program ?: return
        val updated = current.copy(planJson = plan.toJson(), updatedAt = System.currentTimeMillis())
        program = updated
        viewModelScope.launch(Dispatchers.IO) {
            LibraryDatabase.get(getApplication()).woodpecker().put(updated)
        }
    }

    /** Lance le cycle suivant sur le même lot, dans un nouvel ordre. */
    fun startNextCycle() {
        val plan = ui.woodpeckerPlan ?: return
        if (!plan.currentCycle.isComplete) return
        val next = plan.startNextCycle()
        ui = ui.copy(woodpeckerPlan = next)
        persist(next)
        presentWoodpecker()
    }

    fun pauseClock() {
        val started = clockStartedAt ?: return
        clockAccumulatedMs += System.currentTimeMillis() - started
        clockStartedAt = null
    }

    fun resumeClock() {
        if (ui.woodpeckerPlan == null || ui.outcome != PuzzleOutcome.solving || clockStartedAt != null) return
        clockStartedAt = System.currentTimeMillis()
    }

    private fun elapsedOnPuzzleMs(now: Long = System.currentTimeMillis()): Long =
        clockAccumulatedMs + (clockStartedAt?.let { now - it } ?: 0L)

    /** Temps actif du cycle, puzzle en cours compris — le chrono affiché. */
    fun cycleElapsedSeconds(now: Long = System.currentTimeMillis()): Double {
        val plan = ui.woodpeckerPlan ?: return 0.0
        val running = if (ui.outcome == PuzzleOutcome.solving) elapsedOnPuzzleMs(now) / 1000.0 else 0.0
        return plan.currentCycle.activeSeconds + running
    }

    /**
     * Le chargement en cours. Un nouveau filtre ANNULE le précédent : `init`
     * charge sans filtre et l'écran pose le sien aussitôt — deux passes sur la
     * bibliothèque, et la plus lente des deux écrasait la file de l'autre.
     */
    private var loading: Job? = null

    /**
     * Les deux cases du coup de PRÉPARATION d'un puzzle importé, à surligner au
     * départ : « qu'est-ce qui a changé ? ». `null` sans préparation.
     */
    private fun setupSquares(puzzle: Puzzle): Pair<Square, Square>? {
        val lan = puzzle.setup ?: return null
        if (lan.length < 4) return null
        return Square(lan.substring(0, 2)) to Square(lan.substring(2, 4))
    }

    private fun load(filter: PuzzleFilter) {
        program = null
        clockStartedAt = null
        ui = ui.copy(woodpeckerPlan = null)
        loading?.cancel()
        loading = viewModelScope.launch { fill(filter) }
    }

    private suspend fun fill(filter: PuzzleFilter) {
        ui = ui.copy(loading = true, filter = filter, hint = null)
        val app = getApplication<Application>()
        val db = LibraryDatabase.get(app)
        val own = withContext(Dispatchers.IO) { runCatching { db.ownPuzzles().all() }.getOrDefault(emptyList()) }
        val due = withContext(Dispatchers.IO) {
            runCatching { db.puzzleProgress().dueCount(System.currentTimeMillis()) }.getOrDefault(0)
        }
        // Le bilan, recalculé depuis la progression — jamais un compteur qui
        // dérive de ce qu'il compte.
        val stats = withContext(Dispatchers.IO) {
            runCatching { com.chesslab.progression.PuzzleStats.compute(db.puzzleProgress().allForStats()) }.getOrNull()
        }
        queue = PuzzleDraw.draw(app, filter, own, count = filter.limit)
        retryQueue = PuzzleRetryQueue()
        sessionIndex = 0
        resumeIndex = null
        ui = ui.copy(loading = false, dueCount = due, stats = stats, singleReplay = filter.drill && queue.size == 1)
        if (queue.isEmpty()) {
            ui = ui.copy(
                puzzle = null,
                status = s(
                    when {
                        filter.reviewOnly -> R.string.puzzle_no_review
                        filter.missedOnly -> R.string.puzzle_no_missed
                        filter.source == PuzzleSource.ownGames && own.isEmpty() -> R.string.puzzle_no_own
                        !filter.isEmpty -> R.string.puzzle_none_match
                        else -> R.string.puzzle_library_unavailable
                    }
                ),
            )
        } else {
            present(0)
        }
    }

    /** Répétition libre : la journée compte comme travaillée, rien d'autre n'est écrit. */
    private fun recordDrill() {
        com.chesslab.dailysession.TrainingDays.markToday(getApplication())
    }

    /**
     * Range le résultat, et programme la prochaine rencontre. Ce qu'on vient
     * de rater revient demain ; ce qu'on a résolu s'éloigne.
     */
    private fun recordProgress(puzzle: Puzzle, success: Boolean, result: PuzzleResult) {
        if (ui.isRetry) {
            // Une reprise : l'échéance reste celle du premier échec (demain), la maîtrise ne compte pas.
            viewModelScope.launch(Dispatchers.IO) {
                com.chesslab.dailysession.TrainingDays.markToday(getApplication())
                // Retrouvé à la reprise : n'est plus « raté » (voir [PuzzleSchedule.afterRetrySolved]).
                if (success) {
                    val dao = LibraryDatabase.get(getApplication()).puzzleProgress()
                    dao.byId(puzzle.id)?.let { current ->
                        val updated = PuzzleSchedule.afterRetrySolved(current)
                        if (updated != current) dao.put(updated.copy(updatedAt = System.currentTimeMillis()))
                    }
                }
            }
            return
        }
        // Raté : il reviendra quelques positions plus loin, une fois (01/12/2026).
        if (result == PuzzleResult.missed && ui.woodpeckerPlan == null) {
            retryQueue.missed(puzzle, id = puzzle.id, atIndex = sessionIndex)
        }
        store(puzzle, success, result)
    }

    private fun store(puzzle: Puzzle, success: Boolean, result: PuzzleResult) = viewModelScope.launch(Dispatchers.IO) {
        com.chesslab.dailysession.TrainingDays.markToday(getApplication())
        val dao = LibraryDatabase.get(getApplication()).puzzleProgress()
        val now = System.currentTimeMillis()
        val current = dao.byId(puzzle.id) ?: PuzzleProgress(externalId = puzzle.id, theme = puzzle.theme)
        val next = PuzzleSchedule.next(current, result, solved = success)
        // Acquis (trois réussites d'affilée) : un puzzle de vos parties sort de la séance — voir [PuzzleMastery].
        val due = PuzzleMastery.dueAt(PuzzleSchedule.dueAt(next, now), next.repetitions, puzzle.isOwnGame, now)
        dao.put(next.copy(dueAt = due, updatedAt = now, theme = puzzle.theme, rating = puzzle.rating))
        val stats = com.chesslab.progression.PuzzleStats.compute(dao.allForStats())
        withContext(Dispatchers.Main) {
            ui = ui.copy(stats = stats, masteryRepetitions = if (ui.puzzle?.id == puzzle.id) next.repetitions else ui.masteryRepetitions)
        }
    }

    private fun present(index: Int) {
        cursor = index.coerceIn(queue.indices)
        present(queue[cursor], retry = false)
        // Un puzzle rejoué seul (« Tous mes puzzles ») n'a pas de rang « 1/1 ».
        if (ui.filter.drill && queue.size > 1) ui = ui.copy(drillProgress = (cursor + 1) to queue.size)
    }

    private fun present(puzzle: Puzzle, retry: Boolean) {
        sessionIndex++
        val position = Position.fromFen(puzzle.fen) ?: return
        board = Board(position)
        step = 0
        hintUsed = false

        ui = ui.copy(
            puzzle = puzzle,
            isRetry = retry,
            hasNext = true,
            drillProgress = null,
            masteryRepetitions = 0,
            position = board.position,
            orientation = board.position.sideToMove,
            selected = null,
            legalTargets = emptySet(),
            lastMove = setupSquares(puzzle),
            checkedKing = null,
            outcome = PuzzleOutcome.solving,
            result = null,
            attemptsLeft = SettingsStore.state.value.puzzleAttempts,
            allowedAttempts = SettingsStore.state.value.puzzleAttempts,
            hint = null,
            // Cote 0 = SANS cote : c'est le cas des puzzles maison, dont la
            // difficulté n'a jamais été mesurée. Afficher « · 0 » donnerait un
            // chiffre pour une chose qu'on ne sait pas.
            status = if (puzzle.rating > 0)
                s(R.string.puzzle_prompt, s(puzzle.themeLabel), puzzle.rating)
            else s(R.string.puzzle_prompt_unrated, s(puzzle.themeLabel)),
        )
        if (puzzle.isOwnGame) {
            viewModelScope.launch(Dispatchers.IO) {
                val repetitions = runCatching { LibraryDatabase.get(getApplication()).puzzleProgress().byId(puzzle.id)?.repetitions }.getOrNull() ?: 0
                withContext(Dispatchers.Main) { if (ui.puzzle?.id == puzzle.id) ui = ui.copy(masteryRepetitions = repetitions) }
            }
        }
    }

    /** La série « Mes parties » ordinaire : elle suit les échéances, et se vide à mesure qu'on répond. */
    private val isDueSeries: Boolean
        get() = ui.filter.source == PuzzleSource.ownGames && !ui.filter.drill && !ui.filter.missedOnly &&
            !ui.filter.reviewOnly && ui.filter.collection == null && ui.woodpeckerPlan == null

    /** Après une réponse : reste-t-il un puzzle dû, ou une reprise en attente ? Sinon, plus de bouton « Suivant ». */
    private fun dueSeriesHasNext(): Boolean =
        !isDueSeries || !retryQueue.isEmpty || queue.size > (if (ui.isRetry) 0 else 1)

    fun next() {
        if (queue.isEmpty()) return
        // Programme : le puzzle suivant DU CYCLE ; en fin de cycle, l'écran
        // montre le bilan et c'est `startNextCycle` qui repart.
        ui.woodpeckerPlan?.let { plan ->
            if (plan.currentItemIndex != null && ui.outcome != PuzzleOutcome.solving) presentWoodpecker()
            return
        }
        // Répétition libre : au bout du tour, on rebat les cartes sans resservir d'emblée celui qu'on vient de jouer.
        if (ui.filter.drill) {
            if (cursor + 1 < queue.size) {
                present(cursor + 1)
            } else {
                val last = queue[cursor].id
                queue = queue.shuffled().let { if (it.size > 1 && it.first().id == last) it.drop(1) + it.first() else it }
                present(0)
            }
            return
        }
        // Séries « Ratés » et « À revoir ».
        // Un puzzle qui n'a plus l'issue de la série (raté devenu partiel ou maîtrisé,
        // partiel devenu maîtrisé) la quitte — iOS ne le retirerait plus de la base.
        val left = !ui.isRetry && when {
            ui.filter.missedOnly -> ui.result != null && ui.result != PuzzleResult.missed
            ui.filter.reviewOnly -> ui.result == PuzzleResult.mastered
            // « Mes parties » : un puzzle auquel on a répondu n'est plus dû, il quitte la série (iOS ne le retire plus).
            isDueSeries -> ui.result != null
            else -> false
        }
        val target = when {
            ui.isRetry -> resumeIndex ?: ((cursor + 1) % queue.size)
            left -> {
                queue = queue.filterIndexed { index, _ -> index != cursor }
                if (queue.isEmpty() && isDueSeries) {
                    // Plus rien de dû : ce qui a été raté et attend encore passe avant la fin (comme iOS).
                    retryQueue.take(forIndex = sessionIndex + 1, flush = true)?.let {
                        resumeIndex = null
                        present(it, retry = true)
                    }
                    return
                }
                if (queue.isEmpty()) {
                    ui = ui.copy(
                        puzzle = null,
                        status = s(if (ui.filter.reviewOnly) R.string.puzzle_no_review else R.string.puzzle_no_missed),
                    )
                    return
                }
                cursor % queue.size
            }
            else -> (cursor + 1) % queue.size
        }.coerceIn(queue.indices)
        // Une reprise échue passe d'abord ; la série qui boucle rend tout ce qui attend (01/12/2026).
        val retry = retryQueue.take(forIndex = sessionIndex + 1, flush = target == 0)
        if (retry != null) {
            resumeIndex = target
            present(retry, retry = true)
            return
        }
        resumeIndex = null
        present(target)
    }

    fun onSquareTap(square: Square) {
        val puzzle = ui.puzzle ?: return
        if (ui.outcome != PuzzleOutcome.solving || ui.busy || ui.pendingPromotion != null) return

        val selected = ui.selected
        if (selected != null && square in ui.legalTargets) {
            attempt(selected, square, puzzle)
            return
        }

        val piece = board.position.piece(square)
        ui = if (piece != null && piece.color == board.position.sideToMove) {
            ui.copy(selected = square, legalTargets = board.legalMoves(square).toSet())
        } else {
            ui.copy(selected = null, legalTargets = emptySet())
        }
    }

    private fun attempt(from: Square, to: Square, puzzle: Puzzle) {
        val expected = puzzle.solution.getOrNull(step) ?: return
        val played = from.notation + to.notation

        // On compare AVANT de jouer : un coup faux ne doit pas salir le plateau.
        // Un autre coup qui mate reste juste (voir `PuzzleAnswer.deliversMate`) ;
        // une promotion hors solution attend le choix de la pièce pour être jugée.
        val isExpected = expected.startsWith(played)
        if (!isExpected) {
            val promotes = board.position.piece(from)?.kind == Piece.Kind.pawn && to.rank.value in setOf(1, 8)
            if (!promotes && !PuzzleAnswer.deliversMate(board.position, from, to)) {
                registerWrongAttempt(expected)
                return
            }
        }

        var move = board.move(pieceAt = from, to = to) ?: return
        if (isExpected && expected.length == 5) {
            move = board.completePromotion(of = move, to = kindOf(expected[4]))
        } else if (board.state is Board.State.Promotion) {
            ui = ui.copy(selected = null, legalTargets = emptySet(), pendingPromotion = move)
            return
        }
        step++
        advance(move, puzzle)
    }

    /**
     * Toucher à côté ANNULE : le coup n'est pas joué, et il ne compte pas
     * comme un essai. Promouvoir en dame à la place de quelqu'un qui n'a pas
     * encore choisi serait lui faire rater le puzzle.
     */
    fun cancelPromotion() {
        if (ui.pendingPromotion == null) return
        board = Board(ui.position.copy())
        ui = ui.copy(pendingPromotion = null, selected = null, legalTargets = emptySet())
    }

    fun completePromotion(kind: Piece.Kind) {
        val pending = ui.pendingPromotion ?: return
        val puzzle = ui.puzzle ?: return
        val move = board.completePromotion(of = pending, to = kind)
        ui = ui.copy(pendingPromotion = null)
        val expected = puzzle.solution.getOrNull(step) ?: return
        val played = pending.start.notation + pending.end.notation
        // Promotion hors solution : juste seulement si elle mate. Sinon le
        // plateau revient à la position d'avant, comme pour un coup faux.
        if (!expected.startsWith(played) && board.state !is Board.State.Checkmate) {
            board = Board(ui.position.copy())
            registerWrongAttempt(expected)
            return
        }
        step++
        advance(move, puzzle)
    }

    private fun registerWrongAttempt(expected: String) {
        val left = ui.attemptsLeft - 1
        ui = if (left > 0) {
            ui.copy(
                selected = null, legalTargets = emptySet(),
                attemptsLeft = left,
                status = q(R.plurals.puzzle_wrong_tries, left, left),
            )
        } else {
            com.chesslab.sound.Haptics.illegal()
            // `step` compte coups du joueur ET ripostes : il joue aux pas pairs.
            val result = PuzzleResult.classify(
                solved = false, hadWrongAttempt = true, playerMovesFound = (step + 1) / 2,
            )
            if (ui.woodpeckerPlan != null) recordWoodpecker(solved = false)
            else if (ui.filter.drill) recordDrill()
            else {
                StatsStore.recordPuzzle(getApplication(), solvedIt = false)
                ui.puzzle?.let { StatsStore.recordRating(getApplication(), false, it.rating) }
                ui.puzzle?.let { recordProgress(it, success = false, result = result) }
            }
            ui.copy(
                selected = null, legalTargets = emptySet(),
                outcome = PuzzleOutcome.failed,
                result = result,
                hasNext = dueSeriesHasNext(),
                attemptedCount = ui.attemptedCount + 1,
                status = s(R.string.puzzle_wrong_solution, expected),
            )
        }
    }

    /** Le coup du résolveur est joué : on enchaîne la riposte, ou on conclut. */
    private fun advance(move: Move, puzzle: Puzzle) {
        show(move, s(R.string.puzzle_good))

        // Un mat clôt le puzzle même s'il restait des coups à la séquence.
        if (step >= puzzle.solution.size || board.state is Board.State.Checkmate) {
            com.chesslab.sound.Haptics.gameEnded()
            val result = PuzzleResult.classify(
                solved = true, hadWrongAttempt = ui.attemptsLeft < ui.allowedAttempts, playerMovesFound = (step + 1) / 2,
            )
            if (ui.woodpeckerPlan != null) recordWoodpecker(solved = true)
            else if (ui.filter.drill) recordDrill()
            else {
                StatsStore.recordPuzzle(getApplication(), solvedIt = true)
                StatsStore.recordRating(getApplication(), true, puzzle.rating, usedHint = hintUsed)
                recordProgress(puzzle, success = true, result = result)
            }
            ui = ui.copy(
                outcome = PuzzleOutcome.solved,
                result = result,
                hasNext = dueSeriesHasNext(),
                solvedCount = ui.solvedCount + 1,
                attemptedCount = ui.attemptedCount + 1,
                status = s(R.string.puzzle_solved),
            )
            return
        }

        viewModelScope.launch {
            ui = ui.copy(busy = true)
            delay(450)                      // le temps de voir le coup
            val lan = puzzle.solution[step]
            var reply = board.move(pieceAt = Square(lan.substring(0, 2)), to = Square(lan.substring(2, 4)))
            if (reply != null && lan.length == 5) {
                reply = board.completePromotion(of = reply, to = kindOf(lan[4]))
            }
            step++
            ui = ui.copy(busy = false, hint = null)
            if (reply != null) show(reply, s(R.string.your_turn))
        }
    }

    /**
     * Montre le coup à jouer, sans le jouer : l'utilisateur garde la main, et
     * son essai reste entier. C'est un coup de pouce, pas une reddition.
     */
    fun showHint() {
        if (ui.outcome != PuzzleOutcome.solving) return
        val puzzle = ui.puzzle ?: return
        val lan = puzzle.solution.getOrNull(step) ?: return
        if (lan.length < 4) return
        hintUsed = true
        ui = ui.copy(hint = Square(lan.substring(0, 2)) to Square(lan.substring(2, 4)))
    }

    private fun show(move: Move, status: String) {
        val state = board.state
        val checked = when (state) {
            is Board.State.Check -> kingSquare(state.color)
            is Board.State.Checkmate -> kingSquare(state.color)
            else -> null
        }
        ui = ui.copy(
            position = board.position,
            selected = null,
            legalTargets = emptySet(),
            lastMove = move.start to move.end,
            checkedKing = checked,
            status = if (ui.outcome == PuzzleOutcome.solving) status else ui.status,
        )
    }

    private fun kingSquare(color: Piece.Color): Square? =
        board.position.pieces.firstOrNull { it.kind == Piece.Kind.king && it.color == color }?.square

    private fun kindOf(c: Char): Piece.Kind = when (c) {
        'q' -> Piece.Kind.queen
        'r' -> Piece.Kind.rook
        'b' -> Piece.Kind.bishop
        else -> Piece.Kind.knight
    }
}
