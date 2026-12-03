package com.chesslab.twoplayer

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AllInclusive
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.TableRestaurant
import androidx.compose.material.icons.filled.Autorenew
import androidx.compose.material.icons.filled.FlagCircle
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.ScreenRotation
import androidx.compose.material.icons.filled.Speed
import androidx.compose.material.icons.filled.SwapHoriz
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material.icons.filled.Tune
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import com.chesslab.library.PlayerName
import com.chesslab.R
import com.chesslab.play.TimeLimitSection
import com.chesslab.play.rememberTimeLimit
import com.chesslab.ui.BasicTextFieldWithPlaceholder
import com.chesslab.ui.CardShape
import com.chesslab.ui.ChipButton
import com.chesslab.ui.Palette
import com.chesslab.ui.SettingsSection
import com.chesslab.ui.accentGradient

/**
 * La configuration d'une partie à deux. Pendant de `TwoPlayerSetupView`.
 *
 * Elle existe pour une raison qui n'a rien d'esthétique : **les noms**. Une
 * partie rangée dans la bibliothèque sous « Blancs — Noirs » se confond avec
 * toutes les autres ; sous « Thierry — Camille », on la retrouve. Et les noms
 * sont MÉMORISÉS d'une partie sur l'autre : deux joueurs récurrents ne les
 * retapent pas à chaque fois.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
fun TwoPlayerSetupScreen(
    /** La position imposée par un autre mode, ou `null` pour une partie neuve. */
    startFen: String? = null,
    /** Reprendre la partie à deux laissée en cours. */
    onResume: () -> Unit = {},
    onStart: (TwoPlayerSettings) -> Unit,
) {
    val context = LocalContext.current
    // La partie à deux en cours : « Commencer » l'EFFACERAIT, l'écran le dit d'abord — il ne le faisait
    // pas (relevé le 16/11/2026, des deux côtés). Même dialogue que le mode Jouer (`NewGameScreen`).
    // Pendant de `TwoPlayerSetupView` + `ReplaceGameAlert`.
    val autosaves by remember { com.chesslab.library.LibraryDatabase.get(context).autosaves().all() }
        .collectAsState(initial = emptyList())
    val resumable = autosaves.firstOrNull { it.mode == "twoPlayer" }
    var confirmReplace by remember { mutableStateOf(false) }
    // Les réglages d'usine portent des noms VIDES : au tout premier
    // lancement, on les remplit avec « Blancs » / « Noirs » dans la langue
    // active plutôt que de laisser deux champs vides. Un nom déjà enregistré,
    // lui, reste intouché — c'est ce que la personne a tapé une fois.
    val saved = remember { TwoPlayerSettingsStore.load(context) }
    val defaultWhite = stringResource(R.string.color_white)
    val defaultBlack = stringResource(R.string.color_black)
    var white by remember { mutableStateOf(PlayerName.display(context, saved?.whiteName) ?: defaultWhite) }
    var black by remember { mutableStateOf(PlayerName.display(context, saved?.blackName) ?: defaultBlack) }
    var rotation by remember { mutableStateOf(saved?.rotation ?: TwoPlayerSettings.RotationMode.faceToFace) }
    val timeLimit = rememberTimeLimit(
        saved?.timeControlId ?: "none", saved?.customMinutes ?: 15, saved?.customIncrementSeconds ?: 0, "twoPlayer",
    )

    fun launchNew() {
        val settings = TwoPlayerSettings(
            whiteName = white.trim().ifEmpty { defaultWhite },
            blackName = black.trim().ifEmpty { defaultBlack },
            rotation = rotation,
            timeControlId = timeLimit.effectiveId,
            customMinutes = timeLimit.customMinutes,
            customIncrementSeconds = timeLimit.customIncrement,
            startFen = startFen,
        )
        timeLimit.remember()
        TwoPlayerSettingsStore.save(context, settings)
        onStart(settings)
    }

    if (confirmReplace) {
        androidx.compose.material3.AlertDialog(
            onDismissRequest = { confirmReplace = false },
            title = { Text(stringResource(R.string.setup_replace_title)) },
            text = { Text(stringResource(R.string.setup_replace_message, resumable?.moveList?.size ?: 0)) },
            confirmButton = {
                androidx.compose.material3.TextButton(
                    onClick = { confirmReplace = false; onResume() },
                    modifier = Modifier.testTag("remplacer-reprendre"),
                ) { Text(stringResource(R.string.home_resume_title)) }
            },
            dismissButton = {
                Row {
                    androidx.compose.material3.TextButton(onClick = { confirmReplace = false }) { Text(stringResource(R.string.setup_replace_cancel)) }
                    androidx.compose.material3.TextButton(
                        onClick = { confirmReplace = false; launchNew() },
                        modifier = Modifier.testTag("remplacer-confirmer"),
                    ) { Text(stringResource(R.string.setup_replace_confirm)) }
                }
            },
        )
    }

    Column(Modifier.fillMaxSize()) {
      Column(
        Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
      ) {
        // Face à face (03/12/2026) : deux panneaux, un par camp, le nom en grand ; un médaillon sur la jointure inverse les couleurs.
        // Retaper deux noms pour les échanger est la friction typique d'une revanche décidée sur place. Pendant de `playersDuel` (iOS).
        PlayersDuel(white, black, { white = it }, { black = it }) {
            val swap = white; white = black; black = swap
        }

        SettingsSection(stringResource(R.string.two_setup_rotation), Icons.Default.ScreenRotation, Palette.violet) {
            RotationTiles(rotation) { rotation = it }
        }

        TimeLimitSection(timeLimit, Palette.warning)

        Spacer(Modifier.height(4.dp))
      }

      // Le bouton reste EN BAS et toujours visible, comme sur « Nouvelle
      // partie » : c'est la seule action de l'écran, elle ne doit pas se
      // mériter en défilant. (Sur iOS il vit dans la barre de navigation,
      // au même titre : toujours sous les yeux.)
      Box(
          Modifier
              .fillMaxWidth()
              .background(Palette.background.copy(alpha = 0.94f))
              .padding(horizontal = 16.dp, vertical = 14.dp)
      ) {
          Text(
              stringResource(R.string.setup_start),
              fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Palette.background,
              modifier = Modifier
                  .fillMaxWidth()
                  .clip(CircleShape)
                  .background(com.chesslab.ui.tintedActionGradient(Palette.info))
                  .clickable { if (resumable != null) confirmReplace = true else launchNew() }
                  .padding(vertical = 14.dp)
                  .testTag("commencer"),
              textAlign = androidx.compose.ui.text.style.TextAlign.Center,
          )
      }
    }
}

