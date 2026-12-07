package com.chesslab.guess

import com.chesslab.ui.GameTimeline
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.filled.Star
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Contrast
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.DragHandle
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Timer
import androidx.compose.ui.text.style.TextAlign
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
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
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
    onPlayVsEngine: (String) -> Unit = {},
    onOpenTwoPlayer: (String) -> Unit = {},
    onAnalyzePosition: (String) -> Unit = {},
    onOpenLab: (String) -> Unit = {},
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

    // Le menu commun « Modes » (pendant iOS, 28/11/2026) : la position affichée part vers une partie, l'analyse
    // ou le Laboratoire ; le modèle survit à la navigation, le retour retrouve la partie où elle en était.
    // La petite aide du score (29/11/2026, pendant iOS) : le « ? » de la barre, ou toucher le compteur de points.
    var showsScoringHelp by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf(false) }
    if (showsScoringHelp) com.chesslab.ui.GuessScoringHelpSheet(onDismiss = { showsScoringHelp = false })
    TopBarActions {
        androidx.compose.material3.IconButton(
            onClick = { showsScoringHelp = true }, modifier = Modifier.testTag("deviner-aide"),
        ) {
            Icon(Icons.AutoMirrored.Filled.HelpOutline, stringResource(R.string.guess_scale_title), tint = Palette.textPrimary)
        }
        QuickSwitchMenu(
            onPlayVsEngine = { onPlayVsEngine(model.displayedPosition.fen) },
            onOpenTwoPlayer = { onOpenTwoPlayer(model.displayedPosition.fen) },
            onAnalyze = { onAnalyzePosition(model.displayedPosition.fen) },
            onOpenLab = { onOpenLab(model.displayedPosition.fen) },
        )
    }

    // Refonte (pendant iOS du 28/11/2026, portée le 29/11/2026) : le plateau le plus grand possible, encadré par
    // les plaques des deux joueurs comme dans une vraie partie ; dessous (debout) ou à côté (couché), trois lignes :
    // la progression et le score, la carte d'action, le fil des coups entre ‹ et ›. Une seule couleur d'accent, l'or.
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val width = maxWidth
        val height = maxHeight
        if (width > height * 0.95f) {
            val side = maxOf(240.dp, minOf(height - PLATE_HEIGHT * 2 - 40.dp, width * 0.58f))
            Row(
                Modifier.fillMaxSize().padding(horizontal = 20.dp),
                horizontalArrangement = Arrangement.spacedBy(24.dp, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                BoardColumn(model, side)
                Column(Modifier.widthIn(max = 440.dp).verticalScroll(rememberScrollState()).padding(vertical = 8.dp)) {
                    Panel(model) { showsScoringHelp = true }
                }
            }
        } else {
            val reservedPanel = 190.dp
            val side = maxOf(240.dp, minOf(width - 16.dp, height - PLATE_HEIGHT * 2 - reservedPanel))
            // Le plateau à une place FIXE (pendant iOS, 30/11/2026) : le tout était centré d'après la hauteur RÉELLE
            // du panneau, et chaque verdict plus haut ou plus bas déplaçait le plateau. Le décalage se calcule sur la
            // place RÉSERVÉE au panneau, toujours la même ; un panneau plus haut que prévu se fait défiler.
            val boardBlock = side + PLATE_HEIGHT * 2 + 10.dp
            val top = maxOf(4.dp, (height - boardBlock - 8.dp - reservedPanel) / 2)
            Column(
                Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(top = top),
                verticalArrangement = Arrangement.spacedBy(8.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                BoardColumn(model, side)
                Box(Modifier.widthIn(max = maxOf(side, 360.dp))) { Panel(model) { showsScoringHelp = true } }
            }
        }
    }
}

/** Hauteur d'une plaque de joueur. */
private val PLATE_HEIGHT = 32.dp

