package com.chesslab.dailysession

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Autorenew
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.WorkspacePremium
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.courses.CourseRepository
import com.chesslab.puzzles.PuzzleFilter
import com.chesslab.puzzles.PuzzleSource
import com.chesslab.ui.CelebrationOverlay
import com.chesslab.ui.ControlShape
import com.chesslab.ui.Palette
import com.chesslab.ui.tintedCardBorder

/** « 3 jours de suite », ou l'invitation à commencer. */
@Composable
private fun streakText(days: Int): String =
    if (days == 0) stringResource(R.string.daily_streak_none)
    else pluralStringResource(R.plurals.daily_streak_days, days, days)

/** « Médaille d'argent · prochaine à 30 jours », ou la première à gagner. */
@Composable
private fun medalCaption(streak: Int, hasPastMedal: Boolean): String? {
    val medal = StreakMedal.earned(streak)
    val next = StreakMedal.next(streak)
    return when {
        // Une médaille déjà gagnée un jour : ce n'est plus la « première » (2.8).
        medal == null -> next?.let { stringResource(if (hasPastMedal) R.string.medal_next_at else R.string.medal_first, it.days) }
        next == null -> stringResource(medal.nameRes)
        else -> stringResource(R.string.medal_caption, stringResource(medal.nameRes), next.days)
    }
}

private data class StepStyle(val icon: ImageVector, val tint: Color)

private fun style(kind: DailySessionStep.Kind): StepStyle = when (kind) {
    // La teinte de la tuile Ouvertures de l'accueil (bleu depuis le 01/12/2026, comme iOS).
    DailySessionStep.Kind.openings -> StepStyle(Icons.Default.MenuBook, Palette.info)
    DailySessionStep.Kind.missedPuzzles -> StepStyle(Icons.Default.Replay, Palette.violet)
    DailySessionStep.Kind.ownPuzzles -> StepStyle(Icons.Default.Extension, Palette.accent)
    DailySessionStep.Kind.woodpecker -> StepStyle(Icons.Default.Autorenew, Palette.teal)
    DailySessionStep.Kind.endgame -> StepStyle(com.chesslab.ui.CrownIcon, Palette.rose)
}

/**
 * C7 / A5 : la « Séance du jour » en tête de l'accueil. Pendant de `DailySessionCard` (iOS).
 *
 * Une LIGNE de la carte « Aujourd'hui » sur deux niveaux (01/12/2026) : trois anneaux — Ouvertures, Puzzles, Finale,
 * dans les couleurs de leurs tuiles — ce qui est fait sur ce qu'il y avait à faire aujourd'hui ; à droite le titre et
 * le bouton, dessous les trois comptes en pastilles. La phrase reste pour TalkBack.
 */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
fun DailySessionCard(modifier: Modifier = Modifier, repertoireExits: Int = 0, onOpen: () -> Unit) {
    val context = LocalContext.current
    var plan by remember { mutableStateOf<DailySessionPlan?>(null) }
    var rings by remember { mutableStateOf<DailyRings?>(null) }
    // Les anneaux se remplissent à l'apparition : faux d'abord, vrai ensuite.
    var shown by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        val loaded = DailySessionBuilder.load(context)
        plan = loaded
        rings = DailyRingsBuilder.current(context, loaded)
        shown = true
    }
    val tint = Palette.warning
    Row(
        modifier
            .fillMaxWidth()
            .testTag("seance-du-jour")
            .clickable(onClick = onOpen)
            .padding(horizontal = 14.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Rings(rings, shown)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    stringResource(R.string.daily_title), fontSize = 16.sp, fontWeight = FontWeight.Bold,
                    color = Palette.textPrimary, maxLines = 1, modifier = Modifier.weight(1f),
                )
                Spacer(Modifier.width(10.dp))
                val current = plan
                if (current != null && !current.isComplete) {
                    // L'appel à l'action, enfin visible : la séance n'était qu'une carte parmi d'autres.
                    Text(
                        stringResource(if (current.trainedToday) R.string.daily_cta_continue else R.string.daily_cta_start),
                        fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = Palette.background, maxLines = 1,
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(com.chesslab.ui.accentGradient)
                            .padding(horizontal = 14.dp, vertical = 6.dp),
                    )
                } else {
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary)
                }
            }
            CountChips(plan, rings)
            // Les positions du répertoire quittées en partie, à revoir (A3, 2.0) : une ligne dans la carte.
            if (repertoireExits > 0) {
                Row(Modifier.testTag("sortie-repertoire"), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Default.Replay, null, tint = tint, modifier = Modifier.size(14.dp))
                    Spacer(Modifier.width(4.dp))
                    Text(
                        pluralStringResource(R.plurals.home_repertoire_exits, repertoireExits, repertoireExits),
                        fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = tint,
                    )
                }
            }
        }
    }
}

