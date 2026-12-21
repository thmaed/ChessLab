package com.chesslab.puzzles

import androidx.compose.material.icons.filled.Repeat
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.Palette
import com.chesslab.ui.ReadableColumn
import com.chesslab.ui.accentGradient
import com.chesslab.ui.cardGradient
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * « Mes erreurs » : où en sont les puzzles tirés de vos parties, et où les erreurs reviennent (02/12/2026). Un toucher
 * sur un thème ou une phase lance la série correspondante. Pendant de `MyMistakesView.swift`.
 */
@Composable
fun MyMistakesScreen(onStart: (PuzzleFilter) -> Unit, onOpenList: () -> Unit = {}) {
    val context = LocalContext.current
    var summary by remember { mutableStateOf<MyMistakesSummary?>(null) }
    var starredCount by remember { mutableStateOf(0) }
    LaunchedEffect(Unit) {
        summary = withContext(Dispatchers.IO) {
            val db = LibraryDatabase.get(context)
            val progress = runCatching { db.puzzleProgress().all() }.getOrDefault(emptyList()).associateBy { it.externalId }
            val own = runCatching { db.ownPuzzles().all() }.getOrDefault(emptyList())
            starredCount = own.count { it.starred }
            val records = own.map { own ->
                val seen = progress[own.uid]
                MistakeRecord(own.theme, GamePhase.classify(own.fen).raw, seen?.repetitions ?: 0, seen?.dueAt)
            }
            MyMistakesSummary.make(records, System.currentTimeMillis())
        }
    }
    val current = summary ?: return
    if (current.total == 0) {
        Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            com.chesslab.ui.EmptyStateBlock(Icons.Default.Verified, stringResource(R.string.mistakes_empty_title), stringResource(R.string.mistakes_empty_body))
        }
        return
    }
    ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(22.dp),
    ) {
        Hero(
            current,
            onTrain = { onStart(PuzzleFilter(source = PuzzleSource.ownGames)) },
            onRepeat = { onStart(PuzzleFilter(source = PuzzleSource.ownGames, drill = true)) },
            starredCount = starredCount,
            onRepeatStarred = { onStart(PuzzleFilter(source = PuzzleSource.ownGames, drill = true, starredOnly = true)) },
        )
        ListRow(current.total, onOpenList)
        if (current.themes.isNotEmpty()) {
            Breakdown(stringResource(R.string.mistakes_by_theme), current.themes, Palette.violet) { bucket ->
                val kind = PuzzleThemeKind.entries.firstOrNull { it.raw == bucket.key }
                BucketLabel(stringResource(kind?.labelRes ?: R.string.theme_tactic), kind?.icon, bucket) {
                    onStart(PuzzleFilter(theme = kind, source = PuzzleSource.ownGames))
                }
            }
        }
        Breakdown(stringResource(R.string.mistakes_by_phase), current.phases, Palette.info) { bucket ->
            val phase = GamePhase.entries.firstOrNull { it.raw == bucket.key }
            BucketLabel(stringResource(phase?.labelRes ?: R.string.phase_middlegame), phase?.icon, bucket) {
                onStart(PuzzleFilter(phase = phase, source = PuzzleSource.ownGames))
            }
        }
    }
}

@Composable
private fun Hero(
    summary: MyMistakesSummary, onTrain: () -> Unit, onRepeat: () -> Unit,
    starredCount: Int = 0, onRepeatStarred: () -> Unit = {},
) {
    Column(
        Modifier.fillMaxWidth().clip(com.chesslab.ui.CardShape).background(cardGradient).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(
                "${summary.due}", fontSize = 54.sp, fontWeight = FontWeight.Bold,
                color = if (summary.due > 0) Palette.warning else Palette.accent, modifier = Modifier.testTag("erreurs-dues"),
            )
            Text(stringResource(R.string.mistakes_due), fontSize = 20.sp, fontWeight = FontWeight.SemiBold,
                color = Palette.textPrimary, modifier = Modifier.padding(bottom = 10.dp))
        }
        // Une barre en trois tronçons : acquises, en attente, à revoir.
        Row(Modifier.fillMaxWidth().height(12.dp).clip(CircleShape), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
            listOf(summary.acquired to Palette.accent, summary.waiting to Palette.violet, summary.due to Palette.warning)
                .filter { it.first > 0 }
                .forEach { (count, tint) -> Box(Modifier.weight(count.toFloat()).fillMaxHeight().clip(CircleShape).background(tint)) }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
            Legend(summary.acquired, stringResource(R.string.mistakes_acquired), Palette.accent)
            Legend(summary.waiting, stringResource(R.string.mistakes_waiting), Palette.violet)
            Legend(summary.due, stringResource(R.string.mistakes_due), Palette.warning)
        }
        Row(
            Modifier.fillMaxWidth().clip(CircleShape).background(accentGradient).clickable(onClick = onTrain)
                .padding(vertical = 14.dp).testTag("erreurs-entrainer"),
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Default.PlayArrow, null, tint = Palette.background, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(8.dp))
            Text(stringResource(R.string.mistakes_train), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.background)
        }
        Column(verticalArrangement = Arrangement.spacedBy(8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Row(
                Modifier.fillMaxWidth().clip(CircleShape).background(Palette.accent.copy(alpha = 0.12f))
                    .border(1.dp, Palette.accent.copy(alpha = 0.45f), CircleShape)
                    .clickable(onClick = onRepeat).padding(vertical = 13.dp).testTag("erreurs-repeter"),
                horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Default.Repeat, null, tint = Palette.accent, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.mistakes_repeat), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.accent)
            }
            if (starredCount > 0) {
                Row(
                    Modifier.fillMaxWidth().clip(CircleShape).background(Palette.warning.copy(alpha = 0.10f))
                        .border(1.dp, Palette.warning.copy(alpha = 0.40f), CircleShape)
                        .clickable(onClick = onRepeatStarred).padding(vertical = 11.dp).testTag("erreurs-repeter-marques"),
                    horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Default.Star, null, tint = Palette.warning, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(
                        stringResource(R.string.mistakes_repeat_starred, starredCount),
                        fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Palette.warning,
                    )
                }
            }
            Text(
                stringResource(R.string.mistakes_repeat_sub), fontSize = 13.sp, color = Palette.textSecondary,
                textAlign = androidx.compose.ui.text.style.TextAlign.Center, modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}

