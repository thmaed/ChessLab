package com.chesslab.guess

import android.app.Application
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
import com.chesslab.analysis.EcoOpeningLoader
import com.chesslab.analysis.EcoOpeningLookup
import com.chesslab.analysis.MoveClassifier
import com.chesslab.analysis.MoveExplainer
import com.chesslab.analysis.MoveQuality
import com.chesslab.sound.Haptics
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** La roulette du coup du maître : le temps de le voir avant que la partie n'avance (pendant de
 *  `masterAdvanceNanoseconds`, 30/11/2026). */
const val MASTER_ADVANCE_MS = 2_000L

/**
 * L'écran de jeu de « Devinez le coup ». Pendant de `GuessTheMoveViewModel.swift` : même enchaînement —
 * ouverture jouée d'office, calcul du moteur EN COULISSE pendant qu'on réfléchit, verdict avec flèches, puis le
 * coup du maître et les réponses adverses : seul après la roulette si on a deviné le coup du maître, sur
 * « Continuer » sinon — la pause garde les possibilités à l'écran (retour de l'utilisateur, 30/11/2026).
 */
class GuessTheMoveViewModel(app: Application) : AndroidViewModel(app) {

    enum class Phase { starting, replaying, awaitingGuess, evaluating, verdict, finished }

    /** Une flèche du verdict : coup du maître, coup proposé ou meilleur coup du moteur. */
    data class Arrow(val from: Square, val to: Square, val kind: Kind) {
        enum class Kind { master, user, engine }
    }

    var line: GuessTheMove.Line? by mutableStateOf(null)
        private set
    var settings by mutableStateOf(GuessTheMove.Settings())
        private set
    var pgn: String = ""
        private set
    var guessIndices: List<Int> = emptyList()
        private set
    var theoryExitIndex: Int? = null
        private set
    var position: Position by mutableStateOf(Position.standard)
        private set
    var plyIndex by mutableStateOf(0)
        private set
    var lastMove: Pair<Square, Square>? by mutableStateOf(null)
        private set
    var phase by mutableStateOf(Phase.starting)
        private set
    var answers by mutableStateOf<List<GuessTheMove.Answer>>(emptyList())
        private set
    var current: GuessTheMove.Answer? by mutableStateOf(null)
        private set
    var engineUnavailable by mutableStateOf(false)
        private set
    var selected: Square? by mutableStateOf(null)
        private set
    var legalTargets: Set<Square> by mutableStateOf(emptySet())
        private set
    var arrows: List<Arrow> by mutableStateOf(emptyList())
        private set
    /** Le verdict en cours s'efface DE LUI-MÊME : seulement le coup du maître, la roulette tourne
     *  [MASTER_ADVANCE_MS]. Un autre coup (même aussi bon ou meilleur) met la partie en pause sur ses flèches
     *  jusqu'à « Continuer » (pendant de `autoAdvancing`, 30/11/2026). */
    var autoAdvancing by mutableStateOf(false)
        private set

    private var board = Board(Position.standard)
    /** La session ouverte : l'écran n'affiche rien d'une session précédente (le modèle vit avec l'activité). */
    var openedSession: Long? by mutableStateOf(null)
        private set
    var unreadable by mutableStateOf(false)
        private set
    /** `fromTable` : tiré du précalcul ([MasterEngineTable]) plutôt que calculé sur l'appareil. */
    private data class Prefetch(val best: Map<Int, GuessEngine.Line>, val master: GuessEngine.Line?, val fromTable: Boolean = false) {
        companion object {
            /** Le précalcul d'une position du recueil : meilleur, deuxième et maître, d'une même recherche profonde. */
            fun of(entry: MasterEngineTable.Entry): Prefetch {
                fun line(lan: String, s: MasterEngineTable.Score) = GuessEngine.Line(lan, if (lan.isEmpty()) emptyList() else listOf(lan), s.cp, s.mate)
                val best = HashMap<Int, GuessEngine.Line>()
                entry.top.forEachIndexed { rank, candidate -> best[rank + 1] = line(candidate.lan, candidate.score) }
                return Prefetch(best, line(entry.masterLan, entry.masterScore), fromTable = true)
            }
        }
    }
    private var prefetch: Deferred<Prefetch>? = null
    private var work: Job? = null
    private var startsEngine = true
    /** Où ranger la partie après chaque coup deviné, pour la reprendre plus tard (pendant de `progressStore`,
     *  01/12/2026). */
    var progressStore: GuessProgressStore = GuessProgressStore.get(app)
    /** Les réponses d'une partie interrompue, posées au premier coup à deviner (après les moments clés). */
    private var pendingResume: List<GuessTheMove.Answer>? = null

