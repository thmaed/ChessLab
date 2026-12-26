package com.chesslab.dailysession

import android.content.Context
import com.chesslab.courses.CourseRepository
import com.chesslab.library.LibraryDatabase
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/**
 * La série de jours d'entraînement (A5). Pendant de `TrainingStreak`
 * (`TrainingDays.swift`) : combien de jours de suite on a travaillé,
 * aujourd'hui compris — ou jusqu'à hier si la journée n'a pas encore commencé,
 * car une série ne meurt qu'à la fin d'un jour manqué.
 *
 * Un jour compte quand une position d'ouverture est révisée, un puzzle tenté ou
 * une finale ouverte depuis la séance. Les révisions que l'app planifie
 * elle-même après une partie (A3) n'y comptent pas. Local à l'appareil.
 */
object TrainingStreak {
    fun key(millis: Long, zone: ZoneId = ZoneId.systemDefault()): String =
        Instant.ofEpochMilli(millis).atZone(zone).toLocalDate().toString()

    fun current(days: Set<String>, nowMillis: Long = System.currentTimeMillis(), zone: ZoneId = ZoneId.systemDefault()): Int {
        var cursor: LocalDate = Instant.ofEpochMilli(nowMillis).atZone(zone).toLocalDate()
        if (cursor.toString() !in days) cursor = cursor.minusDays(1)
        var count = 0
        while (cursor.toString() in days) {
            count++
            cursor = cursor.minusDays(1)
        }
        return count
    }
}

/** Le journal des jours d'entraînement, dans les préférences. */
object TrainingDays {
    private const val FILE = "training_days"
    private const val DAYS = "days"
    private const val ENDGAME = "endgame_day"
    private const val OPENINGS_DONE = "openings_done"
    private const val WOODPECKER = "woodpecker_day"
    private const val BASELINE = "daily_baseline"

    /**
     * Les médailles et le record se lisent dans ces jours ([MedalHistory]) : on les garde longtemps — une dizaine
     * d'années, une dizaine d'octets par jour. Avant la 2.8 : 400 jours, ce qui suffisait à la seule série en cours.
     */
    private const val RETAINED = 4000
    private const val CELEBRATED = "medal_celebrated_day"

    private fun prefs(context: Context) = context.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun all(context: Context): Set<String> =
        prefs(context).getString(DAYS, "")!!.split(",").filter { it.isNotEmpty() }.toSet()

    fun markToday(context: Context, nowMillis: Long = System.currentTimeMillis()) {
        val today = TrainingStreak.key(nowMillis)
        val days = all(context)
        if (today in days) return
        prefs(context).edit().putString(DAYS, (days + today).sorted().takeLast(RETAINED).joinToString(",")).apply()
    }

    /**
     * Les jours d'un autre appareil (fichier `.clab`) : une simple RÉUNION — un jour travaillé ici ou là-bas reste un
     * jour travaillé. Rend le nombre de jours ajoutés.
     */
    fun merge(context: Context, incoming: Collection<String>): Int {
        val days = all(context)
        val merged = merged(days, incoming)
        if (merged.size == days.size) return 0
        prefs(context).edit().putString(DAYS, merged.sorted().takeLast(RETAINED).joinToString(",")).apply()
        return merged.size - days.size
    }

    /** La réunion, sans les clés illisibles d'un fichier abîmé. Fonction pure. */
    fun merged(current: Set<String>, incoming: Collection<String>): Set<String> =
        current + incoming.filter { MedalHistory.parse(it) != null }

    /**
     * La fête d'un palier ne se joue qu'UNE fois, le jour où la série l'ATTEINT (jour d'entraînement compris).
     * Pendant de `MedalCelebration` (iOS).
     */
    fun shouldCelebrateMedal(context: Context, streak: Int, trainedToday: Boolean, nowMillis: Long = System.currentTimeMillis()): Boolean {
        if (!MedalHistory.isCelebrationDay(streak, trainedToday)) return false
        val today = TrainingStreak.key(nowMillis)
        if (prefs(context).getString(CELEBRATED, null) == today) return false
        prefs(context).edit().putString(CELEBRATED, today).apply()
        return true
    }