@Composable
private fun BoardColumn(model: GuessTheMoveViewModel, side: androidx.compose.ui.unit.Dp) {
    Column(Modifier.width(side), verticalArrangement = Arrangement.spacedBy(5.dp)) {
        Plate(model, model.orientation.opposite)
        Box(Modifier.size(side).shadow(14.dp, RoundedCornerShape(6.dp)).clip(RoundedCornerShape(6.dp))) {
            BoardView(
                position = model.displayedPosition,
                orientation = model.orientation,
                selected = model.selected,
                legalTargets = model.legalTargets,
                lastMove = model.displayedLastMove,
                arrows = model.displayedArrows.map { a ->
                    when (a.kind) {
                        GuessTheMoveViewModel.Arrow.Kind.master -> BoardArrow(a.from, a.to, Palette.accent, 1f)
                        GuessTheMoveViewModel.Arrow.Kind.user -> BoardArrow(a.from, a.to, Palette.danger, 0.6f)
                        GuessTheMoveViewModel.Arrow.Kind.engine -> BoardArrow(a.from, a.to, Palette.info, 0.6f)
                    }
                },
                qualityBadge = model.masterQualityBadge,
                draggableColor = if (model.acceptsMove) model.position.sideToMove else null,
                enabled = model.acceptsMove,
                onSquareTap = model::tap,
            )
            // Pendant la roulette du coup du maître, toucher le plateau garde la position (pendant iOS, 30/11/2026).
            if (model.phase == GuessTheMoveViewModel.Phase.verdict && model.autoAdvancing) {
                Box(Modifier.matchParentSize().clickable(
                    interactionSource = remember { androidx.compose.foundation.interaction.MutableInteractionSource() },
                    indication = null, onClick = model::holdVerdict,
                ).testTag("deviner-garder"))
            }
        }
        Plate(model, model.orientation)
    }
}

/** La plaque d'un joueur : sa couleur, son nom et son prénom sur une ligne ; « À vous » quand c'est son coup qu'on devine. */
@Composable
private fun Plate(model: GuessTheMoveViewModel, color: Piece.Color) {
    val line = model.line ?: return
    val name = if (color == Piece.Color.white) line.white else line.black
    val guessing = model.acceptsMove && model.sideToMove == color
    val shape = RoundedCornerShape(12.dp)
    Row(
        Modifier.fillMaxWidth().height(PLATE_HEIGHT).clip(shape).background(Palette.surface)
            .border(if (guessing) 1.5.dp else 1.dp, if (guessing) Palette.gold.copy(alpha = 0.7f) else Palette.stroke, shape)
            .padding(horizontal = 12.dp).testTag("plaque-${color.name}"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(Modifier.size(14.dp).clip(CircleShape).background(if (color == Piece.Color.white) Color.White else Color.Black)
            .border(1.dp, Palette.strokeStrong, CircleShape))
        Spacer(Modifier.width(10.dp))
        val given = MasterGameLibrary.givenName(name)
        Text(
            buildAnnotatedString {
                withStyle(SpanStyle(fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)) { append(MasterGameLibrary.surname(name)) }
                if (given.isNotEmpty()) withStyle(SpanStyle(fontSize = 12.sp, color = Palette.textTertiary)) { append("  $given") }
            },
            maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f),
        )
        if (guessing) {
            Text(stringResource(R.string.guess_your_turn), fontSize = 12.sp, fontWeight = FontWeight.Black, color = Palette.background,
                modifier = Modifier.clip(CircleShape).background(tintGradient(Palette.gold)).padding(horizontal = 10.dp, vertical = 4.dp)
                    .testTag("deviner-a-vous"))
        }
    }
}

