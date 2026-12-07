package com.chesslab.lab

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.chesslab.maia.OpponentGallery
import com.chesslab.maia.OpponentProfile
import com.chesslab.ui.BoardScaffold
import com.chesslab.ui.BoardView
import com.chesslab.ui.MoveStrip
import androidx.compose.foundation.border
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.ui.text.style.TextAlign
import com.chesslab.ui.accentGradient
import com.chesslab.ui.Palette
import com.chesslab.ui.StatusRow
import androidx.compose.ui.res.stringResource
import com.chesslab.R
import kotlin.math.roundToInt
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalClipboardManager
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.AnnotatedString

@Composable
fun LabScreen(
    /** La position envoyée par un autre mode : la série part de là. */
    startFen: String? = null,
    /** Revoir une partie de la série dans l'écran d'analyse. */
    onAnalyze: (String) -> Unit = {},
    /** Revoir une partie de CHESS960 : sa position de départ, ses coups UCI et son résultat. */
    onAnalyzeChess960: (startFen: String, uciLog: List<String>, result: String) -> Unit = { _, _, _ -> },
    model: LabViewModel = viewModel(),
) {
    val ui = model.ui

    LaunchedEffect(startFen) { if (startFen != null) model.startFrom(startFen) }

    // Une série interrompue attend peut-être sur le disque : on le demande à
    // l'ouverture, une fois.
    LaunchedEffect(Unit) { model.lookForInterruptedSeries() }

    // Une longue série tourne plusieurs minutes sans qu'on touche l'écran :
    // sans ce verrou, l'appareil s'endort et la série s'arrête avec lui. On
    // ne le prend QUE pendant la série, et on le rend en partant.
    val view = androidx.compose.ui.platform.LocalView.current
    DisposableEffect(ui.keepAwake && ui.running) {
        view.keepScreenOn = ui.keepAwake && ui.running
        onDispose { view.keepScreenOn = false }
    }

    BoardScaffold(
        header = {
            com.chesslab.ui.ThermalBadge()
            Scoreboard(ui)
            Spacer(Modifier.height(8.dp))
            SidePicker(stringResource(R.string.lab_side_a), ui.sideA.profile, "a", model::setSideA)
            Spacer(Modifier.height(6.dp))
            SidePicker(stringResource(R.string.lab_side_b), ui.sideB.profile, "b", model::setSideB)

            Spacer(Modifier.height(8.dp))
            StatusRow(ui.status, busy = ui.running)
            if (ui.chess960 && ui.chess960Current != null) {
                Text(
                    stringResource(R.string.lab_chess960_position, ui.chess960Current),
                    fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary,
                    modifier = Modifier.testTag("chess960-position"),
                )
            }
            Spacer(Modifier.height(8.dp))
        },
        board = {
            BoardView(position = ui.position, lastMove = ui.lastMove, enabled = false)
        },
        panel = {
            Spacer(Modifier.height(10.dp))
            MoveStrip(ui.sanMoves)

            ui.resumable?.let { snapshot ->
                Spacer(Modifier.height(12.dp))
                ResumeBanner(
                    played = snapshot.completed.size,
                    total = snapshot.settings.gameCount,
                    onResume = model::resumeInterruptedSeries,
                    onDiscard = model::discardInterruptedSeries,
                )
            }

            Spacer(Modifier.height(12.dp))
            LabStatsPanel(ui)

            Spacer(Modifier.height(12.dp))
            SeriesSettings(ui, model)

            Spacer(Modifier.height(12.dp))
            LabStartSection(ui, model)

            Spacer(Modifier.height(12.dp))
            AdvancedCard(ui, model, enabled = !ui.running)

            if (ui.completed.isNotEmpty()) {
                Spacer(Modifier.height(12.dp))
                ExportRow(model, onAnalyze, onAnalyzeChess960)
            }

            Spacer(Modifier.height(12.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(
                    stringResource(if (ui.running) R.string.lab_pause else R.string.lab_start),
                    fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Palette.background,
                    textAlign = TextAlign.Center,
                    modifier = Modifier
                        .weight(1f)
                        .clip(CircleShape)
                        .background(com.chesslab.ui.tintedActionGradient(Palette.rose))
                        .clickable { model.toggle() }
                        .padding(vertical = 13.dp)
                        .testTag("lancer"),
                )
                Text(
                    stringResource(R.string.lab_reset),
                    fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                    textAlign = TextAlign.Center,
                    modifier = Modifier
                        .weight(1f)
                        .clip(CircleShape)
                        .background(Palette.surfaceElevated)
                        .border(1.dp, Palette.stroke, CircleShape)
                        .clickable { model.reset() }
                        .padding(vertical = 13.dp)
                        .testTag("remise"),
                )
            }
        },
    )
}

/**
 * La bannière de reprise. Pendant de `resumeBanner` (`LabSetupView`).
 *
 * Elle ne reprend RIEN toute seule : une série qu'on retrouve peut aussi être
 * une série qu'on avait abandonnée exprès, et la relancer d'office ferait
 * repartir le moteur pour un quart d'heure sans qu'on l'ait demandé.
 */
@Composable
private fun ResumeBanner(played: Int, total: Int, onResume: () -> Unit, onDiscard: () -> Unit) {
    Column(
        Modifier
            .fillMaxWidth()
            .clip(com.chesslab.ui.ControlShape)
            .background(Palette.surfaceElevated)
            .border(1.dp, Palette.accent.copy(alpha = 0.45f), com.chesslab.ui.ControlShape)
            .padding(14.dp)
            .testTag("reprendre-serie"),
    ) {
        Text(
            stringResource(R.string.lab_resume_title), fontSize = 14.sp,
            fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
        )
        Spacer(Modifier.height(2.dp))
        Text(
            stringResource(R.string.lab_resume_body, played, total),
            fontSize = 12.sp, color = Palette.textSecondary,
        )
        Spacer(Modifier.height(10.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            SmallPill(stringResource(R.string.lab_resume), "reprendre", onResume)
            SmallPill(stringResource(R.string.lab_resume_discard), "recommencer", onDiscard)
        }
    }
}

/**
 * Les réglages de la SÉRIE : sa longueur, l'alternance des couleurs, ce qu'on
 * autorise pour l'abréger, le rythme d'affichage.
 *
 * Ils sont grisés pendant qu'elle tourne : changer la longueur ou le niveau au
 * milieu d'un bilan le fausserait, et un bilan faux ne se voit pas.
 */
@Composable
private fun SeriesSettings(ui: LabUiState, model: LabViewModel) {
    val enabled = !ui.running
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        // Le FACE-À-FACE (03/12/2026) : deux moteurs côte à côte, leur force en grand, une balance qui bouge avec eux. Pendant de
        // `duelCard` (iOS) ; ici la force se règle par « − » « + » (pas de curseur, voir `PARITE.md`).
        LabDuel(ui, model, enabled)
        com.chesslab.ui.SectionHeader(stringResource(R.string.lab_series_section))
        LabGameCount(ui.gameCount, enabled, model::setGameCount)
        // Quatre réglages en tuiles à deux colonnes : une icône, un mot ; le libellé complet reste celui du lecteur d'écran.
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            LabTile(Icons.Default.SwapHoriz, stringResource(R.string.lab_alternate_short), stringResource(R.string.lab_alternate),
                ui.alternateColors, "alterner", enabled, Modifier.weight(1f), model::setAlternateColors)
            LabTile(Icons.Default.Flag, stringResource(R.string.lab_resign_short), stringResource(R.string.lab_resign_allowed),
                ui.resignationEnabled, "abandon", enabled, Modifier.weight(1f), model::setResignation)
        }
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            LabTile(Icons.Default.DragHandle, stringResource(R.string.lab_draw_short), stringResource(R.string.lab_draw_allowed),
                ui.drawAgreementEnabled, "nulle", enabled, Modifier.weight(1f), model::setDrawAgreement)
            LabTile(Icons.Default.PlayCircle, stringResource(R.string.lab_animate_short), stringResource(R.string.lab_animate),
                ui.liveVisualization, "animer", enabled, Modifier.weight(1f), model::setLiveVisualization)
        }
        // Les nulles selon les RÈGLES restent déclarées quoi qu'on coche : le
        // réglage ne porte que sur la nulle par accord.
        Text(
            stringResource(R.string.lab_draw_rules_note),
            fontSize = 11.sp, color = Palette.textTertiary,
        )
    }
}

