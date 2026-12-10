package com.chesslab.dailysession

import androidx.compose.ui.graphics.Color
import com.chesslab.R

/**
 * C8 : les médailles de la série de jours d'entraînement. Pendant de
 * `StreakMedal` (iOS) — mêmes paliers, mêmes teintes.
 *
 * [face] : la face du disque (et la teinte du texte) ; [rim] : le bord et le ruban, le même métal plus sombre ;
 * [ink] : le nombre gravé. Chaque palier diffère aussi en CLARTÉ, pas seulement en teinte (avant la 2.8, le bronze et
 * l'or étaient deux orangés voisins).
 */
enum class StreakMedal(val days: Int, val nameRes: Int, val face: Color, val rim: Color, val ink: Color) {
    bronze(3, R.string.medal_bronze, Color(0.753f, 0.478f, 0.259f), Color(0.541f, 0.322f, 0.157f), Color(0.118f, 0.063f, 0.024f)),
    silver(7, R.string.medal_silver, Color(0.804f, 0.831f, 0.871f), Color(0.529f, 0.573f, 0.639f), Color(0.086f, 0.106f, 0.133f)),
    gold(30, R.string.medal_gold, Color(0.949f, 0.749f, 0.302f), Color(0.722f, 0.525f, 0.165f), Color(0.165f, 0.110f, 0.008f)),
    platinum(100, R.string.medal_platinum, Color(0.867f, 0.945f, 0.937f), Color(0.184f, 0.612f, 0.612f), Color(0.031f, 0.188f, 0.184f)),
    diamond(365, R.string.medal_diamond, Color(0.710f, 0.631f, 0.980f), Color(0.420f, 0.310f, 0.816f), Color(0.102f, 0.059f, 0.271f));

    /** La teinte du texte : celle de la face. */
    val color: Color get() = face

    companion object {
        /** La plus haute médaille méritée par une série, `null` sous trois jours. */
        fun earned(streak: Int): StreakMedal? = entries.lastOrNull { streak >= it.days }

        /** La prochaine à gagner, `null` une fois le diamant acquis. */
        fun next(streak: Int): StreakMedal? = entries.firstOrNull { streak < it.days }

        /** Vrai quand ce jour de série vient d'ATTEINDRE un palier. */
        fun isMilestone(streak: Int): Boolean = entries.any { it.days == streak }
    }
}