/** Trois lignes, pas davantage : où l'on en est et le score ; ce qu'il faut faire ; le fil. */
@Composable
private fun Panel(model: GuessTheMoveViewModel, onShowHelp: () -> Unit) {
    Column(Modifier.padding(horizontal = 8.dp).padding(bottom = 10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        StatusLine(model, onShowHelp)
        Card(model)
        MovesRow(model)
    }
}

/** Le coup en cours, la progression, le score — une ligne. Le détail justes / faux est au bilan. */
@Composable
private fun StatusLine(model: GuessTheMoveViewModel, onShowHelp: () -> Unit) {
    val (current, total) = model.progress
    val fraction = if (total == 0) 0f else model.answers.size.toFloat() / total
    val summary = model.summary
    Row(Modifier.padding(horizontal = 4.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(stringResource(R.string.guess_progress, current, total), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
            color = Palette.textSecondary, maxLines = 1, modifier = Modifier.testTag("deviner-progression"))
        Spacer(Modifier.width(10.dp))
        BoxWithConstraints(Modifier.weight(1f).height(4.dp).clip(CircleShape).background(Palette.surfaceElevated)) {
            val animated by androidx.compose.animation.core.animateFloatAsState(fraction, label = "progression")
            Box(Modifier.fillMaxHeight().width(maxOf(4.dp, maxWidth * animated)).clip(CircleShape).background(tintGradient(Palette.gold)))
        }
        Spacer(Modifier.width(10.dp))
        // Le score EN DIRECT : points obtenus sur points possibles, et leur part. Le toucher ouvre le barème.
        Row(
            Modifier.clip(CircleShape).background(Palette.gold.copy(alpha = 0.14f)).clickable(onClick = onShowHelp)
                .padding(horizontal = 10.dp, vertical = 4.dp).testTag("deviner-points"),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Default.Star, null, tint = Palette.gold, modifier = Modifier.size(11.dp))
            Spacer(Modifier.width(6.dp))
            // Avant la première réponse, « 0/0 pts » n'apprenait rien : l'étoile seule reste, et ouvre le barème.
            if (summary.maxPoints > 0) {
                Text(stringResource(R.string.guess_points_live, summary.points, summary.maxPoints), fontSize = 12.sp,
                    fontWeight = FontWeight.Bold, color = Palette.gold, maxLines = 1)
            }
            if (summary.maxPoints > 0) {
                Text(" · ${summary.percent} %", fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                    color = Palette.gold.copy(alpha = 0.8f), maxLines = 1)
            }
        }
    }
}

/** ‹ le fil des coups › : revoir les coups DÉJÀ joués, jamais au-delà. */
@Composable
private fun MovesRow(model: GuessTheMoveViewModel) {
GameTimeline {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        StepButton(Icons.AutoMirrored.Filled.KeyboardArrowLeft, stringResource(R.string.previous_move), "deviner-precedent", model.canGoBack, model::goBack)
        MoveStrip(model, Modifier.weight(1f))
        StepButton(Icons.AutoMirrored.Filled.KeyboardArrowRight, stringResource(R.string.next_move), "deviner-suivant", model.canGoForward, model::goForward)
    }
}
}

/** Le fil de la partie : les coups joués, chaque coup deviné marqué juste ou faux ; toucher un coup montre sa position. */
@Composable
private fun MoveStrip(model: GuessTheMoveViewModel, modifier: Modifier) {
    val plies = model.playedPlies
    val state = rememberLazyListState()
    LaunchedEffect(plies.size) { if (plies.isNotEmpty()) state.animateScrollToItem(plies.lastIndex) }
    LazyRow(modifier, state = state, horizontalArrangement = Arrangement.spacedBy(6.dp), contentPadding = PaddingValues(horizontal = 2.dp)) {
        itemsIndexed(plies) { index, ply ->
            val answer = model.answer(index)
            // Le coup qui mène à la position consultée est cerclé.
            val shown = model.reviewIndex == index + 1
            val tint = answer?.let { verdictTint(it.verdict) }
            Row(
                Modifier.clip(CircleShape).background(tint?.copy(alpha = 0.14f) ?: Palette.surface)
                    .border(1.5.dp, if (shown) Palette.gold else Color.Transparent, CircleShape)
                    .clickable { model.showPosition(index) }
                    .padding(horizontal = 8.dp, vertical = 5.dp).testTag("deviner-coup-$index"),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (ply.mover == Piece.Color.white) {
                    Text("${ply.moveNumber}.", fontSize = 11.sp, color = Palette.textTertiary)
                    Spacer(Modifier.width(3.dp))
                }
                Text(FigurineSan.format(ply.san), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                    fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace,
                    color = if (answer == null) Palette.textSecondary else Palette.textPrimary)
                if (tint != null) {
                    Spacer(Modifier.width(3.dp))
                    Box(Modifier.size(6.dp).clip(CircleShape).background(tint))
                }
            }
        }
    }
}