/** Les deux moteurs face à face : chacun sa colonne (pastille, force en grand, « − » « + », livre), puis la balance A / B. */
@Composable
private fun LabDuel(ui: LabUiState, model: LabViewModel, enabled: Boolean) {
    Box(Modifier.fillMaxWidth()) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            LabEngineColumn("A", stringResource(R.string.lab_side_a), ui.sideA, ui.bookA, !ui.chess960, Palette.accent, "niveau-a", "livre-a", enabled,
                Modifier.weight(1f), { model.setLevelA(it.toDouble()) }, model::setBookA, model::setSideA)
            LabEngineColumn("B", stringResource(R.string.lab_side_b), ui.sideB, ui.bookB, !ui.chess960, Palette.info, "niveau-b", "livre-b", enabled,
                Modifier.weight(1f), { model.setLevelB(it.toDouble()) }, model::setBookB, model::setSideB)
        }
        // Le médaillon « VS » sur la jointure des deux panneaux : le face-à-face se lit d'un coup d'œil.
        Text("VS", fontSize = 11.sp, fontWeight = FontWeight.ExtraBold, color = Palette.background, textAlign = TextAlign.Center,
            modifier = Modifier.align(Alignment.TopCenter).offset(y = 78.dp).size(34.dp)
                .border(3.dp, Palette.background, CircleShape).clip(CircleShape)
                .background(com.chesslab.ui.tintGradient(Palette.rose)).wrapContentSize(Alignment.Center))
    }
}

