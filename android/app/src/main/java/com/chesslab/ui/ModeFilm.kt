package com.chesslab.ui

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import com.chesslab.R
import kotlin.math.PI
import kotlin.math.cos

/**
 * Le petit film d'une grande tuile de l'accueil (01/12/2026), à la place du motif en filigrane : ce que le mode fait,
 * en quatre secondes qui reviennent. Jouer : un pion avance sous la flèche du coup. Puzzles : un cavalier saute vers la
 * case qui gagne. Ouvertures : un arbre de coups pousse. Analyser : la courbe d'évaluation se dessine, avec le beau
 * coup et la gaffe. Pendant de `ModeFilm` (iOS, `ModeFilm.swift`) : même grille de 112 × 94, même chronologie.
 * Animations réduites : une image fixe, celle où tout est visible.
 */
enum class ModeFilmKind { Play, Puzzles, Openings, Analysis }

private const val PERIOD = 3.6f

@Composable
fun ModeFilm(kind: ModeFilmKind, tint: Color, modifier: Modifier = Modifier) {
    val reduce = rememberReduceMotion()
    val pawn = painterResource(R.drawable.chessnut_wp)
    val knight = painterResource(R.drawable.chessnut_wn)
    val measurer = rememberTextMeasurer()
    val transition = rememberInfiniteTransition(label = "film")
    val phaseAnim by transition.animateFloat(0f, 1f, infiniteRepeatable(tween(3600, easing = LinearEasing), RepeatMode.Restart), label = "phase")
    val marchAnim by transition.animateFloat(0f, 1f, infiniteRepeatable(tween(1100, easing = LinearEasing), RepeatMode.Restart), label = "march")
    val phase = if (reduce) 0f else phaseAnim
    val ink = lightened(tint, 0.38f)
    Canvas(modifier.aspectRatio(112f / 94f)) {
        val s = size.width / 112f
        withTransform({ scale(s, s, Offset.Zero) }) {
            val f = Film(this, ink, phase, if (reduce) 0f else marchAnim, reduce, measurer)
            when (kind) {
                ModeFilmKind.Play -> f.play(pawn)
                ModeFilmKind.Puzzles -> f.puzzles(knight)
                ModeFilmKind.Openings -> f.openings()
                ModeFilmKind.Analysis -> f.analysis()
            }
        }
    }
}

/** Cette couleur mêlée de blanc : [fraction] 0 = elle-même, 1 = blanc. */
private fun lightened(c: Color, fraction: Float) =
    Color(c.red + (1 - c.red) * fraction, c.green + (1 - c.green) * fraction, c.blue + (1 - c.blue) * fraction, c.alpha)

// ——— Chronologie ———

private fun clamp(x: Float) = x.coerceIn(0f, 1f)

/** 0 avant [a], 1 après [b], doucement entre les deux. */
private fun ease(p: Float, a: Float, b: Float): Float {
    val x = clamp((p - a) / (b - a))
    return x * x * (3 - 2 * x)
}

/** L'apparition puis la disparition d'un élément « qui pousse » (bulle, étoile). */
private fun pop(p: Float) = ease(p, 0.30f, 0.42f) * (1 - ease(p, 0.86f, 0.96f))

private fun shifted(p: Float, delay: Float): Float {
    var q = (p - delay / PERIOD) % 1f
    if (q < 0f) q += 1f
    return q
}

/** Un trait qui se dessine, tient, puis s'efface par où il a commencé : (début, fin) à rogner. */
private fun trimOf(p: Float, delay: Float = 0f): Pair<Float, Float> {
    val q = shifted(p, delay)
    return ease(q, 0.84f, 1f) to ease(q, 0f, 0.35f)
}

/** Une valeur qui suit des images clés (instant, x, y), en douceur. */
private fun keyframes(p: Float, keys: List<Triple<Float, Float, Float>>): Offset {
    for (i in 1 until keys.size) {
        if (p <= keys[i].first) {
            val (t0, x0, y0) = keys[i - 1]
            val (t1, x1, y1) = keys[i]
            val e = if (t1 > t0) ease(p, t0, t1) else 1f
            return Offset(x0 + (x1 - x0) * e, y0 + (y1 - y0) * e)
        }
    }
    val last = keys.last()
    return Offset(last.second, last.third)
}