    fun streak(context: Context, nowMillis: Long = System.currentTimeMillis()): Int =
        TrainingStreak.current(all(context), nowMillis)

    fun didTrainToday(context: Context, nowMillis: Long = System.currentTimeMillis()): Boolean =
        TrainingStreak.key(nowMillis) in all(context)

    /**
     * Combien de positions d'ouverture DUES ont été révisées aujourd'hui dans la
     * séance. C'est ce compteur — et non le nombre de positions encore dues — qui
     * dit que l'objectif du jour est atteint : avec un plafond, il reste presque
     * toujours des positions dues après les avoir faites. Pendant d'iOS.
     */
    fun openingsReviewedToday(context: Context, nowMillis: Long = System.currentTimeMillis()): Int {
        val parts = prefs(context).getString(OPENINGS_DONE, "")!!.split(":")
        return if (parts.size == 2 && parts[0] == TrainingStreak.key(nowMillis)) parts[1].toIntOrNull() ?: 0 else 0
    }

    fun addOpeningsReviewed(context: Context, n: Int = 1, nowMillis: Long = System.currentTimeMillis()) {
        val total = openingsReviewedToday(context, nowMillis) + n
        prefs(context).edit().putString(OPENINGS_DONE, "${TrainingStreak.key(nowMillis)}:$total").apply()
    }

    /**
     * A-t-on répondu à un puzzle d'un programme Woodpecker aujourd'hui ? C'est ce qui rend « faite » la
     * tâche Woodpecker de la séance : un cycle dure des jours, il ne se termine pas en une séance. Pendant d'iOS.
     */
    fun woodpeckerPracticedToday(context: Context, nowMillis: Long = System.currentTimeMillis()): Boolean =
        prefs(context).getString(WOODPECKER, null) == TrainingStreak.key(nowMillis)

    fun markWoodpeckerPracticed(context: Context, nowMillis: Long = System.currentTimeMillis()) {
        prefs(context).edit().putString(WOODPECKER, TrainingStreak.key(nowMillis)).apply()
    }

    /** La base du jour des anneaux de l'accueil (01/12/2026) : « jour:ouvertures:puzzles:finale ». Voir [DailyRingsBuilder]. */
    fun baseline(context: Context): DailyBaseline? {
        val parts = prefs(context).getString(BASELINE, "")!!.split(":")
        if (parts.size != 4) return null
        val o = parts[1].toIntOrNull() ?: return null
        val p = parts[2].toIntOrNull() ?: return null
        val f = parts[3].toIntOrNull() ?: return null
        return DailyBaseline(parts[0], o, p, f)
    }

    fun saveBaseline(context: Context, baseline: DailyBaseline) {
        prefs(context).edit().putString(BASELINE, "${baseline.day}:${baseline.openings}:${baseline.puzzles}:${baseline.finale}").apply()
    }

    /** La finale de la séance a-t-elle été ouverte aujourd'hui ? */
    fun endgameOpenedToday(context: Context, nowMillis: Long = System.currentTimeMillis()): Boolean =
        prefs(context).getString(ENDGAME, null) == TrainingStreak.key(nowMillis)

    fun markEndgameOpened(context: Context, nowMillis: Long = System.currentTimeMillis()) {
        prefs(context).edit().putString(ENDGAME, TrainingStreak.key(nowMillis)).apply()
        markToday(context, nowMillis)
    }
}

