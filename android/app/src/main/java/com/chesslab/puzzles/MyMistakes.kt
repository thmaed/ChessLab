package com.chesslab.puzzles

/**
 * « Mes erreurs » (02/12/2026, étape 3 du plan du retour de Mohammed) : l'état des puzzles tirés de VOS parties — ce
 * qui est à revoir, ce qui attend son tour, ce qui est acquis — et où se trouvent les erreurs qui reviennent (par
 * thème, par phase de la partie). Pure : ni base, ni horloge. Pendant de `MyMistakes.swift`.
 */
data class MistakeRecord(val theme: String, val phase: String?, val repetitions: Int, val dueAt: Long?)

data class MyMistakesSummary(
    val total: Int = 0,
    /** Trois réussites d'affilée : le puzzle est sorti de la séance (voir [PuzzleMastery]). */
    val acquired: Int = 0,
    /** Dus maintenant : ils reviennent dans la séance du jour. */
    val due: Int = 0,
    val themes: List<Bucket> = emptyList(),
    val phases: List<Bucket> = emptyList(),
) {
    /** Un groupe (un thème, une phase) : combien de puzzles, dont combien acquis, combien à revoir maintenant. */
    data class Bucket(val key: String, val total: Int = 0, val acquired: Int = 0, val due: Int = 0) {
        /** Ce qui reste à travailler : tout sauf l'acquis. */
        val remaining: Int get() = total - acquired
    }

    /** Les autres : pas encore acquis, mais leur échéance n'est pas venue. */
    val waiting: Int get() = total - acquired - due

    companion object {
        /** Les trois phases dans l'ordre d'une partie, même à zéro : le tableau garde sa forme. */
        val PHASE_ORDER = listOf("opening", "middlegame", "endgame")

        fun make(records: List<MistakeRecord>, now: Long): MyMistakesSummary {
            var acquiredCount = 0
            var dueCount = 0
            val themes = linkedMapOf<String, Bucket>()
            val phases = PHASE_ORDER.associateWithTo(linkedMapOf()) { Bucket(it) }
            for (record in records) {
                val isAcquired = PuzzleMastery.isAcquired(record.repetitions)
                val isDue = !isAcquired && (record.dueAt?.let { it <= now } ?: true)
                if (isAcquired) acquiredCount++
                if (isDue) dueCount++
                fun Bucket.add() = copy(total = this.total + 1, acquired = this.acquired + (if (isAcquired) 1 else 0), due = this.due + (if (isDue) 1 else 0))
                themes[record.theme] = (themes[record.theme] ?: Bucket(record.theme)).add()
                record.phase?.let { phase -> phases[phase]?.let { phases[phase] = it.add() } }
            }
            // Les thèmes où il reste le plus à faire d'abord ; à égalité, le plus gros groupe, puis l'ordre alphabétique.
            val sorted = themes.values.sortedWith(
                compareByDescending<Bucket> { it.remaining }.thenByDescending { it.total }.thenBy { it.key }
            )
            return MyMistakesSummary(records.size, acquiredCount, dueCount, sorted, phases.values.toList())
        }
    }
}
