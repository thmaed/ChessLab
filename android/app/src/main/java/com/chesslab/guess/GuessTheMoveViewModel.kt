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
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * L'écran de jeu de « Devinez le coup ». Pendant de `GuessTheMoveViewModel.swift` : même enchaînement —
 * ouverture jouée d'office, calcul du moteur EN COULISSE pendant qu'on réfléchit, verdict avec flèches,
 * « Continuer » joue le coup du maître puis les réponses adverses.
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

    private var board = Board(Position.standard)
    /** La session ouverte : l'écran n'affiche rien d'une session précédente (le modèle vit avec l'activité). */
    var openedSession: Long? by mutableStateOf(null)
        private set
    var unreadable by mutableStateOf(false)
        private set
    private data class Prefetch(val best: Map<Int, GuessEngine.Line>, val master: GuessEngine.Line?)
    private var prefetch: Deferred<Prefetch>? = null
    private var work: Job? = null
    private var startsEngine = true

    val summary: GuessTheMove.Summary get() = GuessTheMove.Summary.of(answers)
    val currentPly: GuessTheMove.Ply? get() = line?.plies?.getOrNull(plyIndex)
    val acceptsMove: Boolean get() = phase == Phase.awaitingGuess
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
        line = parsed
        guessIndices = parsed.guessIndices(settings)
        theoryExitIndex = parsed.theoryExitIndex(EcoOpeningLoader.bookLines(getApplication<Application>().assets))
        board = Board(Position.standard)
        plyIndex = 0
        lastMove = null
        answers = emptyList()
        current = null
        arrows = emptyList()
        engineUnavailable = !startsEngine
        val firstGuess = guessIndices.firstOrNull() ?: parsed.plies.size
        while (plyIndex < firstGuess) applyMasterPly()
        phase = Phase.starting
        openedSession = session
        beginGuessOrFinish()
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

    fun continueAfterVerdict() {
        if (phase != Phase.verdict) return
        current = null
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

    private fun beginGuessOrFinish() {
        val ply = currentPly
        if (ply == null || plyIndex !in guessIndices) {
            phase = Phase.finished
            Haptics.gameEnded()
            return
        }
        phase = Phase.awaitingGuess
        if (engineUnavailable) { prefetch = null; return }
        val context = getApplication<Application>()
        prefetch = viewModelScope.async {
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
        val pending = prefetch
        val context = getApplication<Application>()
        work = viewModelScope.launch {
            val pre = pending?.await()
            val userLine = if (userLan != null && userLan != ply.lan && !engineUnavailable) {
                GuessEngine.search(context, ply.fenBefore, listOf(userLan))[1]
            } else null
            val verdict = if (userLan != null) {
                GuessTheMove.verdict(userLan, ply.lan, userLine?.winPercent, pre?.master?.winPercent)
            } else GuessTheMove.Verdict.revealed
            val best = pre?.best?.get(1)
            val explanation = if (!verdict.isRight && verdict != GuessTheMove.Verdict.revealed && boardAfterUser != null && userLine != null) {
                MoveExplainer.explain(boardAfterUser.position, userLine.pv.drop(1))?.sentence(context)
            } else null
            val bestShown = best?.takeIf { it.lan != ply.lan && it.lan != userLan }
            val bestSan = bestShown?.let { sanOf(it.lan, ply.fenBefore) }
            val answer = GuessTheMove.Answer(
                plyIndex = index, moveNumber = ply.moveNumber, mover = ply.mover,
                masterSan = ply.san, userSan = userSan, verdict = verdict,
                masterQuality = masterQuality(index, pre), engineBestSan = bestSan, explanation = explanation,
            )
            answers = answers + answer
            current = answer
            arrows = buildList {
                if (userLan != null && userLan != ply.lan) arrow(userLan, Arrow.Kind.user)?.let(::add)
                bestShown?.let { b -> if (b.lan != userLan) arrow(b.lan, Arrow.Kind.engine)?.let(::add) }
                arrow(ply.lan, Arrow.Kind.master)?.let(::add)
            }
            phase = Phase.verdict
            if (verdict.isRight) Haptics.move() else Haptics.illegal()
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
