package com.chesslab.guess

import chesskit.Board
import chesskit.Piece
import chesskit.Position
import chesskit.SanParser
import com.chesslab.analysis.EcoOpening
import com.chesslab.analysis.EcoOpeningLookup
import com.chesslab.analysis.EvalConversion
import com.chesslab.analysis.MoveClassifier
import com.chesslab.analysis.MoveQuality
import kotlin.math.roundToInt

/**
 * « Devinez le coup » (28/11/2026, idée de Ron d'après le *Solitaire Chess* de Pandolfini) : on rejoue une
 * partie de maître en cachant la suite et on devine, coup après coup, ce que le maître a joué. Pendant de
 * `GuessTheMove.swift` : la partie PURE du module (la ligne, les coups à deviner, le verdict, le barème).
 */
object GuessTheMove {

    /** `winner` : le camp qui a gagné (idée de Ron, 29/11/2026), les deux sur une nulle. Pendant iOS. */
    enum class Side {
        white, black, both, winner;

        /** Le camp réel, une fois le résultat connu. */
        fun resolved(result: String?): Side = if (this != winner) this else when (result) {
            "1-0" -> white
            "0-1" -> black
            else -> both
        }

        fun includes(color: Piece.Color): Boolean = when (this) {
            white -> color == Piece.Color.white
            black -> color == Piece.Color.black
            both, winner -> true
        }
    }

    /** [keyMomentsOnly] : ne deviner que les moments clés ([isKeyMoment]) ; parties du recueil seulement. */
    data class Settings(val side: Side = Side.both, val startMove: Int = DEFAULT_START_MOVE, val keyMomentsOnly: Boolean = false)

    /**
     * Un MOMENT CLÉ (idée de Ron, 29/11/2026) : un coup du maître que Stockfish annote — « !! », « ! », « ?! », « ? »,
     * « ?? » ou l'occasion manquée. Pendant de `GuessTheMove.isKeyMoment` (iOS).
     */
    fun isKeyMoment(quality: MoveQuality?): Boolean = when (quality) {
        MoveQuality.brilliant, MoveQuality.great, MoveQuality.inaccuracy, MoveQuality.mistake,
        MoveQuality.miss, MoveQuality.blunder -> true
        else -> false
    }

    /** Un coup de Stockfish et sa valeur, du point de vue du joueur au trait (« +1,2 », « #3 »). Pendant iOS. */
    data class EngineMove(val san: String, val eval: String) {
        companion object {
            fun evalText(cp: Int, mate: Int?): String {
                if (mate != null) return if (mate > 0) "#$mate" else "\u2212#${-mate}"
                val pawns = cp / 100.0
                val text = String.format(java.util.Locale.getDefault(), "%.1f", kotlin.math.abs(pawns))
                return when {
                    pawns >= 0.05 -> "+$text"
                    pawns <= -0.05 -> "\u2212$text"
                    else -> String.format(java.util.Locale.getDefault(), "%.1f", 0.0)
                }
            }
        }
    }

    const val DEFAULT_START_MOVE = 7
    const val MAX_POINTS_PER_MOVE = 3

    /**
     * Les meilleurs coups de Stockfish montrés dans le verdict. Le précalcul en connaît six (01/12/2026), qui servent
     * tous à juger le coup joué sans calcul ; l'écran n'en garde que trois, comme avant.
     */
    const val SHOWN_ENGINE_MOVES = 3

    /** Un demi-coup de la partie du maître. [fenBefore] : la position AVANT le coup. */
    data class Ply(
        val fenBefore: String,
        val san: String,
        val lan: String,
        val mover: Piece.Color,
        val moveNumber: Int,
    )

