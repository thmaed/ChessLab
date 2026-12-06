package com.chesslab.ui

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.border
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.foundation.layout.offset
import androidx.compose.animation.core.Animatable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.unit.IntOffset
import kotlin.math.roundToInt
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.sp
import chesskit.Piece
import chesskit.Position
import chesskit.Square
import com.chesslab.R
import com.chesslab.settings.SettingsStore
import androidx.compose.ui.res.stringResource

/**
 * L'échiquier. Pendant de `BoardView.swift`.
 *
 * Huit rangées de huit cases : à 64 cellules, la simplicité d'un `Column` de
 * `Row` vaut mieux qu'un `Canvas` à calculer soi-même, et l'adaptation à la
 * taille de l'écran vient gratuitement.
 */
@Composable
fun BoardView(
    position: Position,
    /** `null` = celui des réglages. */
    theme: BoardTheme? = null,
    /** `null` = celui des réglages. */
    pieceSet: String? = null,
    orientation: Piece.Color = Piece.Color.white,
    selected: Square? = null,
    legalTargets: Set<Square> = emptySet(),
    lastMove: Pair<Square, Square>? = null,
    checkedKing: Square? = null,
    /**
     * Le coup soufflé, montré comme une FLÈCHE et non comme deux cases
     * teintées. Teinter les cases disait « regarde ici » deux fois sans jamais
     * dire dans quel sens — on ne savait pas laquelle était le départ. C'est
     * aussi ce que fait iOS depuis toujours (`HintMove` de nature `.best`),
     * et les deux apps montrent désormais la même chose.
     */
    hint: Pair<Square, Square>? = null,
    /**
     * Les flèches posées sur le plateau : un coup candidat chacune, teintée
     * comme sa pastille dans la liste. C'est ce qui rend un lecteur
     * d'ouvertures lisible d'un coup d'œil — on VOIT les suites au lieu de les
     * lire.
     */
    arrows: List<BoardArrow> = emptyList(),
    /**
     * Les cases à MARQUER : celles dont la lecture du scanner est douteuse.
     * Un surlignage d'avertissement, pour qu'on les regarde avant de
     * continuer — jamais une correction silencieuse.
     */
    marked: Set<Square> = emptySet(),
    /**
     * Les cases MURÉES des Barricades. Elles ne portent pas de pièce aux yeux
     * de `chesskit` — le mur en est une pour le moteur seul —, donc elles se
     * dessinent ici, à part, comme un bloc plein qu'aucune pièce ne traverse.
     */
    walls: Set<Square> = emptySet(),
    /**
     * La case du CANARD (Duck Chess). Il n'est pas une pièce — il n'appartient
     * à personne et ne se capture pas —, donc il ne figure ni dans la position
     * ni dans la FEN : il se dessine ici, et vit dans le modèle.
     */
    duck: Square? = null,
    /**
     * La PASTILLE de qualité posée sur la case d'arrivée du dernier coup :
     * « !! », « ?? », « ✕ »… C'est le verdict là où il s'est joué, plutôt
     * qu'une ligne de texte à côté du plateau — on regarde la case, on lit le
     * jugement. Pendant du `qualityBadge` de `ChessBoardView.swift`.
     */
    qualityBadge: Pair<Square, com.chesslab.analysis.MoveQuality>? = null,
    /**
     * Toutes les pièces retournées à 180°. Sert au mode « autour d'une
     * table » des parties à deux : l'appareil est posé à plat entre les
     * joueurs, et les pièces se lisent à l'endroit pour celui qui a le trait,
     * quel que soit son côté de la table.
     */
    piecesRotated: Boolean = false,
    /**
     * Le camp qu'on peut SAISIR au doigt. `null` = **aucun glisser-déposer** :
     * c'est le défaut, et il est délibéré.
     *
     * Sur un plateau qui JOUE, un glissé est un coup. Sur un plateau qui
     * COMPOSE — l'éditeur de position, l'éditeur de répertoire —, toucher une
     * case y pose ou y efface une pièce : un glissé y ferait deux gestes
     * d'un coup, au départ ET à l'arrivée. Chaque écran doit donc dire
     * explicitement quel camp se traîne.
     */
    draggableColor: Piece.Color? = null,
    enabled: Boolean = true,
    /**
     * Partie À L'AVEUGLE (17/11/2026) : quelles pièces se dessinent — voir [PieceMask]. Partout où une
     * pièce peut apparaître (glissement, libellé d'accessibilité), le masque s'applique. Pendant du
     * `pieceMask` de `ChessBoardView.swift`.
     */
    pieceMask: PieceMask = PieceMask.None,
    /** Les lettres et chiffres des bords. Coupés pour Visualisation (18/11/2026) : trouver la case EST l'exercice. */
    showCoordinates: Boolean = true,
    onSquareTap: (Square) -> Unit = {},
) {
    // Le thème et le jeu de pièces viennent des réglages : aucun écran n'a à
    // les transmettre, et changer de thème se voit partout d'un coup.
    val settings by SettingsStore.state.collectAsState()
    val boardTheme = theme
        ?: BoardTheme.all.firstOrNull { it.id == settings.boardThemeId }
        ?: BoardTheme.classic
    val pieces = pieceSet ?: settings.pieceSetId

    // rangée 8 en haut quand on joue les blancs, 1 en haut sinon
    val ranks = if (orientation == Piece.Color.white) (8 downTo 1) else (1..8)
    val files = if (orientation == Piece.Color.white) (1..8) else (8 downTo 1)

    // Le plateau prend le CARRÉ le plus grand qui tienne à la fois dans la
    // largeur offerte ET dans la hauteur de l'écran.
    //
    // `fillMaxWidth().aspectRatio(1f)` ne regardait que la largeur : en
    // paysage, le plateau faisait plus du double de la hauteur de l'écran et
    // on n'en voyait qu'une rangée. La contrainte de hauteur ne peut pas
    // venir du parent — tous ces écrans défilent, donc leur hauteur est
    // infinie — elle vient donc de l'écran lui-même, dont on garde un cinquième
    // pour l'entête et le panneau. Quand le parent BORNE bien la hauteur (le
    // côte-à-côte de [BoardScaffold] en paysage), c'est sa borne qui prime.
    val screenHeight = LocalConfiguration.current.screenHeightDp.dp
    BoxWithConstraints(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
        val side = minOf(maxWidth, maxHeight, screenHeight * 0.80f)
        // Les cases, puis les flèches PAR-DESSUS. L'overlay doit être un frère
        // de la colonne, pas son enfant : posé dedans, il devenait une rangée
        // de plus et écrasait les huit autres, dont la hauteur est pondérée.
        // Le glisser-déposer. Il se branche sur le PLATEAU et non sur chaque
        // case : un geste part d'une case et finit sur une autre, et seul le
        // plateau connaît les deux dans le même repère.
        //
        // Il réutilise `onSquareTap` — poser le doigt sélectionne, le lever
        // joue — plutôt qu'un second chemin parallèle : toutes les règles
        // particulières (le canard, le coup volé, la promotion) restent ainsi
        // au même endroit, et un mode qui les respecte au toucher les respecte
        // au glissé.
        // La pièce SAISIE — d'où elle vient et laquelle — change une fois par
        // geste ; sa POSITION, elle, change à chaque doigt qui bouge. Les
        // deux sont séparées à dessein : la position n'est lue que dans la
        // phase de disposition (`offset { … }`), jamais pendant la
        // composition. Lue en composition, elle recomposait les 64 cases à
        // chaque image — et tout ce qui tournait en même temps (le moteur,
        // une suite de tests) s'en ressentait.
        var drag by remember { mutableStateOf<DragState?>(null) }
        val dragOffset = remember { mutableStateOf(Offset.Zero) }
        val cellPx = with(LocalDensity.current) { side.toPx() } / 8f
        val cellDp = side / 8

        // Le GLISSEMENT du dernier coup. Une pièce qui se téléporte d'une
        // case à l'autre se suit mal : on ne voit pas d'où elle vient, et
        // c'est justement ce qu'on cherche quand l'adversaire joue.
        //
        // « Réduire les animations » du système la supprime : la pièce est
        // alors POSÉE sur sa case d'arrivée, sans glisser.
        val reduceMotion = rememberReduceMotion()
        var slide by remember { mutableStateOf<Pair<Square, Square>?>(null) }
        val slideProgress = remember { Animatable(0f) }
        // Vrai juste après un glisser-déposer : la pièce a DÉJÀ suivi le
        // doigt jusqu'à sa case, la rejouer depuis le départ la ferait
        // revenir en arrière.
        var suppressSlide by remember { mutableStateOf(false) }
        LaunchedEffect(lastMove) {
            val move = lastMove
            if (move == null || reduceMotion || suppressSlide) {
                suppressSlide = false
                slide = null
                return@LaunchedEffect
            }
            slide = move
            slideProgress.snapTo(0f)
            slideProgress.animateTo(
                1f,
                androidx.compose.animation.core.spring(dampingRatio = 0.78f, stiffness = 500f),
            )
            slide = null
        }

        /** Le centre d'une case, en pixels, dans le repère du plateau. */
        fun centerOf(square: Square): Offset {
            val file = square.file.number - 1
            val rank = square.rank.value - 1
            val column = if (orientation == Piece.Color.white) file else 7 - file
            val row = if (orientation == Piece.Color.white) 7 - rank else rank
            return Offset((column + 0.5f) * cellPx, (row + 0.5f) * cellPx)
        }
        fun squareAt(offset: Offset): Square? {
            val column = (offset.x / cellPx).toInt()
            val row = (offset.y / cellPx).toInt()
            if (column !in 0..7 || row !in 0..7) return null
            val file = if (orientation == Piece.Color.white) column + 1 else 8 - column
            val rank = if (orientation == Piece.Color.white) 8 - row else row + 1
            return Square(Square.File(file), Square.Rank(rank))
        }

        // Le plateau ne se retourne JAMAIS avec le sens de lecture (arabe) : a1 reste en bas à gauche, et les pièces,
        // posées à la main (`offset`), doivent rester sur les cases que dessinent les Row.
        androidx.compose.runtime.CompositionLocalProvider(
            androidx.compose.ui.platform.LocalLayoutDirection provides androidx.compose.ui.unit.LayoutDirection.Ltr,
        ) {
        Box(
            Modifier
                .size(side)
                .pointerInput(orientation, enabled, draggableColor, position) {
                    detectDragGestures(
                        onDragStart = { offset ->
                            if (!enabled || draggableColor == null) return@detectDragGestures
                            val square = squareAt(offset) ?: return@detectDragGestures
                            val piece = position.piece(square) ?: return@detectDragGestures
                            if (piece.color != draggableColor) return@detectDragGestures
                            drag = DragState(square, piece)
                            dragOffset.value = offset
                            onSquareTap(square)
                        },
                        onDrag = { change, amount ->
                            change.consume()
                            if (drag != null) dragOffset.value += amount
                        },
                        onDragEnd = {
                            val current = drag ?: return@detectDragGestures
                            drag = null
                            val target = squareAt(dragOffset.value)
                            // Lâcher hors du plateau, ou sur sa case de
                            // départ, ANNULE : la pièce reste sélectionnée,
                            // rien n'est joué.
                            if (target != null && target != current.from) {
                                suppressSlide = true
                                onSquareTap(target)
                            }
                        },
                        onDragCancel = { drag = null },
                    )
                }
        ) {
            Column(Modifier.fillMaxSize()) {
                for (rank in ranks) {
                    Row(Modifier.fillMaxWidth().weight(1f)) {
                        for (file in files) {
                            val square = Square(Square.File(file), Square.Rank(rank))
                            SquareCell(
                                square = square,
                                piece = position.piece(square),
                                display = position.piece(square)?.let(pieceMask::display) ?: PieceDisplay.glyph,
                                theme = boardTheme,
                                pieceSet = pieces,
                                isSelected = square == selected,
                                isLegalTarget = square in legalTargets,
                                isLastMove = lastMove?.let { square == it.first || square == it.second } == true,
                                isChecked = square == checkedKing,
                                isMarked = square in marked,
                                isWall = square in walls,
                                isDuck = square == duck,
                                // La pièce qu'on traîne — ou qui glisse —
                                // quitte sa case : la laisser dessinée
                                // dessous en montrerait deux.
                                hidePiece = drag?.from == square || slide?.second == square,
                                piecesRotated = piecesRotated,
                                showFile = showCoordinates && rank == ranks.last,
                                showRank = showCoordinates && file == files.first,
                                modifier = Modifier.weight(1f).fillMaxHeight(),
                                onTap = { if (enabled) onSquareTap(square) },
                            )
                        }
                    }
                }
            }
            val drawn = if (hint == null) arrows
                else arrows + BoardArrow(hint.first, hint.second, HINT_TINT)
            if (drawn.isNotEmpty()) ArrowOverlay(drawn, orientation, Modifier.fillMaxSize())

            // La pastille de qualité, en haut à droite de la case d'arrivée —
            // décalée de 0,30 case comme sur iOS, pour qu'elle mord sur le
            // coin sans cacher la pièce.
            qualityBadge?.let { (square, quality) ->
                val at = centerOf(square)
                val half = cellPx * 0.21f
                Box(
                    Modifier
                        .offset {
                            IntOffset(
                                (at.x + cellPx * 0.30f - half).roundToInt(),
                                (at.y - cellPx * 0.30f - half).roundToInt(),
                            )
                        }
                        .size(cellDp * 0.42f)
                        .clip(CircleShape)
                        .background(quality.tint)
                        .border(cellDp * 0.02f, Color.White.copy(alpha = 0.9f), CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        quality.symbol ?: "",
                        fontSize = (cellDp * 0.30f).value.sp,
                        fontWeight = FontWeight.Black,
                        color = Color.White,
                        maxLines = 1,
                    )
                }
            }

            // La pièce qui GLISSE, entre sa case de départ et son arrivée.
            slide?.let { (from, to) ->
                position.piece(to)?.takeIf { pieceMask.display(it) != PieceDisplay.hidden }?.let { piece ->
                    val start = centerOf(from)
                    val end = centerOf(to)
                    val half = cellPx * 0.46f
                    val slideModifier = Modifier
                            // lambda est évaluée à la DISPOSITION, donc la
                            // progression de l'animation ne recompose rien.
                            .offset {
                                val t = slideProgress.value
                                IntOffset(
                                    (start.x + (end.x - start.x) * t - half).roundToInt(),
                                    (start.y + (end.y - start.y) * t - half).roundToInt(),
                                )
                            }
                            .size(cellDp * 0.92f)
                            .then(if (piecesRotated) Modifier.rotate(180f) else Modifier)
                    val slideDisplay = pieceMask.display(piece)
                    if (slideDisplay == PieceDisplay.disc || slideDisplay == PieceDisplay.greyDisc) {
                        Box(slideModifier, Alignment.Center) {
                            PieceDisc(piece.color.takeIf { slideDisplay == PieceDisplay.disc })
                        }
                    } else {
                        Image(
                            painter = painterResource(drawableFor(piece, pieces)),
                            contentDescription = null,
                            modifier = slideModifier,
                        )
                    }
                }
            }

            // La pièce saisie, sous le doigt et un peu plus grande : c'est
            // elle qu'on déplace, elle doit passer par-dessus tout le reste.
            drag?.let { held ->
                val half = cellPx * 0.6f
                Image(
                    painter = painterResource(drawableFor(held.piece, pieces)),
                    contentDescription = null,
                    modifier = Modifier
                        .offset {
                            val at = dragOffset.value
                            IntOffset((at.x - half).roundToInt(), (at.y - half).roundToInt())
                        }
                        .size(cellDp * 1.2f)
                        .then(if (piecesRotated) Modifier.rotate(180f) else Modifier),
                )
            }
        }
        }
    }
}