@Composable
private fun LabEngineColumn(
    letter: String, name: String, side: LabSide, book: Boolean, showsBook: Boolean, tint: androidx.compose.ui.graphics.Color,
    levelTag: String, bookTag: String, enabled: Boolean, modifier: Modifier, onLevel: (Int) -> Unit, onBook: (Boolean) -> Unit,
    onPick: (OpponentProfile?) -> Unit,
) {
    val shape = RoundedCornerShape(24.dp)
    Column(
        modifier.clip(shape)
            .background(androidx.compose.ui.graphics.Brush.verticalGradient(listOf(tint.copy(alpha = 0.28f), tint.copy(alpha = 0.07f))))
            .border(1.dp, tint.copy(alpha = 0.4f), shape).padding(horizontal = 10.dp, vertical = 14.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(letter, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold, color = Palette.background, textAlign = TextAlign.Center,
                modifier = Modifier.size(22.dp).clip(CircleShape).background(com.chesslab.ui.tintGradient(tint)).wrapContentSize(Alignment.Center))
            Text(name, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary, maxLines = 1)
        }
        // QUEL moteur joue ce camp, dit en toutes lettres (retour du 03/12/2026) : « Stockfish » ou le nom du personnage ; un toucher ouvre le choix.
        EnginePill(side.profile, tint, enabled, levelTag, onPick)
        Text("${side.level.toInt()}", fontSize = 44.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary, maxLines = 1,
            modifier = Modifier.testTag(levelTag))
        // Un camp Maia affiche sa CONSIGNE, pas un Elo Stockfish.
        Text(if (side.profile != null) stringResource(R.string.lab_consigne) else "Elo", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = tint)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("−" to -100, "+" to 100).forEach { (glyph, delta) ->
                Text(
                    glyph, fontSize = 18.sp, fontWeight = FontWeight.Bold, color = if (enabled) tint else Palette.textTertiary, textAlign = TextAlign.Center,
                    modifier = Modifier.weight(1f).clip(CircleShape).background(tint.copy(alpha = 0.12f)).border(1.dp, tint.copy(alpha = 0.3f), CircleShape)
                        .clickable(enabled = enabled) { onLevel((side.level.toInt() + delta).coerceIn(800..3190)) }
                        .padding(vertical = 6.dp).testTag("$levelTag-${if (delta < 0) "moins" else "plus"}"),
                )
            }
        }
        if (showsBook) {
            val bookShape = CircleShape
            val bookLabel = stringResource(R.string.lab_book_section)
            Row(
                Modifier.fillMaxWidth().heightIn(min = 36.dp).clip(bookShape)
                    .then(if (book) Modifier.background(com.chesslab.ui.tintGradient(tint)) else Modifier.background(tint.copy(alpha = 0.12f)).border(1.dp, tint.copy(alpha = 0.3f), bookShape))
                    .clickable(enabled = enabled) { onBook(!book) }
                    .semantics { contentDescription = bookLabel; selected = book }
                    .testTag(bookTag),
                horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally), verticalAlignment = Alignment.CenterVertically,
            ) {
                // L'icône seule ne disait pas ce qu'elle réglait (retour du 03/12/2026) : le nom l'accompagne.
                val ink = if (book) Palette.background else tint
                Icon(Icons.Default.MenuBook, null, tint = ink, modifier = Modifier.size(16.dp))
                Text(stringResource(R.string.lab_book_short), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = ink, maxLines = 1)
            }
        }
    }
}