    /** La ligne principale d'une partie, prête à rejouer. */
    data class Line(
        val plies: List<Ply>,
        val white: String,
        val black: String,
        val event: String?,
        val year: Int?,
        val result: String?,
        /** Comment la partie s'est terminée ([ending]) ; `null` sans résultat ou si la partie n'a pas été lue jusqu'au bout. */
        val outcome: Ending? = null,
    ) {
        fun guessIndices(settings: Settings): List<Int> {
            val side = settings.side.resolved(result)
            return plies.indices.filter { plies[it].moveNumber >= settings.startMove && side.includes(plies[it].mover) }
        }

        /** Le premier demi-coup hors théorie, `null` si toute la partie y reste. */
        fun theoryExitIndex(book: List<EcoOpening>): Int? {
            val path = ArrayList<String>()
            for ((index, ply) in plies.withIndex()) {
                path += ply.san
                if (!EcoOpeningLookup.isInBook(path, book)) return index
            }
            return null
        }

        companion object {
            /**
             * `null` si le PGN ne se lit pas ou commence ailleurs qu'à la position initiale (une partie à
             * avantage ou une finale n'a rien d'une partie de maître).
             */
            fun parse(pgn: String): Line? {
                val headers = MasterGameLibrary.headers(pgn)
                if (!headers["FEN"].isNullOrEmpty()) return null
                val board = Board(Position.standard)
                val plies = ArrayList<Ply>()
                val tokens = MasterGameLibrary.movetext(pgn)
                for (token in tokens) {
                    val position = board.position
                    val move = SanParser.parse(token, position) ?: break
                    val fen = position.fen
                    val mover = position.sideToMove
                    val number = position.clock.fullmoves
                    var made = board.move(move.start, move.end) ?: break
                    if (board.state is Board.State.Promotion) {
                        made = board.completePromotion(made, move.promotedPiece?.kind ?: Piece.Kind.queen)
                    }
                    plies += Ply(fen, made.san, made.lan, mover, number)
                }
                if (plies.isEmpty()) return null
                return Line(
                    plies = plies,
                    white = headers["White"]?.takeIf { it.isNotEmpty() } ?: "?",
                    black = headers["Black"]?.takeIf { it.isNotEmpty() } ?: "?",
                    event = headers["Event"]?.takeIf { it.isNotEmpty() && !it.startsWith("?") },
                    year = headers["Date"]?.take(4)?.toIntOrNull(),
                    result = headers["Result"]?.takeIf { it.isNotEmpty() },
                    outcome = if (plies.size == tokens.size) ending(board.state, headers["Result"], headers["Termination"]) else null,
                )
            }
        }
    }

    /** Comment une partie s'est terminée (29/11/2026). `winner` : `null` sur une nulle. Pendant de `GameOutcome` (iOS). */
    data class Ending(val winner: Piece.Color?, val reason: Reason) {
        @Suppress("EnumEntryName")
        enum class Reason { checkmate, resignation, timeout, agreement, stalemate, repetition, insufficientMaterial, fiftyMoves }
    }

    /**
     * Mat, pat, répétition, matériel insuffisant ou 50 coups se lisent sur l'échiquier final. Sinon, le résultat
     * décide : une partie gagnée sans mat est un ABANDON du perdant (au temps si l'en-tête `Termination` le dit :
     * « Time forfeit » de Lichess, « won on time » de Chess.com), une nulle sans motif sur l'échiquier un ACCORD MUTUEL
     * (sauf motif écrit dans `Termination`). `null` sans résultat. Pendant de `GuessTheMove.outcome` (iOS).
     */
    fun ending(state: Board.State, result: String?, termination: String?): Ending? {
        when (state) {
            is Board.State.Checkmate -> return Ending(state.color.opposite, Ending.Reason.checkmate)
            is Board.State.Draw -> return Ending(null, when (state.reason) {
                Board.State.DrawReason.stalemate -> Ending.Reason.stalemate
                Board.State.DrawReason.repetition -> Ending.Reason.repetition
                Board.State.DrawReason.insufficientMaterial -> Ending.Reason.insufficientMaterial
                Board.State.DrawReason.fiftyMoves -> Ending.Reason.fiftyMoves
                Board.State.DrawReason.agreement -> Ending.Reason.agreement
            })
            else -> Unit
        }
        val reason = termination.orEmpty().lowercase()
        return when (result) {
            "1-0", "0-1" -> Ending(
                if (result == "1-0") Piece.Color.white else Piece.Color.black,
                if ("time" in reason || "temps" in reason) Ending.Reason.timeout else Ending.Reason.resignation,
            )
            "1/2-1/2" -> Ending(null, when {
                "repetition" in reason -> Ending.Reason.repetition
                "insufficient" in reason -> Ending.Reason.insufficientMaterial
                "stalemate" in reason -> Ending.Reason.stalemate
                "50" in reason || "fifty" in reason -> Ending.Reason.fiftyMoves
                else -> Ending.Reason.agreement
            })
            else -> null
        }
    }

