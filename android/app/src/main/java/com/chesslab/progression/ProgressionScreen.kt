package com.chesslab.progression

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.Timeline
import androidx.compose.material.icons.filled.Psychology
import androidx.compose.material.icons.filled.QueryStats
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.library.LibraryDatabase
import com.chesslab.maia.OpponentGallery
import com.chesslab.play.OpponentAvatar
import com.chesslab.ui.Palette
import com.chesslab.ui.SettingsSection
import com.chesslab.ui.tintGradient
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlin.math.roundToInt

/**
 * La progression : ce que l'app a vu de vous. Pendant de `ProgressionView`.
 *
 * Tout vient de la bibliothèque et de la progression des puzzles — rien n'est
 * inventé, et une statistique sans données le dit plutôt que d'afficher un
 * zéro qui ressemblerait à un résultat.
 *
 * @param onTrainTheme lance une série de puzzles sur un thème à travailler.
 * @param onOpenMedals ouvre « Médailles » depuis la carte « Régularité » (2.8).
 */
@Composable
fun ProgressionScreen(onTrainTheme: (String) -> Unit = {}, onOpenGuessStats: () -> Unit = {}, onOpenMedals: () -> Unit = {}) {
    val context = LocalContext.current
    val games by remember { LibraryDatabase.get(context).games().all() }.collectAsState(initial = emptyList())
    var puzzleRows by remember { mutableStateOf<List<com.chesslab.puzzles.PuzzleProgress>?>(null) }
    var range by remember { mutableStateOf(TimeRange.allTime) }

    // La mémorisation. Relue à l'ouverture de l'écran : ces chiffres ne
    // bougent qu'à la fin d'une séance, pas en continu.
    var training by remember { mutableStateOf<TrainingStats?>(null) }
    // « Devinez le coup » : un essai par partie jouée (29/11/2026).
    val guessAttempts by remember { LibraryDatabase.get(context).guessAttempts().observeAll() }.collectAsState(initial = emptyList())
    val guess = remember(guessAttempts) { com.chesslab.guess.GuessStats.compute(guessAttempts) }
    // La régularité (2.8) : série, record, jours et médailles, lus dans les jours d'entraînement.
    var medals by remember { mutableStateOf<com.chesslab.dailysession.MedalHistory?>(null) }
    LaunchedEffect(Unit) {
        training = TrainingStats.read(context)
        medals = com.chesslab.dailysession.MedalHistory.compute(com.chesslab.dailysession.TrainingDays.all(context))
        puzzleRows = withContext(Dispatchers.IO) {
            runCatching { LibraryDatabase.get(context).puzzleProgress().allForStats() }.getOrDefault(emptyList())
        }
    }

    // Le temps que la base réponde, l'écran DIT qu'il travaille. Il rendait
    // une page blanche : impossible de distinguer « rien à montrer » de
    // « pas encore lu », et c'est la première impression de l'écran.
    val rows = puzzleRows ?: run {
        Box(Modifier.fillMaxSize(), contentAlignment = androidx.compose.ui.Alignment.Center) {
            androidx.compose.material3.CircularProgressIndicator(color = Palette.accent)
        }
        return
    }
    val now = System.currentTimeMillis()
    val cutoff = range.cutoff(now)
    val inRange = if (cutoff == null) games else games.filter { it.playedAt >= cutoff }
    val summary = remember(inRange, rows) { ProgressionSummary.compute(inRange, rows) }

    // Bornée à la mesure de lecture et centrée (tablette, pliable ouvert), comme iOS (`Theme.readableWidth`) — 10/12/2026.
    com.chesslab.ui.ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        val regularity = medals?.takeIf { it.totalDays > 0 }
        if (games.isEmpty() && summary.puzzles.attempts == 0 && (training == null || training!!.studied == 0) && guess == null && regularity == null) {
            EmptyState()
        } else {
            regularity?.let { RegularityCard(it, onOpenMedals) }
            if (games.isNotEmpty()) EngineCard(summary, range, onRange = { range = it })
            val profile = remember(games) {
                PlayerProfile.compute(games, com.chesslab.analysis.AnalysisViewModel.ANALYSIS_VERSION)
            }
            if (profile.isMeaningful) ProfileCard(profile)
            if (summary.puzzles.attempts > 0) PuzzleCard(summary.puzzles, onTrainTheme)
            training?.takeIf { it.studied > 0 }?.let { MemoryCard(it) }
            guess?.let { GuessCard(it, onOpenGuessStats) }
        }
        Spacer(Modifier.height(12.dp))
    }
}

