package com.chesslab.play

import com.chesslab.ui.GameTimeline
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import com.chesslab.library.PlayerName

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.ChevronLeft
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.automirrored.filled.List
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.foundation.selection.toggleable
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.filled.GraphicEq
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MicOff
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Mic
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.runtime.collectAsState
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel
import chesskit.Piece
import com.chesslab.R
import com.chesslab.analysis.EvalCurve
import com.chesslab.analysis.CurvePoint
import com.chesslab.ui.*
import com.chesslab.ui.QuickSwitchMenu
import com.chesslab.ui.TopBarActions

/**
 * L'écran de jeu. Pendant de `PlayView` (disposition iPhone).
 *
 * La forme vient d'iOS et elle a ses raisons : les lignes joueurs sont
 * COLLÉES au plateau — identité, pièces prises, avantage et pendule sur une
 * seule ligne chacune — et le plateau va de BORD À BORD, car c'est le seul
 * élément dont chaque point de largeur compte. Tout ce qui suit est à hauteur
 * fixe et toujours là : le plateau ne rétrécit donc pas quand la partie
 * avance.
 */
@Composable
fun PlayScreen(
    settings: PlayGameSettings? = null,
    resume: Boolean = false,
    /** La position envoyée par un autre mode : on joue À PARTIR D'ICI. */
    startFen: String? = null,
    onOpenTwoPlayer: (String) -> Unit = {},
    onAnalyze: (String) -> Unit = {},
    onAnalyzeGame: (String) -> Unit = {},
    /** L'analyse de la partie, qui cherche aussitôt les mats manqués. */
    onOpenLab: (String) -> Unit = {},
    /** Revenir à l'accueil depuis le panneau de fin de partie. */
    onHome: () -> Unit = {},
    model: PlayViewModel = viewModel(),
) {
    val ui = model.ui
    var showMoves by remember { mutableStateOf(false) }
    var confirmResign by remember { mutableStateOf(false) }

    // La partie ne se relance PAS en revenant sur l'écran : aller voir
    // l'analyse et revenir détruisait la partie en cours.
    LaunchedEffect(settings, resume, startFen) {
        if (ui.started && settings == null && !resume && startFen == null) return@LaunchedEffect
        when {
            resume -> model.resumeSaved()
            settings != null -> model.start(settings)
            // « Jouer à partir d'ici » : on reprend les DERNIERS réglages —
            // adversaire, niveau, cadence — et on n'impose que la position et
            // la couleur, celle du camp au trait. C'est ce que fait iOS.
            startFen != null -> model.start(
                model.ui.settings.copy(
                    startFen = startFen,
                    colorChoice = if (chesskit.Position.fromFen(startFen)?.sideToMove == Piece.Color.black)
                        PlayerColorChoice.black else PlayerColorChoice.white,
                )
            )
        }
    }

    // La pendule s'arrête quand l'écran s'en va ou que l'app passe derrière.
    // Sans cela, le drapeau tombait pendant qu'on regardait l'analyse.
    val owner = androidx.lifecycle.compose.LocalLifecycleOwner.current
    // Le micro ne reste pas ouvert derrière l'app (pendant de `scenePhase == .background` sur iOS).
    var appInFront by remember { mutableStateOf(true) }
    DisposableEffect(owner) {
        val observer = androidx.lifecycle.LifecycleEventObserver { _, event ->
            when (event) {
                androidx.lifecycle.Lifecycle.Event.ON_PAUSE -> { appInFront = false; model.pauseForBackground() }
                androidx.lifecycle.Lifecycle.Event.ON_RESUME -> { appInFront = true; model.resumeFromBackground() }
                else -> Unit
            }
        }
        owner.lifecycle.addObserver(observer)
        onDispose {
            owner.lifecycle.removeObserver(observer)
            model.pauseForBackground()
        }
    }

    // La position AFFICHÉE, et non celle du plateau : en consultation d'un
    // coup passé, c'est celle-là qu'on emporte ailleurs.
    TopBarActions {
        ExportMenu(
            fen = { model.ui.position.fen },
            pgn = { model.currentPgn() },
            hasGame = model.ui.sanMoves.isNotEmpty(),
        )
        QuickSwitchMenu(
            onOpenTwoPlayer = { onOpenTwoPlayer(model.ui.position.fen) },
            onAnalyze = { onAnalyze(model.ui.position.fen) },
            onOpenLab = { onOpenLab(model.ui.position.fen) },
        )
    }

    Announce(ui.announcement)

    // Le temps que le moteur se prépare, l'écran attend plutôt que de montrer
    // un plateau sur lequel on ne peut rien faire.
    if (!ui.started && !resume && startFen == null) {
        Box(Modifier.fillMaxSize(), Alignment.Center) { CircularProgressIndicator(color = Palette.accent) }
        return
    }

    val opponentColor = ui.userColor.opposite
    // La marge est portée par CHAQUE élément, et non par la colonne : le
    // plateau est le seul qui n'en veut pas — il va de bord à bord, et chaque
    // point de largeur gagné est un point sur les 64 cases. (Compose refuse
    // une marge négative, là où SwiftUI l'accepte.)
    val gutter = Modifier.padding(horizontal = 12.dp)
    // L'écoute du micro (pendant de `startVoiceIfNeeded` / `stopVoice` / `syncVoiceTurn` d'iOS) : elle tourne tant que
    // la partie est en cours, que « Coups à la voix » et l'interrupteur « Micro » sont allumés et que l'app est au
    // premier plan ; coupé, le micro est LIBÉRÉ.
    val voiceContext = LocalContext.current
    val listener = remember { VoiceMoveListener(voiceContext) { model.voiceLanguage } }
    listener.onTranscripts = { model.handleVoice(it) }
    listener.isDecisive = { model.voiceIsDecisive(it) }
    val voiceStatus by listener.status.collectAsState()
    val wantsVoice = ui.started && ui.settings.voiceMoves && ui.voiceMicOn && !ui.gameOver && appInFront
    // L'écran reste allumé tant que le micro écoute (21/11/2026) : un coup dit est un coup comme un autre, et on ne
    // touche plus l'écran pour jouer — la veille couperait l'écoute. Rendu dès que l'écoute s'arrête.
    val voiceView = androidx.compose.ui.platform.LocalView.current
    DisposableEffect(listener, wantsVoice) {
        if (wantsVoice) {
            listener.start()
            voiceView.keepScreenOn = true
        }
        onDispose {
            listener.stop()
            voiceView.keepScreenOn = false
        }
    }
    LaunchedEffect(listener, ui.isVoiceTurn, ui.sanMoves.size, wantsVoice) {
        val mine = ui.isVoiceTurn
        listener.setTurn(mine, if (mine) model.voiceHints else emptyList())
    }

    // Le contenu ne s'écrit QU'UNE FOIS : la disposition seule change entre
    // le portrait (tout empilé, plateau de bord à bord) et le paysage
    // (plateau à gauche, borné par la hauteur, le reste à droite). Empiler en
    // paysage poussait les lignes joueurs, les commandes et l'état hors de
    // l'écran — on voyait un plateau et rien d'autre.
    val banner: @Composable () -> Unit = {
        // Le bandeau thermique n'occupe aucune place tant que l'appareil est
        // froid ; quand il chauffe, il dit POURQUOI le moteur joue moins bien.
        ThermalBadge(gutter)
        if (ui.engineUnavailable) {
            EngineBanner(gutter, ui.retryingEngine, onRetry = { model.retryEngine() })
            Spacer(Modifier.height(6.dp))
        }
    }
    val opponentRow: @Composable () -> Unit = {
        PlayerRow(
            modifier = gutter,
            name = ui.opponent?.let { stringResource(it.nameRes) } ?: stringResource(R.string.play_computer),
            color = opponentColor,
            active = !ui.gameOver && ui.position.sideToMove == opponentColor,
            captured = ui.captured.captures(opponentColor),
            advantage = ui.captured.advantage(opponentColor),
            clockMs = if (opponentColor == Piece.Color.white) ui.whiteClockMs else ui.blackClockMs,
            thinking = ui.thinking,
            tag = "joueur-adverse",
        )
        if (ui.settings.isBlindfold && !ui.gameOver) {
            Spacer(Modifier.height(6.dp))
            BlindBar(gutter, ui, model)
        }
        // Seulement quand le micro a un PROBLÈME à dire : sinon tout tient dans la pastille de MA ligne (iPhone Duo
        // replié, 20/11/2026 : la rangée prenait sa hauteur au plateau, qui rapetissait). Pendant de `voiceBar` (iOS).
        if (ui.settings.voiceMoves && !ui.gameOver && voiceHasProblem(ui, voiceStatus)) {
            Spacer(Modifier.height(6.dp))
            // L'état de l'écoute vient du micro (VoiceMoveListener).
            VoiceBar(gutter, ui, voiceStatus, onMic = model::setVoiceMic)
        }
    }
    val userRow: @Composable () -> Unit = {
        PlayerRow(
            modifier = gutter,
            // Le nom choisi dans les Réglages, sinon « Vous » — voir PlayerName.
            name = PlayerName.you(LocalContext.current),
            color = ui.userColor,
            active = !ui.gameOver && ui.position.sideToMove == ui.userColor,
            captured = ui.captured.captures(ui.userColor),
            advantage = ui.captured.advantage(ui.userColor),
            clockMs = if (ui.userColor == Piece.Color.white) ui.whiteClockMs else ui.blackClockMs,
            tag = "joueur-vous",
            accessory = if (ui.settings.voiceMoves && !ui.gameOver && !voiceHasProblem(ui, voiceStatus)) {
                { VoicePill(ui, voiceStatus, onMic = model::setVoiceMic) }
            } else null,
        )
    }
    // Une victoire contre l'ordinateur : le bon moment, le cas échéant, pour
    // inviter à laisser un avis (voir [com.chesslab.review.ReviewPrompt]).
    val appContext = androidx.compose.ui.platform.LocalContext.current
    var reviewInvite by androidx.compose.runtime.saveable.rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(ui.gameOver && ui.userWon) {
        if (ui.gameOver && ui.userWon) reviewInvite = com.chesslab.review.ReviewPrompt.recordPositiveMoment(appContext)
    }
    // `movesInline` : la liste des coups est-elle déjà à l'écran ? Le bouton
    // « Coups » ne sert alors à rien, et iOS ne le montre pas.
    val actions: @Composable (movesInline: Boolean) -> Unit = { movesInline ->
        if (ui.gameOver) {
            GameOverPanel(
                gutter, ui.outcome ?: ui.status,
                summary = model.opponentSummaryLine(),
                blindLine = if (ui.settings.isBlindfold) model.blindSummaryLine() else null,
                materialCurve = model.materialCurve(),
                onAnalyze = { onAnalyzeGame(model.currentPgn()) },
                onHome = onHome,
            )
            if (reviewInvite) {
                Spacer(Modifier.height(10.dp))
                com.chesslab.review.ReviewInvite(gutter) { reviewInvite = false }
            }
        }
        else ControlBar(
            modifier = gutter,
            ui = ui,
            onPrevious = model::reviewPrevious,
            onNext = model::reviewNext,
            onResumeHere = model::resumeFromReview,
            onAnalyzeHere = { onAnalyze(ui.position.fen) },
            onCancelResume = model::cancelResumeFromReview,
            onHint = { model.toggleHint() },
            onMoves = { showMoves = true },
            showMovesButton = !movesInline,
            onDraw = { model.offerDraw() },
            onResign = { confirmResign = true },
        )
        Spacer(Modifier.height(6.dp))
        Text(
            ui.status, fontSize = 13.sp, color = Palette.textSecondary,
            modifier = gutter.testTag("statut"),
        )
    }
    val board: @Composable () -> Unit = {
        val masked = ui.boardMask != com.chesslab.ui.PieceMask.None
        Box(Modifier.fillMaxWidth()) {
            BoardView(
                position = ui.position,
                orientation = ui.userColor,
                selected = ui.selected,
                // À l'aveugle, jamais de points de coups légaux : ceux d'une tour s'arrêtent devant une pièce cachée.
                legalTargets = if (masked) emptySet() else ui.legalTargets,
                lastMove = ui.lastMove,
                // L'anneau d'échec trahirait un roi caché.
                checkedKing = ui.checkedKing?.takeIf { square ->
                    ui.position.piece(square)?.let { ui.boardMask.display(it) == com.chesslab.ui.PieceDisplay.glyph } ?: true
                },
                // Pas de flèches en CONSULTATION d'un coup passé : elles
                // porteraient sur une position qu'on ne joue pas. Comme iOS.
                arrows = if (ui.isReviewing) emptyList() else ui.hints,
                // En consultation, le plateau est une PHOTO : on n'y joue pas,
                // et le toucher ne ramène pas au direct par surprise.
                // On ne traîne que SES pièces : un glissé sur une pièce
                // adverse jouerait deux coups de la même couleur d'affilée.
                draggableColor = if (!masked || ui.settings.blindfold.canDrag(ui.userColor)) ui.userColor else null,
                enabled = !ui.thinking && !ui.gameOver && !ui.isReviewing,
                pieceMask = ui.boardMask,
                onSquareTap = model::onSquareTap,
            )
            BlindNotice(ui.blindNoticeId, Modifier.align(Alignment.TopCenter))
            VoiceNoticeView(ui.voiceNotice, Modifier.align(Alignment.TopCenter), onDone = model::dismissVoiceNotice)
        }
    }
    val evalBar: @Composable () -> Unit = {
        if (ui.settings.showEvalBar && !ui.settings.isBlindfold) {
            Spacer(Modifier.height(6.dp))
            EvalBar(gutter, ui.evalCp, ui.evalMate)
        }
    }

    BoxWithConstraints(Modifier.fillMaxSize()) {
    // Sur un grand écran, la liste des coups n'a plus à se cacher derrière un
    // bouton : il y a la place de la montrer en continu, et c'est ce que fait
    // l'iPad. Sur téléphone elle reste dans sa feuille — la place y manque.
    val grandEcran = maxWidth >= com.chesslab.ui.Metrics.regularBreakpoint
    // Lus ICI, dans la portée de `BoxWithConstraints` : plus bas, une
    // `Column` les masque derrière son propre récepteur.
    val boxWidth = maxWidth.value
    val boxHeight = maxHeight.value
    val movesFit = movesListFitsBelowBoard(boxWidth, boxHeight)
    if (isLandscape()) {
        // L'échiquier prend son CARRÉ, le panneau prend ce qui reste, borné
        // entre 340 et 420 dp — le partage d'iOS (`PlayView.panelWidth`). Les
        // deux colonnes se partageaient la largeur à parts égales, et la
        // borne de 420 posée DANS la moitié droite y laissait un vide pendant
        // que l'échiquier restait à l'étroit dans la gauche. Voir [BoardLayout].
        val panelWidth = com.chesslab.ui.BoardLayout
            .panelWidth(boxWidth, boxHeight, gap = 8f).dp
        Row(Modifier.fillMaxSize().padding(vertical = 4.dp)) {
            Box(
                Modifier.weight(1f).fillMaxHeight().padding(horizontal = 4.dp),
                Alignment.Center,
            ) { board() }
            Box(Modifier.width(panelWidth).fillMaxHeight(), Alignment.TopCenter) {
            Column(
                Modifier
                    .fillMaxWidth()
                    .fillMaxHeight()
                    .verticalScroll(rememberScrollState()),
            ) {
                banner()
                opponentRow()
                evalBar()
                Spacer(Modifier.height(6.dp))
                userRow()
                Spacer(Modifier.height(8.dp))
                actions(grandEcran)
                if (grandEcran) {
                    Spacer(Modifier.height(16.dp))
                    Column(gutter) {
                        MovesSection(ui.sanMoves, ui.displayedPly, model::reviewTo)
                    }
                }
                Spacer(Modifier.height(20.dp))
            }
            }
        }
    } else Column(Modifier.fillMaxSize().padding(vertical = 4.dp)) {
        banner()
        opponentRow()
        Spacer(Modifier.height(6.dp))
        board()
        evalBar()
        Spacer(Modifier.height(6.dp))
        userRow()
        Spacer(Modifier.height(8.dp))
        actions(grandEcran && movesFit)
        // Tablette en PORTRAIT : le plateau prend la largeur, et il reste de
        // quoi dérouler les coups en dessous — sans feuille, comme iPad.
        // SAUF quand la colonne est courte (fenêtre partagée) : sous le
        // plateau pleine largeur, il ne resterait plus de quoi loger
        // pendules, commandes ET liste. Elle passe alors dans sa feuille, que
        // le bouton « Coups » de la barre ouvre — la règle d'iOS
        // (`PlayView.movesListFitsBelowBoard`).
        if (grandEcran && movesFit) {
            Spacer(Modifier.height(16.dp))
            Column(gutter.verticalScroll(rememberScrollState())) {
                MovesSection(ui.sanMoves, ui.displayedPly, model::reviewTo)
            }
        }
    }

    // Seuls les confettis passent PAR-DESSUS, et seulement pour une victoire :
    // le bilan s'affiche sous le plateau, qui reste visible et consultable.
    if (ui.gameOver && ui.userWon) CelebrationOverlay(Modifier.fillMaxSize())
    }

    if (ui.pendingPromotion != null) {
        PromotionDialog(onPick = model::completePromotion, onCancel = model::cancelPromotion)
    }

    // Le moteur propose nulle : on répond, et l'offre disparaît.
    if (ui.pendingDrawOffer) {
        AlertDialog(
            onDismissRequest = model::declineDrawOffer,
            title = { Text(stringResource(R.string.play_draw_offered), color = Palette.textPrimary) },
            text = { Text(stringResource(R.string.play_draw_offered_body), color = Palette.textSecondary) },
            confirmButton = {
                TextButton(onClick = model::acceptDrawOffer, modifier = Modifier.testTag("nulle-accepter")) {
                    Text(stringResource(R.string.play_accept), color = Palette.accent)
                }
            },
            dismissButton = {
                TextButton(onClick = model::declineDrawOffer) {
                    Text(stringResource(R.string.play_decline), color = Palette.textSecondary)
                }
            },
            containerColor = Palette.surfaceElevated,
        )
    }

    // Le refus, dit une fois : sans cela il se perdait dans la ligne d'état.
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
            is BlunderSeverity.MissedMate -> stringResource(R.string.blunder_missed_mate)
            is BlunderSeverity.AllowsMate -> stringResource(R.string.blunder_allows_mate)
            is BlunderSeverity.Centipawns ->
                stringResource(R.string.blunder_centipawns, minOf(severity.drop, 1_000) / 100)
        }
        AlertDialog(
            onDismissRequest = model::dismissBlunderWarning,
            title = { Text(stringResource(R.string.blunder_title), color = Palette.textPrimary) },
            text = { Text(message, color = Palette.textSecondary, modifier = Modifier.testTag("alerte-gaffe")) },
            confirmButton = {
                TextButton(onClick = model::takebackAfterWarning, modifier = Modifier.testTag("reprendre-le-coup")) {
                    Text(stringResource(R.string.blunder_takeback), color = Palette.accent)
                }
            },
            dismissButton = {
                TextButton(onClick = model::dismissBlunderWarning) {
                    Text(stringResource(R.string.blunder_keep), color = Palette.textSecondary)
                }
            },
            containerColor = Palette.surfaceElevated,
        )
    }

    if (showMoves) {
        MoveListSheet(
            moves = ui.sanMoves, currentPly = ui.displayedPly,
            onPick = { ply -> model.reviewTo(ply); showMoves = false },
            onClose = { showMoves = false },
        )
    }

    if (confirmResign) {
        AlertDialog(
            onDismissRequest = { confirmResign = false },
            title = { Text(stringResource(R.string.play_resign)) },
            text = { Text(stringResource(R.string.play_resign_confirm)) },
            confirmButton = {
                TextButton(onClick = { confirmResign = false; model.resign() }, modifier = Modifier.testTag("abandonner-oui")) {
                    Text(stringResource(R.string.play_resign), color = Palette.danger)
                }
            },
            dismissButton = {
                TextButton(onClick = { confirmResign = false }) { Text(stringResource(R.string.cancel)) }
            },
            containerColor = Palette.surface,
        )
    }
}

