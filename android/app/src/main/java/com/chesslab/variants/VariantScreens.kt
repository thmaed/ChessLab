package com.chesslab.variants

import com.chesslab.ui.GameTimeline
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import com.chesslab.library.PlayerName
import androidx.compose.ui.platform.LocalContext

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.chesslab.ui.BoardScaffold
import com.chesslab.ui.ControlButton
import com.chesslab.ui.EvalBar
import com.chesslab.ui.BoardView
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.Person
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.material.icons.filled.Casino
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.FlutterDash
import androidx.compose.material.icons.filled.GridOn
import androidx.compose.material.icons.filled.Shuffle
import androidx.compose.material.icons.filled.Groups
import androidx.compose.material.icons.filled.Inventory2
import androidx.compose.material.icons.filled.Looks3
import androidx.compose.material.icons.filled.NorthEast
import androidx.compose.material.icons.filled.SportsScore
import androidx.compose.material.icons.filled.SwapVert
import androidx.compose.material.icons.filled.Terrain
import androidx.compose.material.icons.filled.Whatshot
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.style.TextOverflow
import com.chesslab.ui.CardShape
import com.chesslab.ui.IconBadge
import com.chesslab.ui.cardGradient
import com.chesslab.ui.tintedCardBorder
import androidx.compose.material3.Icon
import androidx.compose.ui.Alignment
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.fillMaxSize
import com.chesslab.ui.Palette
import com.chesslab.ui.StatusRow
import androidx.compose.ui.res.stringResource
import com.chesslab.R
import androidx.compose.ui.res.pluralStringResource
import com.chesslab.ui.QuickSwitchMenu
import com.chesslab.ui.TopBarActions
import com.chesslab.ui.ExportMenu
import androidx.compose.foundation.border
import chesskit.Piece
import chesskit.Square
import com.chesslab.ui.PieceIcon
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.graphics.Brush

@Composable
fun VariantListScreen(onOpen: (String) -> Unit) {
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val columns = ((maxWidth - 40.dp) / 174.dp).toInt().coerceAtLeast(2)
        // Le nom COURT quand la tuile est étroite — « Roi colline » plutôt que
        // « Roi de la colline ». iOS fait le même choix, sur sa classe de taille
        // compacte : c'est la place disponible qui décide, pas la variante.
        val largeurTuile = (maxWidth - 40.dp - 14.dp * (columns - 1)) / columns.toFloat()
        val etroit = largeurTuile < 200.dp
        Column(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Text(
                stringResource(R.string.variants_intro),
                fontSize = 14.sp, color = Palette.textSecondary,
            )
            // Refonte du 04/12/2026 : la dernière variante ouverte en grand (sinon Chess960, « Pour commencer »), puis
            // les douze rangées en trois familles, chaque tuile montrant sa position de départ.
            val context = androidx.compose.ui.platform.LocalContext.current
            var lastId by remember { mutableStateOf(VariantsMemory.last(context)) }
            val open: (String) -> Unit = { id ->
                VariantsMemory.remember(context, id)
                lastId = id
                onOpen(id)
            }
            val hero = lastId?.let { id -> VariantCatalog.all.firstOrNull { it.id == id } } ?: VariantCatalog.all.first()
            VariantHeroCard(hero, isResume = lastId != null, onOpen = { open(hero.id) })
            // Une seule grille, sans titres de famille (retour du 04/12/2026) ; l'ordre reste celui des familles.
            VariantFamily.entries.flatMap { VariantLook.members(it) }.chunked(columns).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    row.forEach { variant ->
                        Box(Modifier.weight(1f)) { VariantCard(variant, etroit, open) }
                    }
                    repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                }
            }
            Spacer(Modifier.height(8.dp))
        }
    }
}

/**
 * Une tuile de variante : le même langage que les tuiles de l'accueil —
 * pastille d'icône, flèche de lancement, icône fantôme, bordure teintée.
 */
