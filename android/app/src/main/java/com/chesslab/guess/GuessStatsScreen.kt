package com.chesslab.guess

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.MenuBook
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Checklist
import androidx.compose.material.icons.filled.CollectionsBookmark
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Timeline
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.analysis.MoveQuality
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.MasterstrokeIcon
import com.chesslab.ui.Palette
import com.chesslab.ui.SettingsSection
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Les statistiques détaillées de « Coup de maître » (01/12/2026) : ouvertes depuis les chiffres en tête de l'écran
 * de choix et depuis la carte de Progression. Les chiffres viennent de [GuessInsights]. Pendant de `GuessStatsView`
 * (iOS).
 */
@Composable
fun GuessStatsScreen() {
    val context = LocalContext.current
    val attempts by remember { LibraryDatabase.get(context).guessAttempts().observeAll() }.collectAsState(initial = null)
    // Le recueil se lit hors du fil de l'interface, comme dans l'écran de choix.
    val games by produceState(MasterGameLibrary.gamesIfLoaded()) {
        if (value == null) value = withContext(Dispatchers.Default) { MasterGameLibrary.games(context.assets) }
    }
    val loadedAttempts = attempts
    val loadedGames = games
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp).testTag("deviner-stats-ecran"),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        if (loadedAttempts == null || loadedGames == null) return@Column
        val stats = remember(loadedAttempts) { GuessStats.compute(loadedAttempts) }
        val insights = remember(loadedAttempts, loadedGames) {
            GuessInsights.compute(loadedAttempts, loadedGames, MasterGameLibrary.scoreKeys(),
                MasterGameLibrary.players(loadedGames))
        }
        if (stats == null || insights == null) {
            Text(stringResource(R.string.guess_stats_empty), fontSize = 14.sp, color = Palette.textSecondary)
            return@Column
        }
        SummarySection(stats)
        if (insights.history.size >= 2) HistorySection(insights)
        AnswersSection(insights)
        KeyMomentsSection(insights)
        MastersSection(insights)
        if (insights.eras.isNotEmpty()) {
            SettingsSection(stringResource(R.string.guess_stats_by_era), Icons.Filled.Schedule, Palette.teal,
                Modifier.testTag("deviner-stats-epoques")) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    for (row in insights.eras) ShareRow(stringResource(eraLabel(row.era)), row.share, Palette.teal)
                }
            }
        }
        if (insights.families.isNotEmpty()) {
            SettingsSection(stringResource(R.string.guess_stats_by_opening), Icons.AutoMirrored.Filled.MenuBook, Palette.teal,
                Modifier.testTag("deviner-stats-ouvertures")) {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    for (row in insights.families) ShareRow(stringResource(familyLabel(row.family)), row.share, Palette.teal)
                }
            }
        }
        CollectionSection(insights)
        Spacer(Modifier.height(12.dp))
    }
}

@Composable
private fun SummarySection(stats: GuessStats) {
    SettingsSection(stringResource(R.string.guess_title), MasterstrokeIcon, Palette.gold) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Tile("${stats.games}", stringResource(R.string.guess_stats_games_short), Palette.textPrimary)
            Tile("${stats.moves}", stringResource(R.string.guess_stats_moves), Palette.gold)
            Tile("${stats.percent} %", stringResource(R.string.guess_stats_points), Palette.accent)
        }
        Spacer(Modifier.height(8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Tile("${stats.rightPercent} %", stringResource(R.string.guess_stats_right), Palette.accent)
            Tile("${stats.masterPercent} %", stringResource(R.string.guess_stats_master), Palette.gold)
            Tile(stats.record?.let { "$it %" } ?: "—", stringResource(R.string.guess_stats_record), Palette.warning)
        }
    }
}