/** Une étape de la séance du jour. */
data class DailySessionStep(
    val kind: Kind,
    /** Ce qu'il reste à faire : positions, puzzles… 1 pour la finale tant qu'elle n'est pas ouverte. */
    val remaining: Int,
    /** Pour la finale : le cours choisi. */
    val courseId: String? = null,
    /** Pour Woodpecker : le programme à reprendre et le numéro de son cycle en cours. */
    val programId: String? = null,
    val cycleNumber: Int? = null,
) {
    enum class Kind { openings, missedPuzzles, ownPuzzles, woodpecker, endgame }

    val isDone: Boolean get() = remaining == 0
}

/**
 * Un cycle Woodpecker en cours, tel que la séance le voit : le programme, son cycle, ce qu'il reste dedans,
 * et si l'on y a déjà travaillé aujourd'hui. Pendant de `WoodpeckerSessionInfo` (iOS).
 */
data class WoodpeckerSessionInfo(val programId: String, val cycle: Int, val puzzlesLeft: Int, val practicedToday: Boolean)

/**
 * La séance du jour : un agrégateur, pas un nouveau contenu. Ouvertures dues →
 * puzzles ratés → puzzles de vos parties → une finale, avec la série de jours.
 * Pendant de `DailySessionPlan` (iOS).
 */
data class DailySessionPlan(val steps: List<DailySessionStep>, val streak: Int, val trainedToday: Boolean) {
    val pending: List<DailySessionStep> get() = steps.filter { !it.isDone }
    val isComplete: Boolean get() = pending.isEmpty()
}

/** Un anneau de la séance du jour (01/12/2026) : ce qui est fait sur ce qu'il y avait à faire AUJOURD'HUI. Pendant de `DailyRing` (iOS). */
data class DailyRing(val done: Int, val total: Int) {
    /** 0 à 1 ; 0 quand il n'y a rien à faire dans ce groupe. */
    val fraction: Float get() = if (total > 0) minOf(1f, done.toFloat() / total) else 0f
    val isComplete: Boolean get() = total > 0 && done >= total
}

/** Les trois anneaux de l'accueil, du plus grand au plus petit : Ouvertures, Puzzles, Finale. Pendant de `DailyRings` (iOS). */
data class DailyRings(val openings: DailyRing, val puzzles: DailyRing, val finale: DailyRing) {
    val all: List<DailyRing> get() = listOf(openings, puzzles, finale)
    /** Rien du tout à faire aujourd'hui (aucun groupe n'a de travail). */
    val isEmpty: Boolean get() = all.all { it.total == 0 }
    /** Tout ce qui était à faire est fait. */
    val isComplete: Boolean get() = !isEmpty && all.all { it.total == 0 || it.isComplete }
}

/**
 * Ce qu'il y avait à faire quand on a regardé la séance pour la première fois aujourd'hui : le plan ne dit que ce qui
 * RESTE, le total du jour se garde d'un affichage à l'autre. Il ne fait que croître dans la journée.
 */
data class DailyBaseline(val day: String, val openings: Int, val puzzles: Int, val finale: Int)

