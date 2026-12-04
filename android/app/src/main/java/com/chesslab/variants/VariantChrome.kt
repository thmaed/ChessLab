package com.chesslab.variants

import android.content.Context
import androidx.annotation.StringRes
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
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
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.FlutterDash
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Balance
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.rememberVectorPainter
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import chesskit.Piece
import com.chesslab.R
import com.chesslab.ui.CardShape
import com.chesslab.ui.IconBadge
import com.chesslab.ui.Palette
import com.chesslab.ui.cardGradient
import com.chesslab.ui.rememberReduceMotion
import com.chesslab.ui.tintedCardBorder

// L'habillage COMMUN du hub Variantes et des écrans de partie (refonte du 04/12/2026). Pendant de `VariantCatalog.swift`,
// `VariantMiniBoard.swift`, `VariantPlayChrome.swift` et `VariantsHubView.swift` (iOS) : les tuiles montrent la position
// de départ en petit, les douze variantes sont rangées en trois familles, la dernière ouverte passe en tête, et chaque
// écran de partie rappelle sa variante (en-tête), montre qui est au trait (barre de joueur) et dit le résultat.
// UNE seule couleur d'accent : la teinte de la variante.

enum class VariantFamily(@StringRes val titleRes: Int) {
    /** Même jeu, autre point de départ. */
    Start(R.string.variants_family_start),
    /** Même jeu, autre façon de gagner. */
    Win(R.string.variants_family_win),
    /** Autres règles pour les coups. */
    Moves(R.string.variants_family_moves),
}

/**
 * Vrai quand la place en hauteur est comptée (téléphone court, paysage, volet de côté) : l'en-tête et les barres de
 * joueur se resserrent pour laisser le plateau grand. Pendant de `variantChromeCompact` (iOS).
 */
@Composable
fun variantChromeCompact(): Boolean = LocalConfiguration.current.screenHeightDp < 860

object VariantLook {
    fun family(id: String): VariantFamily = when (id) {
        "chess960", "horde", BarricadesConfiguration.variantId, BarricadesConfiguration.randomVariantId -> VariantFamily.Start
        "crazyhouse", "stolenmove", "duck" -> VariantFamily.Moves
        else -> VariantFamily.Win
    }

    /** L'ordre d'iOS, famille par famille. */
    private val order = listOf(
        "chess960", "horde", BarricadesConfiguration.variantId, BarricadesConfiguration.randomVariantId,
        "kingofthehill", "3check", "racingkings", "atomic", "antichess",
        "crazyhouse", "stolenmove", "duck",
    )

    fun members(family: VariantFamily): List<Variant> =
        order.filter { family(it) == family }.mapNotNull { id -> VariantCatalog.all.firstOrNull { it.id == id } }

    /** La position DESSINÉE sur la tuile — pour Chess960, un exemple. */
    fun startFen(id: String): String = when (id) {
        "chess960" -> "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1"
        "horde" -> "rnbqkbnr/pppppppp/8/1PP2PP1/PPPPPPPP/PPPPPPPP/PPPPPPPP/PPPPPPPP w kq - 0 1"
        "racingkings" -> "8/8/8/8/8/8/krbnNBRK/qrbnNBRQ w - - 0 1"
        BarricadesConfiguration.variantId -> BarricadesConfiguration.startFen
        else -> "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
    }

    fun lighten(c: Color, fraction: Float) =
        Color(c.red + (1 - c.red) * fraction, c.green + (1 - c.green) * fraction, c.blue + (1 - c.blue) * fraction, c.alpha)
}

/** La dernière variante OUVERTE : le hub la remet en avant (« Rejouer »). */
object VariantsMemory {
    private const val PREFS = "variants"
    private const val KEY = "lastOpenedID"

    fun last(context: Context): String? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)

    fun remember(context: Context, id: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, id).apply()
    }
}

// ——— Le mini-plateau ———

private data class MiniCell(val col: Int, val row: Int, val letter: Char)   // 'W' = mur

private fun parseFen(fen: String): List<MiniCell> {
    val out = mutableListOf<MiniCell>()
    fen.substringBefore(' ').split('/').forEachIndexed { row, rank ->
        var col = 0
        for (ch in rank) {
            if (ch.isDigit()) { col += ch.digitToInt(); continue }
            if (ch == 'W' || ch.isLetter()) out += MiniCell(col, row, ch)
            col++
        }
    }
    return out
}