// MARK: Régularité (2.8)

/**
 * En tête de l'écran : la série en cours, le record, le total des jours, et les cinq médailles d'un coup d'œil. Toute la
 * carte mène à « Médailles ». Pendant de `regularityCard` (iOS).
 */
@Composable
private fun RegularityCard(history: com.chesslab.dailysession.MedalHistory, onOpenMedals: () -> Unit) {
    SettingsSection(stringResource(R.string.progress_regularity), Icons.Default.LocalFireDepartment, Palette.warning) {
        Column(Modifier.clickable(onClick = onOpenMedals).testTag("carte-regularite")) {
            // Trois tuiles de MÊME hauteur, même quand un libellé passe sur deux lignes (« Jours d'entraînement »).
            Row(Modifier.height(IntrinsicSize.Min), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                RegularityTile(stringResource(R.string.online_days_n, history.currentStreak), stringResource(R.string.medals_current_streak), "regularite-serie", Modifier.weight(1f).fillMaxHeight())
                RegularityTile(stringResource(R.string.online_days_n, history.bestStreak), stringResource(R.string.medals_best), "regularite-record", Modifier.weight(1f).fillMaxHeight())
                RegularityTile("${history.totalDays}", stringResource(R.string.medals_training_days), "regularite-jours", Modifier.weight(1f).fillMaxHeight())
            }
            Spacer(Modifier.height(14.dp))
            Row(Modifier.fillMaxWidth()) {
                history.entries.forEach { entry ->
                    Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                        com.chesslab.dailysession.MedalBadge(entry.medal, status = history.status(entry.medal), size = 40.dp)
                    }
                }
            }
            Spacer(Modifier.height(12.dp))
            Row(
                Modifier.fillMaxWidth().heightIn(min = 40.dp).clip(RoundedCornerShape(12.dp)).background(Palette.info.copy(alpha = 0.12f)),
                horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(stringResource(R.string.medals_title), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.info)
                Spacer(Modifier.width(6.dp))
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.info, modifier = Modifier.size(16.dp))
            }
        }
    }
}

