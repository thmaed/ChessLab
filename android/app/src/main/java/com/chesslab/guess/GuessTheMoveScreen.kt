package com.chesslab.guess

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Contrast
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import chesskit.Piece
import com.chesslab.R
import com.chesslab.ui.*

/** L'écran de jeu de « Devinez le coup », puis son bilan. Pendant de `GuessTheMoveView.swift`. */
@Composable
fun GuessTheMoveScreen(
    session: Long,
    pgn: String,
    settings: GuessTheMove.Settings,
    onAnalyze: (String) -> Unit,
    model: GuessTheMoveViewModel = viewModel(),
) {
    var generation by remember { mutableLongStateOf(session) }
    LaunchedEffect(generation) { model.open(generation, pgn, settings) }
    if (model.openedSession != generation) return
    if (model.unreadable) {
        Box(Modifier.fillMaxSize(), Alignment.Center) {
            Text(stringResource(R.string.guess_unreadable), color = Palette.textSecondary)
        }
        return
    }
    val line = model.line ?: return
    if (model.phase == GuessTheMoveViewModel.Phase.finished) {
        GuessSummary(model, onAnalyze = { onAnalyze(model.pgn) }, onRestart = { generation = System.currentTimeMillis() })
        return
    }

    val summary = model.summary
    val (currentIndex, total) = model.progress
    val content: @Composable ColumnScope.() -> Unit = {
        Column(Modifier.fillMaxWidth().padding(horizontal = 16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text("${MasterGameLibrary.surname(line.white)} – ${MasterGameLibrary.surname(line.black)}",
                fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                line.event?.let { Text(listOfNotNull(it, line.year?.toString()).joinToString(" "), fontSize = 12.sp, color = Palette.textSecondary, maxLines = 1) }
                Text(stringResource(R.string.guess_progress, currentIndex, total), fontSize = 12.sp, color = Palette.textSecondary,
                    modifier = Modifier.testTag("deviner-progression"))
                Text(stringResource(R.string.guess_score, summary.right, summary.wrong), fontSize = 12.sp, color = Palette.textSecondary,
                    modifier = Modifier.testTag("deviner-score"))
            }
        }
    }
    val board: @Composable () -> Unit = {
        BoardView(
            position = model.position,
            orientation = model.orientation,
            selected = model.selected,
            legalTargets = model.legalTargets,
            lastMove = model.lastMove,
            arrows = model.arrows.map { a ->
                when (a.kind) {
                    GuessTheMoveViewModel.Arrow.Kind.master -> BoardArrow(a.from, a.to, Palette.accent, 1f)
                    GuessTheMoveViewModel.Arrow.Kind.user -> BoardArrow(a.from, a.to, Palette.danger, 0.6f)
                    GuessTheMoveViewModel.Arrow.Kind.engine -> BoardArrow(a.from, a.to, Palette.info, 0.6f)
                }
            },
            draggableColor = if (model.acceptsMove) model.position.sideToMove else null,
            enabled = model.acceptsMove,
            onSquareTap = model::tap,
        )
    }

    if (isLandscape()) {
        Row(Modifier.fillMaxSize().padding(12.dp)) {
            Box(Modifier.weight(1f).fillMaxHeight(), Alignment.Center) { board() }
            Spacer(Modifier.width(12.dp))
            Column(Modifier.width(320.dp).fillMaxHeight().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                content()
                Card(model)
            }
        }
    } else {
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            content()
            board()
            Card(model)
            Spacer(Modifier.height(16.dp))
        }
    }
}