/** Les trois anneaux, du plus grand (Ouvertures) au plus petit (Finale). Pendant de `ringsView` (iOS). */
@Composable
private fun Rings(rings: DailyRings?, shown: Boolean) {
    val tints = listOf(Palette.info, Palette.violet, Palette.rose)
    val values = rings?.all.orEmpty()
    val reduce = com.chesslab.ui.rememberReduceMotion()
    val sweeps = values.indices.map { index ->
        val target = if (shown) maxOf(values[index].fraction, if (values[index].total > 0) 0.001f else 0f) else 0f
        androidx.compose.animation.core.animateFloatAsState(
            target,
            if (reduce) androidx.compose.animation.core.snap()
            else androidx.compose.animation.core.tween(1100, delayMillis = index * 120, easing = androidx.compose.animation.core.FastOutSlowInEasing),
            label = "ring$index",
        ).value
    }
    androidx.compose.foundation.Canvas(Modifier.size(52.dp)) {
        val stroke = 5.5.dp.toPx()
        listOf(52f, 37f, 22f).forEachIndexed { index, diameter ->
            val px = diameter.dp.toPx()
            val topLeft = androidx.compose.ui.geometry.Offset((size.width - px) / 2f + stroke / 2f, (size.height - px) / 2f + stroke / 2f)
            val arc = androidx.compose.ui.geometry.Size(px - stroke, px - stroke)
            drawArc(Color.White.copy(alpha = 0.10f), 0f, 360f, false, topLeft, arc, style = androidx.compose.ui.graphics.drawscope.Stroke(stroke))
            val sweep = sweeps.getOrNull(index) ?: 0f
            if (sweep > 0f) {
                drawArc(tints[index], -90f, 360f * sweep, false, topLeft, arc,
                    style = androidx.compose.ui.graphics.drawscope.Stroke(stroke, cap = androidx.compose.ui.graphics.StrokeCap.Round))
            }
        }
    }
}

/**
 * « Ouvertures 3/5 · Puzzles 2/5 · Finale 0/1 », une pastille par groupe qui a du travail aujourd'hui ; tout fait : la
 * phrase qui le dit. Le repère `seance-resume` et la description gardent la phrase de la séance pour TalkBack.
 */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