/** Pendant de `DailyRingsBuilder` (iOS, `DailyRings.swift`). */
object DailyRingsBuilder {
    /**
     * Les anneaux d'un plan, avec la base du jour ([baseline], ignorée si elle date d'un autre jour). Ouvertures :
     * fait = positions revues aujourd'hui, total = fait + ce qu'il reste. Puzzles : ratés + ceux de vos parties, et un
     * cycle Woodpecker en cours pour UN. Finale : la finale du jour, ouverte ou non.
     */
    fun compute(plan: DailySessionPlan, openingsDone: Int, baseline: DailyBaseline?, day: String): Pair<DailyRings, DailyBaseline> {
        fun step(kind: DailySessionStep.Kind) = plan.steps.firstOrNull { it.kind == kind }
        val openingsLeft = step(DailySessionStep.Kind.openings)?.remaining ?: 0
        val woodpecker = step(DailySessionStep.Kind.woodpecker)
        val woodpeckerLeft = if ((woodpecker?.remaining ?: 0) > 0) 1 else 0
        val woodpeckerDone = if (woodpecker != null && woodpeckerLeft == 0) 1 else 0
        val puzzlesLeft = (step(DailySessionStep.Kind.missedPuzzles)?.remaining ?: 0) +
            (step(DailySessionStep.Kind.ownPuzzles)?.remaining ?: 0) + woodpeckerLeft
        val endgame = step(DailySessionStep.Kind.endgame)
        val finaleTotal = if (endgame != null) 1 else 0
        val finaleLeft = endgame?.remaining ?: 0

        val base = baseline?.takeIf { it.day == day }
        val openingsTotal = maxOf(base?.openings ?: 0, openingsDone + openingsLeft)
        val puzzlesTotal = maxOf(base?.puzzles ?: 0, puzzlesLeft + woodpeckerDone)
        val rings = DailyRings(
            DailyRing(maxOf(0, openingsTotal - openingsLeft), openingsTotal),
            DailyRing(maxOf(0, puzzlesTotal - puzzlesLeft), puzzlesTotal),
            DailyRing(maxOf(0, finaleTotal - finaleLeft), finaleTotal),
        )
        return rings to DailyBaseline(day, openingsTotal, puzzlesTotal, finaleTotal)
    }

    /** Les anneaux d'aujourd'hui, la base lue et remise à jour dans les préférences. */
    fun current(context: Context, plan: DailySessionPlan, nowMillis: Long = System.currentTimeMillis()): DailyRings {
        val day = TrainingStreak.key(nowMillis)
        val stored = TrainingDays.baseline(context)
        val (rings, baseline) = compute(plan, TrainingDays.openingsReviewedToday(context, nowMillis), stored, day)
        if (baseline != stored) TrainingDays.saveBaseline(context, baseline)
        return rings
    }
}

object DailySessionBuilder {
    /**
     * Une séance se veut courte : au plus 5 puzzles par étape, et un plafond
     * RÉGLABLE de positions d'ouverture — 2, 5 ou 8, 5 par défaut (comme iOS).
     */
    const val DEFAULT_OPENINGS_CAP = 5
    const val PUZZLES_CAP = 5

    fun plan(
        openingsDue: Int, missedPuzzles: Int, ownPuzzles: Int,
        endgameCourseId: String?, endgameOpenedToday: Boolean,
        streak: Int, trainedToday: Boolean,
        openingsCap: Int = DEFAULT_OPENINGS_CAP,
        openingsDoneToday: Int = 0,
        woodpecker: WoodpeckerSessionInfo? = null,
    ): DailySessionPlan {
        val steps = arrayListOf(
            DailySessionStep(DailySessionStep.Kind.openings, minOf(maxOf(0, openingsCap - openingsDoneToday), maxOf(0, openingsDue))),
            DailySessionStep(DailySessionStep.Kind.missedPuzzles, minOf(PUZZLES_CAP, maxOf(0, missedPuzzles))),
            DailySessionStep(DailySessionStep.Kind.ownPuzzles, minOf(PUZZLES_CAP, maxOf(0, ownPuzzles))),
        )
        // Un cycle Woodpecker en cours : sa tâche reste faite pour la journée dès qu'on y a répondu à un puzzle,
        // sinon un cycle de mille puzzles empêcherait la séance de jamais se terminer.
        if (woodpecker != null && woodpecker.puzzlesLeft > 0) {
            steps += DailySessionStep(
                DailySessionStep.Kind.woodpecker, if (woodpecker.practicedToday) 0 else woodpecker.puzzlesLeft,
                programId = woodpecker.programId, cycleNumber = woodpecker.cycle,
            )
        }
        if (endgameCourseId != null) {
            steps += DailySessionStep(DailySessionStep.Kind.endgame, if (endgameOpenedToday) 0 else 1, endgameCourseId)
        }
        return DailySessionPlan(steps, streak, trainedToday)
    }

