package com.chesslab.guess

import com.chesslab.analysis.MoveQuality

/**
 * Le détail coup par coup d'un essai (01/12/2026), rangé dans [GuessAttempt.detail] : DEUX lettres par coup deviné, le
 * verdict puis la qualité du coup du maître (« - » quand le moteur n'a rien dit). Pendant de `GuessDetail` (iOS,
 * `GuessInsights.swift`) : mêmes lettres, le même texte des deux côtés.
 */
object GuessDetail {
    data class Move(val verdict: GuessTheMove.Verdict, val masterQuality: MoveQuality?)

    fun verdictCode(verdict: GuessTheMove.Verdict): Char = when (verdict) {
        GuessTheMove.Verdict.master -> 'm'
        GuessTheMove.Verdict.better -> 'b'
        GuessTheMove.Verdict.equal -> 'e'
        GuessTheMove.Verdict.close -> 'c'
        GuessTheMove.Verdict.inaccurate -> 'i'
        GuessTheMove.Verdict.wrong -> 'w'
        GuessTheMove.Verdict.revealed -> 'r'
    }

    fun qualityCode(quality: MoveQuality?): Char = when (quality) {
        MoveQuality.brilliant -> 'B'
        MoveQuality.great -> 'G'
        MoveQuality.best -> 'S'
        MoveQuality.excellent -> 'E'
        MoveQuality.good -> 'O'
        MoveQuality.book -> 'K'
        MoveQuality.inaccuracy -> 'I'
        MoveQuality.mistake -> 'M'
        MoveQuality.miss -> 'X'
        MoveQuality.blunder -> 'U'
        null -> '-'
    }

    private val verdicts = GuessTheMove.Verdict.entries.associateBy { verdictCode(it) }
    private val qualities = MoveQuality.entries.associateBy { qualityCode(it) }

    fun encode(answers: List<GuessTheMove.Answer>): String =
        buildString { for (a in answers) { append(verdictCode(a.verdict)); append(qualityCode(a.masterQuality)) } }

    /** Les coups d'un détail ; une paire illisible (version future, fichier abîmé) est sautée, pas fatale. */
    fun decode(text: String): List<Move> = (0 until text.length - 1 step 2).mapNotNull { i ->
        verdicts[text[i]]?.let { Move(it, qualities[text[i + 1]]) }
    }
}

/**
 * Les statistiques détaillées de « Coup de maître » (01/12/2026) : la courbe, vos réponses, les moments clés, puis par
 * maître, par époque et par ouverture, et la collection. Pendant de `GuessInsights` (iOS), même calcul.
 */