private fun CountChips(plan: DailySessionPlan?, rings: DailyRings?) {
    if (plan == null || rings == null) {
        Text(" ", fontSize = 12.5.sp, modifier = Modifier.testTag("seance-resume"))
        return
    }
    val sentence = summary(plan)
    if (plan.isComplete) {
        Text(sentence, fontSize = 12.5.sp, color = Palette.textSecondary, modifier = Modifier.testTag("seance-resume"))
        return
    }
    androidx.compose.foundation.layout.FlowRow(
        Modifier
            .testTag("seance-resume")
            .semantics(mergeDescendants = true) { contentDescription = sentence },
        horizontalArrangement = Arrangement.spacedBy(4.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        if (rings.openings.total > 0) CountChip(stringResource(R.string.route_openings), rings.openings, Palette.info)
        if (rings.puzzles.total > 0) CountChip(stringResource(R.string.route_puzzles), rings.puzzles, Palette.violet)
        if (rings.finale.total > 0) CountChip(stringResource(R.string.daily_chip_endgame), rings.finale, Palette.rose)
    }
}

@Composable
private fun CountChip(label: String, ring: DailyRing, tint: Color) {
    Row(
        Modifier
            .clip(RoundedCornerShape(50))
            .background(Color.White.copy(alpha = 0.07f))
            .padding(start = 5.dp, end = 6.dp, top = 2.dp, bottom = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(6.dp).clip(RoundedCornerShape(50)).background(tint))
        Spacer(Modifier.width(3.dp))
        Text(label, fontSize = 10.5.sp, color = Palette.textSecondary, maxLines = 1)
        Spacer(Modifier.width(3.dp))
        Text("${minOf(ring.done, ring.total)}/${ring.total}", fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1)
    }
}

/** « Ouvertures : 12 · Puzzles ratés : 3 · Une finale », ou le constat que tout est fait. */
@Composable
private fun summary(plan: DailySessionPlan): String {
    val parts = plan.pending.map { step ->
        when (step.kind) {
            DailySessionStep.Kind.openings -> stringResource(R.string.daily_sum_openings, step.remaining)
            DailySessionStep.Kind.missedPuzzles -> stringResource(R.string.daily_sum_missed, step.remaining)
            DailySessionStep.Kind.ownPuzzles -> stringResource(R.string.daily_sum_own, step.remaining)
            DailySessionStep.Kind.woodpecker -> stringResource(R.string.daily_sum_woodpecker, step.remaining)
            DailySessionStep.Kind.endgame -> stringResource(R.string.daily_sum_endgame)
        }
    }
    if (parts.isEmpty()) return stringResource(R.string.daily_all_done)
    return parts.joinToString(" · ").replaceFirstChar { it.uppercase() }
}

/** La séance du jour : les étapes dans l'ordre, et la série. Pendant de `DailySessionView` (iOS). */
@Composable
fun DailySessionScreen(
    onOpenOpenings: () -> Unit,
    onOpenPuzzles: (PuzzleFilter) -> Unit,
    onOpenEndgame: (String, String) -> Unit,
    onOpenWoodpecker: (String) -> Unit = {},
    onOpenMedals: () -> Unit = {},
) {
    val context = LocalContext.current
    var plan by remember { mutableStateOf<DailySessionPlan?>(null) }
    // 2.8 : une médaille gagnée un jour change le libellé ; la fête ne se joue qu'UNE fois, au moment du palier.
    var hasPastMedal by remember { mutableStateOf(false) }
    var celebrates by remember { mutableStateOf(false) }
    // Relu à chaque retour sur l'écran : une étape est faite quand il n'y a plus rien à y revoir.
    var resumes by remember { mutableStateOf(0) }
    androidx.lifecycle.compose.LifecycleResumeEffect(Unit) {
        resumes++
        onPauseOrDispose { }
    }
    val cap = com.chesslab.settings.SettingsStore.state.collectAsState().value.dailyOpeningsCap
    LaunchedEffect(resumes, cap) {
        val loaded = DailySessionBuilder.load(context)
        plan = loaded
        hasPastMedal = MedalHistory.compute(TrainingDays.all(context)).hasAnyMedal
        if (TrainingDays.shouldCelebrateMedal(context, loaded.streak, loaded.trainedToday)) celebrates = true
    }
    val current = plan
    Box(Modifier.fillMaxSize()) {
    // Bornée à la mesure de lecture et centrée (tablette, pliable ouvert), comme iOS (`Theme.readableWidth`) — 10/12/2026.
    com.chesslab.ui.ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp).testTag("ecran-seance"),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        if (current != null) {
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.surface).padding(18.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                // Un ANNEAU qui se remplit à chaque étape faite (03/12/2026), la flamme (ou la coche) au centre. Pendant de `header` (iOS).
                val done = current.steps.count { it.isDone }
                val total = maxOf(current.steps.size, 1)
                val sweep by androidx.compose.animation.core.animateFloatAsState(
                    if (current.isComplete) 1f else done.toFloat() / total,
                    androidx.compose.animation.core.spring(0.8f, 200f), label = "anneau-seance",
                )
                val ringTint = if (current.isComplete) Palette.accent else Palette.warning
                Box(Modifier.size(82.dp), contentAlignment = Alignment.Center) {
                    androidx.compose.foundation.Canvas(Modifier.fillMaxSize()) {
                        val stroke = 9.dp.toPx()
                        val inset = stroke / 2f
                        val arc = androidx.compose.ui.geometry.Size(size.width - stroke, size.height - stroke)
                        drawArc(Palette.surfaceElevated, 0f, 360f, false, androidx.compose.ui.geometry.Offset(inset, inset), arc,
                            style = androidx.compose.ui.graphics.drawscope.Stroke(stroke))
                        if (sweep > 0f) drawArc(ringTint, -90f, 360f * sweep, false, androidx.compose.ui.geometry.Offset(inset, inset), arc,
                            style = androidx.compose.ui.graphics.drawscope.Stroke(stroke, cap = androidx.compose.ui.graphics.StrokeCap.Round))
                    }
                    Icon(
                        if (current.isComplete) Icons.Default.Check else Icons.Default.LocalFireDepartment, null,
                        tint = ringTint, modifier = Modifier.size(32.dp),
                    )
                }
                Spacer(Modifier.width(18.dp))
                Column {
                    Text(
                        stringResource(if (current.isComplete) R.string.daily_complete else R.string.daily_todo),
                        fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary,
                    )
                    Text(streakText(current.streak), fontSize = 13.sp, color = Palette.textSecondary, modifier = Modifier.testTag("seance-serie"))
                    medalCaption(current.streak, hasPastMedal)?.let { caption ->
                        val medal = StreakMedal.earned(current.streak)
                        val tint = medal?.color ?: Palette.textSecondary
                        // La ligne de médaille mène à « Médailles » (2.8) : ce qu'on a gagné, et quand.
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.heightIn(min = 28.dp).clickable(onClick = onOpenMedals).testTag("seance-medaille"),
                        ) {
                            if (medal != null) MedalBadge(medal, size = 16.dp)
                            else Icon(Icons.Default.WorkspacePremium, null, tint = tint, modifier = Modifier.size(14.dp))
                            // `weight(fill = false)` : un libellé long passe à la ligne SANS écraser le chevron qui le suit.
                            // Deux lignes au plus, comme côté iOS (écran étroit, langue longue) : trois serraient l'en-tête.
                            Text(
                                caption, fontSize = 12.sp, lineHeight = 15.sp, fontWeight = FontWeight.SemiBold, color = tint,
                                maxLines = 2, overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f, fill = false).padding(start = 6.dp),
                            )
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = tint, modifier = Modifier.padding(start = 2.dp).size(14.dp))
                        }
                    }
                }
            }
            current.steps.forEach { step ->
                StepRow(step) {
                    when (step.kind) {
                        DailySessionStep.Kind.openings -> onOpenOpenings()
                        DailySessionStep.Kind.missedPuzzles -> onOpenPuzzles(PuzzleFilter(missedOnly = true, limit = DailySessionBuilder.PUZZLES_CAP))
                        DailySessionStep.Kind.ownPuzzles -> onOpenPuzzles(PuzzleFilter(source = PuzzleSource.ownGames, limit = DailySessionBuilder.PUZZLES_CAP))
                        DailySessionStep.Kind.woodpecker -> step.programId?.let(onOpenWoodpecker)
                        DailySessionStep.Kind.endgame -> step.courseId?.let { id ->
                            TrainingDays.markEndgameOpened(context)
                            onOpenEndgame(id, CourseRepository.cachedName(id) ?: id)
                        }
                    }
                }
            }
            // Combien de positions d'ouverture la séance propose au plus par jour :
            // une seule ligne discrète, sans carte ni phrase d'explication.
            Row(
                Modifier.fillMaxWidth().padding(horizontal = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    stringResource(R.string.settings_daily_openings), fontSize = 13.sp, color = Palette.textSecondary,
                    modifier = Modifier.weight(1f),
                )
                com.chesslab.settings.SettingsStore.DAILY_OPENINGS_CHOICES.forEach { n ->
                    val active = n == cap
                    Text(
                        n.toString(), fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                        color = if (active) Palette.background else Palette.textSecondary,
                        modifier = Modifier
                            .padding(start = 6.dp)
                            .clip(androidx.compose.foundation.shape.CircleShape)
                            .background(if (active) Palette.warning else Palette.surface)
                            .clickable { com.chesslab.settings.SettingsStore.setDailyOpeningsCap(context, n) }
                            .padding(horizontal = 12.dp, vertical = 5.dp)
                            .testTag("seance-ouvertures-$n"),
                    )
                }
            }
        }
    }
    // Un palier de série atteint : on le fête, UNE fois (2.8 — la fête rejouait à chaque retour sur l'écran ce jour-là).
    if (celebrates) CelebrationOverlay(Modifier.fillMaxSize())
    }
}

