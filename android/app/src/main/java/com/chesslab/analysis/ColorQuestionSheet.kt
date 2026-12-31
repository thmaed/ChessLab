package com.chesslab.analysis

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.ui.Palette
import com.chesslab.ui.chessLabSwitchColors

/**
 * La question posée UNE fois, après l'analyse d'une partie importée : de quel côté jouiez-vous ? (01/12/2026)
 * Sans la réponse, ses erreurs ne peuvent pas devenir des exercices. Pendant de `ColorQuestionSheet` (iOS).
 */
data class ColorQuestion(val key: String, val whiteName: String, val blackName: String)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ColorQuestionSheet(
    question: ColorQuestion,
    /** [rememberName] : le pseudo à retenir, s'il est coché. */
    onAnswer: (PlayerIdentity.Choice, rememberName: String?) -> Unit,
    onDismiss: () -> Unit,
) {
    var remember by remember { mutableStateOf(true) }
    // Déployée d'emblée : à mi-hauteur (l'état par défaut de Material), sa dernière réponse passait sous les boutons
    // du système (Galaxy A16, 31/12/2026 — voir `assertWhollyAboveSystemBar`).
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = androidx.compose.material3.rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Palette.surface,
    ) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp, vertical = 8.dp)
                .testTag("question-camp"),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(stringResource(R.string.color_question_title), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                Text(stringResource(R.string.color_question_body), fontSize = 14.sp, color = Palette.textSecondary)
            }
            SideButton(R.string.color_question_white, question.whiteName, Color.White, "question-camp-blancs") {
                onAnswer(PlayerIdentity.Choice.White, question.whiteName.takeIf { remember && it.isNotEmpty() })
            }
            SideButton(R.string.color_question_black, question.blackName, Color.Black, "question-camp-noirs") {
                onAnswer(PlayerIdentity.Choice.Black, question.blackName.takeIf { remember && it.isNotEmpty() })
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    stringResource(R.string.color_question_remember),
                    fontSize = 14.sp, color = Palette.textSecondary, modifier = Modifier.weight(1f),
                )
                Switch(checked = remember, onCheckedChange = { remember = it }, colors = chessLabSwitchColors(),
                    modifier = Modifier.testTag("question-camp-retenir"))
            }
            Text(
                stringResource(R.string.color_question_neither),
                fontSize = 14.sp, fontWeight = FontWeight.Medium, color = Palette.textTertiary,
                modifier = Modifier.fillMaxWidth().clickable { onAnswer(PlayerIdentity.Choice.Neither, null) }
                    .padding(vertical = 8.dp).testTag("question-camp-aucun"),
                textAlign = TextAlign.Center,
            )
            Spacer(Modifier.height(16.dp))
        }
    }
}

@Composable
private fun SideButton(label: Int, name: String, fill: Color, tag: String, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.surfaceElevated)
            .clickable(onClick = onClick).padding(14.dp).testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Spacer(Modifier.size(22.dp).clip(CircleShape).background(fill).border(1.dp, Palette.stroke, CircleShape))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(stringResource(label), fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
            if (name.isNotEmpty()) {
                Text(name, fontSize = 14.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}