/**
 * La teinte de la flèche d'indice : le gris très sombre d'iOS
 * (`Color(white: 0.12)`), lisible sur les cases claires comme sur les sombres
 * de tous les thèmes, et qui ne se confond avec aucune des couleurs de sens
 * déjà prises — l'ambre du dernier coup, le rouge de l'échec, le vert de
 * l'accent.
 */
private val HINT_TINT = Color(0xFF1F1F1F)

/**
 * Vrai quand le système demande de RÉDUIRE les animations (échelle de durée
 * à zéro dans les options pour développeurs, ou dans l'accessibilité selon
 * les surcouches). Les animations décoratives s'effacent alors.
 */
@Composable
fun rememberReduceMotion(): Boolean {
    val context = androidx.compose.ui.platform.LocalContext.current
    return remember {
        android.provider.Settings.Global.getFloat(
            context.contentResolver,
            android.provider.Settings.Global.ANIMATOR_DURATION_SCALE,
            1f,
        ) == 0f
    }
}

/** La pièce qu'on traîne : d'où elle vient, et laquelle. */
private data class DragState(val from: Square, val piece: Piece)

/** Une flèche : d'où, vers où, de quelle couleur, et à quel point marquée. */
data class BoardArrow(
    val from: Square,
    val to: Square,
    val tint: Color,
    /** 1 = le coup recommandé, plus épais ; en dessous, les variantes. */
    val strength: Float = 1f,
)