@Composable
private fun piecePainters(enabled: Boolean): Map<Char, Painter>? {
    if (!enabled) return null
    return mapOf(
        'P' to painterResource(R.drawable.chessnut_wp), 'N' to painterResource(R.drawable.chessnut_wn),
        'B' to painterResource(R.drawable.chessnut_wb), 'R' to painterResource(R.drawable.chessnut_wr),
        'Q' to painterResource(R.drawable.chessnut_wq), 'K' to painterResource(R.drawable.chessnut_wk),
        'p' to painterResource(R.drawable.chessnut_bp), 'n' to painterResource(R.drawable.chessnut_bn),
        'b' to painterResource(R.drawable.chessnut_bb), 'r' to painterResource(R.drawable.chessnut_br),
        'q' to painterResource(R.drawable.chessnut_bq), 'k' to painterResource(R.drawable.chessnut_bk),
    )
}

/**
 * Le mini-plateau d'une tuile : la VRAIE position de départ, avec son signe distinctif qui vit doucement — les quatre
 * cases du centre (Roi de la colline), la rangée d'arrivée (Course des rois), le souffle d'une capture (Atomique), la
 * pièce qui retombe (Crazyhouse), le canard qui rebondit… Petit : une pastille par pièce ; grand (≥ 110 dp) : les
 * vraies pièces. Animations réduites : une image fixe. Pendant de `VariantMiniBoard` (iOS).
 */
