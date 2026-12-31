package com.chesslab.ui

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.scale
import androidx.compose.ui.composed
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.animation.core.animateFloat
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Casino
import androidx.compose.runtime.getValue
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.sp

/**
 * Les pièces communes de l'identité visuelle, portées de `Theme.swift`.
 *
 * Elles ne servent pas qu'à décorer : ce sont elles qui font qu'un écran
 * ANDROID ressemble au même écran sur iPhone. Chaque valeur — rayon, opacité,
 * taille — vient de la source Swift, pas d'un à-peu-près.
 */

/** Le dégradé d'accent signature (émeraude → sarcelle), en diagonale. */
val accentGradient: Brush
    get() = Brush.linearGradient(listOf(Palette.accent, Palette.accentSecondary))

/**
 * Le dégradé du bouton d'action plein d'un mode (C4, 24/10/2026) : la teinte du
 * mode vers sa version assombrie, comme `PrimaryActionBar` d'iOS.
 */
fun tintedActionGradient(tint: Color): Brush =
    Brush.linearGradient(listOf(tint, tint.copy(alpha = 0.72f)))

/** Le dégradé d'une carte : une lumière très légère en haut. */
val cardGradient: Brush
    get() = Brush.verticalGradient(
        listOf(Palette.surfaceElevated.copy(alpha = 0.9f), Palette.surface)
    )

/** Une teinte vers sa version assombrie — le fond des pastilles d'icône. */
fun tintGradient(color: Color): Brush =
    Brush.linearGradient(listOf(color, color.copy(alpha = 0.72f)))

/** Rayon des cartes (18) et des contrôles (14), comme `Theme.cardShape`. */
val CardShape = RoundedCornerShape(18.dp)
val ControlShape = RoundedCornerShape(14.dp)

/**
 * La pastille d'icône colorée : un carré arrondi rempli d'un dégradé de la
 * teinte, avec un liseré lumineux en haut qui lui donne le volume d'une
 * surface bombée, et le glyphe en SOMBRE — pas en blanc — pour qu'il tranche
 * sur la couleur.
 */
@Composable
fun IconBadge(
    icon: ImageVector,
    tint: Color,
    size: Dp = 48.dp,
    enabled: Boolean = true,
) {
    Box(
        Modifier
            .size(size)
            .clip(RoundedCornerShape(size * 0.3f))
            .then(
                if (enabled) Modifier.background(tintGradient(tint))
                else Modifier.background(Color.White.copy(alpha = 0.06f))
            )
            .border(
                1.dp,
                Brush.verticalGradient(
                    listOf(Color.White.copy(alpha = 0.38f), Color.White.copy(alpha = 0.02f))
                ),
                RoundedCornerShape(size * 0.3f),
            ),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            icon, contentDescription = null,
            tint = if (enabled) Palette.background else Palette.textTertiary,
            modifier = Modifier.requiredSize(size * 0.52f * iconScale(icon)),
        )
    }
}

/**
 * L'intitulé d'une section : un petit trait en dégradé d'accent, puis le titre
 * en capitales espacées. C'est ce qui rythme les écrans longs.
 */
@Composable
fun SectionHeader(
    title: String,
    modifier: Modifier = Modifier,
    /** Pastille teintée devant le titre (C3, 24/10/2026) — comme `SettingsSection` et `filterGroup` d'iOS. */
    icon: ImageVector? = null,
    tint: Color = Palette.accent,
) {
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        if (icon != null) {
            Box(
                Modifier.size(22.dp).clip(RoundedCornerShape(6.dp)).background(tint.copy(alpha = 0.14f)),
                contentAlignment = Alignment.Center,
            ) { Icon(icon, null, tint = tint, modifier = Modifier.size(13.dp)) }
        } else {
            Box(
                Modifier
                    .size(width = 18.dp, height = 3.dp)
                    .clip(CircleShape)
                    .background(accentGradient)
            )
        }
        Spacer(Modifier.width(8.dp))
        Text(
            title.uppercase(),
            fontSize = 13.sp,
            fontWeight = FontWeight.SemiBold,
            letterSpacing = 0.5.sp,
            color = Palette.textSecondary,
        )
    }
}

/**
 * Le bouton rond de la barre d'outils (Aide, Progression, Réglages).
 *
 * Une couleur par fonction plutôt qu'un gris commun : l'accueil y gagne en
 * gaieté ce qu'il perd en hiérarchie, et les trois restent distincts.
 */