data class GuessInsights(
    val history: List<Point>,
    /** Coups au détail connu (essais depuis le 01/12/2026), et leur répartition par verdict. */
    val detailedMoves: Int,
    val verdicts: Map<GuessTheMove.Verdict, Int>,
    /** Les coups « !! » et « ! » du maître, et ceux que vous avez trouvés (verdict juste). */
    val brilliantTotal: Int,
    val brilliantFound: Int,
    /** Les erreurs du maître (« ?! », « ? », « ?? », occasion manquée), et celles corrigées (un coup meilleur). */
    val masterErrorsTotal: Int,
    val masterErrorsImproved: Int,
    /** Les maîtres sur lesquels au moins [MINIMUM_MOVES_PER_MASTER] coups ont été devinés, du mieux lu au plus résistant. */
    val masters: List<MasterShare>,
    val eras: List<EraShare>,
    val families: List<FamilyShare>,
    val libraryPlayed: Int,
    val libraryTotal: Int,
    val famousPlayed: Int,
    val famousTotal: Int,
    val mastersMet: Int,
    val mastersTotal: Int,
    val importedPlayed: Int,
) {
    /** Une partie jouée, dans l'ordre : sa part des points et la moyenne glissante des [ROLLING_WINDOW] dernières. */
    data class Point(val index: Int, val percent: Int, val rolling: Int)

    /** Une ligne d'une répartition (maître, époque, ouverture) : points sur le maximum, coups devinés, parties. */
    data class Share(val points: Int = 0, val maxPoints: Int = 0, val games: Int = 0) {
        val percent: Int get() = GuessStats.percent(points, maxPoints)
        val moves: Int get() = maxPoints / GuessTheMove.MAX_POINTS_PER_MOVE
    }

    data class MasterShare(val name: String, val share: Share)
    data class EraShare(val era: MasterGameLibrary.Era, val share: Share)
    data class FamilyShare(val family: MasterGameLibrary.EcoFamily, val share: Share)

    /** Les mieux lus et les plus résistants, sans doublon : jusqu'à `count` de chaque côté. */
    fun masterExtremes(count: Int = 3): Pair<List<MasterShare>, List<MasterShare>> {
        if (masters.size <= count) return masters to emptyList()
        return masters.take(count) to masters.takeLast(minOf(count, masters.size - count)).reversed()
    }

    companion object {
        const val ROLLING_WINDOW = 5

        /**
         * L'échelle du graphique de progression (03/12/2026) : 0–100 % tant que peu de parties sont jouées ; sinon resserrée de
         * dix points autour des extrêmes (points et moyenne), par paliers de dix, avec au moins 40 points d'amplitude.
         * Pendant de `GuessInsights.chartRange(history:)` (iOS).
         */
        fun chartRange(history: List<Point>): IntRange {
            if (history.size < 4) return 0..100
            val values = history.flatMap { listOf(it.percent, it.rolling) }
            var low = maxOf(0, (values.min() / 10) * 10 - 10)
            var high = minOf(100, ((values.max() + 9) / 10) * 10 + 10)
            if (high - low < 40) {
                val missing = 40 - (high - low)
                low = maxOf(0, low - missing / 2)
                high = minOf(100, low + 40)
                low = maxOf(0, high - 40)
            }
            return low..high
        }
        const val MINIMUM_MOVES_PER_MASTER = 15

        /** Arrondi à la façon de Swift (`.rounded()`, moitié loin de zéro) : les mêmes chiffres qu'iOS. */
        private fun average(values: List<Int>): Int = Math.round(values.sum().toDouble() / values.size).toInt()

        /** `null` tant qu'aucune partie n'a été jouée. `keys` : la clé de score de chaque partie de `games`, même ordre. */
        fun compute(
            attempts: List<GuessAttempt>,
            games: List<MasterGame>,
            keys: List<String>,
            masters: List<MasterGameLibrary.Player>,
        ): GuessInsights? {
            val played = attempts.filter { it.maxPoints > 0 }.sortedBy { it.playedAt }
            if (played.isEmpty()) return null

            val percents = played.map { GuessStats.percent(it.points, it.maxPoints) }
            val history = percents.indices.map { i ->
                Point(i + 1, percents[i], average(percents.subList(maxOf(0, i - ROLLING_WINDOW + 1), i + 1)))
            }

            val verdicts = HashMap<GuessTheMove.Verdict, Int>()
            var detailed = 0; var brilliant = 0; var brilliantFound = 0; var errors = 0; var improved = 0
            for (attempt in played) {
                for (move in GuessDetail.decode(attempt.detail)) {
                    detailed++
                    verdicts[move.verdict] = (verdicts[move.verdict] ?: 0) + 1
                    when (move.masterQuality) {
                        MoveQuality.brilliant, MoveQuality.great -> {
                            brilliant++
                            if (move.verdict.isRight) brilliantFound++
                        }
                        MoveQuality.inaccuracy, MoveQuality.mistake, MoveQuality.miss, MoveQuality.blunder -> {
                            errors++
                            if (move.verdict == GuessTheMove.Verdict.better) improved++
                        }
                        else -> Unit
                    }
                }
            }

            val byKey = HashMap<String, MasterGame>()
            for ((game, key) in games.zip(keys)) byKey.putIfAbsent(key, game)
            val masterNames = masters.mapTo(HashSet()) { it.name }
            val perMaster = HashMap<String, Share>()
            val perEra = HashMap<MasterGameLibrary.Era, Share>()
            val perFamily = HashMap<MasterGameLibrary.EcoFamily, Share>()
            val playedKeys = HashSet<String>()
            val importedKeys = HashSet<String>()
            fun Share.plus(attempt: GuessAttempt, newGame: Boolean) =
                Share(this.points + attempt.points, this.maxPoints + attempt.maxPoints, this.games + if (newGame) 1 else 0)
            for (attempt in played) {
                val game = byKey[attempt.gameKey]
                if (game == null) { importedKeys += attempt.gameKey; continue }
                val newGame = playedKeys.add(attempt.gameKey)
                for (name in setOf(game.white, game.black)) if (name in masterNames) {
                    perMaster[name] = (perMaster[name] ?: Share()).plus(attempt, newGame)
                }
                game.era?.let { perEra[it] = (perEra[it] ?: Share()).plus(attempt, newGame) }
                game.ecoFamily?.let { perFamily[it] = (perFamily[it] ?: Share()).plus(attempt, newGame) }
            }

            val ranked = perMaster.filter { it.value.moves >= MINIMUM_MOVES_PER_MASTER }
                .map { MasterShare(it.key, it.value) }
                .sortedWith(compareByDescending<MasterShare> { it.share.percent }.thenByDescending { it.share.moves }.thenBy { it.name })
            val libraryKeys = keys.toSet()
            val famousKeys = games.zip(keys).filter { it.first.isFamous }.mapTo(HashSet()) { it.second }
            return GuessInsights(
                history = history,
                detailedMoves = detailed,
                verdicts = verdicts,
                brilliantTotal = brilliant,
                brilliantFound = brilliantFound,
                masterErrorsTotal = errors,
                masterErrorsImproved = improved,
                masters = ranked,
                eras = MasterGameLibrary.Era.entries.mapNotNull { era -> perEra[era]?.let { EraShare(era, it) } },
                families = MasterGameLibrary.EcoFamily.entries.mapNotNull { f -> perFamily[f]?.let { FamilyShare(f, it) } },
                libraryPlayed = playedKeys.size,
                libraryTotal = libraryKeys.size,
                famousPlayed = playedKeys.count { it in famousKeys },
                famousTotal = famousKeys.size,
                mastersMet = perMaster.size,
                mastersTotal = masters.size,
                importedPlayed = importedKeys.size,
            )
        }
    }
}