@Composable
private fun Card(model: GuessTheMoveViewModel) {
    val line = model.line ?: return
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(Palette.surface)
            .border(1.dp, model.current?.takeIf { model.phase != GuessTheMoveViewModel.Phase.evaluating && !model.isReviewing }
                ?.let { verdictTint(it.verdict).copy(alpha = 0.5f) } ?: Palette.stroke, RoundedCornerShape(20.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        if (model.isReviewing) {
            // La consultation : ce qu'on regarde, et le chemin du retour. Le verdict et la question attendent.
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(stringResource(R.string.guess_reviewing), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary,
                    modifier = Modifier.weight(1f).testTag("deviner-consultation"))
                Button(
                    onClick = model::goLive,
                    colors = ButtonDefaults.buttonColors(containerColor = Palette.gold, contentColor = Palette.background),
                    modifier = Modifier.testTag("deviner-revenir"),
                ) { Text(stringResource(R.string.guess_back_to_game), fontWeight = FontWeight.Bold) }
            }
        } else {
            // Le dernier verdict reste là, au-dessus de la suite.
            val last = model.current?.takeIf { model.phase != GuessTheMoveViewModel.Phase.evaluating }
            // Le coup du maître : sa roulette ; toucher le verdict le garde (pendant iOS, 30/11/2026).
            val rolling = model.phase == GuessTheMoveViewModel.Phase.verdict && model.autoAdvancing
            last?.let { answer ->
                Row(
                    Modifier.then(if (rolling) Modifier.clickable(
                        interactionSource = remember { androidx.compose.foundation.interaction.MutableInteractionSource() },
                        indication = null, onClick = model::holdVerdict,
                    ) else Modifier),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    VerdictTitle(answer.verdict, Modifier.weight(1f).testTag("deviner-verdict-${answer.verdict.name}"),
                        // Le coup du maître deviné : sa qualité quand elle se remarque (pendant iOS, 30/11/2026).
                        quality = answer.masterQuality?.takeIf { answer.verdict == GuessTheMove.Verdict.master && GuessTheMove.isKeyMoment(it) })
                    // Ce que ce coup rapporte au score en direct.
                    val gain = answer.verdict.points
                    Box(
                        Modifier.clip(CircleShape).background(if (gain > 0) Palette.gold else Palette.surfaceElevated)
                            .padding(horizontal = 10.dp, vertical = 4.dp),
                    ) {
                        Text("+$gain", fontSize = 14.sp, fontWeight = FontWeight.Black,
                            color = if (gain > 0) Palette.background else Palette.textSecondary,
                            modifier = Modifier.testTag("deviner-gain"))
                    }
                    if (rolling) {
                        Spacer(Modifier.width(8.dp))
                        AdvanceRing(MASTER_ADVANCE_MS, model::continueAfterVerdict)
                    } else if (model.phase == GuessTheMoveViewModel.Phase.verdict) {
                        // En haut à droite, à la place de la roulette : pas besoin de descendre jusqu'à lui
                        // (pendant iOS, 30/11/2026).
                        Spacer(Modifier.width(8.dp))
                        Row(
                            Modifier.clip(CircleShape).background(tintGradient(Palette.gold)).clickable(onClick = model::continueAfterVerdict)
                                .padding(horizontal = 12.dp, vertical = 7.dp).testTag("deviner-continuer"),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(stringResource(R.string.guess_continue), fontSize = 14.sp, fontWeight = FontWeight.Bold,
                                color = Palette.background, maxLines = 1)
                            Spacer(Modifier.width(4.dp))
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.background, modifier = Modifier.size(16.dp))
                        }
                    }
                }
                // Le détail dès que votre coup n'était pas celui du maître.
                if (answer.verdict != GuessTheMove.Verdict.master) AnswerLines(answer, compact = true)
                if (model.phase != GuessTheMoveViewModel.Phase.verdict) HorizontalDivider(color = Palette.stroke)
            }
            when (model.phase) {
                GuessTheMoveViewModel.Phase.starting, GuessTheMoveViewModel.Phase.replaying -> if (last == null) Row(verticalAlignment = Alignment.CenterVertically) {
                    CircularProgressIndicator(Modifier.size(16.dp), color = Palette.textSecondary, strokeWidth = 2.dp)
                    Spacer(Modifier.width(10.dp))
                    Text(stringResource(R.string.guess_replaying), fontSize = 14.sp, color = Palette.textSecondary)
                }
                GuessTheMoveViewModel.Phase.awaitingGuess -> BoxWithConstraints {
                    // La question et « Montrer le coup » sur une ligne ; le bouton se réduit à l'œil quand la place
                    // manque (pendant iOS, 29/11/2026).
                    val iconOnly = maxWidth < 360.dp
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        model.currentPly?.let { ply ->
                            val player = MasterGameLibrary.surname(if (ply.mover == Piece.Color.white) line.white else line.black)
                            Text(
                                stringResource(if (ply.mover == Piece.Color.white) R.string.guess_prompt_white else R.string.guess_prompt_black, ply.moveNumber, player),
                                fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                                modifier = Modifier.weight(1f).testTag("deviner-question"),
                            )
                        }
                        Spacer(Modifier.width(8.dp))
                        val reveal = stringResource(R.string.guess_reveal)
                        Row(
                            Modifier.clip(CircleShape).background(Palette.gold.copy(alpha = 0.12f)).clickable(onClick = model::reveal)
                                .padding(horizontal = if (iconOnly) 12.dp else 12.dp, vertical = 7.dp)
                                .semantics { contentDescription = reveal }.testTag("deviner-montrer-coup"),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(Icons.Default.Visibility, null, tint = Palette.gold, modifier = Modifier.size(if (iconOnly) 18.dp else 15.dp))
                            if (!iconOnly) {
                                Spacer(Modifier.width(6.dp))
                                Text(reveal, color = Palette.gold, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
                            }
                        }
                    }
                }
                GuessTheMoveViewModel.Phase.evaluating -> Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.testTag("deviner-calcul")) {
                    CircularProgressIndicator(Modifier.size(16.dp), color = Palette.textSecondary, strokeWidth = 2.dp)
                    Spacer(Modifier.width(10.dp))
                    Text(stringResource(R.string.guess_evaluating), fontSize = 14.sp, color = Palette.textSecondary)
                }
                // Après un autre coup que celui du maître, « Continuer » est dans l'en-tête du verdict.
                GuessTheMoveViewModel.Phase.verdict, GuessTheMoveViewModel.Phase.finished -> {}
            }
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

/** La roulette du coup du maître deviné : elle se remplit le temps de voir le coup, puis la partie avance ; la
 *  toucher avance tout de suite. Pendant de `GuessAdvanceRing` (GuessTheMoveView.swift, 30/11/2026). */
@Composable
private fun AdvanceRing(durationMs: Long, onClick: () -> Unit) {
    val progress = remember { androidx.compose.animation.core.Animatable(0f) }
    LaunchedEffect(Unit) {
        progress.animateTo(1f, androidx.compose.animation.core.tween(durationMs.toInt(), easing = androidx.compose.animation.core.LinearEasing))
    }
    val label = stringResource(R.string.guess_continue)
    Box(
        Modifier.size(36.dp).clip(CircleShape).clickable(onClick = onClick)
            .semantics { contentDescription = label }.testTag("deviner-continuer-auto"),
        Alignment.Center,
    ) {
        CircularProgressIndicator(
            progress = { progress.value }, modifier = Modifier.size(28.dp), color = Palette.gold,
            trackColor = Palette.gold.copy(alpha = 0.2f), strokeWidth = 3.dp,
            strokeCap = androidx.compose.ui.graphics.StrokeCap.Round, gapSize = 0.dp,
        )
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.gold, modifier = Modifier.size(16.dp))
    }
}