@Composable
private fun RegularityTile(value: String, label: String, tag: String, modifier: Modifier) {
    Column(
        modifier.clip(RoundedCornerShape(12.dp)).background(Palette.surfaceElevated.copy(alpha = 0.5f)).padding(horizontal = 4.dp, vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center,
    ) {
        Text(value, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary, modifier = Modifier.testTag(tag))
        // Tuile étroite : deux lignes au plus, sans couper un mot au milieu (pendant du réglage iOS).
        Text(
            label, fontSize = 11.sp, lineHeight = 14.sp, color = Palette.textSecondary, maxLines = 2,
            textAlign = androidx.compose.ui.text.style.TextAlign.Center,
            overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
        )
    }
}

// MARK: Vos parties (A4)

/** Le profil de faiblesses : où l'on perd des points, quelles tactiques on manque, quelles ouvertures coûtent. */
@Composable
private fun ProfileCard(profile: PlayerProfile) {
    fun oneDecimal(value: Double) = String.format(java.util.Locale.getDefault(), "%.1f", value)
    SettingsSection(stringResource(R.string.profile_title), Icons.Default.Timeline, Palette.teal) {
        Column(Modifier.testTag("carte-profil")) {
            profile.accuracy?.let { trend ->
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.testTag("profil-precision")) {
                    Text("${Math.round(trend.recentAverage)} %", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                    Column {
                        Text(stringResource(R.string.profile_accuracy, trend.recent.size), fontSize = 13.sp, color = Palette.textSecondary)
                        trend.delta?.let { delta ->
                            val sign = if (delta >= 0) "+" else "\u2212"
                            Text(
                                stringResource(R.string.profile_delta, "$sign${Math.round(kotlin.math.abs(delta))}"),
                                fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                                color = if (delta >= 0) Palette.accent else Palette.danger,
                            )
                        }
                    }
                }
            }
            profile.weakestPhase?.let { weakest ->
                Divider()
                Text(
                    stringResource(
                        R.string.profile_weakest,
                        stringResource(weakest.phase.labelRes).lowercase(), oneDecimal(weakest.averageLoss),
                    ),
                    fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                    modifier = Modifier.testTag("profil-point-faible"),
                )
                profile.phases.forEach { stat ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
                        Text(stringResource(stat.phase.labelRes), fontSize = 12.sp, color = Palette.textSecondary, modifier = Modifier.weight(1f))
                        Text(
                            oneDecimal(stat.averageLoss), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                            fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace,
                            color = if (stat.phase == weakest.phase) Palette.warning else Palette.textPrimary,
                        )
                    }
                }
            }
            if (profile.themes.isNotEmpty()) {
                Divider()
                SubHeader(stringResource(R.string.profile_themes))
                profile.themes.forEach { stat ->
                    Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
                        Text(profileThemeLabel(stat.theme), fontSize = 12.sp, color = Palette.textPrimary, modifier = Modifier.weight(1f))
                        Text("×${stat.count}", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
                    }
                }
            }
            if (profile.openings.isNotEmpty()) {
                Divider()
                SubHeader(stringResource(R.string.profile_openings))
                profile.openings.forEach { stat ->
                    Column(Modifier.padding(vertical = 3.dp)) {
                        Text(stat.name, fontSize = 12.sp, fontWeight = FontWeight.Medium, color = Palette.textPrimary)
                        Text(
                            stringResource(R.string.profile_opening_line, oneDecimal(stat.averageLoss), stat.games),
                            fontSize = 11.sp, color = Palette.textTertiary,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun profileThemeLabel(theme: String): String = stringResource(
    when (theme) {
        "mate" -> R.string.theme_mate
        "hanging" -> R.string.theme_hanging
        "fork" -> R.string.theme_fork
        "discovery" -> R.string.theme_discovered
        "pin" -> R.string.theme_pin
        else -> R.string.profile_other
    }
)

// MARK: Contre l'ordinateur

@Composable
private fun EngineCard(summary: ProgressionSummary, range: TimeRange, onRange: (TimeRange) -> Unit) {
    SettingsSection(stringResource(R.string.progress_engine), Icons.Default.Memory, Palette.accent) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.testTag("periode")) {
            TimeRange.entries.forEach { r ->
                Text(
                    stringResource(r.labelRes), fontSize = 12.sp, fontWeight = FontWeight.Medium,
                    color = if (r == range) Palette.background else Palette.textPrimary,
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(if (r == range) Palette.accent else Palette.surfaceElevated)
                        .clickable { onRange(r) }
                        .padding(horizontal = 12.dp, vertical = 6.dp)
                        .testTag("periode-${r.name}"),
                )
            }
        }
        if (summary.engineGames == 0) {
            Spacer(Modifier.height(8.dp))
            Text(stringResource(R.string.progress_no_games_period), fontSize = 11.sp, color = Palette.textTertiary)
        }
        Spacer(Modifier.height(10.dp))
        // La répartition d'un coup d'œil (03/12/2026) : une barre vert / gris / rouge, proportionnelle aux résultats. Pendant d'iOS.
        if (summary.engineGames > 0) {
            Row(Modifier.fillMaxWidth().height(8.dp), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                if (summary.engineWins > 0) Box(Modifier.weight(summary.engineWins.toFloat()).fillMaxHeight().clip(CircleShape).background(com.chesslab.ui.tintGradient(Palette.accent)))
                if (summary.engineDraws > 0) Box(Modifier.weight(summary.engineDraws.toFloat()).fillMaxHeight().clip(CircleShape).background(Palette.textTertiary.copy(alpha = 0.7f)))
                if (summary.engineLosses > 0) Box(Modifier.weight(summary.engineLosses.toFloat()).fillMaxHeight().clip(CircleShape).background(com.chesslab.ui.tintGradient(Palette.danger)))
            }
            Spacer(Modifier.height(10.dp))
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stat("${summary.engineWins}", stringResource(R.string.progress_wins), Palette.accent, Modifier.weight(1f))
            Stat("${summary.engineDraws}", stringResource(R.string.progress_draws), Palette.textSecondary, Modifier.weight(1f))
            Stat("${summary.engineLosses}", stringResource(R.string.progress_losses), Palette.danger, Modifier.weight(1f))
        }
        summary.bestWinElo?.let { best ->
            Spacer(Modifier.height(10.dp))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(Icons.Default.EmojiEvents, null, tint = Palette.warning, modifier = Modifier.size(16.dp))
                Text(stringResource(R.string.progress_best_win, best), fontSize = 13.sp,
                    fontWeight = FontWeight.Medium, color = Palette.textPrimary, modifier = Modifier.testTag("meilleure-victoire"))
            }
        }
        if (summary.engineByBand.isNotEmpty()) {
            Divider()
            SubHeader(stringResource(R.string.progress_by_level))
            summary.engineByBand.forEach { record ->
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = 3.dp)) {
                    Text(stringResource(record.band.labelRes), fontSize = 13.sp, color = Palette.textPrimary, modifier = Modifier.weight(1f))
                    // V · N · D compact, la couleur dit le sens sans légende.
                    Pills(record.wins, record.draws, record.losses)
                }
            }
        }
        if (summary.engineByOpponent.isNotEmpty()) {
            Divider()
            SubHeader(stringResource(R.string.progress_by_character))
            summary.engineByOpponent.forEach { record ->
                val profile = OpponentGallery.byId(record.profileId) ?: return@forEach
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = 4.dp)) {
                    OpponentAvatar(profile, 28.dp)
                    Spacer(Modifier.width(10.dp))
                    Column(Modifier.weight(1f)) {
                        Text(stringResource(profile.nameRes), fontSize = 13.sp, color = Palette.textPrimary)
                        record.bestWinLevel?.let {
                            Text(stringResource(R.string.progress_beaten_up_to, it), fontSize = 10.sp, color = Palette.textTertiary)
                        }
                    }
                    Pills(record.wins, record.draws, record.losses)
                }
            }
        }
    }
}