@Composable
private fun PlayersDuel(white: String, black: String, onWhite: (String) -> Unit, onBlack: (String) -> Unit, onSwap: () -> Unit) {
    Box(Modifier.fillMaxWidth()) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            PlayerPanel(true, stringResource(R.string.color_white), white, "nom-blancs", Modifier.weight(1f), onWhite)
            PlayerPanel(false, stringResource(R.string.color_black), black, "nom-noirs", Modifier.weight(1f), onBlack)
        }
        Icon(
            Icons.Default.SwapHoriz, stringResource(R.string.two_setup_swap), tint = Palette.background,
            modifier = Modifier.align(Alignment.TopCenter).offset(y = 82.dp).size(40.dp)
                .border(3.dp, Palette.background, CircleShape).clip(CircleShape)
                .background(com.chesslab.ui.tintGradient(Palette.info))
                .clickable(onClick = onSwap).padding(9.dp).testTag("inverser-couleurs"),
        )
    }
}

/** Un camp : sa pastille blanche ou noire, son nom en grand (étiquette au-dessus, jamais seulement en filigrane). */
@Composable
private fun PlayerPanel(isWhite: Boolean, label: String, value: String, tag: String, modifier: Modifier, onChange: (String) -> Unit) {
    val shape = androidx.compose.foundation.shape.RoundedCornerShape(24.dp)
    val ink = if (isWhite) androidx.compose.ui.graphics.Color.White else androidx.compose.ui.graphics.Color.Black
    Column(
        modifier.clip(shape)
            .background(androidx.compose.ui.graphics.Brush.verticalGradient(
                if (isWhite) listOf(androidx.compose.ui.graphics.Color.White.copy(alpha = 0.18f), androidx.compose.ui.graphics.Color.White.copy(alpha = 0.04f))
                else listOf(androidx.compose.ui.graphics.Color.Black.copy(alpha = 0.45f), androidx.compose.ui.graphics.Color.Black.copy(alpha = 0.12f))))
            .border(1.dp, androidx.compose.ui.graphics.Color.White.copy(alpha = if (isWhite) 0.28f else 0.14f), shape)
            .padding(horizontal = 14.dp, vertical = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(Modifier.size(44.dp).clip(CircleShape).background(ink)
            .border(1.5.dp, if (isWhite) androidx.compose.ui.graphics.Color.Black.copy(alpha = 0.15f) else androidx.compose.ui.graphics.Color.White.copy(alpha = 0.6f), CircleShape))
        Text(label.uppercase(), fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Palette.textTertiary)
        Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.Center) {
            if (value.isEmpty()) Text(label, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary, maxLines = 1)
            androidx.compose.foundation.text.BasicTextField(
                value = value, onValueChange = onChange, singleLine = true,
                textStyle = androidx.compose.ui.text.TextStyle(
                    color = Palette.textPrimary, fontSize = 18.sp, fontWeight = FontWeight.SemiBold, textAlign = androidx.compose.ui.text.style.TextAlign.Center,
                ),
                cursorBrush = androidx.compose.ui.graphics.SolidColor(Palette.accent),
                modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp).testTag(tag),
            )
        }
        Box(Modifier.fillMaxWidth().height(1.dp).background(Palette.stroke))
    }
}