/** Le moteur d'un camp : « Stockfish » ou le prénom du personnage, dans une capsule qui ouvre la liste des adversaires. Pendant de `LabEngineKindPicker` (iOS). */
@Composable
private fun EnginePill(selected: OpponentProfile?, tint: androidx.compose.ui.graphics.Color, enabled: Boolean, tagBase: String, onPick: (OpponentProfile?) -> Unit) {
    var open by remember { mutableStateOf(false) }
    val name = selected?.let { stringResource(it.nameRes) } ?: stringResource(R.string.stockfish)
    Box(Modifier.fillMaxWidth()) {
        Row(
            Modifier.fillMaxWidth().heightIn(min = 30.dp).clip(CircleShape).background(tint.copy(alpha = 0.12f)).border(1.dp, tint.copy(alpha = 0.3f), CircleShape)
                .clickable(enabled = enabled) { open = true }.padding(horizontal = 10.dp).testTag("moteur-$tagBase"),
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(if (selected == null) Icons.Default.Memory else Icons.Default.Psychology, null, tint = tint, modifier = Modifier.size(15.dp))
            Spacer(Modifier.width(5.dp))
            Text(name, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = tint, maxLines = 1)
            Icon(Icons.Default.KeyboardArrowDown, null, tint = tint.copy(alpha = 0.7f), modifier = Modifier.size(16.dp))
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            DropdownMenuItem(text = { Text(stringResource(R.string.stockfish), fontWeight = if (selected == null) FontWeight.Bold else FontWeight.Normal) },
                onClick = { open = false; onPick(null) }, modifier = Modifier.testTag("moteur-$tagBase-stockfish"))
            OpponentGallery.all.forEach { profile ->
                DropdownMenuItem(text = { Text(stringResource(profile.nameRes), fontWeight = if (profile.id == selected?.id) FontWeight.Bold else FontWeight.Normal) },
                    onClick = { open = false; onPick(profile) }, modifier = Modifier.testTag("moteur-$tagBase-${profile.id}"))
            }
        }
    }
}

/** Le nombre de parties : le chiffre en grand entre « − » et « + », puis cinq préréglages. Pendant de `gameCountEditor` (iOS). */
@Composable
private fun LabGameCount(count: Int, enabled: Boolean, onChange: (Int) -> Unit) {
    val tint = Palette.accent
    fun stepAbove(n: Int) = if (n < 5) 1 else if (n < 20) 5 else if (n < 100) 10 else 25
    fun stepBelow(n: Int) = if (n <= 5) 1 else if (n <= 20) 5 else if (n <= 100) 10 else 25
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            listOf("−" to -1, "+" to 1).forEach { (glyph, dir) ->
                if (dir > 0) Spacer(Modifier.weight(1f).also { })
                Text(
                    glyph, fontSize = 24.sp, fontWeight = FontWeight.Bold, color = if (enabled) tint else Palette.textTertiary, textAlign = TextAlign.Center,
                    modifier = Modifier.size(52.dp).clip(CircleShape).background(tint.copy(alpha = 0.14f)).border(1.dp, tint.copy(alpha = 0.35f), CircleShape)
                        .clickable(enabled = enabled) {
                            onChange(if (dir < 0) (count - stepBelow(count)).coerceAtLeast(1) else (count + stepAbove(count)).coerceAtMost(500))
                        }
                        .wrapContentSize(Alignment.Center).testTag("nombre-parties-${if (dir < 0) "moins" else "plus"}"),
                )
                if (dir < 0) {
                    Spacer(Modifier.weight(1f))
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text("$count", fontSize = 52.sp, fontWeight = FontWeight.Bold, color = tint, modifier = Modifier.testTag("nombre-parties"))
                        Text(stringResource(R.string.lab_games), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
                    }
                }
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(10, 20, 50, 100, 200).forEach { n ->
                val on = count == n
                Text(
                    "$n", fontSize = 14.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center,
                    color = if (on) Palette.background else Palette.textSecondary,
                    modifier = Modifier.weight(1f).heightIn(min = 36.dp).clip(CircleShape)
                        .then(if (on) Modifier.background(com.chesslab.ui.tintGradient(tint)) else Modifier.background(Palette.surfaceElevated).border(1.dp, Palette.stroke, CircleShape))
                        .clickable(enabled = enabled) { onChange(n) }.wrapContentSize(Alignment.Center).testTag("parties-$n"),
                )
            }
        }
    }
}