@Composable
private fun StepButton(icon: ImageVector, label: String, tag: String, enabled: Boolean, onClick: () -> Unit) {
    Box(
        Modifier.width(34.dp).height(30.dp).clip(RoundedCornerShape(50)).background(Palette.surface)
            .clickable(enabled = enabled, onClick = onClick).semantics { contentDescription = label }.testTag(tag),
        Alignment.Center,
    ) {
        Icon(icon, null, tint = if (enabled) Palette.textPrimary else Palette.textTertiary.copy(alpha = 0.4f), modifier = Modifier.size(18.dp))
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
private fun VerdictTitle(verdict: GuessTheMove.Verdict, modifier: Modifier = Modifier, quality: com.chesslab.analysis.MoveQuality? = null) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        Icon(verdictIcon(verdict), null, tint = verdictTint(verdict), modifier = Modifier.size(20.dp))
        Spacer(Modifier.width(8.dp))
        Text(stringResource(verdictTitle(verdict)), fontSize = 16.sp, fontWeight = FontWeight.Bold, color = verdictTint(verdict),
            modifier = Modifier.weight(1f, fill = false))
        quality?.symbol?.let { symbol ->
            Spacer(Modifier.width(8.dp))
            val label = stringResource(quality.labelRes)
            Box(Modifier.size(18.dp).clip(CircleShape).background(quality.tint).semantics { contentDescription = label }
                .testTag("deviner-qualite-maitre"), Alignment.Center) {
                Text(symbol, fontSize = 10.sp, fontWeight = FontWeight.Black, color = Color.White)
            }
        }
    }
}