/**
 * Les flèches, dessinées PAR-DESSUS les cases.
 *
 * Elles partent du bord de la case de départ et non de son centre : une
 * flèche qui sort de sous la pièce la cache, et c'est la pièce qu'on regarde.
 */
@Composable
private fun ArrowOverlay(arrows: List<BoardArrow>, orientation: Piece.Color, modifier: Modifier) {
    androidx.compose.foundation.Canvas(modifier) {
        val cell = size.width / 8f
        fun center(square: Square): Offset {
            val file = square.file.number - 1
            val rank = square.rank.value - 1
            val x = if (orientation == Piece.Color.white) file else 7 - file
            val y = if (orientation == Piece.Color.white) 7 - rank else rank
            return Offset((x + 0.5f) * cell, (y + 0.5f) * cell)
        }
        // Les moins marquées d'abord : la recommandée se pose au-dessus.
        arrows.sortedBy { it.strength }.forEach { arrow ->
            val a = center(arrow.from)
            val b = center(arrow.to)
            val dx = b.x - a.x
            val dy = b.y - a.y
            val length = kotlin.math.hypot(dx, dy)
            if (length < 1f) return@forEach
            val ux = dx / length
            val uy = dy / length
            // Proportions d'iOS : `shaftWidthRatio` 0,18 de case, multiplié
            // par un facteur de 0,7 à 1,35 selon la force — soit 0,126 à 0,243
            // de case. Une flèche faible se voit sans peser autant qu'une
            // forte, et les deux apps dessinent la même chose.
            val width = cell * (0.126f + 0.117f * arrow.strength)
            val head = cell * 0.42f
            // On démarre au bord de la case de départ, on s'arrête au bord de
            // la pointe : la flèche relie deux cases sans les masquer.
            val start = Offset(a.x + ux * cell * 0.34f, a.y + uy * cell * 0.34f)
            val tip = Offset(b.x - ux * cell * 0.10f, b.y - uy * cell * 0.10f)
            val neck = Offset(tip.x - ux * head, tip.y - uy * head)
            val colour = arrow.tint.copy(alpha = 0.55f + 0.35f * arrow.strength)
            drawLine(colour, start, neck, strokeWidth = width, cap = androidx.compose.ui.graphics.StrokeCap.Round)
            val path = androidx.compose.ui.graphics.Path().apply {
                moveTo(tip.x, tip.y)
                lineTo(neck.x - uy * head * 0.52f, neck.y + ux * head * 0.52f)
                lineTo(neck.x + uy * head * 0.52f, neck.y - ux * head * 0.52f)
                close()
            }
            drawPath(path, colour)
        }
    }
}

