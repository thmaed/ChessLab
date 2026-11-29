package com.chesslab.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.guess.GuessStats
import com.chesslab.guess.GuessTheMove

/**
 * Une PETITE aide, ouverte depuis un module (29/11/2026) : ce qu'il faut savoir pour jouer, en un écran, et « Toute
 * l'aide du mode », qui ouvre dans la même feuille la rubrique de l'Aide, dépliée. Faite pour « Coup de maître »
 * (le barème), réutilisable par d'autres modules. Pendant de `QuickHelpSheet` (iOS).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun QuickHelpSheet(
    title: String,
    icon: ImageVector,
    tint: Color,
    helpModule: String,
    onDismiss: () -> Unit,
    content: @Composable () -> Unit,
) {
    var showsFullHelp by rememberSaveable { mutableStateOf(false) }
    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Palette.background) {
        if (showsFullHelp) {
            Column {
                IconButton(onClick = { showsFullHelp = false }, modifier = Modifier.testTag("aide-rapide-retour")) {
                    Icon(Icons.AutoMirrored.Filled.ArrowBack, stringResource(R.string.back), tint = Palette.textPrimary)
                }
                com.chesslab.help.HelpScreen(focus = helpModule, embedded = true)
            }
        } else {
            Column(
                Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp)
                    .padding(bottom = 28.dp).testTag("aide-rapide"),
                verticalArrangement = Arrangement.spacedBy(16.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    IconBadge(icon, tint, 36.dp)
                    Text(title, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                }
                content()
                Text(
                    stringResource(R.string.quick_help_more) + " →", fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                    color = tint,
                    modifier = Modifier.clickable { showsFullHelp = true }.padding(vertical = 4.dp).testTag("aide-rapide-plus"),
                )
            }
        }
    }
}

/**
 * Le barème de « Coup de maître » : ce que rapporte chaque verdict, et ce que comptent le score et le record.
 * Affiché dans la petite aide du module ET dans sa rubrique de l'Aide. Pendant de `GuessScoringTable` (iOS).
 */
@Composable
fun GuessScoringTable() {
    val rows = listOf(
        R.string.guess_scale_master to GuessTheMove.Verdict.master,
        R.string.guess_scale_better to GuessTheMove.Verdict.better,
        R.string.guess_scale_equal to GuessTheMove.Verdict.equal,
        R.string.guess_scale_close to GuessTheMove.Verdict.close,
        R.string.guess_scale_inaccurate to GuessTheMove.Verdict.inaccurate,
        R.string.guess_scale_revealed to GuessTheMove.Verdict.revealed,
    )
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Column(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(Palette.surfaceElevated.copy(alpha = 0.5f))
                .padding(horizontal = 12.dp).testTag("deviner-bareme"),
        ) {
            rows.forEachIndexed { index, (label, verdict) ->
                if (index > 0) HorizontalDivider(color = Palette.stroke)
                Row(Modifier.fillMaxWidth().padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(label), fontSize = 14.sp, color = Palette.textPrimary)
                    if (verdict.isRight) {
                        Spacer(Modifier.width(6.dp))
                        Text(
                            stringResource(R.string.guess_scale_right), fontSize = 11.sp, fontWeight = FontWeight.Bold,
                            color = Palette.accent,
                            modifier = Modifier.clip(CircleShape).background(Palette.accent.copy(alpha = 0.14f))
                                .padding(horizontal = 6.dp, vertical = 2.dp),
                        )
                    }
                    Spacer(Modifier.weight(1f).size(8.dp))
                    Text(
                        if (verdict.points > 0) "+${verdict.points}" else "0", fontSize = 14.sp, fontWeight = FontWeight.Bold,
                        color = if (verdict.points > 0) Palette.gold else Palette.textTertiary,
                    )
                }
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(stringResource(R.string.guess_scale_note_engine), fontSize = 13.sp, color = Palette.textSecondary)
            Text(stringResource(R.string.guess_scale_note_score), fontSize = 13.sp, color = Palette.textSecondary)
            Text(
                stringResource(R.string.guess_scale_note_record, GuessStats.MINIMUM_MOVES_FOR_RECORD),
                fontSize = 13.sp, color = Palette.textSecondary,
            )
        }
    }
}

/** La petite aide de « Coup de maître » : le barème. */
@Composable
fun GuessScoringHelpSheet(onDismiss: () -> Unit) {
    QuickHelpSheet(stringResource(R.string.guess_scale_title), MasterstrokeIcon, Palette.gold, "guess", onDismiss) {
        GuessScoringTable()
    }
}