@Composable
fun CircleIconButton(
    icon: ImageVector,
    label: String,
    /** `null` : le style NEUTRE (glyphe clair, fond sombre) des trois boutons de l'accueil, comme iOS (01/12/2026). */
    tint: Color?,
    tag: String,
    modifier: Modifier = Modifier,
    /** Le diamètre du rond DESSINÉ : 34 dp ; 42 dp dans la capsule de l'en-tête de l'accueil (30/12/2026). */
    size: androidx.compose.ui.unit.Dp = 34.dp,
    /**
     * Le côté de la case TOUCHABLE autour du rond ; `null` : le rond seul. L'accueil en demande 48 dp, la zone de
     * toucher que Material recommande (30/12/2026, retour de NauKlau ; pendant du `hitSize` de
     * `toolbarCircleButton`, 44 points côté iOS).
     */
    hitSize: androidx.compose.ui.unit.Dp? = null,
    onClick: () -> Unit,
) {
    val circle = Modifier
        .size(size)
        .clip(CircleShape)
        .background(tint?.copy(alpha = 0.16f) ?: Palette.surfaceElevated.copy(alpha = 0.92f))
        .border(1.dp, tint?.copy(alpha = 0.5f) ?: Palette.stroke, CircleShape)
    val glyph = when {
        size >= 40.dp -> 20.dp
        size < 32.dp -> 15.dp
        else -> 17.dp
    }
    if (hitSize == null) {
        Box(modifier.then(circle).clickable(onClick = onClick).testTag(tag), contentAlignment = Alignment.Center) {
            Icon(icon, label, tint = tint ?: Palette.textPrimary.copy(alpha = 0.82f), modifier = Modifier.size(glyph))
        }
    } else {
        // La case répond au doigt, le rond n'est que le dessin posé en son centre.
        Box(
            modifier.size(hitSize).clip(CircleShape).clickable(onClick = onClick).testTag(tag),
            contentAlignment = Alignment.Center,
        ) {
            Box(circle, contentAlignment = Alignment.Center) {
                Icon(icon, label, tint = tint ?: Palette.textPrimary.copy(alpha = 0.82f), modifier = Modifier.size(glyph))
            }
        }
    }
}

/**
 * La bordure d'une carte : la teinte du mode en haut à gauche, le trait neutre
 * en bas à droite. Elle accroche la lumière au lieu d'être un liseré uniforme.
 */
fun Modifier.tintedCardBorder(tint: Color, enabled: Boolean = true, shape: RoundedCornerShape = CardShape) =
    border(
        1.dp,
        Brush.linearGradient(
            listOf(tint.copy(alpha = if (enabled) 0.48f else 0.10f), Palette.stroke)
        ),
        shape,
    )

/** Le liseré neutre des surfaces ordinaires. */
fun Modifier.subtleBorder(shape: RoundedCornerShape = CardShape) =
    border(BorderStroke(1.dp, Palette.stroke), shape)

/**
 * L'en-tête d'une section de réglages : une petite pastille teintée qui porte
 * l'icône, puis le titre en capitales. Pendant de `SettingsSection`.
 */
@Composable
fun SettingsSection(
    title: String,
    icon: ImageVector? = null,
    tint: Color = Palette.accent,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (icon != null) {
                // Teinte pâle et icône colorée — le langage « au repos » des
                // puces — plutôt que la pastille pleine : un en-tête n'est pas
                // un élément actif.
                Box(
                    Modifier
                        .size(22.dp)
                        .clip(RoundedCornerShape(6.dp))
                        .background(tint.copy(alpha = 0.14f)),
                    contentAlignment = Alignment.Center,
                ) { Icon(icon, null, tint = tint, modifier = Modifier.size(13.dp)) }
            } else {
                Box(Modifier.size(width = 18.dp, height = 3.dp).clip(CircleShape).background(accentGradient))
            }
            Spacer(Modifier.width(8.dp))
            Text(
                title.uppercase(), fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                letterSpacing = 0.4.sp, color = Palette.textSecondary,
            )
        }
        Column(
            Modifier
                .fillMaxWidth()
                .clip(CardShape)
                .background(cardGradient)
                .subtleBorder()
                .padding(14.dp),
            content = content,
        )
    }
}

/**
 * La puce de choix : capsule pleine en dégradé d'accent quand elle est
 * choisie, surface élevée sinon. C'est le contrôle « un parmi n » de l'app.
 */