/**
 * Votre coup, celui du maître (avec sa qualité), le meilleur du moteur, et pourquoi. Pendant de `GuessAnswerLines`.
 * `compact` : sous le plateau, pendant la partie (30/11/2026) — votre coup et celui du maître sur UNE ligne, en
 * pastilles, l'explication en plus petit ; le bilan garde la mise en page large.
 */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
private fun AnswerLines(answer: GuessTheMove.Answer, compact: Boolean = false) {
    if (compact) {
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            val quality = answer.masterQuality?.takeIf {
                it != com.chesslab.analysis.MoveQuality.good && it != com.chesslab.analysis.MoveQuality.excellent
            }
            androidx.compose.foundation.layout.FlowRow(
                horizontalArrangement = Arrangement.spacedBy(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                if (answer.userSan != null && answer.verdict != GuessTheMove.Verdict.master) {
                    MovePair(stringResource(R.string.guess_your_move), answer.userSan, verdictTint(answer.verdict), null)
                }
                MovePair(stringResource(R.string.guess_master), answer.masterSan, Palette.accent, quality)
            }
            if (answer.engineTop.isNotEmpty()) EngineLine(answer.engineTop, compact = true)
            answer.explanation?.takeIf { it.isNotEmpty() }?.let {
                Text(it, fontSize = 13.sp, color = Palette.textSecondary)
            }
        }
        return
    }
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
        if (answer.engineTop.isNotEmpty()) EngineLine(answer.engineTop)
        answer.explanation?.takeIf { it.isNotEmpty() }?.let {
            Text(it, fontSize = 14.sp, color = Palette.textSecondary)
        }
    }
}