/** Un réglage oui / non en tuile : l'icône et un mot ; allumée, elle prend la teinte et coche sa pastille. Pendant de `LabTile` (iOS). */
@Composable
private fun LabTile(
    icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, spoken: String,
    checked: Boolean, tag: String, enabled: Boolean, modifier: Modifier, onChange: (Boolean) -> Unit,
) {
    val tint = Palette.accent
    val shape = RoundedCornerShape(14.dp)
    Row(
        modifier.heightIn(min = 44.dp).clip(shape)
            .background(if (checked) tint.copy(alpha = 0.16f) else Palette.surfaceElevated)
            .border(1.dp, if (checked) tint.copy(alpha = 0.55f) else Palette.stroke, shape)
            .clickable(enabled = enabled) { onChange(!checked) }
            .semantics { contentDescription = spoken; selected = checked }
            .testTag(tag).padding(horizontal = 12.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        val alpha = if (enabled) 1f else 0.5f
        Icon(icon, null, tint = (if (checked) tint else Palette.textTertiary).copy(alpha = alpha), modifier = Modifier.size(18.dp))
        Text(label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, modifier = Modifier.weight(1f),
            color = (if (checked) Palette.textPrimary else Palette.textSecondary).copy(alpha = alpha))
        Icon(if (checked) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked, null,
            tint = (if (checked) tint else Palette.textTertiary).copy(alpha = alpha), modifier = Modifier.size(18.dp))
    }
}

/** « Départ » : trois façons de partir, UNE à la fois (standard, position, Chess960). Pendant de la section « Départ » (iOS). */
@Composable
private fun LabStartSection(ui: LabUiState, model: LabViewModel) {
    val enabled = !ui.running
    var positionMode by remember { mutableStateOf(ui.startFen != null) }
    val mode = when { ui.chess960 -> 2; positionMode || ui.startFen != null -> 1; else -> 0 }
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        com.chesslab.ui.SectionHeader(stringResource(R.string.ng_start))
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            LabStartTile(Icons.Default.GridOn, stringResource(R.string.lab_depart_standard), mode == 0, "depart-standard", enabled, Modifier.weight(1f)) {
                positionMode = false; model.setChess960(false); model.clearStartPosition()
            }
            LabStartTile(Icons.Default.Edit, stringResource(R.string.lab_depart_position), mode == 1, "depart-position", enabled, Modifier.weight(1f)) {
                model.setChess960(false); positionMode = true
            }
            LabStartTile(Icons.Default.Casino, stringResource(R.string.lab_chess960), mode == 2, "chess960", enabled, Modifier.weight(1f)) {
                positionMode = false; model.clearStartPosition(); model.setChess960(true)
            }
        }
        androidx.compose.animation.AnimatedVisibility(mode == 1) {
            StartPositionField(ui, model::startFrom, model::clearStartPosition)
        }
        androidx.compose.animation.AnimatedVisibility(mode == 2) {
            Chess960Field(ui, model)
        }
    }
}

@Composable
private fun LabStartTile(
    icon: androidx.compose.ui.graphics.vector.ImageVector, label: String, selected: Boolean, tag: String, enabled: Boolean,
    modifier: Modifier, onClick: () -> Unit,
) {
    val shape = RoundedCornerShape(16.dp)
    Column(
        modifier.heightIn(min = 64.dp).clip(shape)
            .then(if (selected) Modifier.background(com.chesslab.ui.tintGradient(Palette.accent)) else Modifier.background(Palette.surfaceElevated).border(1.dp, Palette.stroke, shape))
            .clickable(enabled = enabled, onClick = onClick)
            .semantics { this.selected = selected }
            .testTag(tag).padding(vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center,
    ) {
        val ink = if (selected) Palette.background else Palette.textSecondary
        Icon(icon, null, tint = ink, modifier = Modifier.size(24.dp))
        Spacer(Modifier.height(6.dp))
        Text(label, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = ink, maxLines = 1)
    }
}

/** Les réglages avancés, REPLIÉS d'emblée : un en-tête qui garde lisible ce qui est réglé (le temps par coup). Pendant de `advancedCard` (iOS). */
@Composable
private fun AdvancedCard(ui: LabUiState, model: LabViewModel, enabled: Boolean) {
    var open by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf(false) }
    val shape = RoundedCornerShape(20.dp)
    Column(Modifier.fillMaxWidth().clip(shape).background(Palette.surface).border(1.dp, Palette.stroke, shape).padding(14.dp)) {
        Row(Modifier.fillMaxWidth().clickable { open = !open }.testTag("reglages-avances"), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Default.Tune, null, tint = Palette.rose, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(8.dp))
            Text(stringResource(R.string.lab_advanced_section), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, modifier = Modifier.weight(1f))
            Text(if (ui.movetimeMs >= 1_000) "%.1f s".format(ui.movetimeMs / 1000.0) else "${ui.movetimeMs} ms",
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
            Icon(Icons.Default.KeyboardArrowDown, null, tint = Palette.textTertiary,
                modifier = Modifier.size(22.dp).rotate(if (open) 180f else 0f))
        }
        androidx.compose.animation.AnimatedVisibility(open) {
            Column(Modifier.padding(top = 12.dp)) { AdvancedSettings(ui, model, enabled) }
        }
    }
}

