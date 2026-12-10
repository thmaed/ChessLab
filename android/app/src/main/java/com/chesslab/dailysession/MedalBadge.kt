package com.chesslab.dailysession

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/**
 * La médaille DESSINÉE (2.8) : un disque à deux tons, deux pans de ruban, et le nombre de jours gravé au centre — on la
 * reconnaît sans se fier à la couleur. Trois états : obtenue (pleine), prochaine (contour + anneau qui se remplit, comme
 * celui de la séance du jour), à venir (contour). Pendant de `MedalBadge.swift`, mêmes proportions (64 × 76).
 */
@Composable
fun MedalBadge(
    medal: StreakMedal,
    modifier: Modifier = Modifier,
    status: MedalHistory.Status = MedalHistory.Status.Earned,
    /** Largeur ; la hauteur suit (76/64). */
    size: Dp = 64.dp,
) {
    val earned = status == MedalHistory.Status.Earned
    Box(modifier.size(size, size * 76f / 64f), contentAlignment = Alignment.TopCenter) {
        Canvas(Modifier.size(size, size * 76f / 64f)) {
            val u = this.size.width / 64f
            fun point(x: Float, y: Float) = Offset(x * u, y * u)
            if (earned) {
                val ribbon = Path().apply {
                    moveTo(20 * u, 44 * u); lineTo(13 * u, 75 * u); lineTo(24 * u, 67 * u); lineTo(32 * u, 75 * u); lineTo(32 * u, 44 * u); close()
                    moveTo(44 * u, 44 * u); lineTo(51 * u, 75 * u); lineTo(40 * u, 67 * u); lineTo(32 * u, 75 * u); lineTo(32 * u, 44 * u); close()
                }
                drawPath(ribbon, medal.rim)
                drawCircle(medal.rim, radius = 28 * u, center = point(32f, 30f))
                drawCircle(medal.face, radius = 22 * u, center = point(32f, 30f))
            } else {
                val line = maxOf(1.5f * density, 2 * u)
                drawCircle(Color.White.copy(alpha = 0.2f), radius = 28 * u - line / 2, center = point(32f, 30f), style = Stroke(line))
                if (status is MedalHistory.Status.Next) {
                    val arc = maxOf(2f * density, 3 * u)
                    drawArc(
                        medal.face, startAngle = -90f, sweepAngle = 360f * status.progress.coerceIn(0f, 1f), useCenter = false,
                        topLeft = point(5f, 3f), size = Size(54 * u, 54 * u), style = Stroke(arc, cap = StrokeCap.Round),
                    )
                }
            }
        }
        // Le nombre de jours : illisible en très petit (ligne de l'accueil), où la forme suffit.
        if (size >= 26.dp) {
            val u = size.value / 64f
            // Taille en dp convertie en sp SANS l'échelle de police : le nombre fait partie du dessin.
            val fontSp = with(LocalDensity.current) { ((if (medal.days >= 100) 15f else 20f) * u).dp.toSp() }
            Box(Modifier.offset(y = size * 2f / 64f).size(size * 56f / 64f), contentAlignment = Alignment.Center) {
                Text(
                    "${medal.days}", fontSize = fontSp, fontWeight = FontWeight.ExtraBold,
                    color = if (earned) medal.ink else Color.White.copy(alpha = 0.6f), maxLines = 1,
                )
            }
        }
    }
}