/**
 * Une ligne joueur : la pastille de couleur, le nom, les pièces prises,
 * l'avantage, et la pendule. Elle s'allume quand c'est à ce camp de jouer.
 */
@Composable
private fun PlayerRow(
    modifier: Modifier = Modifier,
    name: String,
    color: Piece.Color,
    active: Boolean,
    captured: List<Piece.Kind>,
    advantage: Int,
    clockMs: Long?,
    tag: String,
    thinking: Boolean = false,
    /** À droite, avant la pendule : la pastille du micro sur MA ligne (coups à la voix, 20/11/2026). */
    accessory: (@Composable () -> Unit)? = null,
) {
    Row(
        modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(10.dp))
            .background(if (active) Palette.surfaceElevated else Color.Transparent)
            .border(
                1.dp,
                if (active) Palette.accent.copy(alpha = 0.40f) else Color.Transparent,
                RoundedCornerShape(10.dp),
            )
            .padding(horizontal = 12.dp, vertical = 6.dp)
            .testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier
                .size(9.dp)
                .clip(CircleShape)
                .background(if (color == Piece.Color.white) Color.White else Color.Black)
                .border(1.dp, Palette.stroke, CircleShape)
        )
        Spacer(Modifier.width(7.dp))
        Text(
            name, fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            color = if (active) Palette.textPrimary else Palette.textSecondary,
        )
        if (thinking) {
            Spacer(Modifier.width(7.dp))
            CircularProgressIndicator(Modifier.size(13.dp), strokeWidth = 2.dp, color = Palette.warning)
        }
        Spacer(Modifier.width(8.dp))
        CapturedTray(captured, color.opposite, advantage)
        Spacer(Modifier.weight(1f))
        if (accessory != null) {
            accessory()
            if (clockMs != null) Spacer(Modifier.width(8.dp))
        }

        if (clockMs != null) {
            Text(
                GameClock.format(clockMs), fontSize = 19.sp, fontWeight = FontWeight.SemiBold,
                color = if (active) Palette.textPrimary else Palette.textTertiary,
                modifier = Modifier.testTag("$tag-pendule"),
            )
        }
    }
}

