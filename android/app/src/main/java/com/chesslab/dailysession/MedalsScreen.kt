package com.chesslab.dailysession

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.ui.CardShape
import com.chesslab.ui.Palette
import com.chesslab.ui.ReadableColumn
import com.chesslab.ui.cardGradient
import com.chesslab.ui.subtleBorder
import java.time.ZoneId
import java.util.Date

/**
 * « Médailles » (2.8) : la prochaine médaille et sa progression, les cinq paliers avec ce qui a été gagné et quand, le
 * record et le total des jours. Tout vient de [MedalHistory], recalculé à chaque retour. Pendant de `MedalsView.swift`.
 */
@Composable
fun MedalsScreen() {
    val context = LocalContext.current
    var history by remember { mutableStateOf(MedalHistory.compute(TrainingDays.all(context))) }
    androidx.lifecycle.compose.LifecycleResumeEffect(Unit) {
        history = MedalHistory.compute(TrainingDays.all(context))
        onPauseOrDispose { }
    }
    // Bornée à la mesure de lecture et centrée (tablette, pliable ouvert), comme iOS (`Theme.readableWidth`).
    ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp).testTag("medailles-ecran"),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Hero(history)
        Column(Modifier.fillMaxWidth().card().padding(horizontal = 16.dp, vertical = 8.dp)) {
            history.entries.forEach { MedalRow(it, history) }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Figure(stringResource(R.string.online_days_n, history.bestStreak), stringResource(R.string.medals_best), "medailles-record", Modifier.weight(1f))
            Figure("${history.totalDays}", stringResource(R.string.medals_training_days), "medailles-total", Modifier.weight(1f))
        }
    }
}

private fun Modifier.card(): Modifier = this.clip(CardShape).background(cardGradient).subtleBorder()

/** La prochaine médaille de la série en cours ; le diamant acquis, la série elle-même. */
@Composable
private fun Hero(history: MedalHistory) {
    val next = history.nextMedal
    Row(
        Modifier.fillMaxWidth().card().padding(18.dp).testTag("medailles-prochaine").semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (next != null) {
            MedalBadge(next, Modifier.clearAndSetSemantics { }, MedalHistory.Status.Next(history.currentStreak.toFloat() / next.days), 72.dp)
            Spacer(Modifier.width(16.dp))
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(stringResource(R.string.medals_next).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Palette.textSecondary)
                Text(stringResource(next.nameRes), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                Text(stringResource(R.string.medals_progress, history.currentStreak, next.days), fontSize = 14.sp, color = Palette.textSecondary)
            }
        } else {
            MedalBadge(StreakMedal.diamond, Modifier.clearAndSetSemantics { }, size = 72.dp)
            Spacer(Modifier.width(16.dp))
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(stringResource(StreakMedal.diamond.nameRes), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                Text(
                    pluralStringResource(R.plurals.daily_streak_days, history.currentStreak, history.currentStreak),
                    fontSize = 14.sp, color = Palette.textSecondary,
                )
            }
        }
    }
}

/** « Obtenue le 9 sept. 2026 », « 4 fois · première le 2 sept. 2026 », « Encore 18 jours », « Pas encore obtenue ». */
@Composable
private fun medalDetail(entry: MedalHistory.Entry, history: MedalHistory): String {
    val first = entry.firstEarned
    if (first != null && entry.count > 0) {
        val date = java.text.DateFormat.getDateInstance(java.text.DateFormat.MEDIUM)
            .format(Date.from(first.atTime(12, 0).atZone(ZoneId.systemDefault()).toInstant()))
        return if (entry.count == 1) stringResource(R.string.medals_earned_on, date)
        else stringResource(R.string.medals_earned_times, entry.count, date)
    }
    if (history.status(entry.medal) !is MedalHistory.Status.Next) return stringResource(R.string.medals_not_earned)
    val left = entry.medal.days - history.currentStreak
    return if (left == 1) stringResource(R.string.medals_one_day_left) else stringResource(R.string.medals_days_left, left)
}

@Composable
private fun MedalRow(entry: MedalHistory.Entry, history: MedalHistory) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = 8.dp).testTag("medaille-${entry.medal.days}").semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
    ) {
        MedalBadge(entry.medal, Modifier.clearAndSetSemantics { }, history.status(entry.medal), 40.dp)
        Spacer(Modifier.width(14.dp))
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(entry.medal.nameRes), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
            Text(medalDetail(entry, history), fontSize = 12.sp, color = Palette.textSecondary)
        }
    }
}

@Composable
private fun Figure(value: String, label: String, tag: String, modifier: Modifier) {
    Column(modifier.card().padding(horizontal = 16.dp, vertical = 14.dp), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(value, fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary, modifier = Modifier.testTag(tag))
        Text(label, fontSize = 12.sp, color = Palette.textSecondary)
    }
}