@Composable
fun ChipButton(
    label: String,
    selected: Boolean,
    modifier: Modifier = Modifier,
    icon: ImageVector? = null,
    /** Une pastille pleine (blanche ou noire) à la place de l'icône — les puces de couleur. */
    disc: Color? = null,
    /**
     * La couleur du groupe. Elle remplit la puce quand elle est choisie et
     * teinte son icône sinon — c'est ce qui distingue trois rangées de filtres
     * empilées (niveau, phase, thème) sans avoir à lire leurs en-têtes. Même
     * paramètre que le `FilterChip` d'iOS ; Android les peignait toutes en vert.
     */
    tint: Color = Palette.accent,
    /** Grisée et sans effet : le filtre ne retiendrait rien (ex. « Ratés » quand il n'y en a aucun). */
    enabled: Boolean = true,
    onClick: () -> Unit,
) {
    Row(
        modifier
            .alpha(if (enabled) 1f else 0.35f)
            .clip(CircleShape)
            .then(
                if (selected) Modifier.background(tintGradient(tint))
                else Modifier.background(tint.copy(alpha = 0.10f)).border(1.dp, tint.copy(alpha = 0.28f), CircleShape)
            )
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (disc != null) {
            Box(Modifier.size(14.dp).clip(CircleShape).background(disc).border(1.dp, Color.White.copy(alpha = 0.7f), CircleShape))
            Spacer(Modifier.width(6.dp))
        } else if (icon != null) {
            Icon(
                icon, null, modifier = Modifier.size(15.dp),
                tint = if (selected) Palette.background else tint,
            )
            Spacer(Modifier.width(6.dp))
        }
        Text(
            label, fontSize = 14.sp, fontWeight = FontWeight.Medium, maxLines = 1,
            color = if (selected) Palette.background else Palette.textPrimary,
        )
    }
}

/**
 * Les couleurs d'un interrupteur, à la palette de l'app.
 *
 * Material 3 peint un `Switch` sans couleurs explicites en VIOLET — sa teinte
 * primaire par défaut, qui n'est celle d'aucun autre élément de l'app. Trois
 * écrans (Réglages, Laboratoire, éditeur de position) avaient donc des
 * interrupteurs violets à côté de ceux, verts, des écrans de partie.
 */
@Composable
fun chessLabSwitchColors(tint: Color = Palette.accent): androidx.compose.material3.SwitchColors =
    androidx.compose.material3.SwitchDefaults.colors(
        checkedTrackColor = tint,
        checkedThumbColor = Palette.background,
        checkedBorderColor = Color.Transparent,
        uncheckedTrackColor = Palette.surfaceElevated,
        uncheckedThumbColor = Palette.textTertiary,
        uncheckedBorderColor = Palette.stroke,
        disabledCheckedTrackColor = tint.copy(alpha = 0.35f),
        disabledCheckedThumbColor = Palette.background.copy(alpha = 0.6f),
        disabledUncheckedTrackColor = Palette.surface,
        disabledUncheckedThumbColor = Palette.textTertiary.copy(alpha = 0.5f),
    )

/**
 * Les couleurs d'un curseur, à la palette — et SANS graduations.
 *
 * Material 3 dessine un point par pas dès qu'on lui donne `steps` : sur un
 * curseur de 50 ms à 5 s par pas de 50, cela fait quatre-vingt-dix-huit points
 * qui transforment la piste en pointillé illisible. Le pas reste utile pour la
 * valeur, jamais pour le décor — il se fait donc dans `onValueChange`, et les
 * graduations sont rendues transparentes ici.
 */
@Composable
fun chessLabSliderColors(tint: Color = Palette.accent): androidx.compose.material3.SliderColors =
    androidx.compose.material3.SliderDefaults.colors(
        thumbColor = tint,
        activeTrackColor = tint,
        inactiveTrackColor = Palette.surfaceElevated,
        activeTickColor = Color.Transparent,
        inactiveTickColor = Color.Transparent,
        disabledThumbColor = Palette.textTertiary,
        disabledActiveTrackColor = Palette.textTertiary.copy(alpha = 0.4f),
        disabledInactiveTrackColor = Palette.surface,
    )

/** Une rangée à bascule : le libellé, puis l'interrupteur. */
@Composable
fun ToggleRow(label: String, checked: Boolean, tag: String = "", tint: Color = Palette.accent, onChange: (Boolean) -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            // TOUTE la ligne bascule, pas seulement le petit interrupteur :
            // viser un rectangle de 50 dp sur 30 quand la phrase juste à côté
            // ne répond pas est une gêne inutile, et iOS coche la ligne
            // entière.
            .clickable { onChange(!checked) }
            .padding(vertical = 2.dp)
            .testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, fontSize = 14.sp, color = Palette.textPrimary, modifier = Modifier.weight(1f))
        Spacer(Modifier.width(12.dp))
        androidx.compose.material3.Switch(
            checked = checked, onCheckedChange = onChange,
            colors = chessLabSwitchColors(tint),
        )
    }
}