/**
 * Les réglages AVANCÉS : le temps de réflexion, le livre d'ouvertures, la mise
 * en veille. Pendant de la section du même nom de `LabSetupView`.
 *
 * Le temps est un curseur et non un incrémenteur : de 50 ms à 5 s, on ne
 * parcourt pas cette plage en tapant cinquante fois sur « + ». Et il porte sa
 * NOTE : les Elo de Stockfish sont calibrés à deux ou trois secondes par coup,
 * un chiffre qu'on ne devine pas et qui rend les étiquettes honnêtes.
 */
@Composable
private fun AdvancedSettings(ui: LabUiState, model: LabViewModel, enabled: Boolean) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                stringResource(R.string.lab_movetime), fontSize = 13.sp,
                color = if (enabled) Palette.textPrimary else Palette.textTertiary,
                modifier = Modifier.weight(1f),
            )
            Text(
                if (ui.movetimeMs >= 1_000) "%.1f s".format(ui.movetimeMs / 1000.0)
                else "${ui.movetimeMs} ms",
                fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace,
                color = Palette.textSecondary,
                modifier = Modifier.testTag("temps-coup"),
            )
        }
        androidx.compose.material3.Slider(
            value = ui.movetimeMs.toFloat(),
            // Le pas de 50 ms se fait ICI et non par `steps` : Material
            // dessinerait alors quatre-vingt-dix-huit graduations, et la piste
            // deviendrait un pointillé.
            onValueChange = { model.setMovetime((it / 50).roundToInt() * 50) },
            valueRange = 50f..5_000f,
            enabled = enabled,
            colors = com.chesslab.ui.chessLabSliderColors(),
            modifier = Modifier.testTag("curseur-temps"),
        )
        Text(
            stringResource(R.string.lab_movetime_note),
            fontSize = 11.sp, color = Palette.textTertiary,
        )
        if (ui.shortTimeWarning) {
            Text(
                stringResource(R.string.lab_short_time_warning),
                fontSize = 11.sp, color = Palette.warning,
                modifier = Modifier.testTag("avertissement-temps"),
            )
        }

        Spacer(Modifier.height(6.dp))
        Text(
            stringResource(R.string.lab_book_section), fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold, color = Palette.textSecondary,
        )
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(
                com.chesslab.play.BookWidth.mainLinesOnly to R.string.setup_book_main,
                com.chesslab.play.BookWidth.includeSidelines to R.string.setup_book_sidelines,
            ).forEach { (width, label) ->
                com.chesslab.ui.ChipButton(
                    stringResource(label), ui.bookWidth == width,
                    Modifier.testTag("livre-${width.name}"),
                ) { if (enabled) model.setBookWidth(width) }
            }
        }
        Text(
            stringResource(R.string.lab_book_note),
            fontSize = 11.sp, color = Palette.textTertiary,
        )

        Spacer(Modifier.height(6.dp))
        Toggle(stringResource(R.string.lab_keep_awake), ui.keepAwake, "eveil", enabled, model::setKeepAwake)
        Text(
            stringResource(R.string.lab_keep_awake_note),
            fontSize = 11.sp, color = Palette.textTertiary,
        )
    }
}

/** Un nombre qu'on règle à la main, entre deux bornes. */
@Composable
private fun Stepper(
    title: String,
    value: Int,
    range: IntRange,
    step: Int,
    tag: String,
    enabled: Boolean,
    onChange: (Int) -> Unit,
) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(
            title, fontSize = 13.sp,
            color = if (enabled) Palette.textPrimary else Palette.textTertiary,
            modifier = Modifier.weight(1f),
        )
        listOf("−" to -step, "+" to step).forEach { (glyph, delta) ->
            Text(
                glyph, fontSize = 18.sp, fontWeight = FontWeight.Bold,
                color = if (enabled) Palette.accent else Palette.textTertiary,
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Palette.surfaceElevated)
                    .clickable(enabled = enabled) { onChange((value + delta).coerceIn(range)) }
                    .padding(horizontal = 14.dp, vertical = 4.dp)
                    .testTag("$tag-${if (delta < 0) "moins" else "plus"}"),
            )
            if (delta < 0) {
                Text(
                    "$value", fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                    color = if (enabled) Palette.textPrimary else Palette.textTertiary,
                    modifier = Modifier.padding(horizontal = 10.dp).testTag(tag),
                )
            }
        }
    }
}