// MARK: Puzzles

@Composable
private fun PuzzleCard(stats: PuzzleStats, onTrainTheme: (String) -> Unit) {
    SettingsSection(stringResource(R.string.progress_puzzles), Icons.Default.Extension, Palette.violet) {
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(
                stats.successRate?.let { "${(it * 100).roundToInt()}" + stringResource(R.string.percent_suffix) } ?: "—",
                fontSize = 36.sp, fontWeight = FontWeight.Bold, color = Palette.violet,
                modifier = Modifier.testTag("reussite-puzzles"),
            )
            Column(Modifier.padding(bottom = 6.dp)) {
                Text(stringResource(R.string.progress_success_rate), fontSize = 13.sp, color = Palette.textSecondary)
                Text(stringResource(R.string.progress_of_attempts, stats.successes, stats.attempts), fontSize = 11.sp, color = Palette.textTertiary)
            }
        }
        stats.reachedTier?.let { tier ->
            Spacer(Modifier.height(8.dp))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(Icons.Default.Flag, null, tint = Palette.accent, modifier = Modifier.size(15.dp))
                Text(stringResource(R.string.progress_level_reached), fontSize = 13.sp, color = Palette.textSecondary)
                Text(stringResource(tier.labelRes), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                    modifier = Modifier.testTag("niveau-atteint"))
            }
        }
        if (stats.byTier.isNotEmpty()) {
            Divider()
            SubHeader(stringResource(R.string.progress_by_difficulty))
            stats.byTier.forEach { record ->
                Column(Modifier.padding(vertical = 4.dp)) {
                    Row {
                        Text(stringResource(record.tier.labelRes), fontSize = 13.sp, color = Palette.textPrimary, modifier = Modifier.weight(1f))
                        Text("${(record.successRate * 100).roundToInt()}" + stringResource(R.string.percent_suffix),
                            fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
                    }
                    Spacer(Modifier.height(4.dp))
                    // Une barre de réussite : lecture d'un coup d'œil, pas besoin d'un graphe pour un ratio.
                    Box(Modifier.fillMaxWidth().height(6.dp).clip(CircleShape).background(Palette.surfaceElevated)) {
                        Box(
                            Modifier.fillMaxWidth(record.successRate.toFloat().coerceIn(0.02f, 1f)).fillMaxHeight()
                                .clip(CircleShape).background(tintGradient(Palette.violet)),
                        )
                    }
                }
            }
        }
        if (stats.weakestThemes.isNotEmpty()) {
            Divider()
            SubHeader(stringResource(R.string.progress_to_work_on))
            stats.weakestThemes.take(3).forEach { record ->
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp)).clickable { onTrainTheme(record.theme) }
                        .padding(vertical = 6.dp).testTag("travailler-${record.theme}"),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(stringResource(record.labelRes), fontSize = 13.sp, color = Palette.textPrimary, modifier = Modifier.weight(1f))
                    Text(stringResource(R.string.progress_failed, (record.failureRate * 100).roundToInt()),
                        fontSize = 12.sp, color = Palette.textTertiary)
                    Spacer(Modifier.width(6.dp))
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, stringResource(R.string.progress_train_theme), tint = Palette.accent, modifier = Modifier.size(14.dp))
                }
            }
        }
    }
}