/**
 * Une carte d'entrée : pastille d'icône, titre, sous-titre, chevron.
 *
 * C'est le langage des écrans de CHOIX (Analyser, Variantes) : chaque ligne
 * annonce où elle mène et ce qu'elle demande, là où une liste de mots obligeait
 * à deviner.
 */
@Composable
fun EntryCard(
    title: String,
    subtitle: String,
    icon: ImageVector,
    tint: Color,
    tag: String,
    enabled: Boolean = true,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    Row(
        modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(cardGradient)
            .tintedCardBorder(tint, enabled)
            .clickable(enabled = enabled, onClick = onClick)
            .padding(14.dp)
            .testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconBadge(icon, tint, 42.dp, enabled)
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(
                title, fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                color = if (enabled) Palette.textPrimary else Palette.textTertiary,
            )
            Text(subtitle, fontSize = 12.sp, color = Palette.textSecondary)
        }
    }
}

/**
 * Un champ de saisie nu, avec sa consigne quand il est vide.
 *
 * `OutlinedTextField` de Material apporte son propre cadre, son étiquette
 * flottante et ses couleurs : dans une barre de recherche déjà dessinée, tout
 * cela se contrarie. Ici, le texte et rien d'autre.
 */
@Composable
fun BasicTextFieldWithPlaceholder(
    value: String,
    placeholder: String,
    modifier: Modifier = Modifier,
    /** Le repère va sur le CHAMP, pas sur la boîte : un test qui vise la boîte
     *  ne trouve pas de quoi prendre le focus. */
    tag: String = "",
    onChange: (String) -> Unit,
) {
    Box(modifier, contentAlignment = Alignment.CenterStart) {
        if (value.isEmpty()) {
            Text(placeholder, fontSize = 14.sp, color = Palette.textTertiary, maxLines = 1)
        }
        androidx.compose.foundation.text.BasicTextField(
            value = value,
            onValueChange = onChange,
            singleLine = true,
            textStyle = androidx.compose.ui.text.TextStyle(
                color = Palette.textPrimary, fontSize = 14.sp,
            ),
            cursorBrush = androidx.compose.ui.graphics.SolidColor(Palette.accent),
            modifier = Modifier.fillMaxWidth().padding(vertical = 14.dp).testTag(tag),
        )
    }
}

/**
 * Un écran sans contenu (03/12/2026) : l'icône dans un grand badge teinté qui respire, un titre, une phrase, et les gestes utiles
 * dessous. Pendant de `EmptyStateView` (iOS).
 */