    /** L'identité de la partie pour ses scores ([GuessScores.key]). */
    var scoreKey: String = ""
        private set
    /** L'essai de CETTE partie est-il enregistré ? Une seule fois par partie. */
    private var attemptRecorded = false
    /** Le meilleur des essais PRÉCÉDENTS sur cette partie, pour le bilan (`null` = premier essai). */
    var previousBest: GuessScores.Best? by mutableStateOf(null)
        private set

    val summary: GuessTheMove.Summary get() = GuessTheMove.Summary.of(answers)
    val currentPly: GuessTheMove.Ply? get() = line?.plies?.getOrNull(plyIndex)
    /** Pendant la consultation, le plateau ne prend aucun coup : on ne devine que sur la position de la partie. */
    val acceptsMove: Boolean get() = phase == Phase.awaitingGuess && reviewIndex == null

    // MARK: Consultation (28/11/2026, pendant de GuessTheMoveViewModel.swift)

    /** Revoir les coups DÉJÀ joués : le nombre de demi-coups de la position consultée (0 = position initiale),
     *  toujours inférieur à [plyIndex] — avancer au-delà montrerait la réponse. `null` = la partie, en direct. */
    var reviewIndex: Int? by mutableStateOf(null)
        private set
    val isReviewing: Boolean get() = reviewIndex != null
    /** La position montrée : celle de la partie, ou celle qu'on consulte. */
    val displayedPosition: Position get() {
        val k = reviewIndex ?: return position
        return line?.plies?.getOrNull(k)?.let { Position.fromFen(it.fenBefore) } ?: position
    }
    /** Le dernier coup de la position montrée, pour son surlignage. */
    val displayedLastMove: Pair<Square, Square>? get() {
        val k = reviewIndex ?: return lastMove
        val ply = line?.plies?.getOrNull(k - 1) ?: return null
        return Square.valueOf(ply.lan.substring(0, 2)) to Square.valueOf(ply.lan.substring(2, 4))
    }
    /** Les flèches du verdict ne valent que pour la position de la partie. */
    val displayedArrows: List<Arrow> get() = if (reviewIndex == null) arrows else emptyList()

    /** Le coup du maître deviné : sa qualité sur l'échiquier quand elle se remarque (!!, !, ?!, ?, ??, coup manqué —
     *  [GuessTheMove.isKeyMoment]), sur sa case d'arrivée — au bout de la flèche pendant le verdict, puis sur la pièce
     *  jouée jusqu'au coup suivant (pendant de `masterQualityBadge`, 30/11/2026). Sans pause : la roulette tourne. */
    val masterQualityBadge: Pair<Square, MoveQuality>? get() {
        if (reviewIndex != null || phase == Phase.evaluating) return null
        val answer = current ?: return null
        if (answer.verdict != GuessTheMove.Verdict.master) return null
        val quality = answer.masterQuality ?: return null
        if (!GuessTheMove.isKeyMoment(quality)) return null
        if (plyIndex != answer.plyIndex && plyIndex != answer.plyIndex + 1) return null
        val ply = line?.plies?.getOrNull(answer.plyIndex) ?: return null
        return Square.valueOf(ply.lan.substring(2, 4)) to quality
    }
    val canGoBack: Boolean get() = (reviewIndex ?: plyIndex) > 0 && phase != Phase.starting && phase != Phase.finished
    val canGoForward: Boolean get() = reviewIndex != null

    fun goBack() {
        if (!canGoBack) return
        selected = null; legalTargets = emptySet()
        holdVerdict()
        reviewIndex = (reviewIndex ?: plyIndex) - 1
    }

    fun goForward() {
        val k = reviewIndex ?: return
        reviewIndex = if (k + 1 >= plyIndex) null else k + 1
    }