/** Chaque partie en point gris, la moyenne glissante en ligne verte — comme le graphique iOS (Swift Charts). */
@Composable
private fun HistorySection(insights: GuessInsights) {
    SettingsSection(stringResource(R.string.guess_stats_progress), Icons.Filled.Timeline, Palette.accent,
        Modifier.testTag("deviner-stats-courbe")) {
        val points = insights.history
        // Un axe resserré sur ce qui est joué (45–85 % tenait dans la moitié du cadre) : la progression se lit.
        val range = remember(points) { GuessInsights.chartRange(points) }
        val low = range.first
        val span = (range.last - range.first).toFloat()
        Row(Modifier.fillMaxWidth().height(160.dp)) {
            Column(Modifier.fillMaxHeight().padding(end = 6.dp), verticalArrangement = Arrangement.SpaceBetween) {
                for (label in listOf(range.last, (range.first + range.last) / 2, range.first)) Text("$label", fontSize = 10.sp, color = Palette.textTertiary)
            }
            Canvas(Modifier.weight(1f).fillMaxHeight().padding(vertical = 6.dp)) {
                val dash = PathEffect.dashPathEffect(floatArrayOf(6f, 6f))
                for (level in listOf(0f, 0.5f, 1f)) {
                    val y = size.height * (1 - level)
                    drawLine(Color.White.copy(alpha = 0.10f), Offset(0f, y), Offset(size.width, y), 1f, pathEffect = dash)
                }
                fun x(i: Int) = if (points.size == 1) size.width / 2 else size.width * i / (points.size - 1)
                fun y(percent: Int) = size.height * (1 - (percent - low) / span)
                if (points.size <= 60) {
                    points.forEachIndexed { i, p -> drawCircle(Palette.textTertiary, 2.5.dp.toPx(), Offset(x(i), y(p.percent))) }
                }
                val path = Path()
                points.forEachIndexed { i, p ->
                    if (i == 0) path.moveTo(x(i), y(p.rolling)) else path.lineTo(x(i), y(p.rolling))
                }
                drawPath(path, Palette.accent, style = Stroke(width = 2.5.dp.toPx(), cap = StrokeCap.Round))
            }
        }
        Spacer(Modifier.height(8.dp))
        Text(stringResource(R.string.guess_stats_progress_note, GuessInsights.ROLLING_WINDOW), fontSize = 11.sp,
            color = Palette.textTertiary)
    }
}

private val verdictOrder = listOf(
    GuessTheMove.Verdict.master, GuessTheMove.Verdict.better, GuessTheMove.Verdict.equal, GuessTheMove.Verdict.close,
    GuessTheMove.Verdict.inaccurate, GuessTheMove.Verdict.wrong, GuessTheMove.Verdict.revealed,
)

/** Une couleur par verdict : l'or du maître, le vert des coups justes, puis l'orange et le rouge. Pendant iOS. */
private fun verdictTint(verdict: GuessTheMove.Verdict): Color = when (verdict) {
    GuessTheMove.Verdict.master -> Palette.gold
    GuessTheMove.Verdict.better -> Palette.accent
    GuessTheMove.Verdict.equal -> Palette.accent.copy(alpha = 0.55f)
    GuessTheMove.Verdict.close -> Palette.warning
    GuessTheMove.Verdict.inaccurate -> Palette.danger.copy(alpha = 0.6f)
    GuessTheMove.Verdict.wrong -> Palette.danger
    GuessTheMove.Verdict.revealed -> Palette.textTertiary
}

private fun verdictLabel(verdict: GuessTheMove.Verdict): Int = when (verdict) {
    GuessTheMove.Verdict.master -> R.string.guess_stats_v_master
    GuessTheMove.Verdict.better -> R.string.guess_stats_v_better
    GuessTheMove.Verdict.equal -> R.string.guess_stats_v_equal
    GuessTheMove.Verdict.close -> R.string.guess_stats_v_close
    GuessTheMove.Verdict.inaccurate -> R.string.guess_verdict_inaccurate
    GuessTheMove.Verdict.wrong -> R.string.guess_verdict_wrong
    GuessTheMove.Verdict.revealed -> R.string.guess_verdict_revealed
}

