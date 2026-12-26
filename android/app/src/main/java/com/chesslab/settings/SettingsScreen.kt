package com.chesslab.settings

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.ui.res.painterResource
import chesskit.Piece
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import chesskit.Position
import com.chesslab.ui.BoardTheme
import com.chesslab.ui.BoardView
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material.icons.filled.Category
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.Info
import androidx.compose.material.icons.filled.Abc
import androidx.compose.material.icons.filled.Language
import androidx.compose.material.icons.filled.Vibration
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material.icons.filled.Speed
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.VolumeUp
import com.chesslab.ui.IconBadge
import com.chesslab.ui.SettingsSection
import com.chesslab.ui.Palette
import androidx.compose.ui.res.stringResource
import com.chesslab.R
import androidx.compose.runtime.*

@Composable
fun SettingsScreen(
    onOpenLicences: () -> Unit = {},
    /** « Sources des données » : à quoi les ouvertures doivent leurs chiffres. */
    onOpenSources: () -> Unit = {},
    /** « Comment ça marche » : le même écran que le « ? » de l'accueil. */
    onOpenHelp: () -> Unit = {},
) {
    val context = LocalContext.current
    val settings by SettingsStore.state.collectAsState()

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(20.dp),
    ) {
        // L'ORDRE d'iOS (`SettingsView`) : la langue d'abord — c'est le
        // réglage qu'on vient changer —, puis ce qui se voit sur le
        // plateau, puis ce qui change la façon de travailler, et enfin
        // l'aide et les licences. L'aperçu suit le thème qu'il montre.
        SettingsSection(stringResource(R.string.settings_language), Icons.Default.Language) {
        val activity = LocalContext.current as? android.app.Activity
        var language by remember { mutableStateOf(AppLanguage.current(context)) }
        // Des pastilles qui se replient plutôt que six rangées (pendant de la rangée de pastilles d'iOS).
        @OptIn(androidx.compose.foundation.layout.ExperimentalLayoutApi::class)
        androidx.compose.foundation.layout.FlowRow(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            listOf(
                AppLanguage.system to R.string.settings_language_system,
                AppLanguage.french to R.string.settings_language_fr,
                AppLanguage.english to R.string.settings_language_en,
                AppLanguage.spanish to R.string.settings_language_es,
                AppLanguage.german to R.string.settings_language_de,
                AppLanguage.italian to R.string.settings_language_it,
                AppLanguage.portuguese to R.string.settings_language_pt,
                AppLanguage.portuguesePortugal to R.string.settings_language_pt_pt,
                AppLanguage.arabic to R.string.settings_language_ar,
            ).forEach { (value, label) ->
                LanguageChip(stringResource(label), value == language, "langue-${value.name}") {
                    language = value
                    AppLanguage.apply(context, value) { activity?.recreate() }
                }
            }
        }

        }

        // Le nom sous lequel on joue — juste sous la langue, comme sur iOS.
        // L'état du champ est LOCAL : lié directement au magasin, il se
        // ferait réécrire par les relectures en différé et perdrait des
        // frappes. On écrit à chaque changement, on ne relit jamais.
        SettingsSection(stringResource(R.string.settings_player_name), Icons.Default.Person) {
            var name by remember { mutableStateOf(settings.playerName) }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(
                    Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(10.dp))
                        .background(Palette.surfaceElevated)
                        .border(1.dp, Palette.stroke, RoundedCornerShape(10.dp))
                        .padding(horizontal = 12.dp),
                ) {
                    com.chesslab.ui.BasicTextFieldWithPlaceholder(
                        value = name,
                        placeholder = stringResource(R.string.you),
                        tag = "player-name",
                    ) {
                        val cleaned = SettingsStore.sanitizedPlayerName(it)
                        name = cleaned
                        SettingsStore.setPlayerName(context, cleaned)
                    }
                }
                Text(
                    stringResource(R.string.settings_player_name_hint),
                    fontSize = 12.sp, color = Palette.textTertiary,
                )
            }
        }

        // Une LIGNE par thème, avec ses VRAIES pièces posées dessus — comme
        // iOS. Android montrait des pastilles de deux couleurs, puis un grand
        // échiquier d'aperçu à part : deux endroits pour une seule question,
        // et aucun des deux ne disait à quoi ressemble une pièce sur ce thème.
        SettingsSection(stringResource(R.string.settings_board_theme), Icons.Default.Palette) {
            // Des VIGNETTES côte à côte (2.3, comme iOS) au lieu d'une liste : deux par ligne sur un téléphone,
            // toutes sur une rangée dès qu'il y a la place (tablette, écran déplié).
            val parLigne = if (androidx.compose.ui.platform.LocalConfiguration.current.screenWidthDp >= 600) 4 else 2
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                BoardTheme.all.chunked(parLigne).forEach { ligne ->
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        ligne.forEach { theme ->
                            PreviewTile(
                                theme, settings.pieceSetId, 4, stringResource(theme.labelRes),
                                theme.id == settings.boardThemeId, "theme-${theme.id}", Modifier.weight(1f),
                            ) { SettingsStore.setBoardTheme(context, theme.id) }
                        }
                        repeat(parLigne - ligne.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
            }
        }

                SettingsSection(stringResource(R.string.settings_piece_set), Icons.Default.Category) {
        // Trois vignettes sur une rangée, chacune avec SES pièces posées sur le thème courant.
        val themeCourant = BoardTheme.all.firstOrNull { it.id == settings.boardThemeId } ?: BoardTheme.all.first()
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf(
                "classic" to R.string.pieces_classic,
                "chessnut" to R.string.pieces_modern,
                "merida" to R.string.pieces_bold,
            ).forEach { (id, label) ->
                PreviewTile(
                    themeCourant, id, 3, stringResource(label),
                    id == settings.pieceSetId, "piece-$id", Modifier.weight(1f),
                ) { SettingsStore.setPieceSet(context, id) }
            }
        }

        }

        SettingsSection(stringResource(R.string.settings_notation), Icons.Default.Abc) {
        // Deux par ligne : à quatre de front, « Französisch » se coupait en
        // pleine syllabe (allemand, 2.3).
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            // Le libellé porte son propre EXEMPLE : « Cf3 » explique mieux que
            // n'importe quelle phrase ce que le réglage change.
            val exemples = mapOf(
                com.chesslab.settings.PieceNotation.french to "Cf3, Dxd5, O-O",
                com.chesslab.settings.PieceNotation.english to "Nf3, Qxd5, O-O",
                com.chesslab.settings.PieceNotation.spanish to "Cf3, Dxd5, O-O",
                com.chesslab.settings.PieceNotation.german to "Sf3, Dxd5, O-O",
                com.chesslab.settings.PieceNotation.italian to "Cf3, Dxd5, O-O",
                com.chesslab.settings.PieceNotation.portuguese to "Cf3, Dxd5, O-O",
            )
            // « Automatique » d'abord (défaut) : la notation suit la langue de l'app ; il montre l'exemple de
            // la notation qu'IL donnerait — pas celui du choix en cours (26/12/2026, vu sur le Galaxy : en
            // français, « Allemande » choisie, la tuile « Automatique » affichait « Sf3 »). Sept tuiles : trois
            // lignes pleines et une demie.
            (listOf<com.chesslab.settings.PieceNotation?>(null) + com.chesslab.settings.PieceNotation.entries)
                .map { it to exemples.getValue(it ?: SettingsStore.automaticNotation()) }
                .chunked(2).forEach { pair ->
              Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
              pair.forEach { (notation, exemple) ->
                val active = if (notation == null) settings.pieceNotationAuto
                    else !settings.pieceNotationAuto && settings.pieceNotation == notation
                Column(
                    Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (active) Palette.accent.copy(alpha = 0.18f) else Palette.surface)
                        .clickable { SettingsStore.setPieceNotation(context, notation) }
                        .padding(horizontal = 12.dp, vertical = 10.dp)
                        .testTag("notation-${notation?.name ?: "auto"}"),
                ) {
                    Text(
                        stringResource(
                            when (notation) {
                                null -> R.string.settings_language_system
                                com.chesslab.settings.PieceNotation.french -> R.string.settings_notation_french
                                com.chesslab.settings.PieceNotation.english -> R.string.settings_notation_english
                                com.chesslab.settings.PieceNotation.spanish -> R.string.settings_notation_spanish
                                com.chesslab.settings.PieceNotation.german -> R.string.settings_notation_german
                                com.chesslab.settings.PieceNotation.italian -> R.string.settings_notation_italian
                                com.chesslab.settings.PieceNotation.portuguese -> R.string.settings_notation_portuguese
                            }
                        ),
                        fontSize = 13.sp,
                        color = if (active) Palette.accent else Palette.textPrimary,
                    )
                    Text(exemple, fontSize = 11.sp, color = Palette.textTertiary)
                }
              }
              if (pair.size == 1) Spacer(Modifier.weight(1f))
              }
            }
        }

            Spacer(Modifier.height(6.dp))
            Text(
                stringResource(R.string.settings_notation_note),
                fontSize = 11.sp, color = Palette.textTertiary,
            )
        }

        SettingsSection(stringResource(R.string.progress_puzzles), Icons.Default.Extension) {
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            listOf(1 to R.string.settings_one_try, 3 to R.string.settings_three_tries).forEach { (n, label) ->
                Choice(stringResource(label), n == settings.puzzleAttempts, "essais-$n") {
                    SettingsStore.setPuzzleAttempts(context, n)
                }
            }
        }
            // La note d'iOS, et elle SEULE : Android en avait écrit une
            // seconde qui disait la même chose autrement, et deux phrases
            // jumelles l'une sous l'autre se lisent moins bien qu'une.
            Spacer(Modifier.height(6.dp))
            Text(
                stringResource(R.string.settings_puzzle_attempts_note),
                fontSize = 11.sp, color = Palette.textTertiary,
            )
            Spacer(Modifier.height(10.dp))
            Row(
                Modifier
                    .fillMaxWidth()
                    .testTag("theme-puzzle")
                    .clip(RoundedCornerShape(8.dp))
                    .background(Palette.surface)
                    .clickable { SettingsStore.setShowPuzzleTheme(context, !settings.showPuzzleTheme) }
                    .padding(horizontal = 12.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Switch(
                    checked = settings.showPuzzleTheme,
                    onCheckedChange = { SettingsStore.setShowPuzzleTheme(context, it) },
                    colors = com.chesslab.ui.chessLabSwitchColors(),
                )
                Spacer(Modifier.width(10.dp))
                Text(stringResource(R.string.settings_show_puzzle_theme), fontSize = 13.sp, color = Palette.textPrimary)
            }
            Spacer(Modifier.height(6.dp))
            Text(
                stringResource(R.string.settings_show_puzzle_theme_note),
                fontSize = 11.sp, color = Palette.textTertiary,
            )
        }

        // Sons et vibrations dans la MÊME section, comme iOS : ce sont les
        // deux façons dont l'app répond au doigt, et les séparer en faisait
        // deux réglages sans rapport.
        SettingsSection(stringResource(R.string.settings_feedback), Icons.Default.VolumeUp) {
        Row(
            Modifier
                .fillMaxWidth()
                .testTag("sons")
                .clip(RoundedCornerShape(8.dp))
                .background(Palette.surface)
                .clickable { SettingsStore.setSounds(context, !settings.soundsEnabled) }
                .padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Switch(
                checked = settings.soundsEnabled,
                onCheckedChange = { SettingsStore.setSounds(context, it) },
                colors = com.chesslab.ui.chessLabSwitchColors(),
            )
            Spacer(Modifier.width(10.dp))
            Column {
                Text(stringResource(R.string.settings_board_sounds), fontSize = 13.sp, color = Palette.textPrimary)
                Text(
                    stringResource(R.string.settings_sounds_note),
                    fontSize = 10.sp, color = Palette.textTertiary,
                )
            }
        }

        

            Spacer(Modifier.height(6.dp))

        Row(
            Modifier
                .fillMaxWidth()
                .testTag("haptique")
                .clip(RoundedCornerShape(8.dp))
                .background(Palette.surface)
                .clickable { SettingsStore.setHaptics(context, !settings.hapticsEnabled) }
                .padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Switch(
                checked = settings.hapticsEnabled,
                onCheckedChange = { SettingsStore.setHaptics(context, it) },
                colors = com.chesslab.ui.chessLabSwitchColors(),
            )
            Spacer(Modifier.width(10.dp))
            Column {
                Text(stringResource(R.string.settings_board_haptics), fontSize = 13.sp, color = Palette.textPrimary)
                Text(
                    stringResource(R.string.settings_haptics_note),
                    fontSize = 10.sp, color = Palette.textTertiary,
                )
            }
        }

        
        }

        SettingsSection(stringResource(R.string.settings_help), Icons.AutoMirrored.Filled.HelpOutline) {
            LinkRow(
                Icons.AutoMirrored.Filled.HelpOutline, stringResource(R.string.route_help),
                stringResource(R.string.settings_help_sub), "aide", onOpenHelp,
            )
        }

        // « À propos » : les licences, et les sources des données d'ouvertures — elles avaient leur propre
        // section « Ouvertures », qui ne servait à rien d'autre (retour du 16/11/2026, comme iOS).
        SettingsSection(stringResource(R.string.settings_about), Icons.Default.Info) {
            LinkRow(
                Icons.Default.Description, stringResource(R.string.licences_title),
                stringResource(R.string.settings_licences_subtitle), "licences", onOpenLicences,
            )
            LinkRow(
                Icons.Default.Description, stringResource(R.string.settings_sources),
                stringResource(R.string.settings_sources_subtitle), "sources", onOpenSources,
            )
        }

        // Le numéro de version, là où on le cherche — comme iOS (28/10/2026).
        val context = androidx.compose.ui.platform.LocalContext.current
        val version = remember {
            runCatching {
                val info = context.packageManager.getPackageInfo(context.packageName, 0)
                val code = if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode
                    else @Suppress("DEPRECATION") info.versionCode.toLong()
                "${info.versionName} ($code)"
            }.getOrDefault("?")
        }
        Text(
            stringResource(R.string.settings_version, version),
            fontSize = 12.sp, color = Palette.textTertiary,
            textAlign = androidx.compose.ui.text.style.TextAlign.Center,
            modifier = Modifier.fillMaxWidth().padding(top = 4.dp).testTag("version"),
        )

        Spacer(Modifier.height(12.dp))
    }
}