@Composable
private fun Card(model: GuessTheMoveViewModel) {
    val line = model.line ?: return
    Column(
        Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(CardShape).background(cardGradient).subtleBorder().padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        when (model.phase) {
            GuessTheMoveViewModel.Phase.starting, GuessTheMoveViewModel.Phase.replaying -> Row(verticalAlignment = Alignment.CenterVertically) {
                CircularProgressIndicator(Modifier.size(16.dp), color = Palette.textSecondary, strokeWidth = 2.dp)
                Spacer(Modifier.width(10.dp))
                Text(stringResource(R.string.guess_replaying), fontSize = 14.sp, color = Palette.textSecondary)
            }
            GuessTheMoveViewModel.Phase.awaitingGuess -> {
                model.currentPly?.let { ply ->
                    val player = MasterGameLibrary.surname(if (ply.mover == Piece.Color.white) line.white else line.black)
                    Text(
                        stringResource(if (ply.mover == Piece.Color.white) R.string.guess_prompt_white else R.string.guess_prompt_black, ply.moveNumber, player),
                        fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                        modifier = Modifier.testTag("deviner-question"),
                    )
                }
                OutlinedButton(onClick = model::reveal, modifier = Modifier.testTag("deviner-montrer-coup")) {
                    Icon(Icons.Default.Visibility, null, tint = Palette.info, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(R.string.guess_reveal), color = Palette.info)
                }
            }
            GuessTheMoveViewModel.Phase.evaluating -> Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.testTag("deviner-calcul")) {
                CircularProgressIndicator(Modifier.size(16.dp), color = Palette.textSecondary, strokeWidth = 2.dp)
                Spacer(Modifier.width(10.dp))
                Text(stringResource(R.string.guess_evaluating), fontSize = 14.sp, color = Palette.textSecondary)
            }
            GuessTheMoveViewModel.Phase.verdict -> model.current?.let { answer ->
                VerdictTitle(answer.verdict, Modifier.testTag("deviner-verdict-${answer.verdict.name}"))
                AnswerLines(answer)
                Button(
                    onClick = model::continueAfterVerdict,
                    colors = ButtonDefaults.buttonColors(containerColor = Palette.accent, contentColor = Palette.background),
                    modifier = Modifier.fillMaxWidth().testTag("deviner-continuer"),
                ) {
                    Text(stringResource(R.string.guess_continue), fontWeight = FontWeight.Bold)
                    Spacer(Modifier.width(6.dp))
                    Icon(Icons.Default.ChevronRight, null)
                }
            }
            GuessTheMoveViewModel.Phase.finished -> {}
        }
        if (model.engineUnavailable) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.Warning, null, tint = Palette.warning, modifier = Modifier.size(14.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.guess_engine_down), fontSize = 12.sp, color = Palette.warning)
            }
        }
    }
}

private fun verdictTitle(verdict: GuessTheMove.Verdict): Int = when (verdict) {
    GuessTheMove.Verdict.master -> R.string.guess_verdict_master
    GuessTheMove.Verdict.better -> R.string.guess_verdict_better
    GuessTheMove.Verdict.equal -> R.string.guess_verdict_equal
    GuessTheMove.Verdict.close -> R.string.guess_verdict_close
    GuessTheMove.Verdict.inaccurate -> R.string.guess_verdict_inaccurate
    GuessTheMove.Verdict.wrong -> R.string.guess_verdict_wrong
    GuessTheMove.Verdict.revealed -> R.string.guess_verdict_revealed
}

private fun verdictTint(verdict: GuessTheMove.Verdict): Color = when (verdict) {
    GuessTheMove.Verdict.master, GuessTheMove.Verdict.better, GuessTheMove.Verdict.equal -> Palette.accent
    GuessTheMove.Verdict.close -> Palette.warning
    GuessTheMove.Verdict.inaccurate, GuessTheMove.Verdict.wrong -> Palette.danger
    GuessTheMove.Verdict.revealed -> Palette.textSecondary
}

private fun verdictIcon(verdict: GuessTheMove.Verdict): ImageVector = when (verdict) {
    GuessTheMove.Verdict.master, GuessTheMove.Verdict.better, GuessTheMove.Verdict.equal -> Icons.Default.CheckCircle
    GuessTheMove.Verdict.close -> Icons.Default.Contrast
    GuessTheMove.Verdict.inaccurate, GuessTheMove.Verdict.wrong -> Icons.Default.Cancel
    GuessTheMove.Verdict.revealed -> Icons.Default.Visibility
}

@Composable
private fun VerdictTitle(verdict: GuessTheMove.Verdict, modifier: Modifier = Modifier) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        Icon(verdictIcon(verdict), null, tint = verdictTint(verdict), modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(8.dp))
        Text(stringResource(verdictTitle(verdict)), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = verdictTint(verdict))
    }
}