@Composable
private fun VariantCard(variant: Variant, etroit: Boolean, onOpen: (String) -> Unit) {
    val tint = variantTint(variant.id)
    val icon = variantIcon(variant.id)
    Box(
        Modifier
            .testTag("variante-${variant.id}")
            .height(122.dp)
            .clip(CardShape)
            .background(cardGradient)
            .background(Brush.linearGradient(listOf(tint.copy(alpha = 0.30f), tint.copy(alpha = 0.05f))))
            .tintedCardBorder(tint)
            .clickable { onOpen(variant.id) }
    ) {
        // La position de départ, en petit, avec le signe vivant de la variante (iOS : `VariantMiniBoard`).
        VariantMiniBoard(
            VariantLook.startFen(variant.id), variant.id, tint, 54.dp,
            Modifier.align(Alignment.TopEnd).padding(top = 8.dp, end = 8.dp),
        )
        Column(Modifier.fillMaxSize().padding(12.dp)) {
            IconBadge(icon, tint, size = 36.dp)
            Spacer(Modifier.weight(1f))
            Text(
                stringResource(if (etroit) variant.shortTitleRes else variant.titleRes),
                fontSize = 16.sp, fontWeight = FontWeight.SemiBold,
                color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            // Une ligne, comme les tuiles à illustration d'iOS : deux lignes montaient sous le mini-plateau.
            Text(
                stringResource(variant.shortRes), fontSize = 12.sp, color = Palette.textSecondary,
                modifier = Modifier.padding(top = 2.dp), maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

/**
 * La réserve d'un camp : les pièces prises qui attendent d'être posées.
 *
 * Rien du tout quand elle est vide — une bande vide sous un plateau ne dit
 * rien et vole de la place à l'échiquier, qui en manque toujours. La sienne se
 * touche pour choisir la pièce à poser ; celle d'en face ne se touche pas.
 */
@Composable
private fun Reserve(ui: VariantUiState, color: Piece.Color, model: VariantPlayViewModel) {
    val hand = ui.pocket[color].orEmpty()
    if (hand.isEmpty()) return
    val mine = color == Piece.Color.white
    Row(
        Modifier.fillMaxWidth().padding(vertical = 2.dp).testTag("reserve-${if (mine) "blancs" else "noirs"}"),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        CrazyhouseFen.order.forEach { kind ->
            val count = hand[kind] ?: 0
            if (count == 0) return@forEach
            val selected = mine && ui.selectedDrop == kind
            Row(
                Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .background(if (selected) Palette.accent.copy(alpha = 0.28f) else Color.Transparent)
                    .border(
                        1.5.dp,
                        if (selected) Palette.accent else Color.Transparent,
                        RoundedCornerShape(8.dp),
                    )
                    .clickable(enabled = mine) { model.selectPocketPiece(kind) }
                    .padding(horizontal = 6.dp, vertical = 3.dp)
                    .testTag("reserve-${CrazyhouseFen.letter(kind)}-${if (mine) "moi" else "lui"}"),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                PieceIcon(Piece(kind, color, Square("a1")), Modifier.size(26.dp))
                if (count > 1) {
                    Text(
                        "$count", fontSize = 11.sp, fontWeight = FontWeight.Bold,
                        color = Palette.textSecondary,
                    )
                }
            }
        }
    }
}

/**
 * Une couleur par variante, RELEVÉE sur l'écran iOS.
 *
 * Trois divergeaient : les Barricades étaient grises au lieu d'ambrées, et le
 * Duck Chess et le Coup Volé avaient leurs teintes ÉCHANGÉES. Une couleur de
 * tuile n'est pas un détail : c'est ce à quoi on reconnaît une variante d'un
 * coup d'œil, et deux apps qui ne s'accordent pas là-dessus désorientent celui
 * qui passe de l'une à l'autre.
 */
internal fun variantTint(id: String): Color = when (id) {
    "chess960" -> Palette.violet
    "kingofthehill" -> Palette.gold
    "3check" -> Palette.danger
    "horde" -> Palette.teal
    "racingkings" -> Palette.info
    "atomic" -> Palette.danger
    "antichess" -> Palette.rose
    "crazyhouse" -> Palette.accent
    "stolenmove" -> Palette.gold
    "duck" -> Palette.warning
    "barricades" -> Palette.warning
    "randombarricades" -> Palette.violet
    else -> Palette.rose
}

/**
 * L'icône d'une variante, au plus près de celle d'iOS.
 *
 * Material ne porte pas les mêmes symboles que SF Symbols : là où iOS met une
 * montagne, un dé ou une grille, on prend l'équivalent le plus proche. Une
 * seule était franchement fausse — le Duck Chess portait une PATTE, alors que
 * la variante doit son nom à un canard qu'on voit ensuite sur le plateau.
 */
internal fun variantIcon(id: String): ImageVector = when (id) {
    "chess960" -> Icons.Default.Casino               // dé
    "kingofthehill" -> Icons.Default.Terrain         // montagne
    "3check" -> Icons.Default.Looks3                 // le chiffre trois
    "horde" -> Icons.Default.Groups                  // la foule
    "racingkings" -> Icons.Default.SportsScore       // drapeau à damier
    "atomic" -> Icons.Default.Whatshot               // l'explosion
    "antichess" -> Icons.Default.SwapVert            // l'inversion
    "crazyhouse" -> Icons.Default.Inventory2         // la réserve
    "stolenmove" -> Icons.Default.Bolt               // l'éclair du jeton
    "duck" -> Icons.Default.FlutterDash              // un canard, enfin
    "barricades" -> Icons.Default.GridOn             // la grille murée
    "randombarricades" -> Icons.Default.Shuffle      // le tirage
    else -> Icons.Default.SwapVert
}

@Composable
fun VariantPlayScreen(
    variantId: String,
    /** La position Chess960 choisie au réglage ; `null` = tirage au sort. */
    chess960Number: Int? = null,
    twoPlayer: Boolean = false,
    /** Ce qui a été réglé avant de commencer : force, camp, cadence, aides. */
    settings: VariantSettings = VariantSettings(),
    /**
     * Seule l'analyse est proposée : les autres modes jouent aux règles
     * ORTHODOXES, et y envoyer une position de Horde ou de Roi de la colline
     * donnerait une partie qui n'a plus rien à voir. iOS fait le même
     * choix sur son écran Chess960.
     */
    onAnalyze: (String) -> Unit = {},
    /** Revoir la partie AUX RÈGLES DE LA VARIANTE : l'analyse ordinaire ment ici. */
    onReviewGame: (String, String?, List<String>, String?) -> Unit = { _, _, _, _ -> },
    model: VariantPlayViewModel = viewModel(),
) {
    LaunchedEffect(variantId, chess960Number, twoPlayer, settings) {
        model.load(variantId, chess960Number, twoPlayer, settings)
    }
    val live = model.ui
    // En consultation, tout ce qui DÉCRIT la position — plateau, réserves,
    // compteurs d'échecs — montre le coup consulté ; la partie vive continue
    // dessous, intacte.
    val ui = live.review?.let { r ->
        live.copy(
            position = r.position, pocket = r.pocket, walls = r.walls, lastMove = r.lastMove,
            checkedKing = null, checksGiven = r.checksGiven, selected = null, selectedDrop = null,
            legalTargets = emptySet(), hints = emptyList(),
        )
    } ?: live
    var confirmResign by remember { mutableStateOf(false) }

    // L'écran s'en va : la pendule s'arrête, et repart au retour. Le modèle de
    // vue survit à la navigation — sans ces deux gestes, aller voir l'analyse
    // faisait tomber le drapeau sans que personne n'ait joué, et la pendule ne
    // repartait jamais.
    DisposableEffect(Unit) {
        model.resumeFromBackground()
        onDispose { model.pauseForBackground() }
    }

    // Le menu d'export d'iOS (copier la position, copier ou partager la
    // partie) : il n'existait ici que sur la REVUE d'une variante, pas sur
    // l'écran de jeu — on ne pouvait pas envoyer une partie en cours.
    TopBarActions {
        ExportMenu(
            fen = { model.ui.position.fen },
            pgn = { model.exportedPgn() },
            hasGame = model.ui.sanMoves.isNotEmpty(),
        )
        QuickSwitchMenu(onAnalyze = { onAnalyze(model.ui.position.fen) })
    }

    val settings by com.chesslab.settings.SettingsStore.state.collectAsState()
    val autoFlip = settings.autoFlipTwoPlayer

    BoardScaffold(
        header = {
            // Pas de rappel des RÈGLES ici : on les a lues sur l'écran de
            // réglages, juste avant de lancer la partie, et une fois le
            // plateau posé elles ne font plus que voler de la hauteur au
            // plateau — sur les appareils courts, deux à quatre lignes. iOS
            // n'en affiche aucune sur ses écrans de jeu.
            ui.variant?.let { v ->
                VariantHeader(v, titleOverride = ui.chess960Number?.let { "Chess960 · n° $it" })
                Spacer(Modifier.height(8.dp))
            }
            StatusRow(ui.status, busy = ui.thinking)
            Spacer(Modifier.height(8.dp))
            VariantPlayerRow(ui, top = true)
            // La réserve ADVERSE, au-dessus du plateau comme le camp qu'elle
            // sert : un relevé de ce qui peut nous tomber dessus.
            Reserve(ui, Piece.Color.black, model)
            ui.chess960Number?.let {
                Text(
                    stringResource(R.string.chess960_number) + " $it",
                    fontSize = 11.sp, fontFamily = FontFamily.Monospace, color = Palette.textTertiary,
                    modifier = Modifier.testTag("numero-position"),
                )
            }
        },
        board = {
            BoardView(
                position = ui.position,
                // À deux sur un seul appareil, le plateau se retourne pour
                // celui qui doit jouer — le même réglage que le mode Deux
                // joueurs ordinaire le commande.
                orientation = if (ui.twoPlayer && autoFlip) ui.position.sideToMove
                else ui.userColor,
                selected = ui.selected,
                legalTargets = ui.legalTargets,
                lastMove = ui.lastMove,
                checkedKing = ui.checkedKing,
                walls = ui.walls,
                arrows = ui.hints,
                draggableColor = ui.position.sideToMove,
                enabled = ui.ready && !ui.thinking && !ui.gameOver && live.review == null,
                onSquareTap = model::onSquareTap,
            )
        },
        panel = {
            if (ui.settings.showEvalBar) {
                Spacer(Modifier.height(6.dp))
                EvalBar(cp = ui.evalCp, mate = ui.evalMate)
            }
            Spacer(Modifier.height(6.dp))
            VariantPlayerRow(ui, top = false)
            // La NÔTRE, sous le plateau, du côté où l'on joue.
            Reserve(ui, Piece.Color.white, model)
            Spacer(Modifier.height(4.dp))
            // La consultation, comme iOS : remonter la partie, et en repartir.
            VariantReviewBar(
                undoCount = live.resumeUndoCount,
                canPrevious = model.canReviewPrevious,
                canNext = model.canReviewNext,
                canResume = model.canResumeFromReview,
                onPrevious = model::reviewPrevious,
                onNext = model::reviewNext,
                onResume = model::resumeFromReview,
                onCancelResume = model::cancelResumeFromReview,
            )
            Spacer(Modifier.height(6.dp))
            if (!ui.twoPlayer) {
                VariantControlBar(
                    ui = ui,
                    onHint = model::toggleHint,
                    onDraw = model::offerDraw,
                    onResign = { confirmResign = true },
                )
                Spacer(Modifier.height(8.dp))
            }
            // La bande des coups, comme iOS : on voit la partie qu'on joue.
            // Elle n'y était pas — seul un « 12 demi-coups » disait qu'il
            // s'était passé quelque chose.
            com.chesslab.ui.MoveStrip(
                moves = ui.sanMoves,
                selected = (model.displayedPly - 1).takeIf { it >= 0 },
                // Toucher un coup y mène — au demi-coup près, comme sur iOS.
                onSelect = { index -> model.reviewTo(index + 1) },
            )
            Spacer(Modifier.height(6.dp))
            Text(
                pluralStringResource(R.plurals.variant_halfmoves, ui.plies, ui.plies),
                fontSize = 11.sp, color = Palette.textTertiary,
                modifier = Modifier.testTag("compteur"),
            )
            if (ui.gameOver) {
                // Le panneau de fin, comme dans les autres modes : le mot de
                // la fin, et de quoi continuer. « Analyser » passe par
                // l'analyse DE LA VARIANTE — l'orthodoxe jugerait une position
                // de Horde à des règles qui n'y sont pas.
                Spacer(Modifier.height(10.dp))
                VariantResultBanner(
                    ui.status, verdictOf(ui.pgnResult, ui.userColor, versusEngine = !ui.twoPlayer),
                    ui.variant?.let { variantTint(it.id) } ?: Palette.accent,
                )
                Spacer(Modifier.height(6.dp))
                Row(
                    Modifier.fillMaxWidth().testTag("fin-de-partie"),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    TextButton(onClick = model::newGame, modifier = Modifier.testTag("nouvelle")) {
                        Text(stringResource(R.string.new_game), color = Palette.accent)
                    }
                    Spacer(Modifier.weight(1f))
                    TextButton(
                        onClick = { onReviewGame(ui.variant?.id ?: "", model.startFen(), ui.uciLog, ui.pgnResult) },
                        enabled = ui.uciLog.isNotEmpty(),
                        modifier = Modifier.testTag("analyser-la-partie"),
                    ) {
                        Text(stringResource(R.string.route_analysis), color = Palette.teal)
                    }
                }
            } else {
                TextButton(onClick = model::newGame, modifier = Modifier.testTag("nouvelle")) {
                    Text(stringResource(R.string.new_game), color = Palette.accent)
                }
            }
        },
    )

    if (confirmResign) {
        AlertDialog(
            onDismissRequest = { confirmResign = false },
            title = { Text(stringResource(R.string.play_resign)) },
            text = { Text(stringResource(R.string.play_resign_confirm)) },
            confirmButton = {
                TextButton(
                    onClick = { confirmResign = false; model.resign() },
                    modifier = Modifier.testTag("abandonner-oui"),
                ) { Text(stringResource(R.string.play_resign), color = Palette.danger) }
            },
            dismissButton = {
                TextButton(onClick = { confirmResign = false }) { Text(stringResource(R.string.cancel)) }
            },
            containerColor = Palette.surface,
        )
    }

    // Le refus, dit une fois : sans cela il se perdrait dans la ligne d'état.
    if (ui.drawDeclined) {
        AlertDialog(
            onDismissRequest = model::dismissDrawDeclined,
            title = { Text(stringResource(R.string.play_draw_declined), color = Palette.textPrimary) },
            text = { Text(stringResource(R.string.play_draw_declined_body), color = Palette.textSecondary) },
            confirmButton = {
                TextButton(onClick = model::dismissDrawDeclined) {
                    Text(stringResource(android.R.string.ok), color = Palette.accent)
                }
            },
            containerColor = Palette.surfaceElevated,
        )
    }

    ui.blunderWarning?.let { severity ->
        val message = when (severity) {
            is com.chesslab.play.BlunderSeverity.MissedMate -> stringResource(R.string.blunder_missed_mate)
            is com.chesslab.play.BlunderSeverity.AllowsMate -> stringResource(R.string.blunder_allows_mate)
            is com.chesslab.play.BlunderSeverity.Centipawns ->
                stringResource(R.string.blunder_centipawns, minOf(severity.drop, 1_000) / 100)
        }
        AlertDialog(
            onDismissRequest = model::dismissBlunderWarning,
            title = { Text(stringResource(R.string.blunder_title), color = Palette.textPrimary) },
            text = { Text(message, color = Palette.textSecondary, modifier = Modifier.testTag("alerte-gaffe")) },
            confirmButton = {
                TextButton(
                    onClick = model::takebackAfterBlunderWarning,
                    modifier = Modifier.testTag("reprendre-le-coup"),
                ) { Text(stringResource(R.string.blunder_takeback), color = Palette.accent) }
            },
            dismissButton = {
                TextButton(onClick = model::dismissBlunderWarning) {
                    Text(stringResource(R.string.blunder_keep), color = Palette.textSecondary)
                }
            },
            containerColor = Palette.surfaceElevated,
        )
    }
}

/**
 * Le bandeau d'un joueur : qui c'est, s'il réfléchit, ses échecs, sa pendule.
 * Pendant du `playerRow` de `FairyVariantPlayView`.
 *
 * Il ne portait qu'une pendule — et seulement quand il y en avait une : sans
 * cadence, l'écran ne disait nulle part qui jouait quoi. Il dit maintenant
 * « Ordinateur » ou « Vous », comme iOS, et le compteur des Trois Échecs y
 * tient sa place : c'est la ressource qui décide cette partie-là, autant que
 * le temps restant.
 */
@Composable
private fun VariantPlayerRow(ui: VariantUiState, top: Boolean) {
    val color = if (top) ui.userColor.opposite else ui.userColor
    val isEngine = !ui.twoPlayer && color != ui.userColor
    val ms = if (color == Piece.Color.white) ui.whiteClockMs else ui.blackClockMs
    val active = ui.position.sideToMove == color && !ui.gameOver
    val variantTint = ui.variant?.let { variantTint(it.id) } ?: Palette.accent

    VariantPlayerBar(
        // À deux sur le même appareil, personne n'est « l'ordinateur » ni « vous » : c'est la couleur qui désigne
        // le joueur.
        name = if (ui.twoPlayer) stringResource(
            if (color == Piece.Color.white) R.string.color_white else R.string.color_black
        ) else if (isEngine) stringResource(R.string.variant_player_engine) else PlayerName.you(LocalContext.current),
        side = color,
        isEngine = isEngine,
        tint = variantTint,
        thinking = isEngine && ui.thinking,
        toMove = active && live(ui),
        modifier = Modifier.testTag(if (top) "joueur-adversaire" else "joueur-moi"),
        accessory = {
            ui.checksGiven[color]?.let { given ->
                ThreeCheckBadge(given, variantTint)
            }
        },
        trailing = {
            if (ms != null) {
                Text(
                    com.chesslab.play.GameClock.format(ms),
                    fontSize = 19.sp, fontWeight = FontWeight.SemiBold, fontFamily = FontFamily.Monospace,
                    color = when {
                        ms < 30_000 -> Palette.danger
                        active -> Palette.textPrimary
                        else -> Palette.textTertiary
                    },
                    modifier = Modifier.testTag(if (top) "pendule-adversaire" else "pendule-moi"),
                )
            }
        },
    )
}

/** Hors consultation : en revoyant un coup passé, personne n'est « au trait ». */
private fun live(ui: VariantUiState) = ui.review == null

/** « 2/3 » : les échecs déjà donnés, visibles en permanence. */
@Composable
private fun ThreeCheckBadge(given: Int, tint: Color) {
    val description = stringResource(R.string.variant_three_checks_a11y, given)
    Row(
        Modifier
            .clip(CircleShape)
            .background(tint.copy(alpha = 0.16f))
            .padding(horizontal = 8.dp, vertical = 3.dp)
            .semantics { contentDescription = description }
            .testTag("compteur-echecs"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Default.Bolt, null, tint = tint, modifier = Modifier.size(12.dp))
        Spacer(Modifier.width(3.dp))
        Text(
            stringResource(R.string.variant_three_checks_badge, given),
            fontSize = 12.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace,
            color = tint,
        )
    }
}

/** Indice, nulle, abandon — les trois actions que toute partie doit offrir. */
@Composable
private fun VariantControlBar(
    ui: VariantUiState,
    onHint: () -> Unit,
    onDraw: () -> Unit,
    onResign: () -> Unit,
) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        ControlButton(
            Icons.Default.Lightbulb, stringResource(R.string.train_hint),
            enabled = ui.settings.hintsEnabled && !ui.gameOver,
            tint = if (ui.hintWanted) Palette.background else Palette.textPrimary,
            background = if (ui.hintWanted) Palette.accent else Palette.surfaceElevated,
            tag = "indice", onClick = onHint,
        )
        Spacer(Modifier.weight(1f))
        ControlButton(
            text = "½", caption = stringResource(R.string.two_draw_button), label = stringResource(R.string.play_offer_draw),
            tint = Palette.info, enabled = !ui.gameOver && !ui.thinking,
            tag = "nulle", onClick = onDraw,
        )
        Spacer(Modifier.width(10.dp))
        ControlButton(
            Icons.Default.Flag, stringResource(R.string.play_resign),
            tint = Palette.danger, enabled = !ui.gameOver, tag = "abandonner", onClick = onResign,
        )
    }
}

/**
 * Précédent / suivant, et « Reprendre ici » en consultation — pendant de la
 * barre de consultation d'iOS (`PlayControlBar`) sur ses écrans de variantes.
 * Commune aux trois écrans : variantes du moteur, Duck Chess, Coup Volé.
 * Contre l'ordinateur, les flèches vont par coup complet, vers les positions
 * du joueur.
 */
@Composable
internal fun VariantReviewBar(
    /** Coups écartés qu'on peut encore rendre, `null` sans offre d'annulation. */
    undoCount: Int?,
    canPrevious: Boolean,
    canNext: Boolean,
    canResume: Boolean,
    onPrevious: () -> Unit,
    onNext: () -> Unit,
    onResume: () -> Unit,
    onCancelResume: () -> Unit,
) {
GameTimeline {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        ControlButton(
            Icons.AutoMirrored.Filled.KeyboardArrowLeft, stringResource(R.string.previous_move),
            enabled = canPrevious, tag = "precedent", onClick = onPrevious,
        )
        Spacer(Modifier.width(10.dp))
        ControlButton(
            Icons.AutoMirrored.Filled.KeyboardArrowRight, stringResource(R.string.next_move),
            enabled = canNext, tag = "suivant", onClick = onNext,
        )
        if (canResume) {
            Spacer(Modifier.width(10.dp))
            Text(
                stringResource(R.string.play_resume_here),
                fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.background,
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Palette.accent)
                    .clickable(onClick = onResume)
                    .padding(horizontal = 12.dp, vertical = 6.dp)
                    .testTag("reprendre-ici"),
            )
        }
        // Huit secondes pour se raviser : la reprise écarte des coups sans
        // rien demander, mais elle ne les jette pas tout de suite.
        if (undoCount != null) {
            Spacer(Modifier.width(10.dp))
            Text(
                stringResource(R.string.play_resume_undo),
                fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.warning,
                modifier = Modifier
                    .clip(CircleShape)
                    .border(1.dp, Palette.warning.copy(alpha = 0.6f), CircleShape)
                    .clickable(onClick = onCancelResume)
                    .padding(horizontal = 12.dp, vertical = 6.dp)
                    .testTag("annuler-reprise"),
            )
        }
    }
}
}