/** Une ligne qui MÈNE ailleurs : une icône, un titre, une explication, un chevron. */
@Composable
private fun LinkRow(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    subtitle: String,
    tag: String,
    onClick: () -> Unit,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(8.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 4.dp)
            .testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        IconBadge(icon, Palette.textSecondary, 34.dp)
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.Medium, color = Palette.textPrimary)
            Text(subtitle, fontSize = 11.sp, color = Palette.textTertiary)
        }
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, contentDescription = null, tint = Palette.textTertiary)
    }
}

private val remembered: Position get() = Position.standard

@Composable
private fun Section(title: String) {
    Text(
        title,
        fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary,
        modifier = Modifier.padding(bottom = 6.dp),
    )
}

/**
 * Une vignette de choix : quelques pièces RÉELLES sur les cases du thème, le libellé dessous, un contour et une
 * coche quand elle est choisie. Sert au thème du plateau et au jeu de pièces. Pendant de `selectableTile` (iOS).
 */
@Composable
private fun PreviewTile(
    theme: BoardTheme,
    pieceSetId: String,
    /** Combien de cases dans l'aperçu : 4 pour un thème, 3 pour un jeu de pièces (vignettes plus étroites). */
    cases: Int,
    label: String,
    selected: Boolean,
    tag: String,
    modifier: Modifier = Modifier,
    onPick: () -> Unit,
) {
    Column(
        modifier
            .testTag(tag)
            .clip(RoundedCornerShape(12.dp))
            .background(if (selected) Palette.accent.copy(alpha = 0.12f) else Palette.surface)
            .border(1.dp, if (selected) Palette.accent.copy(alpha = 0.6f) else Palette.stroke, RoundedCornerShape(12.dp))
            .selectable(selected = selected, role = androidx.compose.ui.semantics.Role.RadioButton, onClick = onPick)
            .padding(horizontal = 6.dp, vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(
            Modifier
                .clip(RoundedCornerShape(7.dp))
                .border(1.dp, Palette.stroke, RoundedCornerShape(7.dp))
        ) {
            val exemples = listOf(
                Piece.Color.white to Piece.Kind.king,
                Piece.Color.black to Piece.Kind.queen,
                Piece.Color.white to Piece.Kind.knight,
                Piece.Color.black to Piece.Kind.king,
            ).take(cases)
            exemples.forEachIndexed { index, (couleur, genre) ->
                Box(
                    Modifier
                        .size(28.dp)
                        .background(if (index % 2 == 0) theme.lightSquare else theme.darkSquare),
                    contentAlignment = Alignment.Center,
                ) {
                    Image(
                        painterResource(
                            com.chesslab.ui.drawableFor(Piece(genre, couleur, chesskit.Square.e1), pieceSetId)
                        ),
                        contentDescription = null,
                        modifier = Modifier.fillMaxSize().padding(3.dp),
                    )
                }
            }
        }
        Spacer(Modifier.height(6.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            if (selected) {
                Icon(Icons.Default.CheckCircle, null, tint = Palette.accent, modifier = Modifier.size(13.dp))
                Spacer(Modifier.width(4.dp))
            }
            Text(
                label, fontSize = 12.sp, maxLines = 1,
                overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
                color = if (selected) Palette.textPrimary else Palette.textSecondary,
                fontWeight = FontWeight.Medium,
            )
        }
    }
}

/**
 * Un choix parmi plusieurs (langue, jeu de pièces, nombre d'essais). Pendant des
 * rangées de choix d'iOS : le libellé, et une coche à droite sur le choix actif.
 *
 * Il portait un `RadioButton`, dont la zone tactile minimale de 48 dp faisait
 * des rangées de 67 dp là où iOS tient en 44 pt ; la rangée entière reste
 * touchable, et son rôle de bouton radio est dit à TalkBack par `selectable`.
 */
@Composable
private fun Choice(label: String, selected: Boolean, tag: String, onPick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .testTag(tag)
            .clip(RoundedCornerShape(8.dp))
            .background(if (selected) Palette.accent.copy(alpha = 0.12f) else Palette.surface)
            .selectable(selected = selected, role = androidx.compose.ui.semantics.Role.RadioButton, onClick = onPick)
            .padding(horizontal = 14.dp, vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            label, fontSize = 14.sp,
            color = if (selected) Palette.accent else Palette.textPrimary,
            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
            modifier = Modifier.weight(1f),
        )
        if (selected) {
            Icon(Icons.Default.CheckCircle, null, tint = Palette.accent, modifier = Modifier.size(18.dp))
        }
    }
}

/** Une pastille de choix de langue : capsule teintée quand elle est choisie. */
@Composable
private fun LanguageChip(label: String, selected: Boolean, tag: String, onPick: () -> Unit) {
    Box(
        Modifier
            .testTag(tag)
            .clip(RoundedCornerShape(50))
            .background(if (selected) Palette.accent.copy(alpha = 0.18f) else Palette.surface)
            .border(1.dp, if (selected) Palette.accent else Palette.stroke, RoundedCornerShape(50))
            .selectable(selected = selected, role = androidx.compose.ui.semantics.Role.RadioButton, onClick = onPick)
            .padding(horizontal = 16.dp, vertical = 9.dp),
    ) {
        Text(
            label, fontSize = 14.sp,
            color = if (selected) Palette.accent else Palette.textPrimary,
            fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Normal,
        )
    }
}

private val unusedColor: Color = Color.Transparent