@Composable
private fun Toggle(
    label: String,
    checked: Boolean,
    tag: String,
    enabled: Boolean,
    onChange: (Boolean) -> Unit,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(CircleShape)
            .clickable(enabled = enabled) { onChange(!checked) }
            .padding(vertical = 2.dp)
            .testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        androidx.compose.material3.Switch(
            checked = checked, onCheckedChange = { onChange(it) }, enabled = enabled,
            colors = com.chesslab.ui.chessLabSwitchColors(),
        )
        Spacer(Modifier.width(10.dp))
        Text(
            label, fontSize = 13.sp,
            color = if (enabled) Palette.textPrimary else Palette.textTertiary,
        )
    }
}

/**
 * Le champ qui impose la position de départ. Un FEN ou un PGN — un PGN fait
 * partir la série de sa position FINALE, ce qui permet de tester une ouverture
 * qu'on vient de coller sans en recopier la position.
 */
@Composable
private fun StartPositionField(
    ui: LabUiState,
    onResolve: (String) -> Unit,
    onClear: () -> Unit,
) {
    var text by remember { mutableStateOf("") }
    var error by remember { mutableStateOf<String?>(null) }
    var note by remember { mutableStateOf<String?>(null) }
    val unreadable = stringResource(R.string.lab_start_unreadable)
    val fromPgn = stringResource(R.string.lab_start_from_pgn, 0)

    Column(Modifier.fillMaxWidth()) {
        Text(
            stringResource(R.string.lab_start_position),
            fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary,
        )
        Spacer(Modifier.height(2.dp))
        Text(
            stringResource(R.string.lab_start_position_sub),
            fontSize = 10.sp, color = Palette.textTertiary,
        )
        Spacer(Modifier.height(6.dp))
        OutlinedTextField(
            value = text,
            onValueChange = { text = it; error = null },
            modifier = Modifier.fillMaxWidth().heightIn(min = 72.dp).testTag("position-depart"),
            textStyle = androidx.compose.ui.text.TextStyle(
                fontSize = 11.sp,
                fontFamily = androidx.compose.ui.text.font.FontFamily.Monospace,
                color = Palette.textPrimary,
            ),
        )
        error?.let {
            Text(it, fontSize = 11.sp, color = Palette.danger, modifier = Modifier.padding(top = 4.dp))
        }
        note?.let {
            Text(it, fontSize = 11.sp, color = Palette.textTertiary, modifier = Modifier.padding(top = 4.dp))
        }
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            SmallPill(stringResource(R.string.lab_start_position), "poser-position") {
                val resolved = LabStartPosition.resolve(text)
                if (resolved == null) { error = unreadable; note = null; return@SmallPill }
                error = null
                note = if (resolved.fromPgn) fromPgn.replace("0", "${resolved.plies}") else null
                onResolve(resolved.fen)
            }
            if (ui.startFen != null) {
                SmallPill(stringResource(R.string.lab_start_standard), "position-standard") {
                    text = ""; error = null; note = null; onClear()
                }
            }
        }
    }
}

/**
 * Chess960 : une série de positions mélangées. Remplace la position personnalisée,
 * et passe Stockfish seul (ni livre ni personnage). Pendant de `chess960Editor`
 * dans `LabSetupView` (iOS).
 */
@Composable
private fun Chess960Field(ui: LabUiState, model: LabViewModel) {
    var text by remember { mutableStateOf("518") }
    Column(Modifier.fillMaxWidth()) {
        if (ui.chess960) {
            Text(
                stringResource(R.string.lab_chess960_sub),
                fontSize = 10.sp, color = Palette.textTertiary,
                modifier = Modifier.padding(top = 2.dp),
            )
            Toggle(
                stringResource(R.string.lab_chess960_random), ui.chess960Number == null, "chess960-hasard", !ui.running,
            ) { random ->
                model.setChess960Number(if (random) null else text.toIntOrNull() ?: 518)
            }
            if (ui.chess960Number != null) {
                OutlinedTextField(
                    value = text,
                    onValueChange = { input ->
                        text = input.filter { it.isDigit() }.take(3)
                        model.setChess960Number(text.toIntOrNull() ?: 518)
                    },
                    label = { Text(stringResource(R.string.lab_chess960_number)) },
                    singleLine = true,
                    enabled = !ui.running,
                    keyboardOptions = androidx.compose.foundation.text.KeyboardOptions(
                        keyboardType = androidx.compose.ui.text.input.KeyboardType.Number,
                    ),
                    modifier = Modifier.fillMaxWidth().testTag("chess960-numero"),
                )
            }
        }
    }
}