/** L'orientation en trois tuiles ; la phrase qui explique le choix est celle de la tuile allumée. Pendant de `orientationTile` (iOS). */
@Composable
private fun RotationTiles(selected: TwoPlayerSettings.RotationMode, onPick: (TwoPlayerSettings.RotationMode) -> Unit) {
    val options = listOf(
        Triple(TwoPlayerSettings.RotationMode.faceToFace, R.string.two_rotation_face to R.string.two_rotation_face_note, Icons.Default.Autorenew),
        Triple(TwoPlayerSettings.RotationMode.fixed, R.string.two_rotation_fixed to R.string.two_rotation_fixed_note, Icons.Default.People),
        Triple(TwoPlayerSettings.RotationMode.tabletop, R.string.two_rotation_table to R.string.two_rotation_table_note, Icons.Default.TableRestaurant),
    )
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            options.forEach { (mode, texts, icon) ->
                val on = selected == mode
                val shape = androidx.compose.foundation.shape.RoundedCornerShape(16.dp)
                Column(
                    Modifier.weight(1f).heightIn(min = 84.dp).clip(shape)
                        .then(if (on) Modifier.background(com.chesslab.ui.tintGradient(Palette.violet)) else Modifier.background(Palette.surfaceElevated).border(1.dp, Palette.stroke, shape))
                        .clickable { onPick(mode) }.padding(horizontal = 6.dp, vertical = 10.dp).testTag("rotation-${mode.name}"),
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center,
                ) {
                    val ink = if (on) Palette.background else Palette.textSecondary
                    Icon(icon, null, tint = ink, modifier = Modifier.size(24.dp))
                    Spacer(Modifier.height(8.dp))
                    Text(stringResource(texts.first), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = ink, maxLines = 2,
                        textAlign = androidx.compose.ui.text.style.TextAlign.Center)
                }
            }
        }
        val note = options.first { it.first == selected }.second.second
        Text(stringResource(note), fontSize = 13.sp, color = Palette.textSecondary)
    }
}

/** Un nombre qu'on règle à la main, entre deux bornes. */
@Composable
private fun Stepper(title: String, value: Int, range: IntRange, tag: String, onChange: (Int) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(title, fontSize = 13.sp, color = Palette.textPrimary, modifier = Modifier.weight(1f))
        listOf("−" to -1, "+" to 1).forEach { (glyph, delta) ->
            Text(
                glyph, fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Palette.accent,
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Palette.surfaceElevated)
                    .clickable { onChange((value + delta).coerceIn(range)) }
                    .padding(horizontal = 14.dp, vertical = 4.dp)
                    .testTag("$tag-$delta"),
            )
            if (delta == -1) {
                Text(
                    "$value", fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                    color = Palette.textPrimary,
                    modifier = Modifier.padding(horizontal = 12.dp).testTag(tag),
                )
            }
        }
    }
}