// MARK: Mémorisation (les ouvertures, FSRS)

@Composable
private fun MemoryCard(memo: TrainingStats) {
    SettingsSection(stringResource(R.string.progress_memory), Icons.Default.Psychology, Palette.accent) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stat("${memo.studied}", stringResource(R.string.progress_positions), Palette.textPrimary, Modifier.weight(1f))
            Stat("${memo.solid}", stringResource(R.string.progress_solid), Palette.accent, Modifier.weight(1f))
            Stat("${memo.hard}", stringResource(R.string.progress_to_firm), Palette.danger, Modifier.weight(1f))
        }
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Stat("${memo.due}", stringResource(R.string.progress_due), Palette.warning, Modifier.weight(1f))
            Stat("${memo.reviewsThisWeek}", stringResource(R.string.progress_reviews_week), Palette.info, Modifier.weight(1f))
            Stat(memo.retentionLabel, stringResource(R.string.progress_success_rate), Palette.violet, Modifier.weight(1f))
        }
        memo.nextDueLabel(LocalContext.current)?.let {
            Spacer(Modifier.height(8.dp))
            Text(it, fontSize = 11.sp, color = Palette.textTertiary, modifier = Modifier.testTag("prochaine-revision"))
        }
    }
}

// MARK: Devinez le coup

/**
 * Les parties de maîtres devinées (29/11/2026) : la part des points sur les dernières parties et sa tendance, puis
 * les compteurs. Mêmes chiffres qu'en tête de l'explorateur. Pendant de `guessCard` (iOS).
 */