/**
 * La rangée de contrôle : à gauche la navigation dans la partie, à droite les
 * actions. Les boutons gardent leurs 46 dp — la cible tactile minimale — et
 * ce sont les ÉCARTS qui cèdent quand la place manque.
 */
@Composable
private fun ControlBar(
    modifier: Modifier = Modifier,
    ui: PlayUiState,
    onPrevious: () -> Unit,
    onNext: () -> Unit,
    onResumeHere: () -> Unit,
    /** Consultation AVEC pendule : la porte vers l'Analyse, à la place de « Reprendre ici ». */
    onAnalyzeHere: () -> Unit = {},
    onCancelResume: () -> Unit,
    onHint: () -> Unit,
    onMoves: () -> Unit,
    /** Faux quand la liste des coups est déjà affichée à côté ou dessous. */
    showMovesButton: Boolean = true,
    onDraw: () -> Unit,
    onResign: () -> Unit,
) {
GameTimeline {
    Row(modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        ControlButton(Icons.AutoMirrored.Filled.KeyboardArrowLeft, stringResource(R.string.previous_move),
            enabled = ui.canReviewPrevious, tag = "precedent", onClick = onPrevious)
        Spacer(Modifier.width(10.dp))
        ControlButton(Icons.AutoMirrored.Filled.KeyboardArrowRight, stringResource(R.string.next_move),
            enabled = ui.canReviewNext, tag = "suivant", onClick = onNext)

        // « Reprendre ici » ne s'offre que si la reprise est POSSIBLE : avec
        // une pendule, on ne rend pas du temps écoulé.
        if (ui.canResumeFromReview) {
            Spacer(Modifier.width(10.dp))
            Text(
                stringResource(R.string.play_resume_here),
                fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.background,
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Palette.accent)
                    .clickable(onClick = onResumeHere)
                    .padding(horizontal = 12.dp, vertical = 6.dp)
                    .testTag("reprendre-ici"),
            )
        }
        // Pendule : pas de reprise possible, mais une porte vers l'Analyse à la
        // MÊME place, en texte court comme « Reprendre ici » (retour d'un
        // utilisateur, 28/10/2026 : le bouton disparaissait sans un mot).
        if (ui.isReviewing && !ui.canResumeFromReview && ui.settings.timeControl.hasClock) {
            Spacer(Modifier.width(10.dp))
            Text(
                stringResource(R.string.play_analyze_here),
                fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.violet,
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Palette.violet.copy(alpha = 0.14f))
                    .border(1.dp, Palette.violet.copy(alpha = 0.4f), CircleShape)
                    .clickable(onClick = onAnalyzeHere)
                    .padding(horizontal = 12.dp, vertical = 6.dp)
                    .testTag("analyser-ici"),
            )
        }
        // Huit secondes pour se raviser : la reprise écarte des coups sans
        // rien demander, mais elle ne les jette pas tout de suite.
        ui.resumeUndo?.let { undo ->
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

        Spacer(Modifier.weight(1f))
        // Pas de bouton « Annuler » : comme sur iOS (qui fait foi, décision du 28/10/2026),
        // revenir sur un coup passe par ← puis « Reprendre ici ».
        // L'indice est un ÉTAT : allumé, il suit la partie et se repose après
        // chaque coup. Le bouton le dit par son fond, pas seulement sa teinte.
        // À l'aveugle, l'indice n'existe pas : le bouton disparaît plutôt que de rester grisé. Comme iOS.
        if (!ui.settings.isBlindfold) {
            ControlButton(Icons.Default.Lightbulb, stringResource(R.string.train_hint),
                enabled = ui.settings.hintsEnabled && !ui.gameOver,
                tint = if (ui.hintsWanted) Palette.background else Palette.textPrimary,
                background = if (ui.hintsWanted) Palette.accent else Palette.surfaceElevated,
                tag = "indice", onClick = onHint)
        }
        if (!ui.isReviewing && showMovesButton) {
            Spacer(Modifier.width(10.dp))
            ControlButton(Icons.AutoMirrored.Filled.List, stringResource(R.string.play_moves),
                tag = "coups-joues", onClick = onMoves)
        }
        Spacer(Modifier.width(10.dp))
        ControlButton(text = "½", caption = stringResource(R.string.two_draw_button), label = stringResource(R.string.play_offer_draw),
            tint = Palette.info, enabled = !ui.gameOver && !ui.thinking, tag = "nulle", onClick = onDraw)
        Spacer(Modifier.width(10.dp))
        ControlButton(Icons.Default.Flag, stringResource(R.string.play_resign),
            tint = Palette.danger, enabled = !ui.gameOver, tag = "abandonner", onClick = onResign)
    }
}
}