    fun goLive() { reviewIndex = null }

    /** Toucher un coup du fil : la position juste APRÈS lui (le dernier coup joué = la partie en direct). */
    fun showPosition(afterPly: Int) {
        if (afterPly >= plyIndex || phase == Phase.starting || phase == Phase.finished) return
        selected = null; legalTargets = emptySet()
        holdVerdict()
        reviewIndex = if (afterPly + 1 >= plyIndex) null else afterPly + 1
    }
    /** Le fil de la partie : les coups déjà joués (pendant de `playedPlies`). */
    val playedPlies: List<GuessTheMove.Ply> get() = line?.plies?.take(plyIndex).orEmpty()
    /** La réponse donnée sur ce demi-coup, s'il a été deviné. */
    fun answer(at: Int): GuessTheMove.Answer? = answers.firstOrNull { it.plyIndex == at }
    /** Le camp au trait dans la partie — sa plaque dit « À vous » quand c'est son coup qu'on devine. */
    val sideToMove: Piece.Color get() = position.sideToMove
    val orientation: Piece.Color get() = if (settings.side == GuessTheMove.Side.black) Piece.Color.black else Piece.Color.white
    val progress: Pair<Int, Int> get() = minOf(answers.size + 1, guessIndices.size) to guessIndices.size

    /** Ouvre une partie. Sans effet si cette session est déjà ouverte (retour d'un autre écran). */
    fun open(session: Long, pgn: String, settings: GuessTheMove.Settings, startsEngine: Boolean = true) {
        if (openedSession == session) return
        work?.cancel(); prefetch?.cancel()
        val parsed = GuessTheMove.Line.parse(pgn)
        unreadable = parsed == null
        if (parsed == null) { line = null; openedSession = session; return }
        this.startsEngine = startsEngine
        this.pgn = pgn
        this.settings = settings
        scoreKey = GuessScores.key(pgn)
        attemptRecorded = false
        previousBest = null
        line = parsed
        guessIndices = parsed.guessIndices(settings)
        theoryExitIndex = parsed.theoryExitIndex(EcoOpeningLoader.bookLines(getApplication<Application>().assets))
        board = Board(Position.standard)
        plyIndex = 0
        lastMove = null
        answers = emptyList()
        current = null
        arrows = emptyList()
        autoAdvancing = false
        reviewIndex = null
        engineUnavailable = !startsEngine
        phase = Phase.starting
        openedSession = session
        // Une partie interrompue de la même partie, aux MÊMES réglages : on la reprend. L'écran de choix efface la
        // sauvegarde avant un nouveau départ (« Commencer ») ; on ne reprend que sur « Reprendre » (pendant iOS).
        pendingResume = progressStore.progress(scoreKey)?.takeIf { it.settings == settings }?.answers
        if (!settings.keyMomentsOnly) {
            startAtFirstGuess()
            return
        }
        // Les moments clés se lisent dans le précalcul, HORS du fil de l'interface (pendant iOS, 29/11/2026).
        val context = getApplication<Application>()
        work = viewModelScope.launch {
            val all = guessIndices
            val key = withContext(Dispatchers.Default) {
                all.filter { index ->
                    val ply = parsed.plies[index]
                    val entry = MasterEngineTable.entry(context.assets, ply.fenBefore, ply.lan) ?: return@filter false
                    GuessTheMove.isKeyMoment(masterQuality(index, Prefetch.of(entry)))
                }
            }
            // Une partie sans moment clé dans la plage (ou absente du précalcul) se devine en entier.
            if (key.isNotEmpty()) guessIndices = key
            startAtFirstGuess()
        }
    }

    private fun startAtFirstGuess() {
        val plies = line?.plies ?: return
        var target = guessIndices.firstOrNull() ?: plies.size
        // La reprise (01/12/2026) : au premier coup à deviner APRÈS la dernière réponse, le dernier verdict affiché
        // au-dessus de la question ; toutes les réponses déjà données, elle mène au bilan.
        val resumed = pendingResume
        pendingResume = null
        if (!resumed.isNullOrEmpty() && resumed.all { it.plyIndex in plies.indices }) {
            answers = resumed
            current = resumed.last()
            target = guessIndices.firstOrNull { it > resumed.last().plyIndex } ?: plies.size
        }
        while (plyIndex < target && currentPly != null) {
            val before = plyIndex
            applyMasterPly()
            if (plyIndex == before) break
        }
        beginGuessOrFinish()
    }