/** L'entrée de la liste : tous les puzzles un par un. Pendant de `MyMistakesView.listRow`. */
@Composable
private fun ListRow(total: Int, onOpen: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.surface)
            .border(1.dp, Palette.stroke, RoundedCornerShape(16.dp)).clickable(onClick = onOpen)
            .padding(16.dp).testTag("erreurs-tous-mes-puzzles"),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(Icons.AutoMirrored.Filled.List, null, tint = Palette.accent, modifier = Modifier.size(24.dp))
        Column(Modifier.weight(1f)) {
            Text(stringResource(R.string.own_puzzles_title), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
            Text(stringResource(R.string.own_puzzles_sub), fontSize = 13.sp, color = Palette.textSecondary)
        }
        Text("$total", fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
    }
}

@Composable
private fun Legend(count: Int, label: String, tint: Color) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(Modifier.size(8.dp).clip(CircleShape).background(tint))
        Text("$count", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
        Text(label, fontSize = 13.sp, color = Palette.textSecondary)
    }
}

@Composable
private fun Breakdown(
    title: String, buckets: List<MyMistakesSummary.Bucket>, tint: Color,
    row: @Composable (MyMistakesSummary.Bucket) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(title.uppercase(), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.4.sp, color = Palette.textSecondary)
        val maxTotal = (buckets.maxOfOrNull { it.total } ?: 1).coerceAtLeast(1)
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            buckets.forEach { bucket ->
                Column(
                    Modifier.fillMaxWidth()
                        .then(if (bucket.total == 0) Modifier.background(Color.Transparent) else Modifier),
                ) { BarRow(bucket, tint, maxTotal, row) }
            }
        }
    }
}

@Composable
private fun BarRow(bucket: MyMistakesSummary.Bucket, tint: Color, maxTotal: Int, row: @Composable (MyMistakesSummary.Bucket) -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.surface)
            .border(1.dp, Palette.stroke, RoundedCornerShape(16.dp)).padding(14.dp)
            .testTag("erreurs-${bucket.key}"),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        row(bucket)
        Box(Modifier.fillMaxWidth().height(6.dp).clip(CircleShape).background(Color.White.copy(alpha = 0.08f))) {
            Box(Modifier.fillMaxWidth(bucket.total.toFloat() / maxTotal).fillMaxHeight().clip(CircleShape).background(tint.copy(alpha = 0.35f)))
            Box(Modifier.fillMaxWidth(bucket.acquired.toFloat() / maxTotal).fillMaxHeight().clip(CircleShape).background(tint))
        }
    }
}

@Composable
private fun BucketLabel(
    label: String, icon: androidx.compose.ui.graphics.vector.ImageVector?, bucket: MyMistakesSummary.Bucket, onClick: () -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().then(if (bucket.total > 0) Modifier.clickable(onClick = onClick) else Modifier),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        if (icon != null) Icon(icon, null, tint = Palette.textSecondary, modifier = Modifier.size(20.dp))
        Text(label, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = if (bucket.total > 0) Palette.textPrimary else Palette.textTertiary,
            modifier = Modifier.weight(1f))
        if (bucket.due > 0) {
            Text("${bucket.due}", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Palette.background,
                modifier = Modifier.clip(CircleShape).background(Palette.warning).padding(horizontal = 7.dp, vertical = 2.dp))
        }
        Text("${bucket.acquired}/${bucket.total}", fontSize = 12.sp, color = Palette.textTertiary)
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
    }
}