@Composable
fun VariantMiniBoard(fen: String, variantId: String, tint: Color, side: Dp, modifier: Modifier = Modifier) {
    val reduce = rememberReduceMotion()
    val cells = remember(fen) { parseFen(fen) }
    val blackKing = cells.firstOrNull { it.letter == 'k' }
    val glyphs = side >= 110.dp
    val painters = piecePainters(glyphs)
    val bolt = rememberVectorPainter(Icons.Default.Bolt)
    val duck = rememberVectorPainter(Icons.Default.FlutterDash)
    val transition = rememberInfiniteTransition(label = "variantMini")
    val pulseAnim by transition.animateFloat(0f, 1f, infiniteRepeatable(tween(900, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "pulse")
    val phaseAnim by transition.animateFloat(0f, 1f, infiniteRepeatable(tween(3200, easing = LinearEasing), RepeatMode.Restart), label = "phase")
    val bounceAnim by transition.animateFloat(0f, 1f, infiniteRepeatable(tween(700, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "bounce")
    val pulse = if (reduce) 0.8f else pulseAnim
    val phase = if (reduce) 0f else phaseAnim
    val bounce = if (reduce) 0f else bounceAnim
    val ink = VariantLook.lighten(tint, 0.38f)
    val shape = RoundedCornerShape(side * 0.09f)

    Canvas(modifier.size(side).clip(shape).border(1.dp, ink.copy(alpha = 0.35f), shape)) {
        val cell = size.width / 8f
        fun at(col: Float, row: Float) = Offset(col * cell, row * cell)
        fun wall(col: Int, row: Int) = drawRoundRect(
            ink.copy(alpha = 0.85f), at(col + 0.06f, row + 0.06f), Size(cell * 0.88f, cell * 0.88f), CornerRadius(cell * 0.18f),
        )

        // Le damier.
        for (row in 0 until 8) for (col in 0 until 8) {
            drawRect(ink.copy(alpha = if ((row + col) % 2 == 0) 0.20f else 0.08f), at(col.toFloat(), row.toFloat()), Size(cell, cell))
        }

        // Dessous les pièces.
        when (variantId) {
            "kingofthehill" -> for ((c, r) in listOf(3 to 3, 4 to 3, 3 to 4, 4 to 4)) {
                drawRect(ink.copy(alpha = 0.18f + 0.34f * pulse), at(c.toFloat(), r.toFloat()), Size(cell, cell))
            }
            "racingkings" -> for (col in 0 until 8) {
                drawRect(ink.copy(alpha = (if (col % 2 == 0) 0.20f else 0.04f) + 0.22f * pulse), at(col.toFloat(), 0f), Size(cell, cell))
            }
            "3check" -> blackKing?.let {
                drawRect(ink.copy(alpha = 0.15f + 0.40f * pulse), at(it.col.toFloat(), it.row.toFloat()), Size(cell, cell))
            }
        }

        // Les murs : des blocs pleins.
        cells.filter { it.letter == 'W' }.forEach { wall(it.col, it.row) }
        if (variantId.contains("random")) {
            val squares = if (phase < 0.5f) listOf(1 to 3, 5 to 4, 3 to 2) else listOf(6 to 3, 2 to 4, 4 to 5)
            squares.forEach { (c, r) -> wall(c, r) }
        }

        // Les pièces.
        for (piece in cells) {
            if (piece.letter == 'W') continue
            val origin = at(piece.col.toFloat(), piece.row.toFloat())
            if (painters != null) {
                val painter = painters[piece.letter] ?: continue
                translate(origin.x - cell * 0.04f, origin.y - cell * 0.04f) {
                    with(painter) { draw(Size(cell * 1.08f, cell * 1.08f)) }
                }
            } else {
                // Petit : une carte de la position. Plus grosse pour les pièces lourdes — la densité de Horde et
                // l'équilibre du départ se lisent d'un coup d'œil, sans bruit.
                val white = piece.letter.isUpperCase()
                val radius = when (piece.letter.uppercaseChar()) { 'P' -> 0.24f; 'N', 'B' -> 0.31f; else -> 0.37f } * cell
                val center = Offset(origin.x + cell / 2f, origin.y + cell / 2f)
                drawCircle(if (white) Color.White.copy(alpha = 0.94f) else Color(0.07f, 0.07f, 0.07f, 0.92f), radius, center)
                if (!white) drawCircle(ink.copy(alpha = 0.55f), radius, center, style = Stroke(0.6.dp.toPx()))
            }
        }

        // Par-dessus : le signe vivant de la variante.
        fun symbol(painter: Painter, col: Float, row: Float, span: Float, color: Color) = translate(col * cell, row * cell) {
            with(painter) { draw(Size(span * cell, span * cell), colorFilter = ColorFilter.tint(color)) }
        }
        when (variantId) {
            "atomic" -> {
                // Le souffle d'une capture : un disque qui grandit au centre et s'éteint.
                val grow = minOf(1f, phase / 0.7f)
                val radius = cell * (0.4f + 2.6f * grow)
                val fade = if (phase < 0.7f) 1f - grow * 0.7f else maxOf(0f, 1f - (phase - 0.7f) / 0.3f) * 0.3f
                drawCircle(ink.copy(alpha = 0.55f * fade), radius, at(4f, 4f))
            }
            "crazyhouse" -> {
                // Une pièce capturée retombe sur le plateau.
                val fall = minOf(1f, phase / 0.55f)
                val y = -1f + 4f * fall * fall
                val alpha = if (phase < 0.85f) 1f else maxOf(0f, 1f - (phase - 0.85f) / 0.15f)
                val knight = painters?.get('N')
                if (knight != null) {
                    translate(4 * cell, y * cell) { with(knight) { draw(Size(cell, cell), alpha = alpha) } }
                } else {
                    drawCircle(Color.White.copy(alpha = 0.94f * alpha), cell * 0.31f, at(4.5f, y + 0.5f))
                }
            }
            "stolenmove" -> symbol(bolt, 3.2f, 3.2f, 1.6f, Color.White.copy(alpha = 0.35f + 0.6f * pulse))
            "duck" -> symbol(duck, 3f, 3f - bounce * 0.5f, 2f, Color(0.99f, 0.84f, 0.25f))
        }
    }
}

// ——— La carte du haut du hub ———

@Composable
fun VariantHeroCard(variant: Variant, isResume: Boolean, onOpen: () -> Unit, modifier: Modifier = Modifier) {
    val tint = variantTint(variant.id)
    Row(
        modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(cardGradient)
            .background(Brush.linearGradient(listOf(tint.copy(alpha = 0.28f), tint.copy(alpha = 0.04f))))
            .tintedCardBorder(tint)
            .clickable(onClick = onOpen)
            .padding(14.dp)
            .testTag("variante-a-la-une"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        VariantMiniBoard(VariantLook.startFen(variant.id), variant.id, tint, 112.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(
                stringResource(if (isResume) R.string.variants_hero_last else R.string.variants_hero_first),
                fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = VariantLook.lighten(tint, 0.3f),
            )
            Text(
                stringResource(variant.titleRes), fontSize = 20.sp, fontWeight = FontWeight.Bold,
                color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Text(
                stringResource(variant.shortRes), fontSize = 14.sp, color = Palette.textSecondary, maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            Row(
                Modifier
                    .padding(top = 2.dp)
                    .clip(CircleShape)
                    .background(tint)
                    .padding(horizontal = 12.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Default.PlayArrow, null, tint = Palette.background, modifier = Modifier.size(14.dp))
                Spacer(Modifier.width(6.dp))
                Text(
                    stringResource(if (isResume) R.string.variants_hero_replay else R.string.variants_hero_try),
                    fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.background,
                )
            }
        }
    }
}

// ——— L'en-tête et la règle ———

/** L'icône de la variante, son nom et son accroche, et « i » qui ouvre la règle complète. */
@Composable
fun VariantHeader(variant: Variant, modifier: Modifier = Modifier, titleOverride: String? = null) {
    val tint = variantTint(variant.id)
    var showRules by remember { mutableStateOf(false) }
    val compact = variantChromeCompact()
    val shape = RoundedCornerShape(14.dp)
    Row(
        modifier
            .fillMaxWidth()
            .clip(shape)
            .background(Palette.surface)
            .background(Brush.horizontalGradient(listOf(tint.copy(alpha = 0.22f), tint.copy(alpha = 0.03f))))
            .border(1.dp, tint.copy(alpha = 0.28f), shape)
            .padding(start = 10.dp, top = if (compact) 0.dp else 4.dp, bottom = if (compact) 0.dp else 4.dp)
            .testTag("variante-entete"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconBadge(variantIcon(variant.id), tint, size = if (compact) 24.dp else 32.dp)
        if (compact) {
            // Serré : le titre est déjà dans la barre du haut — il ne reste que l'accroche.
            Text(
                stringResource(variant.shortRes), fontSize = 13.sp, color = Palette.textSecondary, maxLines = 1,
                overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f).padding(start = 8.dp),
            )
        } else {
            Column(Modifier.weight(1f).padding(start = 10.dp)) {
                Text(
                    titleOverride ?: stringResource(variant.titleRes), fontSize = 14.sp, fontWeight = FontWeight.Bold,
                    color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
                Text(
                    stringResource(variant.shortRes), fontSize = 12.sp, color = Palette.textSecondary, maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
        val label = stringResource(R.string.variant_rules_a11y)
        IconButton(onClick = { showRules = true }, modifier = Modifier.size(if (compact) 36.dp else 48.dp).testTag("variante-regles")) {
            Icon(Icons.Outlined.Info, label, tint = VariantLook.lighten(tint, 0.3f))
        }
    }
    if (showRules) VariantRulesSheet(variant) { showRules = false }
}

/** La règle complète de la variante, en feuille, avec son mini-plateau. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VariantRulesSheet(variant: Variant, onDismiss: () -> Unit) {
    val tint = variantTint(variant.id)
    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Palette.background) {
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                IconBadge(variantIcon(variant.id), tint, size = 52.dp)
                Column {
                    Text(stringResource(variant.titleRes), fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                    Text(stringResource(variant.shortRes), fontSize = 14.sp, color = Palette.textSecondary)
                }
            }
            Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
                VariantMiniBoard(VariantLook.startFen(variant.id), variant.id, tint, 150.dp)
            }
            Text(stringResource(variant.blurbRes), fontSize = 16.sp, color = Palette.textPrimary)
        }
    }
}

// ——— La barre d'un joueur ———

/**
 * Pastille de couleur du camp, avatar, nom, ce qui est propre à la variante, et la pendule. Le camp AU TRAIT porte la
 * teinte de la variante (liseré + voile) ; l'autre reste neutre. Pendant de `VariantPlayerBar` (iOS).
 */
@Composable
fun VariantPlayerBar(
    name: String,
    side: Piece.Color,
    isEngine: Boolean,
    tint: Color,
    thinking: Boolean,
    toMove: Boolean,
    modifier: Modifier = Modifier,
    accessory: @Composable () -> Unit = {},
    trailing: @Composable () -> Unit = {},
) {
    val shape = RoundedCornerShape(14.dp)
    val compact = variantChromeCompact()
    // Le camp, en clair : on ne devine pas sa couleur à la position quand le plateau est retourné.
    val sideLabel: @Composable () -> Unit = {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                Modifier.size(9.dp).clip(CircleShape)
                    .background(if (side == Piece.Color.white) Color.White else Color.Black)
                    .border(1.dp, Color.White.copy(alpha = 0.5f), CircleShape),
            )
            Spacer(Modifier.width(5.dp))
            Text(
                stringResource(if (side == Piece.Color.white) R.string.color_white else R.string.color_black),
                fontSize = 11.sp, color = Palette.textTertiary,
            )
            if (toMove) {
                Text(
                    " · " + stringResource(R.string.variant_to_move), fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                    color = VariantLook.lighten(tint, 0.3f),
                )
            }
        }
    }
    Row(
        modifier
            .fillMaxWidth()
            .clip(shape)
            .background(Palette.surface)
            .background(if (toMove) tint.copy(alpha = 0.10f) else Color.Transparent)
            .border(1.dp, if (toMove) tint.copy(alpha = 0.55f) else Palette.stroke, shape)
            .padding(horizontal = 12.dp, vertical = if (compact) 4.dp else 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.size(if (compact) 26.dp else 32.dp).clip(CircleShape)
                .background(if (toMove) tint.copy(alpha = 0.24f) else Color.White.copy(alpha = 0.07f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                if (isEngine) Icons.Default.Memory else Icons.Default.Person,
                // Décoratif : le nom, juste à côté, porte déjà l'information.
                contentDescription = null,
                tint = if (toMove) VariantLook.lighten(tint, 0.3f) else Palette.textSecondary,
                modifier = Modifier.size(if (compact) 16.dp else 18.dp),
            )
        }
        val nameRow: @Composable () -> Unit = {
            Text(name, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1)
            if (thinking) {
                Spacer(Modifier.width(6.dp))
                CircularProgressIndicator(Modifier.size(12.dp), strokeWidth = 2.dp, color = Palette.textSecondary)
            }
        }
        if (compact) {
            // Serré : tout sur UNE ligne.
            Row(Modifier.padding(start = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                nameRow()
                Spacer(Modifier.width(8.dp))
                sideLabel()
            }
        } else {
            Column(Modifier.padding(start = 10.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) { nameRow() }
                sideLabel()
            }
        }
        Spacer(Modifier.width(8.dp))
        accessory()
        Spacer(Modifier.weight(1f))
        trailing()
    }
}

// ——— Le résultat ———

enum class VariantVerdict { Win, Loss, Draw }

/** Le haut du bandeau de fin de partie : une grande pastille (trophée, drapeau ou égalité) et la phrase du résultat. */
@Composable
fun VariantResultBanner(summary: String, verdict: VariantVerdict, tint: Color, modifier: Modifier = Modifier) {
    val icon: ImageVector = when (verdict) {
        VariantVerdict.Win -> Icons.Default.EmojiEvents
        VariantVerdict.Loss -> Icons.Default.Flag
        VariantVerdict.Draw -> Icons.Default.Balance
    }
    val win = verdict == VariantVerdict.Win
    Row(modifier.fillMaxWidth().testTag("resultat-bandeau"), verticalAlignment = Alignment.CenterVertically) {
        Box(
            Modifier.size(44.dp).clip(CircleShape).background(if (win) tint.copy(alpha = 0.28f) else Color.White.copy(alpha = 0.08f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                icon, null, modifier = Modifier.size(22.dp),
                tint = if (win) VariantLook.lighten(tint, 0.3f) else Palette.textSecondary,
            )
        }
        Spacer(Modifier.width(12.dp))
        Text(summary, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
    }
}

/** Le résultat PGN (« 1-0 », « 0-1 », « 1/2-1/2 ») vu du côté de [user] ; [versusEngine] faux : tout vainqueur est un succès. */
fun verdictOf(pgnResult: String?, user: Piece.Color, versusEngine: Boolean = true): VariantVerdict = when (pgnResult) {
    "1-0" -> if (!versusEngine || user == Piece.Color.white) VariantVerdict.Win else VariantVerdict.Loss
    "0-1" -> if (!versusEngine || user == Piece.Color.black) VariantVerdict.Win else VariantVerdict.Loss
    else -> VariantVerdict.Draw
}