@Composable
private fun SquareCell(
    square: Square,
    piece: Piece?,
    display: PieceDisplay = PieceDisplay.glyph,
    theme: BoardTheme,
    pieceSet: String,
    isSelected: Boolean,
    isLegalTarget: Boolean,
    isLastMove: Boolean,
    isChecked: Boolean,
    isMarked: Boolean = false,
    isWall: Boolean = false,
    isDuck: Boolean = false,
    hidePiece: Boolean = false,
    piecesRotated: Boolean = false,
    showFile: Boolean,
    showRank: Boolean,
    modifier: Modifier,
    onTap: () -> Unit,
) {
    val isLight = square.color == Square.Color.light
    val base = if (isLight) theme.lightSquare else theme.darkSquare
    val background = when {
        // Le mur passe AVANT tout le reste : une case murée n'est ni en échec,
        // ni sélectionnée, ni le dernier coup — elle est hors du jeu.
        isWall -> wallColour
        isDuck -> Palette.gold.copy(alpha = 0.45f).compositeOver(base)
        isChecked -> theme.checkColor
        isSelected -> theme.selectedColor.compositeOver(base)
        isMarked -> Palette.warning.copy(alpha = 0.45f).compositeOver(base)
        isLastMove -> (if (isLight) theme.lastMoveLight else theme.lastMoveDark).compositeOver(base)
        else -> base
    }

    // La case porte son nom : les tests d'interface cliquent « case-e2 »
    // plutôt que des pixels, et restent valides quand la mise en page bouge.
    Box(
        modifier
            .testTag("case-${square.notation}")
            .background(background)
            .clickable(onClick = onTap),
        Alignment.Center,
    ) {
        if (piece != null && !hidePiece && display == PieceDisplay.glyph) {
            Image(
                painter = painterResource(drawableFor(piece, pieceSet)),
                contentDescription = describe(piece),
                modifier = Modifier
                    .fillMaxSize(0.92f)
                    .then(if (piecesRotated) Modifier.rotate(180f) else Modifier),
            )
        } else if (piece != null && !hidePiece && (display == PieceDisplay.disc || display == PieceDisplay.greyDisc)) {
            // À l'aveugle, « Cases occupées » : le camp, pas la pièce — et le libellé n'en dit pas plus ; en
            // gris, ni le camp : « case occupée ».
            val grey = display == PieceDisplay.greyDisc
            val label = stringResource(
                when {
                    grey -> R.string.blind_disc_grey
                    piece.color == Piece.Color.white -> R.string.blind_disc_white
                    else -> R.string.blind_disc_black
                }
            )
            Box(
                Modifier.fillMaxSize().semantics { contentDescription = label },
                Alignment.Center,
            ) { PieceDisc(piece.color.takeIf { !grey }) }
        }

        // Le canard, en toutes lettres : aucun jeu de pièces n'en a, et
        // l'emoji dit la chose mieux qu'un symbole emprunté à autre chose.
        if (isDuck) {
            androidx.compose.material3.Text(
                "\uD83E\uDD86",
                fontSize = 22.sp,
                modifier = Modifier.testTag("canard"),
            )
        }

        // pastille des coups possibles : un point sur case vide, un anneau sur
        // une pièce à prendre — la convention de l'app iOS
        if (isLegalTarget) {
            if (piece == null) {
                // Une case vide : une PASTILLE pleine, petite.
                Box(
                    Modifier
                        .fillMaxSize(0.32f)
                        .clip(CircleShape)
                        .background(theme.legalDotColor)
                )
            } else {
                // Une prise : un ANNEAU autour de la pièce, qui reste
                // visible. Un disque translucide par-dessus la ternissait,
                // et ne disait plus « ici, tu prends ». Dessiné au Canvas et
                // non avec une sous-composition : il y en aurait une par
                // case atteignable, à chaque sélection.
                androidx.compose.foundation.Canvas(Modifier.fillMaxSize()) {
                    val ring = size.minDimension * 0.86f
                    drawCircle(
                        color = theme.legalDotColor,
                        radius = (ring - size.minDimension * 0.08f) / 2f,
                        style = androidx.compose.ui.graphics.drawscope.Stroke(size.minDimension * 0.08f),
                    )
                }
            }
        }

        if (showRank) {
            Text(
                "${square.rank.value}",
                style = TextStyle(fontSize = 9.sp, color = theme.coordinateColor, fontWeight = FontWeight.Medium),
                modifier = Modifier.align(Alignment.TopStart).padding(start = 2.dp, top = 1.dp),
            )
        }
        if (showFile) {
            Text(
                square.file.letter,
                style = TextStyle(fontSize = 9.sp, color = theme.coordinateColor, fontWeight = FontWeight.Medium),
                modifier = Modifier.align(Alignment.BottomEnd).padding(end = 2.dp, bottom = 1.dp),
            )
        }
    }
}