    /** Après chaque réponse : la partie telle qu'elle reprendra. */
    private fun saveProgress() {
        val plies = line?.plies ?: return
        val last = answers.lastOrNull() ?: return
        val next = guessIndices.firstOrNull { it > last.plyIndex }
        val summary = this.summary
        progressStore.save(GuessProgress(
            scoreKey, pgn, settings, answers, System.currentTimeMillis(),
            next?.let { plies[it].moveNumber }, summary.points, summary.maxPoints,
        ))
    }

    // MARK: Saisie

    fun tap(square: Square) {
        if (!acceptsMove) return
        val from = selected
        if (from != null && square in legalTargets) {
            attemptMove(from, square)
            return
        }
        val piece = board.position.piece(square)
        if (piece != null && piece.color == board.position.sideToMove) {
            selected = square
            legalTargets = board.legalMoves(square).toSet()
        } else {
            selected = null
            legalTargets = emptySet()
        }
    }

    fun attemptMove(from: Square, to: Square) {
        val ply = currentPly ?: return
        selected = null
        legalTargets = emptySet()
        if (!acceptsMove || board.position.piece(from)?.color != board.position.sideToMove || !board.canMove(from, to)) {
            Haptics.illegal()
            return
        }
        val scratch = Board(board.position)
        var made = scratch.move(from, to) ?: return
        if (scratch.state is Board.State.Promotion) {
            val masterKind = if (ply.lan.length == 5 && ply.lan.startsWith(from.name + to.name)) promotionKind(ply.lan.last()) else null
            made = scratch.completePromotion(made, masterKind ?: Piece.Kind.queen)
        }
        Haptics.move()
        judge(made.lan, made.san, scratch)
    }

    /** « Montrer le coup » : la réponse, comptée fausse. */
    fun reveal() {
        if (!acceptsMove) return
        selected = null
        legalTargets = emptySet()
        judge(null, null, null)
    }

    /** Arrête la roulette du coup du maître : la partie reste sur le verdict et ses flèches, jusqu'à « Continuer ».
     *  Toucher le plateau ou le verdict, ou revoir un coup, pendant que la roulette tourne. */
    fun holdVerdict() {
        if (phase != Phase.verdict || !autoAdvancing) return
        autoAdvancing = false
    }

    /**
     * Après le verdict : le coup du maître est joué, puis les réponses adverses jusqu'au coup suivant à deviner.
     * « Continuer », ou la roulette du coup du maître au bout de [MASTER_ADVANCE_MS] ; le verdict ([current])
     * reste affiché au-dessus de la question suivante.
     */
    fun continueAfterVerdict() {
        if (phase != Phase.verdict) return
        autoAdvancing = false
        arrows = emptyList()
        applyMasterPly()
        Haptics.move()
        phase = Phase.replaying
        work = viewModelScope.launch {
            val plies = line?.plies ?: return@launch
            while (plyIndex < plies.size && plyIndex !in guessIndices) {
                delay(450)
                applyMasterPly()
                Haptics.move()
            }
            beginGuessOrFinish()
        }
    }

    // MARK: Interne

    private fun applyMasterPly() {
        val ply = currentPly ?: return
        val from = Square.valueOf(ply.lan.substring(0, 2))
        val to = Square.valueOf(ply.lan.substring(2, 4))
        var made = board.move(from, to) ?: return
        if (board.state is Board.State.Promotion) {
            made = board.completePromotion(made, (if (ply.lan.length == 5) promotionKind(ply.lan.last()) else null) ?: Piece.Kind.queen)
        }
        position = board.position
        lastMove = made.start to made.end
        plyIndex += 1
    }