@Composable
private fun AnswersSection(insights: GuessInsights) {
    SettingsSection(stringResource(R.string.guess_stats_answers), Icons.Filled.Checklist, Palette.accent,
        Modifier.testTag("deviner-stats-reponses")) {
        if (insights.detailedMoves == 0) {
            Text(stringResource(R.string.guess_stats_answers_empty), fontSize = 14.sp, color = Palette.textSecondary)
            return@SettingsSection
        }
        val shown = verdictOrder.filter { (insights.verdicts[it] ?: 0) > 0 }
        Row(Modifier.fillMaxWidth().height(14.dp).clip(CircleShape), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            for (verdict in shown) {
                Box(Modifier.weight((insights.verdicts[verdict] ?: 0).toFloat()).fillMaxHeight().background(verdictTint(verdict)))
            }
        }
        Spacer(Modifier.height(12.dp))
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            for (verdict in verdictOrder) {
                val count = insights.verdicts[verdict] ?: 0
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(10.dp).clip(CircleShape).background(verdictTint(verdict)))
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(verdictLabel(verdict)), fontSize = 14.sp, color = Palette.textPrimary,
                        modifier = Modifier.weight(1f))
                    Text("$count", fontSize = 14.sp, color = Palette.textSecondary)
                    Text("${GuessStats.percent(count, insights.detailedMoves)} %", fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, textAlign = TextAlign.End,
                        modifier = Modifier.widthIn(min = 48.dp))
                }
            }
        }
        Spacer(Modifier.height(10.dp))
        Text(stringResource(R.string.guess_stats_answers_note, insights.detailedMoves), fontSize = 11.sp,
            color = Palette.textTertiary)
    }
}

@Composable
private fun KeyMomentsSection(insights: GuessInsights) {
    if (insights.brilliantTotal + insights.masterErrorsTotal == 0) return
    SettingsSection(stringResource(R.string.guess_stats_moments), Icons.Filled.AutoAwesome, Palette.gold,
        Modifier.testTag("deviner-stats-moments")) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (insights.brilliantTotal > 0) {
                MomentRow("!!", MoveQuality.brilliant.tint, stringResource(R.string.guess_stats_brilliant),
                    stringResource(R.string.guess_stats_brilliant_note), insights.brilliantFound, insights.brilliantTotal)
            }
            if (insights.masterErrorsTotal > 0) {
                MomentRow("?", MoveQuality.mistake.tint, stringResource(R.string.guess_stats_errors),
                    stringResource(R.string.guess_stats_errors_note), insights.masterErrorsImproved, insights.masterErrorsTotal)
            }
        }
    }
}

@Composable
private fun MomentRow(symbol: String, tint: Color, title: String, detail: String, found: Int, total: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Box(Modifier.size(34.dp).clip(CircleShape).background(tint.copy(alpha = 0.16f)), contentAlignment = Alignment.Center) {
            Text(symbol, fontSize = 16.sp, fontWeight = FontWeight.Black, color = tint)
        }
        Column(Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                    modifier = Modifier.weight(1f))
                Text("$found / $total", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tint)
            }
            Text(detail, fontSize = 12.sp, lineHeight = 16.sp, color = Palette.textSecondary)
        }
    }
}

@Composable
private fun MastersSection(insights: GuessInsights) {
    SettingsSection(stringResource(R.string.guess_stats_by_master), Icons.Filled.People, Palette.gold,
        Modifier.testTag("deviner-stats-maitres")) {
        if (insights.masters.isEmpty()) {
            Text(stringResource(R.string.guess_stats_by_master_empty, GuessInsights.MINIMUM_MOVES_PER_MASTER),
                fontSize = 14.sp, color = Palette.textSecondary)
            return@SettingsSection
        }
        val (best, toughest) = insights.masterExtremes()
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (toughest.isNotEmpty()) SubTitle(stringResource(R.string.guess_stats_best_read))
            for (m in best) ShareRow(MasterGameLibrary.displayName(m.name), m.share, Palette.accent)
            if (toughest.isNotEmpty()) {
                SubTitle(stringResource(R.string.guess_stats_toughest))
                for (m in toughest) ShareRow(MasterGameLibrary.displayName(m.name), m.share, Palette.warning)
            }
        }
    }
}