/**
 * L'ardoise d'un mur : plus sombre que n'importe quelle case, pour qu'on voie
 * d'un coup d'œil que le plateau a un trou plutôt qu'une case foncée.
 */
private val wallColour = Color(0.13f, 0.14f, 0.17f)

/**
 * Une pièce dessinée HORS du plateau : la réserve du Crazyhouse. Le jeu de
 * pièces est celui des réglages, comme sur l'échiquier — deux pièces
 * différentes pour la même chose se verraient tout de suite.
 */
@Composable
fun PieceIcon(piece: Piece, modifier: Modifier = Modifier) {
    val settings by com.chesslab.settings.SettingsStore.state.collectAsState()
    Image(
        painter = painterResource(drawableFor(piece, settings.pieceSetId)),
        contentDescription = describe(piece),
        modifier = modifier,
    )
}

/**
 * Les trois jeux de l'app iOS — mêmes SVG, convertis en `VectorDrawable` par
 * `tools/svg-to-vector/convert_pieces.py`.
 */
internal fun drawableFor(piece: Piece, set: String): Int {
    val white = piece.color == Piece.Color.white
    return when (set) {
        "chessnut" -> if (white) when (piece.kind) {
            Piece.Kind.king -> R.drawable.chessnut_wk
            Piece.Kind.queen -> R.drawable.chessnut_wq
            Piece.Kind.rook -> R.drawable.chessnut_wr
            Piece.Kind.bishop -> R.drawable.chessnut_wb
            Piece.Kind.knight -> R.drawable.chessnut_wn
            Piece.Kind.pawn -> R.drawable.chessnut_wp
        } else when (piece.kind) {
            Piece.Kind.king -> R.drawable.chessnut_bk
            Piece.Kind.queen -> R.drawable.chessnut_bq
            Piece.Kind.rook -> R.drawable.chessnut_br
            Piece.Kind.bishop -> R.drawable.chessnut_bb
            Piece.Kind.knight -> R.drawable.chessnut_bn
            Piece.Kind.pawn -> R.drawable.chessnut_bp
        }
        "merida" -> if (white) when (piece.kind) {
            Piece.Kind.king -> R.drawable.merida_wk
            Piece.Kind.queen -> R.drawable.merida_wq
            Piece.Kind.rook -> R.drawable.merida_wr
            Piece.Kind.bishop -> R.drawable.merida_wb
            Piece.Kind.knight -> R.drawable.merida_wn
            Piece.Kind.pawn -> R.drawable.merida_wp
        } else when (piece.kind) {
            Piece.Kind.king -> R.drawable.merida_bk
            Piece.Kind.queen -> R.drawable.merida_bq
            Piece.Kind.rook -> R.drawable.merida_br
            Piece.Kind.bishop -> R.drawable.merida_bb
            Piece.Kind.knight -> R.drawable.merida_bn
            Piece.Kind.pawn -> R.drawable.merida_bp
        }
        else -> if (white) when (piece.kind) {
            Piece.Kind.king -> R.drawable.piece_wk
            Piece.Kind.queen -> R.drawable.piece_wq
            Piece.Kind.rook -> R.drawable.piece_wr
            Piece.Kind.bishop -> R.drawable.piece_wb
            Piece.Kind.knight -> R.drawable.piece_wn
            Piece.Kind.pawn -> R.drawable.piece_wp
        } else when (piece.kind) {
            Piece.Kind.king -> R.drawable.piece_bk
            Piece.Kind.queen -> R.drawable.piece_bq
            Piece.Kind.rook -> R.drawable.piece_br
            Piece.Kind.bishop -> R.drawable.piece_bb
            Piece.Kind.knight -> R.drawable.piece_bn
            Piece.Kind.pawn -> R.drawable.piece_bp
        }
    }
}

