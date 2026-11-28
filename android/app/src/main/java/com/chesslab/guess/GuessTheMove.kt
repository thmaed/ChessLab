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

    enum class Side {
        white, black, both;

        fun includes(color: Piece.Color): Boolean = when (this) {
            white -> color == Piece.Color.white
            black -> color == Piece.Color.black
            both -> true
        }
    }

    data class Settings(val side: Side = Side.both, val startMove: Int = DEFAULT_START_MOVE)

    const val DEFAULT_START_MOVE = 7
    const val MAX_POINTS_PER_MOVE = 3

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
    ) {
        fun guessIndices(settings: Settings): List<Int> = plies.indices.filter {
            plies[it].moveNumber >= settings.startMove && settings.side.includes(plies[it].mover)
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
                for (token in MasterGameLibrary.movetext(pgn)) {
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
                )
            }
        }
    }

    enum class Verdict {
        master, better, equal, close, inaccurate, wrong, revealed;

        /** Juste ou faux — le compte que fait Ron. « Aussi bon que le maître » est juste. */
        val isRight: Boolean get() = this == master || this == better || this == equal

        val points: Int
            get() = when (this) {
                master, better, equal -> 3
                close -> 2
                inaccurate -> 1
                wrong, revealed -> 0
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
        val engineBestSan: String? = null,
        val explanation: String? = null,
    )

    data class Summary(val right: Int, val wrong: Int, val points: Int, val maxPoints: Int) {
        val percent: Int get() = if (maxPoints == 0) 0 else (points.toDouble() / maxPoints * 100).roundToInt()

        companion object {
            fun of(answers: List<Answer>): Summary {
                val right = answers.count { it.verdict.isRight }
                return Summary(
                    right = right,
                    wrong = answers.size - right,
                    points = answers.sumOf { it.verdict.points },
                    maxPoints = answers.size * MAX_POINTS_PER_MOVE,
                )
            }
        }
    }
}
