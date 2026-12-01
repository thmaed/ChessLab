package com.chesslab.guess

import androidx.room.ColumnInfo
import androidx.room.Dao
import androidx.room.Entity
import androidx.room.Index
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.PrimaryKey
import androidx.room.Query
import kotlinx.coroutines.flow.Flow
import kotlin.math.roundToInt

/**
 * Les scores de « Devinez le coup » (28/11/2026). Pendant de `GuessScores.swift`.
 *
 * Un enregistrement par ESSAI (partie jouée jusqu'au bilan), jamais modifié ensuite : le meilleur score et le
 * nombre d'essais s'en déduisent. Le transfert `.clab` les emporte, et la fusion n'a qu'à ajouter ceux qui
 * manquent (identifiant stable) — aucun conflit à trancher.
 */
@Entity(tableName = "guess_attempts", indices = [Index("gameKey")])
data class GuessAttempt(
    @PrimaryKey val uid: String,
    /** La partie : [GuessScores.key]. */
    val gameKey: String,
    val points: Int,
    val maxPoints: Int,
    val playedAt: Long,
    /**
     * Les coups jugés justes et, parmi eux, ceux du maître trouvés tels quels — pour les statistiques générales
     * (29/11/2026, base v16). Le nombre de coups devinés vaut `maxPoints / 3`.
     */
    @ColumnInfo(defaultValue = "0") val rightCount: Int = 0,
    @ColumnInfo(defaultValue = "0") val masterCount: Int = 0,
    /**
     * Le détail coup par coup (01/12/2026, base v17, [GuessDetail]) : le verdict et la qualité du coup du maître, deux
     * lettres par coup deviné. Vide pour les essais plus anciens : les statistiques détaillées ne comptent qu'eux.
     */
    @ColumnInfo(defaultValue = "") val detail: String = "",
) {
    val moveCount: Int get() = maxPoints / GuessTheMove.MAX_POINTS_PER_MOVE
}

/**
 * Les statistiques générales de « Devinez le coup » (29/11/2026), tirées de tous les essais : en tête de
 * l'explorateur et dans Progression. Pendant de `GuessStats` (iOS), même calcul.
 */
data class GuessStats(
    val games: Int,
    val moves: Int,
    val right: Int,
    val master: Int,
    val points: Int,
    val maxPoints: Int,
    /** La meilleure part des points sur une partie d'au moins [MINIMUM_MOVES_FOR_RECORD] coups devinés. */
    val record: Int?,
    /** La moyenne des [TREND_WINDOW] dernières parties, et celle des dix d'avant (dès trois) : la tendance. */
    val recentAverage: Int?,
    val recentCount: Int,
    val previousAverage: Int?,
) {
    /** La part des points sur l'ensemble des coups (pondérée par coup, pas par partie). */
    val percent: Int get() = percent(points, maxPoints)
    val rightPercent: Int get() = if (moves == 0) 0 else (right.toDouble() / moves * 100).roundToInt()
    val masterPercent: Int get() = if (moves == 0) 0 else (master.toDouble() / moves * 100).roundToInt()
    val delta: Int? get() = if (previousAverage != null && recentAverage != null) recentAverage - previousAverage else null

    companion object {
        const val MINIMUM_MOVES_FOR_RECORD = 10
        const val TREND_WINDOW = 10

        fun percent(points: Int, maxPoints: Int): Int =
            if (maxPoints == 0) 0 else (points.toDouble() / maxPoints * 100).roundToInt()

        /** `null` tant qu'aucune partie n'a été jouée. */
        fun compute(attempts: List<GuessAttempt>): GuessStats? {
            val played = attempts.filter { it.maxPoints > 0 }.sortedBy { it.playedAt }
            if (played.isEmpty()) return null
            val percents = played.map { percent(it.points, it.maxPoints) }
            val recent = percents.takeLast(TREND_WINDOW)
            val earlier = percents.dropLast(recent.size).takeLast(TREND_WINDOW)
            fun average(values: List<Int>) = (values.sum().toDouble() / values.size).roundToInt()
            return GuessStats(
                games = played.size,
                moves = played.sumOf { it.moveCount },
                right = played.sumOf { it.rightCount },
                master = played.sumOf { it.masterCount },
                points = played.sumOf { it.points },
                maxPoints = played.sumOf { it.maxPoints },
                record = played.filter { it.moveCount >= MINIMUM_MOVES_FOR_RECORD }.maxOfOrNull { percent(it.points, it.maxPoints) },
                recentAverage = average(recent),
                recentCount = recent.size,
                previousAverage = if (earlier.size >= 3) average(earlier) else null,
            )
        }
    }
}