/** Lu par les lecteurs d'écran, comme le `accessibilityLabel` iOS. */
@Composable
private fun describe(piece: Piece): String = stringResource(
    R.string.square_piece,
    stringResource(
        when (piece.kind) {
            Piece.Kind.king -> R.string.piece_king
            Piece.Kind.queen -> R.string.piece_queen
            Piece.Kind.rook -> R.string.piece_rook
            Piece.Kind.bishop -> R.string.piece_bishop
            Piece.Kind.knight -> R.string.piece_knight
            Piece.Kind.pawn -> R.string.piece_pawn
        }
    ),
    stringResource(if (piece.color == Piece.Color.white) R.string.colour_white_adj else R.string.colour_black_adj),
    piece.square.notation,
)

private fun Color.compositeOver(background: Color): Color {
    val a = alpha
    return Color(
        red = red * a + background.red * (1 - a),
        green = green * a + background.green * (1 - a),
        blue = blue * a + background.blue * (1 - a),
        alpha = 1f,
    )
}


/**
 * Ce que le plateau montre d'une pièce, en partie À L'AVEUGLE (17/11/2026). Pendant de `PieceMask.Display`
 * (iOS).
 */
enum class PieceDisplay { glyph, disc, greyDisc, hidden }

/**
 * Ce que le plateau montre des pièces, en partie À L'AVEUGLE (17/11/2026, mail aux testeurs : « tout
 * l'échiquier, juste tes pièces ou celles de l'adversaire, ou les cases occupées »). Pendant de
 * `PieceMask` (`ChessBoardView.swift`).
 */