/** Votre coup, celui du maître (avec sa qualité), le meilleur du moteur, et pourquoi. Pendant de `GuessAnswerLines`. */
@Composable
private fun AnswerLines(answer: GuessTheMove.Answer) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        if (answer.userSan != null && answer.verdict != GuessTheMove.Verdict.master) {
            MoveLine(stringResource(R.string.guess_your_move), answer.userSan, verdictTint(answer.verdict))
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            MoveLine(stringResource(R.string.guess_master), answer.masterSan, Palette.accent)
            val quality = answer.masterQuality
            if (quality != null && quality != com.chesslab.analysis.MoveQuality.good && quality != com.chesslab.analysis.MoveQuality.excellent) {
                Spacer(Modifier.width(8.dp))
                quality.symbol?.let { symbol ->
                    Box(Modifier.size(20.dp).clip(CircleShape).background(quality.tint), Alignment.Center) {
                        Text(symbol, fontSize = 10.sp, fontWeight = FontWeight.Black, color = Color.White)
                    }
                    Spacer(Modifier.width(6.dp))
                }
                Text(stringResource(quality.labelRes), fontSize = 12.sp, color = quality.tint)
            }
        }
        answer.engineBestSan?.let { MoveLine(stringResource(R.string.guess_engine_preferred), it, Palette.info) }
        answer.explanation?.takeIf { it.isNotEmpty() }?.let {
            Text(it, fontSize = 14.sp, color = Palette.textSecondary)
        }
    }
}

@Composable
private fun MoveLine(title: String, san: String, tint: Color) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(title, fontSize = 14.sp, color = Palette.textSecondary)
        Spacer(Modifier.width(6.dp))
        Text(FigurineSan.format(san), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tint)
    }
}

/** Le bilan : justes et faux d'abord, puis chaque coup. Pendant de `GuessSummaryView`. */
@Composable
private fun GuessSummary(model: GuessTheMoveViewModel, onAnalyze: () -> Unit, onRestart: () -> Unit) {
    val line = model.line ?: return
    val summary = model.summary
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp).testTag("deviner-bilan"),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Text("${MasterGameLibrary.surname(line.white)} – ${MasterGameLibrary.surname(line.black)}",
            fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Tile("${summary.right}", stringResource(R.string.guess_right_label), Palette.accent, Modifier.weight(1f).testTag("bilan-justes"))
            Tile("${summary.wrong}", stringResource(R.string.guess_wrong_label), Palette.danger, Modifier.weight(1f).testTag("bilan-faux"))
            Tile("${summary.percent} %", stringResource(R.string.guess_points_label), Palette.gold, Modifier.weight(1f))
        }
        model.theoryExitIndex?.let { line.plies.getOrNull(it) }?.let { ply ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.MenuBook, null, tint = Palette.textSecondary, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(if (ply.mover == Piece.Color.white) R.string.guess_theory_exit_white else R.string.guess_theory_exit_black, ply.moveNumber),
                    fontSize = 14.sp, color = Palette.textSecondary)
            }
        }
        model.answers.forEach { answer ->
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(Palette.surface).padding(12.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(verdictIcon(answer.verdict), null, tint = verdictTint(answer.verdict), modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(if (answer.mover == Piece.Color.white) "${answer.moveNumber}." else "${answer.moveNumber}…",
                        fontSize = 14.sp, color = Palette.textTertiary)
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(verdictTitle(answer.verdict)), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = verdictTint(answer.verdict))
                }
                AnswerLines(answer)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OutlinedButton(onClick = onRestart, modifier = Modifier.weight(1f).testTag("deviner-rejouer")) {
                Icon(Icons.Default.Refresh, null, tint = Palette.info, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.guess_restart), color = Palette.info)
            }
            Button(
                onClick = onAnalyze,
                colors = ButtonDefaults.buttonColors(containerColor = Palette.accent, contentColor = Palette.background),
                modifier = Modifier.weight(1f).testTag("deviner-analyser"),
            ) {
                Icon(Icons.Default.ShowChart, null, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.guess_analyze), fontWeight = FontWeight.Bold)
            }
        }
    }
}

@Composable
private fun Tile(value: String, label: String, tint: Color, modifier: Modifier) {
    Column(modifier.clip(RoundedCornerShape(12.dp)).background(Palette.surface).padding(vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontSize = 26.sp, fontWeight = FontWeight.Bold, color = tint)
        Text(label, fontSize = 12.sp, color = Palette.textSecondary)
    }
}