/** Exporter la série : le PGN de toutes les parties, ou le CSV des résultats. */
@Composable
private fun ExportRow(
    model: LabViewModel,
    onAnalyze: (String) -> Unit,
    onAnalyzeChess960: (String, List<String>, String) -> Unit,
) {
    val context = LocalContext.current
    val clipboard = LocalClipboardManager.current
    val chooserTitle = stringResource(R.string.lab_export)

    fun send(text: String) {
        if (text.isEmpty()) return
        // Le presse-papiers EN PLUS du partage, comme pour l'analyse : la
        // feuille de partage dépend des apps installées, le presse-papiers non.
        clipboard.setText(AnnotatedString(text))
        val intent = android.content.Intent(android.content.Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(android.content.Intent.EXTRA_TEXT, text)
        }
        runCatching { context.startActivity(android.content.Intent.createChooser(intent, chooserTitle)) }
    }

    Column {
        Text(
            stringResource(R.string.lab_export),
            fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary,
        )
        Spacer(Modifier.height(6.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            SmallPill(stringResource(R.string.lab_export_pgn), "export-pgn") { send(model.exportPgn()) }
            SmallPill(stringResource(R.string.lab_export_csv), "export-csv") { send(model.exportCsv()) }
        }
        // Revoir la DERNIÈRE partie, comme iOS le propose. Sans elle, il
        // fallait exporter la série entière et recoller le tout dans
        // l'analyse pour regarder une seule partie.
        if (model.ui.completed.isNotEmpty()) {
            Spacer(Modifier.height(8.dp))
            SmallPill(stringResource(R.string.lab_analyse_last), "analyser-derniere") {
                val last = model.ui.completed.lastOrNull()
                val start = last?.chess960StartFen
                if (last != null && start != null) {
                    // Une partie de Chess960 va à SON analyse : le roque et la position de
                    // départ n'existent pas dans celle des échecs classiques.
                    onAnalyzeChess960(start, last.chess960Moves.orEmpty().split(" ").filter { it.isNotEmpty() }, last.pgnResult)
                } else {
                    model.lastGamePgn().takeIf { it.isNotEmpty() }?.let(onAnalyze)
                }
            }
        }
    }
}

@Composable
private fun SmallPill(label: String, tag: String, onClick: () -> Unit) {
    Text(
        label,
        fontSize = 12.sp, fontWeight = FontWeight.Medium, color = Palette.textPrimary,
        modifier = Modifier
            .clip(CircleShape)
            .background(Palette.surfaceElevated)
            .border(1.dp, Palette.stroke, CircleShape)
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 8.dp)
            .testTag(tag),
    )
}

@Composable
private fun Scoreboard(ui: LabUiState) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(10.dp))
            .background(Palette.surface)
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(
                "${ui.winsA} — ${ui.draws} — ${ui.winsB}",
                fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                modifier = Modifier.testTag("bilan"),
            )
            // Ces trois libellés étaient écrits EN DUR, donc en français au
            // milieu d'un écran anglais. Les ressources existaient déjà.
            Text(
                stringResource(R.string.lab_game_number, ui.gameNumber + 1) + " · " +
                    stringResource(if (ui.aPlaysWhite) R.string.lab_a_white else R.string.lab_a_black),
                fontSize = 11.sp, color = Palette.textTertiary,
            )
        }
        Text(stringResource(R.string.lab_legend), fontSize = 11.sp, color = Palette.textSecondary)
    }
}

@Composable
private fun SidePicker(label: String, selected: OpponentProfile?, tag: String, onPick: (OpponentProfile?) -> Unit) {
    Column {
        Text(label, fontSize = 11.sp, color = Palette.textTertiary)
        Row(
            Modifier.horizontalScroll(rememberScrollState()),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Chip(stringResource(R.string.stockfish), selected == null, "camp-$tag-stockfish") { onPick(null) }
            OpponentGallery.all.forEach { profile ->
                Chip(stringResource(profile.nameRes), profile.id == selected?.id, "camp-$tag-${profile.id}") { onPick(profile) }
            }
        }
    }
}

@Composable
private fun Chip(label: String, active: Boolean, tag: String, onClick: () -> Unit) {
    Text(
        label,
        fontSize = 11.sp,
        color = if (active) Palette.background else Palette.textSecondary,
        modifier = Modifier
            .testTag(tag)
            .clip(RoundedCornerShape(12.dp))
            .background(if (active) Palette.accent else Palette.surface)
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 5.dp),
    )
}