@Dao
interface GuessAttemptDao {
    @Insert(onConflict = OnConflictStrategy.IGNORE)
    suspend fun insert(attempt: GuessAttempt)

    @Query("SELECT * FROM guess_attempts")
    suspend fun all(): List<GuessAttempt>

    @Query("SELECT * FROM guess_attempts")
    fun observeAll(): Flow<List<GuessAttempt>>
}

object GuessScores {
    /** Le meilleur score d'une partie, et le nombre d'essais. */
    data class Best(val attempts: Int, val bestPoints: Int, val bestMaxPoints: Int) {
        val percent: Int get() = if (bestMaxPoints == 0) 0 else (bestPoints.toDouble() / bestMaxPoints * 100).roundToInt()
    }

    private val comment = Regex("\\{[^}]*\\}")
    private val lineComment = Regex(";[^\\n]*")
    private val nag = Regex("\\$\\d+")
    private val moveNumber = Regex("^\\d+\\.+")
    private val suffix = Regex("[+#!?]+$")
    private val spaces = Regex("\\s+")
    private val results = setOf("1-0", "0-1", "1/2-1/2", "*")

    /**
     * L'identité d'une partie, tirée de ses COUPS seulement (ni en-têtes, ni commentaires, ni variantes, ni signes
     * d'échec ou d'appréciation). FNV-1a 64 bits en hexadécimal : le même calcul qu'iOS, vérifié par le même
     * vecteur de test des deux côtés.
     */
    fun key(pgn: String): String {
        val body = pgn.split("\n").filterNot { it.trim().startsWith("[") }.joinToString("\n")
        val text = lineComment.replace(comment.replace(body, " "), " ")
        // Les variantes, imbriquées : on ne garde que la profondeur zéro.
        var depth = 0
        val kept = StringBuilder()
        for (c in text) {
            when {
                c == '(' -> depth++
                c == ')' -> depth = maxOf(0, depth - 1)
                depth == 0 -> kept.append(c)
            }
        }
        val tokens = nag.replace(kept, " ").split(spaces).mapNotNull { raw ->
            val token = moveNumber.replace(raw, "")
            if (token.isEmpty() || token in results) return@mapNotNull null
            suffix.replace(token, "").replace("0-0-0", "O-O-O").replace("0-0", "O-O").ifEmpty { null }
        }
        var hash = -0x340d631b7bdddcdbL // 0xcbf29ce484222325
        for (byte in tokens.joinToString(" ").toByteArray(Charsets.UTF_8)) {
            hash = hash xor (byte.toLong() and 0xff)
            hash *= 0x100000001b3L
        }
        return java.lang.Long.toUnsignedString(hash, 16).padStart(16, '0')
    }

    /** Le meilleur de chaque partie : la plus forte PART des points (à part égale, le plus de points). */
    fun best(attempts: List<GuessAttempt>): Map<String, Best> {
        val result = HashMap<String, Best>()
        for (a in attempts) {
            if (a.maxPoints <= 0) continue
            val entry = result[a.gameKey] ?: Best(0, 0, 0)
            val candidate = Best(0, a.points, a.maxPoints)
            result[a.gameKey] = if (entry.bestMaxPoints == 0 || isBetter(candidate, entry)) {
                Best(entry.attempts + 1, a.points, a.maxPoints)
            } else {
                entry.copy(attempts = entry.attempts + 1)
            }
        }
        return result
    }

    fun isBetter(a: Best, b: Best): Boolean {
        val left = a.bestPoints.toLong() * b.bestMaxPoints
        val right = b.bestPoints.toLong() * a.bestMaxPoints
        return if (left != right) left > right else a.bestPoints > b.bestPoints
    }
}