@Composable
private fun GuessCard(stats: com.chesslab.guess.GuessStats, onOpenStats: () -> Unit) {
    SettingsSection(stringResource(R.string.guess_title), com.chesslab.ui.MasterstrokeIcon, Palette.gold) {
        Column(Modifier.testTag("carte-deviner")) {
            stats.recentAverage?.let { recent ->
                Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp),
                    modifier = Modifier.testTag("deviner-recent")) {
                    Text("$recent %", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                    Column {
                        Text(stringResource(R.string.guess_stats_recent, stats.recentCount), fontSize = 13.sp, color = Palette.textSecondary)
                        stats.delta?.let { delta ->
                            val sign = if (delta >= 0) "+" else "\u2212"
                            Text(
                                stringResource(R.string.profile_delta, "$sign${kotlin.math.abs(delta)}"),
                                fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                                color = if (delta >= 0) Palette.accent else Palette.danger,
                            )
                        }
                    }
                }
                Spacer(Modifier.height(12.dp))
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Stat("${stats.games}", stringResource(R.string.guess_stats_games_short), Palette.textPrimary, Modifier.weight(1f))
                Stat("${stats.moves}", stringResource(R.string.guess_stats_moves), Palette.gold, Modifier.weight(1f))
                Stat("${stats.percent} %", stringResource(R.string.guess_stats_points), Palette.accent, Modifier.weight(1f))
            }
            Spacer(Modifier.height(8.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Stat("${stats.rightPercent} %", stringResource(R.string.guess_stats_right), Palette.accent, Modifier.weight(1f))
                Stat("${stats.masterPercent} %", stringResource(R.string.guess_stats_master), Palette.gold, Modifier.weight(1f))
                Stat(stats.record?.let { "$it %" } ?: "—", stringResource(R.string.guess_stats_record), Palette.warning, Modifier.weight(1f))
            }
            Spacer(Modifier.height(8.dp))
            Text(
                stringResource(R.string.guess_stats_record_note, com.chesslab.guess.GuessStats.MINIMUM_MOVES_FOR_RECORD),
                fontSize = 11.sp, color = Palette.textTertiary,
            )
            Spacer(Modifier.height(10.dp))
            Row(
                Modifier.fillMaxWidth().heightIn(min = 40.dp).clip(RoundedCornerShape(12.dp))
                    .background(Palette.gold.copy(alpha = 0.12f)).clickable(onClick = onOpenStats)
                    .testTag("deviner-toutes-statistiques"),
                horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(stringResource(R.string.guess_stats_all), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.gold)
                Spacer(Modifier.width(6.dp))
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.gold, modifier = Modifier.size(16.dp))
            }
        }
    }
}

// MARK: Briques

@Composable
private fun EmptyState() {
    com.chesslab.ui.EmptyStateBlock(
        Icons.Default.QueryStats, stringResource(R.string.progress_empty_title), stringResource(R.string.progress_empty_body),
        Modifier.padding(vertical = 60.dp),
    )
}

@Composable
private fun Stat(value: String, label: String, tint: Color, modifier: Modifier) {
    Column(
        modifier
            .clip(RoundedCornerShape(12.dp))
            .background(Palette.surfaceElevated.copy(alpha = 0.5f))
            .padding(vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(value, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = tint)
        Text(label, fontSize = 11.sp, color = Palette.textSecondary)
    }
}

@Composable
private fun Pills(wins: Int, draws: Int, losses: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Pill("$wins", Palette.accent); Pill("$draws", Palette.textSecondary); Pill("$losses", Palette.danger)
    }
}

@Composable
private fun Pill(value: String, tint: Color) {
    Text(
        value, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = tint,
        modifier = Modifier.clip(CircleShape).background(tint.copy(alpha = 0.14f))
            .widthIn(min = 26.dp).padding(horizontal = 6.dp, vertical = 3.dp),
        textAlign = androidx.compose.ui.text.style.TextAlign.Center,
    )
}

@Composable
private fun SubHeader(text: String) {
    Text(text, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary, modifier = Modifier.padding(bottom = 4.dp))
}

@Composable
private fun Divider() {
    Spacer(Modifier.height(10.dp))
    Box(Modifier.fillMaxWidth().height(1.dp).background(Palette.stroke))
    Spacer(Modifier.height(10.dp))
}