    /** La partie terminée laisse son essai (pendant iOS, 28/11/2026) : une fois, si un coup a été deviné. */
    private fun recordAttempt() {
        val summary = this.summary
        if (attemptRecorded || summary.maxPoints == 0) return
        attemptRecorded = true
        val key = scoreKey
        val dao = com.chesslab.library.LibraryDatabase.get(getApplication()).guessAttempts()
        viewModelScope.launch {
            val previous = withContext(Dispatchers.IO) {
                val best = GuessScores.best(dao.all().filter { it.gameKey == key })[key]
                dao.insert(GuessAttempt(java.util.UUID.randomUUID().toString(), key, summary.points, summary.maxPoints, System.currentTimeMillis(),
                    rightCount = summary.right, masterCount = summary.master, detail = GuessDetail.encode(answers)))
                best
            }
            previousBest = previous
        }
    }

    private fun beginGuessOrFinish() {
        val ply = currentPly
        if (ply == null || plyIndex !in guessIndices) {
            phase = Phase.finished
            reviewIndex = null
            Haptics.gameEnded()
            recordAttempt()
            // Terminée : son essai est enregistré, il n'y a plus rien à reprendre.
            progressStore.remove(scoreKey)
            return
        }
        phase = Phase.awaitingGuess
        val context = getApplication<Application>()
        prefetch = viewModelScope.async {
            // Une partie du recueil : le calcul est déjà fait (pendant iOS, 29/11/2026), le téléphone ne calcule
            // rien ici. La table se lit hors du fil de l'interface (81 000 lignes, la première fois).
            val entry = withContext(Dispatchers.Default) { MasterEngineTable.entry(context.assets, ply.fenBefore, ply.lan) }
            if (entry != null) return@async Prefetch.of(entry)
            if (engineUnavailable) return@async Prefetch(emptyMap(), null)
            val best = GuessEngine.search(context, ply.fenBefore, multipv = 2)
            if (best.isEmpty()) engineUnavailable = true
            if (best[1]?.lan == ply.lan) return@async Prefetch(best, best[1])
            Prefetch(best, GuessEngine.search(context, ply.fenBefore, listOf(ply.lan))[1])
        }
    }

    private fun judge(userLan: String?, userSan: String?, boardAfterUser: Board?) {
        val ply = currentPly ?: return
        val index = plyIndex
        phase = Phase.evaluating
        current = null
        val pending = prefetch
        val context = getApplication<Application>()
        work = viewModelScope.launch {
            val pre = pending?.await()
            val userLine = when {
                userLan == null || userLan == ply.lan -> null
                // Un des six meilleurs coups du précalcul : sa valeur vient de la même recherche que celle du
                // maître, le téléphone ne calcule rien.
                pre?.fromTable == true && pre.best.values.any { it.lan == userLan } -> pre.best.values.first { it.lan == userLan }
                engineUnavailable -> null
                else -> GuessEngine.search(context, ply.fenBefore, listOf(userLan))[1]
            }
            val verdict = if (userLan != null) {
                GuessTheMove.verdict(userLan, ply.lan, userLine?.winPercent, pre?.master?.winPercent)
            } else GuessTheMove.Verdict.revealed
            val best = pre?.best?.get(1)
            val explanation = if (!verdict.isRight && verdict != GuessTheMove.Verdict.revealed && boardAfterUser != null && userLine != null) {
                MoveExplainer.explain(boardAfterUser.position, userLine.pv.drop(1))?.sentence(context)
            } else null
            val bestShown = best?.takeIf { it.lan != ply.lan && it.lan != userLan }
            // Les meilleurs coups de Stockfish, quand il y a à comparer : le maître n'a pas joué le meilleur, ou vous
            // avez joué un autre coup que lui (pendant iOS).
            val engineTop = if (pre != null && best != null && (best.lan != ply.lan || (userLan != null && userLan != ply.lan))) {
                // Trois au plus à l'écran, même quand le précalcul en connaît six.
                pre.best.keys.sorted().take(GuessTheMove.SHOWN_ENGINE_MOVES).mapNotNull { rank ->
                    pre.best[rank]?.takeIf { it.lan.isNotEmpty() }?.let { line ->
                        GuessTheMove.EngineMove(sanOf(line.lan, ply.fenBefore), GuessTheMove.EngineMove.evalText(line.cp, line.mate))
                    }
                }
            } else emptyList()
            val answer = GuessTheMove.Answer(
                plyIndex = index, moveNumber = ply.moveNumber, mover = ply.mover,
                masterSan = ply.san, userSan = userSan, verdict = verdict,
                masterQuality = masterQuality(index, pre), engineTop = engineTop, explanation = explanation,
            )
            answers = answers + answer
            current = answer
            saveProgress()
            arrows = buildList {
                if (userLan != null && userLan != ply.lan) arrow(userLan, Arrow.Kind.user)?.let(::add)
                bestShown?.let { b -> if (b.lan != userLan) arrow(b.lan, Arrow.Kind.engine)?.let(::add) }
                arrow(ply.lan, Arrow.Kind.master)?.let(::add)
            }
            autoAdvancing = verdict == GuessTheMove.Verdict.master
            phase = Phase.verdict
            if (verdict.isRight) Haptics.move() else Haptics.illegal()
            // Le coup du maître : la roulette, puis la partie avance d'elle-même. Tout autre coup : pause.
            if (verdict != GuessTheMove.Verdict.master) return@launch
            val answered = answers.size
            delay(MASTER_ADVANCE_MS)
            if (phase == Phase.verdict && autoAdvancing && answers.size == answered) continueAfterVerdict()
        }
    }