/** Les meilleurs coups de Stockfish, avec leur valeur ; à la ligne si la largeur manque. Pendant de `engineRow` (iOS). */
@OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
@Composable
private fun EngineLine(moves: List<GuessTheMove.EngineMove>, compact: Boolean = false) {
    Row(verticalAlignment = Alignment.Top, modifier = Modifier.testTag("deviner-stockfish")) {
        Text("Stockfish", fontSize = if (compact) 13.sp else 14.sp, color = Palette.textSecondary, modifier = Modifier.padding(top = 3.dp))
        Spacer(Modifier.width(if (compact) 6.dp else 8.dp))
        androidx.compose.foundation.layout.FlowRow(
            horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            moves.forEachIndexed { rank, move ->
                Row(
                    Modifier.clip(CircleShape).background(Palette.info.copy(alpha = if (rank == 0) 0.18f else 0.08f))
                        .padding(horizontal = 8.dp, vertical = 3.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(FigurineSan.format(move.san), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.info)
                    Spacer(Modifier.width(4.dp))
                    Text(move.eval, fontSize = 12.sp, color = Palette.textSecondary)
                }
            }
        }
    }
}

/** Un coup en pastille, précédé de son titre, et la qualité du coup du maître (pendant de `pair`, iOS). */
@Composable
private fun MovePair(title: String, san: String, tint: Color, quality: com.chesslab.analysis.MoveQuality?) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(title, fontSize = 13.sp, color = Palette.textSecondary, maxLines = 1)
        Spacer(Modifier.width(6.dp))
        Text(FigurineSan.format(san), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tint, maxLines = 1,
            modifier = Modifier.clip(CircleShape).background(tint.copy(alpha = 0.14f)).padding(horizontal = 8.dp, vertical = 3.dp))
        quality?.symbol?.let { symbol ->
            Spacer(Modifier.width(6.dp))
            Box(Modifier.size(16.dp).clip(CircleShape).background(quality.tint), Alignment.Center) {
                Text(symbol, fontSize = 9.sp, fontWeight = FontWeight.Black, color = Color.White)
            }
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

/**
 * Comment la partie s'est terminée (29/11/2026) : le résultat, le vainqueur, et le motif — l'abandon et le temps
 * nomment le joueur qui a perdu. Pendant de `GuessSummaryView.endingRow` (iOS).
 */
@Composable
private fun EndingRow(line: GuessTheMove.Line, ending: GuessTheMove.Ending, modifier: Modifier = Modifier) {
    val white = MasterGameLibrary.surname(line.white)
    val black = MasterGameLibrary.surname(line.black)
    val loser = if (ending.winner == Piece.Color.white) black else white
    val score = when (ending.winner) { Piece.Color.white -> "1-0"; Piece.Color.black -> "0-1"; null -> "\u00bd-\u00bd" }
    val headline = when (ending.winner) {
        Piece.Color.white -> stringResource(R.string.guess_end_wins, white)
        Piece.Color.black -> stringResource(R.string.guess_end_wins, black)
        null -> stringResource(R.string.guess_end_draw)
    }
    val detail = when (ending.reason) {
        GuessTheMove.Ending.Reason.resignation -> stringResource(R.string.guess_end_resigns, loser)
        GuessTheMove.Ending.Reason.timeout -> stringResource(R.string.guess_end_time, loser)
        GuessTheMove.Ending.Reason.checkmate -> stringResource(R.string.reason_checkmate)
        GuessTheMove.Ending.Reason.agreement -> stringResource(R.string.draw_agreement)
        GuessTheMove.Ending.Reason.stalemate -> stringResource(R.string.draw_stalemate)
        GuessTheMove.Ending.Reason.repetition -> stringResource(R.string.draw_repetition)
        GuessTheMove.Ending.Reason.insufficientMaterial -> stringResource(R.string.draw_material)
        GuessTheMove.Ending.Reason.fiftyMoves -> stringResource(R.string.draw_fifty)
    }.replaceFirstChar { it.uppercase() }
    val icon = when (ending.reason) {
        GuessTheMove.Ending.Reason.checkmate -> Icons.Default.EmojiEvents
        GuessTheMove.Ending.Reason.resignation -> Icons.Default.Flag
        GuessTheMove.Ending.Reason.timeout -> Icons.Default.Timer
        else -> Icons.Default.DragHandle
    }
    Row(
        modifier.clip(RoundedCornerShape(14.dp)).background(Palette.surface).border(1.dp, Palette.stroke, RoundedCornerShape(14.dp))
            .padding(horizontal = 14.dp, vertical = 8.dp).testTag("bilan-fin"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, tint = Palette.gold, modifier = Modifier.size(16.dp))
        Spacer(Modifier.width(8.dp))
        Text(score, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
        Spacer(Modifier.width(8.dp))
        Text(
            buildAnnotatedString {
                withStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)) { append(headline) }
                withStyle(SpanStyle(color = Palette.textTertiary)) { append(" \u00b7 ") }
                withStyle(SpanStyle(color = Palette.textSecondary)) { append(detail) }
            },
            fontSize = 15.sp, textAlign = TextAlign.Center,
        )
    }
}

/** Le bilan : justes et faux d'abord, puis chaque coup. Pendant de `GuessSummaryView`. */
/** Le bilan : l'anneau du score, les points, votre meilleur, justes / faux, chaque réponse. Pendant de `GuessSummaryView`. */
@Composable
private fun GuessSummary(model: GuessTheMoveViewModel, onAnalyze: () -> Unit, onRestart: () -> Unit) {
    val line = model.line ?: return
    val summary = model.summary
    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
    Column(
        Modifier.widthIn(max = 640.dp).fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp).testTag("deviner-bilan"),
        verticalArrangement = Arrangement.spacedBy(20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text("${MasterGameLibrary.surname(line.white)} – ${MasterGameLibrary.surname(line.black)}",
                fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
            val place = listOfNotNull(line.event, line.year?.toString()).joinToString(" · ")
            if (place.isNotEmpty()) Text(place, fontSize = 15.sp, color = Palette.textTertiary)
            line.outcome?.let { EndingRow(line, it, Modifier.padding(top = 8.dp)) }
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            ScoreRing(summary.percent)
            Text(stringResource(R.string.guess_points_live, summary.points, summary.maxPoints), fontSize = 15.sp,
                fontWeight = FontWeight.Bold, color = Palette.gold, modifier = Modifier.testTag("bilan-points"))
            // Votre meilleur score sur CETTE partie, essais précédents compris (pendant iOS, 28/11/2026).
            model.previousBest?.let { best ->
                val now = GuessScores.Best(1, summary.points, summary.maxPoints)
                val record = GuessScores.isBetter(now, best)
                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.testTag("bilan-meilleur")) {
                    Icon(Icons.Default.EmojiEvents, null, tint = if (record) Palette.gold else Palette.textSecondary, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(
                        if (record) stringResource(R.string.guess_new_record, best.percent)
                        else stringResource(R.string.guess_personal_best, best.percent, best.attempts + 1),
                        fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = if (record) Palette.gold else Palette.textSecondary,
                    )
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Tile("${summary.right}", stringResource(R.string.guess_right_label), Palette.accent, Modifier.weight(1f).testTag("bilan-justes"))
            Tile("${summary.wrong}", stringResource(R.string.guess_wrong_label), Palette.danger, Modifier.weight(1f).testTag("bilan-faux"))
        }
        model.theoryExitIndex?.let { line.plies.getOrNull(it) }?.let { ply ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.MenuBook, null, tint = Palette.textSecondary, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(if (ply.mover == Piece.Color.white) R.string.guess_theory_exit_white else R.string.guess_theory_exit_black, ply.moveNumber),
                    fontSize = 15.sp, color = Palette.textSecondary)
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            model.answers.forEach { answer ->
                Column(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(Palette.surface)
                        .border(1.dp, Palette.stroke, RoundedCornerShape(16.dp)).padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(verdictIcon(answer.verdict), null, tint = verdictTint(answer.verdict), modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(if (answer.mover == Piece.Color.white) "${answer.moveNumber}." else "${answer.moveNumber}…",
                            fontSize = 15.sp, color = Palette.textTertiary)
                        Spacer(Modifier.width(8.dp))
                        Text(stringResource(verdictTitle(answer.verdict)), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = verdictTint(answer.verdict))
                    }
                    AnswerLines(answer)
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(
                Modifier.weight(1f).clip(CircleShape).background(Palette.gold.copy(alpha = 0.12f))
                    .border(1.dp, Palette.gold.copy(alpha = 0.35f), CircleShape).clickable(onClick = onRestart)
                    .padding(vertical = 13.dp).testTag("deviner-rejouer"),
                horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Default.Refresh, null, tint = Palette.gold, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.guess_restart), color = Palette.gold, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
            }
            Row(
                Modifier.weight(1f).clip(CircleShape).background(tintGradient(Palette.gold)).clickable(onClick = onAnalyze)
                    .padding(vertical = 13.dp).testTag("deviner-analyser"),
                horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Default.ShowChart, null, tint = Palette.background, modifier = Modifier.size(16.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.guess_analyze), color = Palette.background, fontSize = 15.sp, fontWeight = FontWeight.Bold,
                    maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
    }
}

/** L'anneau du score : la part des points, en or. */
@Composable
private fun ScoreRing(percent: Int) {
    Box(Modifier.size(150.dp).padding(vertical = 4.dp), contentAlignment = Alignment.Center) {
        androidx.compose.foundation.Canvas(Modifier.fillMaxSize()) {
            val stroke = 12.dp.toPx()
            val inset = stroke / 2
            val arcSize = androidx.compose.ui.geometry.Size(size.width - stroke, size.height - stroke)
            val topLeft = androidx.compose.ui.geometry.Offset(inset, inset)
            drawArc(Palette.surfaceElevated, 0f, 360f, false, topLeft, arcSize,
                style = androidx.compose.ui.graphics.drawscope.Stroke(stroke))
            drawArc(tintGradient(Palette.gold), -90f, 360f * percent / 100f, false, topLeft, arcSize,
                style = androidx.compose.ui.graphics.drawscope.Stroke(stroke, cap = androidx.compose.ui.graphics.StrokeCap.Round))
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Text("$percent %", fontSize = 36.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary, modifier = Modifier.testTag("bilan-pourcentage"))
            Text(stringResource(R.string.guess_points_label), fontSize = 12.sp, color = Palette.textSecondary)
        }
    }
}

@Composable
private fun Tile(value: String, label: String, tint: Color, modifier: Modifier) {
    Column(modifier.clip(RoundedCornerShape(16.dp)).background(tint.copy(alpha = 0.10f)).padding(vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontSize = 26.sp, fontWeight = FontWeight.Bold, color = tint)
        Text(label, fontSize = 12.sp, color = Palette.textSecondary)
    }
}