    /**
     * La finale du jour : on tourne sur les finales du catalogue, une par jour
     * (jours locaux depuis l'epoch modulo leur nombre). Mêmes règles qu'iOS.
     */
    fun endgameCourseId(ids: List<String>, nowMillis: Long = System.currentTimeMillis(), zone: ZoneId = ZoneId.systemDefault()): String? {
        if (ids.isEmpty()) return null
        val days = Instant.ofEpochMilli(nowMillis).atZone(zone).toLocalDate().toEpochDay()
        return ids[Math.floorMod(days, ids.size.toLong()).toInt()]
    }

    /**
     * Le cycle Woodpecker EN COURS, s'il y en a un : le programme le plus récemment travaillé parmi ceux qui
     * n'ont pas été arrêtés, dont le cycle courant n'est pas bouclé. Pendant d'iOS (`woodpeckerInfo`).
     */
    suspend fun woodpeckerInfo(context: Context, nowMillis: Long = System.currentTimeMillis()): WoodpeckerSessionInfo? {
        val programs = reading(emptyList()) { LibraryDatabase.get(context).woodpecker().all() }
        for (program in programs.filter { !it.archived }.sortedByDescending { it.updatedAt }.take(8)) {
            val plan = program.plan ?: continue
            val cycle = plan.currentCycle
            if (cycle.isComplete) continue
            return WoodpeckerSessionInfo(
                program.id, cycle.number, cycle.order.size - cycle.attempts.size,
                TrainingDays.woodpeckerPracticedToday(context, nowMillis),
            )
        }
        return null
    }

    /**
     * Une lecture en base qui échoue vaut « rien à faire »… SAUF si c'est une annulation, qui doit remonter.
     * L'écran relance son chargement dès son ouverture (`LaunchedEffect(resumes, cap)`) : le premier est annulé,
     * le second le remplace. Avec `runCatching`, l'annulation était avalée, le chargement annulé rendait un plan
     * fait de zéros, et il pouvait l'afficher APRÈS le bon — l'écran restait sur « rien de dû » jusqu'au retour
     * suivant (26/12/2026 : un tiers des essais sur le Galaxy sous la règle de test Compose v2,
     * `DailySessionCancelledLoadTest`). iOS lit de façon synchrone : rien de tel à y craindre.
     */
    private inline fun <T> reading(fallback: T, read: () -> T): T =
        try {
            read()
        } catch (cancelled: kotlinx.coroutines.CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            fallback
        }

    /** Le plan d'aujourd'hui, lu dans les bases locales. Annulé, il ne rend RIEN (voir [reading]). */
    suspend fun load(context: Context, nowMillis: Long = System.currentTimeMillis()): DailySessionPlan {
        val db = LibraryDatabase.get(context)
        val due = reading(0) { db.training().dueCount(nowMillis) }
        val progress = reading(emptyList()) { db.puzzleProgress().all() }
        val missed = reading(0) { db.puzzleProgress().missedIds().size }
        val byId = progress.associateBy { it.externalId }
        val own = reading(emptyList()) { db.ownPuzzles().all() }
            .count { (byId[it.uid]?.dueAt ?: 0L) <= nowMillis }
        val endgames = CourseRepository.catalog(context.assets).filter { it.isEndgame }.map { it.id }
        return plan(
            openingsDue = due, missedPuzzles = missed, ownPuzzles = own,
            endgameCourseId = endgameCourseId(endgames, nowMillis),
            endgameOpenedToday = TrainingDays.endgameOpenedToday(context, nowMillis),
            streak = TrainingDays.streak(context, nowMillis),
            trainedToday = TrainingDays.didTrainToday(context, nowMillis),
            openingsCap = com.chesslab.settings.SettingsStore.state.value.dailyOpeningsCap,
            openingsDoneToday = TrainingDays.openingsReviewedToday(context, nowMillis),
            woodpecker = woodpeckerInfo(context, nowMillis),
        )
    }
}