@Composable
private fun CollectionSection(insights: GuessInsights) {
    SettingsSection(stringResource(R.string.guess_stats_collection), Icons.Filled.CollectionsBookmark, Palette.gold,
        Modifier.testTag("deviner-stats-collection")) {
        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
            ProgressRow(stringResource(R.string.guess_stats_library), insights.libraryPlayed, insights.libraryTotal)
            ProgressRow(stringResource(R.string.guess_famous), insights.famousPlayed, insights.famousTotal)
            ProgressRow(stringResource(R.string.guess_stats_masters_met), insights.mastersMet, insights.mastersTotal)
            if (insights.importedPlayed > 0) {
                Row {
                    Text(stringResource(R.string.guess_imported), fontSize = 14.sp, color = Palette.textPrimary,
                        modifier = Modifier.weight(1f))
                    Text("${insights.importedPlayed}", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
                }
            }
        }
    }
}

// MARK: Briques

@Composable
private fun RowScope.Tile(value: String, label: String, tint: Color) {
    Column(
        Modifier.weight(1f).clip(RoundedCornerShape(12.dp)).background(Palette.surfaceElevated.copy(alpha = 0.5f))
            .padding(vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(value, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = tint, maxLines = 1)
        Text(label, fontSize = 11.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun SubTitle(text: String) {
    Text(text, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
}

/** Un nom, la barre de sa part des points, et le nombre de coups devinés. */
@Composable
private fun ShareRow(title: String, share: GuessInsights.Share, tint: Color) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, fontSize = 14.sp, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f))
            Text(stringResource(R.string.guess_stats_moves_count, share.moves), fontSize = 12.sp, color = Palette.textTertiary)
            Text("${share.percent} %", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                textAlign = TextAlign.End, modifier = Modifier.widthIn(min = 48.dp))
        }
        Bar(share.percent / 100f, tint)
    }
}

@Composable
private fun ProgressRow(title: String, value: Int, total: Int) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, fontSize = 14.sp, color = Palette.textPrimary, modifier = Modifier.weight(1f))
            Text("$value / $total", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
        }
        Bar(if (total == 0) 0f else value.toFloat() / total, Palette.gold)
    }
}

@Composable
private fun Bar(fraction: Float, tint: Color) {
    Box(Modifier.fillMaxWidth().height(6.dp).clip(CircleShape).background(Palette.surfaceElevated)) {
        if (fraction > 0f) {
            Box(Modifier.fillMaxWidth(fraction.coerceIn(0.02f, 1f)).fillMaxHeight().clip(CircleShape).background(tint))
        }
    }
}

private fun eraLabel(era: MasterGameLibrary.Era): Int = when (era) {
    MasterGameLibrary.Era.romantic -> R.string.guess_era_romantic
    MasterGameLibrary.Era.classical -> R.string.guess_era_classical
    MasterGameLibrary.Era.modern -> R.string.guess_era_modern
    MasterGameLibrary.Era.contemporary -> R.string.guess_era_contemporary
}

private fun familyLabel(family: MasterGameLibrary.EcoFamily): Int = when (family) {
    MasterGameLibrary.EcoFamily.a -> R.string.guess_eco_a
    MasterGameLibrary.EcoFamily.b -> R.string.guess_eco_b
    MasterGameLibrary.EcoFamily.c -> R.string.guess_eco_c
    MasterGameLibrary.EcoFamily.d -> R.string.guess_eco_d
    MasterGameLibrary.EcoFamily.e -> R.string.guess_eco_e
}