@Composable
private fun StepRow(step: DailySessionStep, onStart: () -> Unit) {
    val look = style(step.kind)
    val title = stringResource(
        when (step.kind) {
            DailySessionStep.Kind.openings -> R.string.daily_step_openings
            DailySessionStep.Kind.missedPuzzles -> R.string.daily_step_missed
            DailySessionStep.Kind.ownPuzzles -> R.string.daily_step_own
            DailySessionStep.Kind.woodpecker -> R.string.daily_step_woodpecker
            DailySessionStep.Kind.endgame -> R.string.daily_step_endgame
        }
    )
    val detail = if (step.isDone) stringResource(
        when (step.kind) {
            DailySessionStep.Kind.openings -> R.string.daily_done_openings
            DailySessionStep.Kind.missedPuzzles -> R.string.daily_done_missed
            DailySessionStep.Kind.ownPuzzles -> R.string.daily_done_own
            DailySessionStep.Kind.woodpecker -> R.string.daily_done_woodpecker
            DailySessionStep.Kind.endgame -> R.string.daily_done_endgame
        }
    ) else when (step.kind) {
        DailySessionStep.Kind.openings -> stringResource(R.string.daily_todo_openings, step.remaining)
        DailySessionStep.Kind.missedPuzzles -> stringResource(R.string.daily_todo_missed, step.remaining)
        DailySessionStep.Kind.ownPuzzles -> stringResource(R.string.daily_todo_own, step.remaining)
        DailySessionStep.Kind.woodpecker ->
            pluralStringResource(R.plurals.daily_todo_woodpecker, step.remaining, step.cycleNumber ?: 1, step.remaining)
        DailySessionStep.Kind.endgame -> stringResource(R.string.daily_todo_endgame)
    }
    val tint = look.tint
    Row(
        Modifier
            .fillMaxWidth()
            .testTag("etape-${step.kind.name}")
            .clip(ControlShape)
            .background(tint.copy(alpha = if (step.isDone) 0.06f else 0.14f))
            .tintedCardBorder(tint, shape = ControlShape)
            .then(if (step.isDone) Modifier else Modifier.clickable(onClick = onStart))
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        com.chesslab.ui.IconBadge(if (step.isDone) Icons.Default.Check else look.icon, if (step.isDone) Palette.accent else tint, size = 40.dp)
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
            Text(detail, fontSize = 13.sp, color = Palette.textSecondary)
        }
        if (!step.isDone) Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary)
    }
}