    private fun arrow(lan: String, kind: Arrow.Kind): Arrow? = runCatching {
        Arrow(Square.valueOf(lan.substring(0, 2)), Square.valueOf(lan.substring(2, 4)), kind)
    }.getOrNull()

    /** La qualité du coup du MAÎTRE (!!, !, ?!…), `null` sans calcul du moteur. */
    private fun masterQuality(index: Int, pre: Prefetch?): MoveQuality? {
        val best = pre?.best?.get(1) ?: return null
        val master = pre.master ?: return null
        val plies = line?.plies ?: return null
        val ply = plies[index]
        val scratch = Board(Position.fromFen(ply.fenBefore) ?: return null)
        val forced = legalMoveCount(scratch.position) == 1
        var move = scratch.move(Square.valueOf(ply.lan.substring(0, 2)), Square.valueOf(ply.lan.substring(2, 4))) ?: return null
        if (scratch.state is Board.State.Promotion) {
            move = scratch.completePromotion(move, (if (ply.lan.length == 5) promotionKind(ply.lan.last()) else null) ?: Piece.Kind.queen)
        }
        val next: Move? = plies.getOrNull(index + 1)?.let { n ->
            Board(scratch.position).move(Square.valueOf(n.lan.substring(0, 2)), Square.valueOf(n.lan.substring(2, 4)))
        }
        return MoveClassifier.classify(MoveClassifier.Input(
            winPercentBefore = best.winPercent,
            winPercentAfter = master.winPercent,
            isBestMove = best.lan == ply.lan,
            gapToSecondBest = pre.best[2]?.let { best.winPercent - it.winPercent },
            isBook = EcoOpeningLookup.isInBook(plies.take(index + 1).map { it.san },
                EcoOpeningLoader.bookLines(getApplication<Application>().assets)),
            isSacrifice = MoveClassifier.involvesSacrifice(move, scratch),
            sacrificeImmediatelyRecaptured = MoveClassifier.isImmediatelyRecaptured(move, next),
            isForced = forced,
        ))
    }

    companion object {
        fun promotionKind(letter: Char): Piece.Kind? = when (letter) {
            'q' -> Piece.Kind.queen
            'r' -> Piece.Kind.rook
            'b' -> Piece.Kind.bishop
            'n' -> Piece.Kind.knight
            else -> null
        }

        fun sanOf(lan: String, fen: String): String {
            val board = Board(Position.fromFen(fen) ?: return lan)
            var made = board.move(Square.valueOf(lan.substring(0, 2)), Square.valueOf(lan.substring(2, 4))) ?: return lan
            if (board.state is Board.State.Promotion) {
                made = board.completePromotion(made, (if (lan.length == 5) promotionKind(lan.last()) else null) ?: Piece.Kind.queen)
            }
            return made.san
        }

        fun legalMoveCount(position: Position): Int {
            val board = Board(position)
            return position.pieces.filter { it.color == position.sideToMove }.sumOf { board.legalMoves(it.square).size }
        }
    }
}