/** Le panneau de fin : le mot de la fin, et de quoi recommencer. */
@Composable
private fun GameOverPanel(
    modifier: Modifier,
    message: String,
    summary: String,
    /** À l'aveugle : « À l'aveugle · Tout caché · 2 coups d'œil ». */
    blindLine: String? = null,
    materialCurve: List<CurvePoint>,
    onAnalyze: () -> Unit,
    onHome: () -> Unit,
) {
    Column(
        modifier
            .fillMaxWidth()
            .clip(ControlShape)
            .background(Palette.surfaceElevated)
            .subtleBorder(ControlShape)
            .padding(14.dp)
            .testTag("fin-de-partie"),
    ) {
        Text(message, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
        blindLine?.let {
            Text(
                it, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.teal,
                modifier = Modifier.padding(top = 2.dp).testTag("bilan-aveugle"),
            )
        }
        // Contre qui, à quel niveau, et ce que le filet a corrigé : la partie
        // ne se juge pas sans savoir qui la jouait en face.
        Text(
            summary, fontSize = 11.sp, color = Palette.textTertiary,
            modifier = Modifier.padding(top = 2.dp).testTag("resume-adversaire"),
        )
        Spacer(Modifier.height(10.dp))
        // C8 : le matériel au fil de la partie, sans moteur (celui-ci reste tenu par l'écran de jeu).
        if (materialCurve.size >= 4) {
            Column(Modifier.testTag("courbe-materiel")) {
                Text(stringResource(R.string.play_material_curve), fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
                EvalCurve(materialCurve, currentPly = null, onSelect = {})
            }
            Spacer(Modifier.height(10.dp))
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
        Text(
            stringResource(R.string.play_home),
            fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary,
            modifier = Modifier
                .clip(CircleShape)
                .border(1.dp, Palette.stroke, CircleShape)
                .clickable(onClick = onHome)
                .padding(horizontal = 14.dp, vertical = 8.dp)
                .testTag("accueil"),
        )
        Spacer(Modifier.weight(1f))
        // « Analyser » mène la partie qu'on vient de jouer vers son bilan :
        // c'est le moment où on veut savoir ce qui s'est passé.
        Text(
            stringResource(R.string.route_analysis),
            fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.teal,
            modifier = Modifier
                .clip(CircleShape)
                .border(1.dp, Palette.teal.copy(alpha = 0.5f), CircleShape)
                .clickable(onClick = onAnalyze)
                .padding(horizontal = 14.dp, vertical = 8.dp)
                .testTag("analyser-la-partie"),
        )
        }
        // Une phrase permanente plutôt qu'une infobulle : c'est le moment où l'on a une partie à analyser,
        // et on ne sait pas qu'« Analyser » fabrique aussi des puzzles de ses erreurs.
        Row(
            Modifier
                .padding(top = 10.dp)
                .fillMaxWidth()
                .clip(RoundedCornerShape(10.dp))
                .background(Palette.violet.copy(alpha = 0.12f))
                .border(1.dp, Palette.violet.copy(alpha = 0.3f), RoundedCornerShape(10.dp))
                .padding(horizontal = 12.dp, vertical = 9.dp)
                .testTag("indice-analyser-puzzles"),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Default.Extension, null, tint = Palette.violet, modifier = Modifier.size(14.dp))
            Spacer(Modifier.width(8.dp))
            Text(stringResource(R.string.play_analyze_hint), fontSize = 12.sp, fontWeight = FontWeight.Medium, color = Palette.violet)
        }
    }
}

/**
 * « L'ordinateur n'a pas démarré : il ne jouera pas. » — et un bouton pour
 * retenter. Dans le FLUX et non en superposition : posée par-dessus, elle
 * recouvrait la 8e rangée.
 */
@Composable
private fun EngineBanner(modifier: Modifier, retrying: Boolean, onRetry: () -> Unit) {
    Row(
        modifier
            .fillMaxWidth()
            .clip(ControlShape)
            .background(Palette.danger.copy(alpha = 0.14f))
            .padding(horizontal = 12.dp, vertical = 8.dp)
            .testTag("moteur-absent"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            stringResource(R.string.play_engine_down),
            fontSize = 12.sp, color = Palette.danger, modifier = Modifier.weight(1f),
        )
        if (retrying) {
            CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp, color = Palette.danger)
        } else {
            Text(
                stringResource(R.string.play_engine_retry),
                fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.danger,
                modifier = Modifier
                    .clip(CircleShape)
                    .border(1.dp, Palette.danger.copy(alpha = 0.6f), CircleShape)
                    .clickable(onClick = onRetry)
                    .padding(horizontal = 12.dp, vertical = 5.dp)
                    .testTag("moteur-reessayer"),
            )
        }
    }
}