    /**
     * La position de la vignette d'une partie importée (le recueil l'a déjà, dans son en-tête `Thumb`) : celle du
     * 12e coup, ou la dernière d'une partie plus courte. Même règle que `build_collection.py` et que
     * `GuessTheMove.thumbnailFEN(pgn:)` (iOS).
     */
    const val THUMBNAIL_PLIES = 22

    fun thumbnailFen(pgn: String): String? {
        if (!MasterGameLibrary.headers(pgn)["FEN"].isNullOrEmpty()) return null
        val board = Board(Position.standard)
        for (token in MasterGameLibrary.movetext(pgn).take(THUMBNAIL_PLIES)) {
            val move = SanParser.parse(token, board.position) ?: break
            val made = board.move(move.start, move.end) ?: break
            if (board.state is Board.State.Promotion) board.completePromotion(made, move.promotedPiece?.kind ?: Piece.Kind.queen)
        }
        return board.position.fen
    }

    enum class Verdict {
        master, better, equal, close, inaccurate, wrong, revealed;

        /** Juste ou faux — le compte que fait Ron. « Aussi bon que le maître » est juste. */
        val isRight: Boolean get() = this == master || this == better || this == equal

        /**
         * Le barème (29/11/2026, mesuré sur 1 868 coups avec Maia-3 et Stockfish ; pendant iOS) : le coup du maître
         * et un coup MEILLEUR valent 3 ; « aussi bon » reste juste mais vaut 2 ; « presque » 1 ; une imprécision ne
         * rapporte plus rien. L'ancien barème (3/3/3/2/1/0) donnait 31 % des points à un joueur jouant au hasard.
         */
        val points: Int
            get() = when (this) {
                master, better -> 3
                equal -> 2
                close -> 1
                inaccurate, wrong, revealed -> 0
            }
    }

    /**
     * Le verdict d'un coup deviné, avec les probabilités de gain du JOUEUR AU TRAIT après le coup deviné et
     * après celui du maître. Mêmes seuils que [MoveClassifier]. Pendant de `GuessTheMove.verdict`.
     */
    fun verdict(userLan: String, masterLan: String, userWin: Double?, masterWin: Double?): Verdict {
        if (userLan == masterLan) return Verdict.master
        if (userWin == null || masterWin == null) return Verdict.wrong
        val loss = masterWin - userWin
        return when {
            loss <= -MoveClassifier.EXCELLENT_THRESHOLD -> Verdict.better
            loss < MoveClassifier.EXCELLENT_THRESHOLD -> Verdict.equal
            loss < MoveClassifier.INACCURACY_THRESHOLD -> Verdict.close
            loss < MoveClassifier.MISTAKE_THRESHOLD -> Verdict.inaccurate
            else -> Verdict.wrong
        }
    }

    fun winPercent(cp: Int, mate: Int?): Double =
        if (mate != null) EvalConversion.fromMate(mate) else EvalConversion.fromCentipawns(cp)

    data class Answer(
        val plyIndex: Int,
        val moveNumber: Int,
        val mover: Piece.Color,
        val masterSan: String,
        val userSan: String?,
        val verdict: Verdict,
        val masterQuality: MoveQuality? = null,
        /** Les meilleurs coups de Stockfish (trois pour une partie du recueil, deux sinon), quand il y a à comparer. */
        val engineTop: List<EngineMove> = emptyList(),
        val explanation: String? = null,
    )

    /** `master` : les coups du maître trouvés tels quels (comptés aussi dans `right`). */
    data class Summary(val right: Int, val wrong: Int, val points: Int, val maxPoints: Int, val master: Int = 0) {
        val percent: Int get() = if (maxPoints == 0) 0 else (points.toDouble() / maxPoints * 100).roundToInt()

        companion object {
            fun of(answers: List<Answer>): Summary {
                val right = answers.count { it.verdict.isRight }
                return Summary(
                    right = right,
                    master = answers.count { it.verdict == Verdict.master },
                    wrong = answers.size - right,
                    points = answers.sumOf { it.verdict.points },
                    maxPoints = answers.size * MAX_POINTS_PER_MOVE,
                )
            }
        }
    }
}