@Composable
fun EmptyStateBlock(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    body: String? = null,
    modifier: Modifier = Modifier,
    tint: androidx.compose.ui.graphics.Color = Palette.accent,
    actions: @Composable androidx.compose.foundation.layout.ColumnScope.() -> Unit = {},
) {
    val reduce = rememberReduceMotion()
    val breathe by androidx.compose.animation.core.rememberInfiniteTransition(label = "souffle").animateFloat(
        0.96f, 1.06f,
        androidx.compose.animation.core.infiniteRepeatable(androidx.compose.animation.core.tween(2400), androidx.compose.animation.core.RepeatMode.Reverse),
        label = "souffle",
    )
    androidx.compose.foundation.layout.Column(
        modifier.fillMaxWidth().padding(horizontal = 32.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(Modifier.size(132.dp), contentAlignment = Alignment.Center) {
            Box(Modifier.size(132.dp).graphicsLayer { val k = if (reduce) 1f else breathe; scaleX = k; scaleY = k }
                .background(tint.copy(alpha = 0.10f), androidx.compose.foundation.shape.CircleShape))
            Box(Modifier.size(100.dp).background(tint.copy(alpha = 0.16f), androidx.compose.foundation.shape.CircleShape))
            IconBadge(icon, tint, size = 64.dp)
        }
        Text(title, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary,
            textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        if (body != null) {
            Text(body, fontSize = 14.sp, color = Palette.textSecondary, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
        }
        actions()
    }
}

/**
 * Le choix de la couleur en TROIS TUILES (03/12/2026) : une pastille blanche, une noire, deux flèches pour « Aléatoire ». Un seul
 * choix à la fois ; la tuile choisie se remplit de la teinte. Pendant de `ColorChoiceTiles` (iOS). Repères : `couleur-<nom>`.
 */
@Composable
fun ColorChoiceTiles(
    options: List<Triple<String, String, androidx.compose.ui.graphics.Color?>>,
    selected: String,
    tint: androidx.compose.ui.graphics.Color,
    onPick: (String) -> Unit,
) {
    androidx.compose.foundation.layout.Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        options.forEach { (name, label, disc) ->
            val on = selected == name
            val shape = androidx.compose.foundation.shape.RoundedCornerShape(16.dp)
            androidx.compose.foundation.layout.Column(
                Modifier.weight(1f).heightIn(min = 74.dp).clip(shape)
                    .then(if (on) Modifier.background(tintGradient(tint)) else Modifier.background(Palette.surfaceElevated).border(1.dp, Palette.stroke, shape))
                    .clickable { onPick(name) }.testTag("couleur-$name").padding(vertical = 10.dp),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center,
            ) {
                val ink = if (on) Palette.background else Palette.textSecondary
                if (disc != null) {
                    Box(Modifier.size(26.dp).clip(androidx.compose.foundation.shape.CircleShape).background(disc)
                        .border(1.5.dp, androidx.compose.ui.graphics.Color.White.copy(alpha = if (disc == androidx.compose.ui.graphics.Color.Black) 0.7f else 0.15f),
                            androidx.compose.foundation.shape.CircleShape))
                } else {
                    Icon(Icons.Default.Casino, null, tint = ink, modifier = Modifier.size(26.dp))
                }
                androidx.compose.foundation.layout.Spacer(Modifier.height(8.dp))
                Text(label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = ink, maxLines = 1)
            }
        }
    }
}

/**
 * La force du moteur : le chiffre en grand (« Elo » dessous), puis le curseur. Pendant de `StrengthPanel` (iOS) ; repères
 * `niveau` et `curseur-niveau` conservés. Ne remplace pas `LevelSlider`, que « Nouvelle partie » garde.
 */
@Composable
fun StrengthPanel(
    valueLabel: String, value: Double, range: ClosedFloatingPointRange<Float>, tint: androidx.compose.ui.graphics.Color,
    lowLabel: String, highLabel: String, note: String?, onChange: (Double) -> Unit,
) {
    androidx.compose.foundation.layout.Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        androidx.compose.foundation.layout.Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(valueLabel, fontSize = 46.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary, maxLines = 1,
                modifier = Modifier.testTag("niveau"))
            Text("Elo", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tint)
        }
        androidx.compose.material3.Slider(
            value = value.toFloat().coerceIn(range.start, range.endInclusive),
            onValueChange = { onChange(((it / 10).let { v -> kotlin.math.round(v) } * 10).toDouble().coerceIn(range.start.toDouble(), range.endInclusive.toDouble())) },
            valueRange = range, colors = chessLabSliderColors(tint), modifier = Modifier.testTag("curseur-niveau"),
        )
        androidx.compose.foundation.layout.Row {
            Text(lowLabel, fontSize = 12.sp, color = Palette.textTertiary)
            androidx.compose.foundation.layout.Spacer(Modifier.weight(1f))
            Text(highLabel, fontSize = 12.sp, color = Palette.textTertiary)
        }
        note?.let { Text(it, fontSize = 11.sp, color = Palette.textTertiary) }
    }
}



/**
 * Retourne une icône DIRECTIONNELLE qui n'a pas de version « auto-miroir » (|< et >| : début et fin) quand la langue
 * se lit de droite à gauche (arabe). Les chevrons, eux, passent par `Icons.AutoMirrored`.
 */
fun Modifier.mirrorIfRtl(): Modifier = composed {
    if (androidx.compose.ui.platform.LocalLayoutDirection.current == androidx.compose.ui.unit.LayoutDirection.Rtl)
        this.scale(scaleX = -1f, scaleY = 1f)
    else this
}

/**
 * Tout ce qui porte la PARTIE dans le temps reste de gauche à droite, dans toutes les langues, comme l'échiquier
 * (a1 en bas à gauche) et la notation : les flèches « précédent / suivant » et leur curseur, le fil des coups.
 * En arabe, un ruban qui se lisait de droite à gauche faisait pointer « suivant » vers le début de la partie.
 * Les icônes auto-miroir (`Icons.AutoMirrored`) et `mirrorIfRtl` lisent ce sens : dedans, elles ne se retournent plus.
 * Les boutons de retour et les chevrons de liste, eux, se retournent toujours. Pendant de `gameTimeline()` (iOS).
 */
@androidx.compose.runtime.Composable
fun GameTimeline(content: @androidx.compose.runtime.Composable () -> Unit) {
    androidx.compose.runtime.CompositionLocalProvider(
        androidx.compose.ui.platform.LocalLayoutDirection provides androidx.compose.ui.unit.LayoutDirection.Ltr,
        content = content,
    )
}