private class Film(
    val d: DrawScope, val ink: Color, val phase: Float, val march: Float, val still: Boolean, val measurer: TextMeasurer,
) {
    /** Là où en est le film, [seconds] d'AVANCE (la première image n'est pas un écran vide) ; immobile : l'image où tout se voit. */
    private fun at(ahead: Float): Float = if (still) 0.6f else (phase + ahead / PERIOD) % 1f

    private fun board() {
        for (row in 0 until 3) for (col in 0 until 3) {
            d.drawRect(ink.copy(alpha = if ((row + col) % 2 == 0) 0.22f else 0.09f), Offset(col * 28f, row * 28f), Size(28f, 28f))
        }
    }

    private fun target(col: Int, row: Int) {
        val pulse = 0.65f + 0.35f * cos((if (still) 0f else phase * PERIOD) * 2f * PI.toFloat() / 1.8f)
        d.drawRect(ink.copy(alpha = 0.5f * pulse), Offset(col * 28f, row * 28f), Size(28f, 28f))
    }

    private fun dashed() = PathEffect.dashPathEffect(floatArrayOf(4f, 5f), -march * 18f)

    private fun piece(painter: Painter, x: Float, y: Float) {
        d.withTransform({ translate(x, y) }) { with(painter) { draw(Size(28f, 28f)) } }
    }

    private fun trimmed(path: Path, from: Float, to: Float): Path {
        val m = PathMeasure(); m.setPath(path, false)
        return Path().also { m.getSegment(m.length * from, m.length * to, it, true) }
    }

    private fun line(vararg pts: Float, curve: Boolean = false): Path = Path().apply {
        moveTo(pts[0], pts[1])
        if (curve) cubicTo(pts[2], pts[3], pts[4], pts[5], pts[6], pts[7]) else lineTo(pts[2], pts[3])
    }

    /** Un texte posé par son coin bas-gauche (« bottomLeading ») ou par son centre. */
    private fun label(text: String, x: Float, y: Float, sizePx: Float, color: Color, weight: FontWeight, center: Boolean = false) {
        with(d) {
            val style = TextStyle(fontSize = sizePx.toSp(), fontWeight = weight, color = color)
            val r = measurer.measure(text, style)
            val topLeft = if (center) Offset(x - r.size.width / 2f, y - r.size.height / 2f) else Offset(x, y - r.size.height)
            drawText(r, topLeft = topLeft)
        }
    }

    private fun bubble(text: String, c: Offset, radius: Float, color: Color, scale: Float) {
        if (scale <= 0.01f) return
        d.withTransform({ scale(scale, scale, c) }) {
            drawCircle(Color.White, radius, c)
            label(text, c.x, c.y, 12f, color, FontWeight.Bold, center = true)
        }
    }

    private fun tag(text: String, dot: Offset, box: androidx.compose.ui.geometry.Rect, color: Color, scale: Float) {
        if (scale <= 0.01f) return
        d.withTransform({ scale(scale, scale, box.center) }) {
            drawCircle(Color.White, 4.5f, dot)
            drawRoundRect(Color.White, box.topLeft, box.size, CornerRadius(7.5f))
            label(text, box.center.x, box.center.y, 10.5f, color, FontWeight.Bold, center = true)
        }
    }

    fun play(pawn: Painter) {
        val p = at(1.4f)
        d.withTransform({ translate(14f, 5f); rotate(-5f, Offset(42f, 42f)) }) {
            board(); target(1, 0)
            drawLine(ink, Offset(42f, 54f), Offset(42f, 16f), 2.6f, StrokeCap.Round, dashed())
            val lift = -56f * (ease(p, 0.12f, 0.36f) - ease(p, 0.82f, 0.94f))
            piece(pawn, 28f, 56f + lift)
        }
    }

    fun puzzles(knight: Painter) {
        val p = at(1.6f)
        d.withTransform({ translate(14f, 5f) }) {
            board(); target(2, 1)
            val path = Path().apply { moveTo(14f, 70f); lineTo(70f, 70f); lineTo(70f, 42f) }
            drawPath(path, ink, style = Stroke(2.4f, cap = StrokeCap.Round, join = StrokeJoin.Round, pathEffect = dashed()))
            val hop = keyframes(p, listOf(Triple(0f, 0f, 0f), Triple(0.12f, 0f, 0f), Triple(0.28f, 28f, -40f), Triple(0.40f, 56f, -28f),
                Triple(0.82f, 56f, -28f), Triple(0.94f, 0f, 0f), Triple(1f, 0f, 0f)))
            piece(knight, hop.x, 56f + hop.y)
            // L'étincelle sur la case gagnante.
            val sparkle = pop(shifted(at(1.9f), 0.2f))
            if (sparkle > 0.01f) {
                val c = Offset(80f, 33f)
                val pts = listOf(0f to -9f, 2.6f to -2.6f, 9f to 0f, 2.6f to 2.6f, 0f to 9f, -2.6f to 2.6f, -9f to 0f, -2.6f to -2.6f)
                val star = Path()
                pts.forEachIndexed { i, (x, y) -> if (i == 0) star.moveTo(c.x + x * sparkle, c.y + y * sparkle) else star.lineTo(c.x + x * sparkle, c.y + y * sparkle) }
                star.close()
                drawPath(star, Color.White)
            }
        }
    }

    fun openings() {
        val p = at(1.5f)
        d.withTransform({ translate(8f, 5f) }) {
            val curves = listOf(
                line(10f, 47f, 28f, 47f, 30f, 22f, 48f, 22f, curve = true) to 0f,
                line(10f, 47f, 48f, 47f) to 0.12f,
                line(10f, 47f, 28f, 47f, 30f, 72f, 48f, 72f, curve = true) to 0.24f,
                line(52f, 22f, 66f, 22f, 68f, 10f, 84f, 10f, curve = true) to 0.45f,
                line(52f, 22f, 66f, 22f, 68f, 34f, 84f, 34f, curve = true) to 0.55f,
            )
            for ((path, delay) in curves) {
                val (from, to) = trimOf(p, delay)
                if (to > from) drawPath(trimmed(path, from, to), ink, style = Stroke(2.2f, cap = StrokeCap.Round))
            }
            listOf(
                Triple(Offset(10f, 47f), 6f, 1f), Triple(Offset(50f, 22f), 4.6f, 1f), Triple(Offset(50f, 47f), 4.6f, 0.6f),
                Triple(Offset(50f, 72f), 4.6f, 0.6f), Triple(Offset(87f, 10f), 4f, 0.85f), Triple(Offset(87f, 34f), 4f, 0.85f),
            ).forEach { (c, r, a) -> drawCircle(ink.copy(alpha = a), r, c) }
            listOf(Triple("e4", 4f to 66f, 1f), Triple("e5", 40f to 14f, 1f), Triple("c5", 42f to 86f, 0.8f),
                Triple("Cf3", 78f to 6f, 1f), Triple("Fc4", 76f to 52f, 1f))
                .forEach { (t, xy, a) -> label(t, xy.first, xy.second, 9.5f, ink.copy(alpha = a), FontWeight.SemiBold) }
            bubble("12", Offset(92f, 68f), 11f, Color(0.17f, 0.37f, 0.75f), pop(at(1.9f)))
        }
    }

    fun analysis() {
        val p = at(1.5f)
        val pts = listOf(0f to 62f, 14f to 58f, 28f to 52f, 40f to 55f, 56f to 26f, 68f to 30f, 82f to 78f, 96f to 72f, 112f to 76f)
        val curve = Path().apply { pts.forEachIndexed { i, (x, y) -> if (i == 0) moveTo(x, y) else lineTo(x, y) } }
        val area = Path().apply { addPath(curve); lineTo(112f, 94f); lineTo(0f, 94f); close() }
        d.drawLine(ink.copy(alpha = 0.35f), Offset(0f, 52f), Offset(112f, 52f), 1.2f, pathEffect = PathEffect.dashPathEffect(floatArrayOf(3f, 4f)))
        d.drawPath(area, Brush.verticalGradient(listOf(ink.copy(alpha = 0.45f), ink.copy(alpha = 0f)), startY = 26f, endY = 94f))
        val (from, to) = trimOf(p)
        if (to > from) d.drawPath(trimmed(curve, from, to), ink, style = Stroke(2.6f, cap = StrokeCap.Round, join = StrokeJoin.Round))
        val good = pop(at(1.9f))
        val bad = pop(shifted(at(1.9f), 0.1f))
        tag("!!", Offset(pts[4].first, pts[4].second), androidx.compose.ui.geometry.Rect(42f, 2f, 70f, 17f), Color(0.11f, 0.56f, 0.29f), good)
        tag("??", Offset(pts[6].first, pts[6].second), androidx.compose.ui.geometry.Rect(68f, 58f, 96f, 73f), Color(0.85f, 0.22f, 0.18f), bad)
    }
}