/** La liste des coups, en feuille : deux colonnes par numéro. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun MoveListSheet(
    moves: List<String>,
    currentPly: Int,
    onPick: (Int) -> Unit,
    onClose: () -> Unit,
) {
    ModalBottomSheet(onDismissRequest = onClose, containerColor = Palette.surface) {
        Column(Modifier.padding(horizontal = 20.dp).padding(bottom = 28.dp)) {
            MovesSection(moves, currentPly, onPick, maxHeight = 420.dp)
        }
    }
}

/**
 * Les coups joués, en deux colonnes. Pendant de `movesSection` (`PlayView`).
 *
 * Elle vivait DANS la feuille modale, et n'existait donc que sur téléphone,
 * derrière un bouton. Sur une tablette il y a la place de la montrer en
 * continu — c'est ce que fait iPad — et la colonne de droite, qui était vide
 * aux trois quarts, a enfin quelque chose à dire.
 */
@Composable
fun MovesSection(
    moves: List<String>,
    currentPly: Int,
    onPick: (Int) -> Unit,
    maxHeight: Dp = Dp.Unspecified,
) {
    Text(stringResource(R.string.play_moves), fontSize = 16.sp,
        fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
    Spacer(Modifier.height(12.dp))
    if (moves.isEmpty()) {
        Text(stringResource(R.string.no_moves_played), fontSize = 13.sp, color = Palette.textSecondary)
        return
    }
    val defilement = if (maxHeight == Dp.Unspecified) Modifier
    else Modifier.heightIn(max = maxHeight).verticalScroll(rememberScrollState())
    Column(defilement) {
        moves.chunked(2).forEachIndexed { index, pair ->
            Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
                Text("${index + 1}.", fontSize = 13.sp, color = Palette.textTertiary,
                    modifier = Modifier.width(34.dp))
                pair.forEachIndexed { half, san ->
                    val ply = index * 2 + half + 1
                    Text(
                        sanText(san), fontSize = 14.sp,
                        fontWeight = if (ply == currentPly) FontWeight.Bold else FontWeight.Normal,
                        color = if (ply == currentPly) Palette.accent else Palette.textPrimary,
                        modifier = Modifier
                            .weight(1f)
                            .clickable { onPick(ply) }
                            .testTag("coup-${ply - 1}"),
                    )
                }
                if (pair.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
}

@Composable
fun PromotionDialog(
    onPick: (Piece.Kind) -> Unit,
    onCancel: () -> Unit = {},
    /**
     * Retourné à 180°. Sert au mode « autour d'une table » : si c'est le
     * joueur d'en face qui promeut, le sélecteur doit se lire depuis SON
     * côté.
     */
    rotated: Boolean = false,
) {
    val turn = if (rotated) Modifier.rotate(180f) else Modifier
    AlertDialog(
        // Toucher à côté ANNULE le coup. Promouvoir en dame par défaut, c'est
        // jouer à la place de quelqu'un qui n'a pas encore choisi.
        onDismissRequest = onCancel,
        modifier = turn,
        title = { Text(stringResource(R.string.theme_promotion)) },
        text = { Text(stringResource(R.string.promote_to)) },
        confirmButton = {
            Row {
                listOf(
                    Piece.Kind.queen to R.string.piece_queen,
                    Piece.Kind.rook to R.string.piece_rook,
                    Piece.Kind.bishop to R.string.piece_bishop,
                    Piece.Kind.knight to R.string.piece_knight,
                ).forEach { (kind, label) ->
                    TextButton(onClick = { onPick(kind) }) { Text(stringResource(label)) }
                }
            }
        },
        containerColor = Palette.surface,
    )
}

/**
 * Reste-t-il, sous un plateau pleine largeur, de quoi loger la liste des
 * coups en plus des pendules, de l'évaluation et des commandes ? Le plateau
 * est carré : posé sur la largeur, il en consomme autant en hauteur. Ce qui
 * reste doit valoir au moins 330 dp. Pendant de `PlayView.movesListFitsBelowBoard`.
 */
internal fun movesListFitsBelowBoard(width: Float, height: Float): Boolean = height - width >= 330f


// MARK: À l'aveugle (17/11/2026) — pendant de `blindBar`, `peekButton` et `blindNoticeView` (PlayView.swift)

/**
 * Au-dessus du plateau : le dernier coup de l'adversaire EN GROS (c'est lui qui permet de suivre la partie),
 * et « Coup d'œil » — on le maintient, chaque appui compte.
 */
@Composable
private fun BlindBar(modifier: Modifier, ui: PlayUiState, model: PlayViewModel) {
    val settings by com.chesslab.settings.SettingsStore.state.collectAsState()
    val name = ui.opponent?.let { stringResource(it.nameRes) } ?: stringResource(R.string.play_computer)
    val text = ui.lastOpponentSan?.let { "$name : ${com.chesslab.ui.SanFormatter.display(it, settings.pieceNotation)}" }
        ?: if (ui.position.sideToMove == ui.userColor) stringResource(R.string.your_turn_blind)
        else stringResource(R.string.blind_thinking, name)
    Row(
        modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(Palette.surfaceElevated)
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary, maxLines = 1,
            modifier = Modifier.weight(1f).testTag("aveugle-dernier-coup"),
        )
        Spacer(Modifier.width(8.dp))
        PeekButton(ui, model)
    }
}

/** Maintenir pour voir : impossible d'oublier de refermer (décision du 17/11/2026). */
@Composable
private fun PeekButton(ui: PlayUiState, model: PlayViewModel) {
    val label = stringResource(R.string.blind_peek)
    val shape = CircleShape
    Row(
        Modifier
            .clip(shape)
            .background(if (ui.isPeeking) Palette.teal else Palette.teal.copy(alpha = 0.12f))
            .border(1.dp, Palette.teal.copy(alpha = 0.4f), shape)
            .pointerInput(Unit) {
                detectTapGestures(onPress = {
                    model.beginPeek()
                    tryAwaitRelease()
                    model.endPeek()
                })
            }
            .semantics(mergeDescendants = true) {
                contentDescription = label
                stateDescription = "${ui.peekCount}"
            }
            .padding(horizontal = 12.dp, vertical = 8.dp)
            .testTag("coup-d-oeil"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        val tint = if (ui.isPeeking) Palette.background else Palette.teal
        Icon(if (ui.isPeeking) Icons.Default.Visibility else Icons.Outlined.Visibility, null, tint = tint, modifier = Modifier.size(18.dp))
        Text(label, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tint)
        if (ui.peekCount > 0) {
            Text(
                "${ui.peekCount}", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tint,
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Palette.teal.copy(alpha = 0.25f))
                    .padding(horizontal = 6.dp, vertical = 1.dp)
                    .testTag("coup-d-oeil-compte"),
            )
        }
    }
}

/** Ce que fait le micro, vu de la barre au-dessus du plateau. Pendant de `VoiceMoveListener.Status` (iOS). */
enum class VoiceListenStatus { starting, listening, recognizing, waiting, denied, unavailable }

/** Le micro a-t-il un problème à dire (non autorisé, indisponible) ? Pendant de `voiceHasProblem` (iOS). */
private fun voiceHasProblem(ui: PlayUiState, status: VoiceListenStatus): Boolean =
    ui.voiceMicOn && (status == VoiceListenStatus.denied || status == VoiceListenStatus.unavailable)

/**
 * Sur MA ligne, sous le plateau : ce que fait le micro, d'un symbole (et « Dites votre coup » quand il écoute) ; la
 * toucher coupe ou rallume le micro — le plateau joue dans tous les cas. Pendant de `voicePill` (iOS).
 */
@Composable
private fun VoicePill(ui: PlayUiState, status: VoiceListenStatus, onMic: (Boolean) -> Unit) {
    val micOn = ui.voiceMicOn
    val listening = micOn && status == VoiceListenStatus.listening
    val icon = when {
        !micOn -> Icons.Default.MicOff
        status == VoiceListenStatus.listening -> Icons.Default.Mic
        status == VoiceListenStatus.recognizing -> Icons.Default.GraphicEq
        else -> Icons.Outlined.Mic
    }
    val tint = when {
        micOn && (status == VoiceListenStatus.listening || status == VoiceListenStatus.recognizing) -> Palette.accent
        else -> Palette.textSecondary
    }
    val state = stringResource(
        if (!micOn) R.string.voice_mic_off else when (status) {
            VoiceListenStatus.starting -> R.string.voice_status_starting
            VoiceListenStatus.listening -> R.string.voice_status_listening
            VoiceListenStatus.recognizing -> R.string.voice_status_recognizing
            VoiceListenStatus.waiting -> R.string.voice_status_waiting
            VoiceListenStatus.denied -> R.string.voice_status_denied
            VoiceListenStatus.unavailable -> R.string.voice_status_unavailable
        },
    )
    val label = stringResource(R.string.voice_mic)
    Row(
        Modifier
            .clip(CircleShape)
            .background(if (listening) Palette.accent.copy(alpha = 0.15f) else Palette.surface)
            .border(1.dp, if (listening) Palette.accent.copy(alpha = 0.45f) else Palette.stroke, CircleShape)
            .toggleable(value = micOn, role = Role.Switch, onValueChange = onMic)
            .semantics {
                contentDescription = label
                stateDescription = state
            }
            .padding(horizontal = 9.dp, vertical = 4.dp)
            .testTag("voix-micro"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Icon(icon, null, tint = tint, modifier = Modifier.size(16.dp))
        if (listening) {
            Text(
                stringResource(R.string.voice_status_listening), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                color = tint, maxLines = 1, softWrap = false,
            )
        }
    }
}

/**
 * Au-dessus du plateau, SEULEMENT quand le micro a un problème à dire (voir [voiceHasProblem]) : le message en
 * entier, et l'interrupteur « Micro ». Pendant de `voiceBar` (iOS).
 */
@Composable
private fun VoiceBar(modifier: Modifier, ui: PlayUiState, status: VoiceListenStatus, onMic: (Boolean) -> Unit) {
    val micOn = ui.voiceMicOn
    val icon = when {
        !micOn -> Icons.Default.MicOff
        status == VoiceListenStatus.listening -> Icons.Default.Mic
        status == VoiceListenStatus.recognizing -> Icons.Default.GraphicEq
        status == VoiceListenStatus.denied || status == VoiceListenStatus.unavailable -> Icons.Default.MicOff
        else -> Icons.Outlined.Mic
    }
    val tint = when {
        !micOn -> Palette.textSecondary
        status == VoiceListenStatus.listening || status == VoiceListenStatus.recognizing -> Palette.accent
        status == VoiceListenStatus.denied || status == VoiceListenStatus.unavailable -> Palette.warning
        else -> Palette.textSecondary
    }
    val text = stringResource(
        if (!micOn) R.string.voice_mic_off else when (status) {
            VoiceListenStatus.starting -> R.string.voice_status_starting
            VoiceListenStatus.listening -> R.string.voice_status_listening
            VoiceListenStatus.recognizing -> R.string.voice_status_recognizing
            VoiceListenStatus.waiting -> R.string.voice_status_waiting
            VoiceListenStatus.denied -> R.string.voice_status_denied
            VoiceListenStatus.unavailable -> R.string.voice_status_unavailable
        },
    )
    Row(
        modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(Palette.surfaceElevated)
            .padding(horizontal = 12.dp, vertical = 4.dp)
            .testTag("voix-barre"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Icon(icon, null, tint = tint, modifier = Modifier.size(22.dp))
        Text(
            text, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 2,
            modifier = Modifier.weight(1f).testTag("voix-etat"),
        )
        if (!micOn || (status != VoiceListenStatus.denied && status != VoiceListenStatus.unavailable)) {
            Text(stringResource(R.string.voice_mic), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
            Switch(
                checked = micOn, onCheckedChange = onMic,
                colors = SwitchDefaults.colors(checkedTrackColor = Palette.accent),
                modifier = Modifier.testTag("voix-micro"),
            )
        }
    }
}

/** Le coup joué à la voix (retour À L'ÉCRAN, décision du 19/11/2026), ou ce qui n'a pas marché, en haut du plateau. */
@Composable
private fun VoiceNoticeView(notice: VoiceNotice?, modifier: Modifier, onDone: (Int) -> Unit) {
    if (notice == null) return
    LaunchedEffect(notice.id) {
        kotlinx.coroutines.delay(if (notice.isError) 2200 else 2500)
        onDone(notice.id)
    }
    Row(
        modifier
            .padding(top = 10.dp)
            .clip(CircleShape)
            .background(if (notice.isError) Palette.danger.copy(alpha = 0.92f) else Palette.accent.copy(alpha = 0.95f))
            .padding(horizontal = 16.dp, vertical = 8.dp)
            .testTag("voix-message"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        val color = if (notice.isError) Color.White else Palette.background
        Icon(if (notice.isError) Icons.Outlined.ErrorOutline else Icons.Default.Mic, null, tint = color, modifier = Modifier.size(20.dp))
        Text(
            notice.text, color = color,
            fontSize = if (notice.isError) 14.sp else 20.sp,
            fontWeight = if (notice.isError) FontWeight.SemiBold else FontWeight.Bold,
        )
    }
}

/** « Coup impossible », un instant, en haut du plateau. */
@Composable
private fun BlindNotice(id: Int, modifier: Modifier) {
    var shown by remember { mutableStateOf(0) }
    LaunchedEffect(id) {
        if (id == 0) return@LaunchedEffect
        shown = id
        kotlinx.coroutines.delay(1400)
        shown = 0
    }
    if (shown != 0) {
        Text(
            stringResource(R.string.blind_illegal), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            color = Color.White,
            modifier = modifier
                .padding(top = 10.dp)
                .clip(CircleShape)
                .background(Palette.danger.copy(alpha = 0.9f))
                .padding(horizontal = 14.dp, vertical = 7.dp)
                .testTag("coup-impossible"),
        )
    }
}