data class PieceMask(
    /** Un disque à la couleur de la pièce, sans dire laquelle (niveau « Cases occupées »). */
    val discs: Boolean = false,
    /** Un disque GRIS, le même pour les deux camps (niveau « Cases occupées en gris », 18/11/2026). */
    val greyDiscs: Boolean = false,
    /** Les pièces de ces camps ne se dessinent pas. */
    val hidden: Set<Piece.Color> = emptySet(),
) {
    fun display(piece: Piece): PieceDisplay = when {
        discs -> PieceDisplay.disc
        greyDiscs -> PieceDisplay.greyDisc
        piece.color in hidden -> PieceDisplay.hidden
        else -> PieceDisplay.glyph
    }

    companion object {
        val None = PieceMask()
    }
}

/**
 * Une pièce dont on ne dit que le camp : un disque blanc ou noir, cerclé — comme `PieceDiscView` (iOS).
 * Sans camp (`null`), un disque gris moyen cerclé de sombre, lisible sur les deux couleurs de cases.
 */
@Composable
fun PieceDisc(color: Piece.Color?) {
    val (fill, stroke) = when (color) {
        Piece.Color.white -> Color.White to Color.Black.copy(alpha = 0.55f)
        Piece.Color.black -> Color(0.08f, 0.08f, 0.08f) to Color.White.copy(alpha = 0.35f)
        null -> Color(0.55f, 0.55f, 0.55f) to Color.Black.copy(alpha = 0.5f)
    }
    Box(
        Modifier
            .fillMaxSize(0.56f)
            .clip(CircleShape)
            .background(fill)
            .border(2.dp, stroke, CircleShape),
    )
}
