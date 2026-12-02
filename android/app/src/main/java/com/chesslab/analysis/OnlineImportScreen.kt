package com.chesslab.analysis

import android.app.Application
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ErrorOutline
import androidx.compose.material.icons.filled.HourglassBottom
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.compose.viewModel
import com.chesslab.R
import com.chesslab.library.GameSignature
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.ChipButton
import com.chesslab.ui.Palette
import com.chesslab.ui.ReadableColumn
import com.chesslab.ui.accentGradient
import com.chesslab.ui.tintGradient
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

enum class OnlineImportPhase { Form, Loading, List, Done }

/**
 * L'état de l'import en ligne : site, pseudo, liste, filtres, sélection, bilan. Pendant d'`OnlineImportViewModel`
 * (iOS) — mêmes règles : tout ce qui est visible et nouveau est coché d'emblée, une partie déjà rangée ne se coche pas.
 */
class OnlineImportViewModel(app: Application) : AndroidViewModel(app) {
    var provider by mutableStateOf(OnlineProvider.Lichess); private set
    var username by mutableStateOf("")
    var phase by mutableStateOf(OnlineImportPhase.Form); private set
    var error by mutableStateOf<OnlineGamesError?>(null); private set
    var games by mutableStateOf<List<OnlineGame>>(emptyList()); private set
    var known by mutableStateOf<Set<String>>(emptySet()); private set
    var selected by mutableStateOf<Set<String>>(emptySet()); private set
    var filter by mutableStateOf(OnlineGameFilter()); private set
    var added by mutableStateOf(0); private set
    var duplicates by mutableStateOf(0); private set
    var newestPgn by mutableStateOf<String?>(null); private set
    /** Un import part : un second toucher n'en lance pas un deuxième (02/12/2026). */
    var importing by mutableStateOf(false); private set

    private val prefs = app.getSharedPreferences("online_import", android.content.Context.MODE_PRIVATE)
    private val service = OnlineGamesService()

    init { username = remembered(OnlineProvider.Lichess) }

    private fun remembered(provider: OnlineProvider) = prefs.getString("username.${provider.name}", "").orEmpty()

    val visible: List<OnlineGame> get() = filter.apply(games)
    val canSearch: Boolean get() = provider.isValid(username.trim()) && phase != OnlineImportPhase.Loading
    val selectedCount: Int get() = visible.count { it.id in selected }
    val canImport: Boolean get() = selectedCount > 0 && !importing
    val selectableCount: Int get() = visible.count { it.id !in known }

    fun pick(provider: OnlineProvider) {
        if (provider == this.provider) return
        this.provider = provider
        username = remembered(provider)
        error = null
    }

    fun setSpeed(speed: OnlineSpeed?) { filter = filter.copy(speed = speed); resetSelection() }
    fun setOutcome(outcome: OnlineOutcome?) { filter = filter.copy(outcome = outcome); resetSelection() }

    private fun resetSelection() { selected = visible.filter { it.id !in known }.map { it.id }.toSet() }

    fun toggle(game: OnlineGame) {
        if (game.id in known) return
        selected = if (game.id in selected) selected - game.id else selected + game.id
    }

    fun selectAll(on: Boolean) { if (on) resetSelection() else selected = emptySet() }

    fun search() {
        if (!canSearch) return
        val name = username.trim()
        error = null
        phase = OnlineImportPhase.Loading
        viewModelScope.launch {
            try {
                val found = service.games(provider, name)
                val existing = withContext(Dispatchers.IO) {
                    LibraryDatabase.get(getApplication()).games().allOnce().mapNotNull { GameSignature.of(it.pgn) }.toSet()
                }
                receive(found, existing)
            } catch (e: OnlineGamesException) {
                error = e.error
                phase = OnlineImportPhase.Form
            }
        }
    }

    /** Les parties trouvées : celles dont la signature est déjà en bibliothèque ne se cochent pas. */
    fun receive(found: List<OnlineGame>, existing: Set<String>) {
        games = found
        known = found.filter { game -> GameSignature.of(PgnSanitizer.sanitize(game.pgn))?.let { it in existing } == true }.map { it.id }.toSet()
        filter = OnlineGameFilter()
        prefs.edit().putString("username.${provider.name}", username.trim()).apply()
        resetSelection()
        phase = OnlineImportPhase.List
    }

    fun backToForm() { phase = OnlineImportPhase.Form; error = null }

    fun importSelection() {
        val chosen = visible.filter { it.id in selected }
        if (chosen.isEmpty() || importing) return
        importing = true
        // Le pseudo est retenu : le camp de chaque partie importée se reconnaît ensuite sans question.
        PlayerIdentity.addName(getApplication(), username.trim())
        viewModelScope.launch {
            val outcome = withContext(Dispatchers.IO) {
                importPgnText(chosen.joinToString("\n\n") { it.pgn }, LibraryDatabase.get(getApplication()).games())
            }
            added = outcome?.added ?: 0
            duplicates = outcome?.duplicates ?: 0
            newestPgn = chosen.firstOrNull()?.let { PgnSanitizer.sanitize(it.pgn) }
            importing = false
            phase = OnlineImportPhase.Done
        }
    }
}

private fun OnlineProvider.tint(): Color = if (this == OnlineProvider.Lichess) Palette.info else Palette.accent

@Composable
fun OnlineImportScreen(
    onOpenLibrary: () -> Unit,
    onAnalyze: (String) -> Unit,
    model: OnlineImportViewModel = viewModel(),
) {
    when (model.phase) {
        OnlineImportPhase.Form, OnlineImportPhase.Loading -> FormPage(model)
        OnlineImportPhase.List -> ListPage(model)
        OnlineImportPhase.Done -> DonePage(model, onOpenLibrary, onAnalyze)
    }
}

// ---- Formulaire

@Composable
private fun FormPage(model: OnlineImportViewModel) {
    val tint = model.provider.tint()
    ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(18.dp),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OnlineProvider.entries.forEach { provider ->
                ProviderCard(provider, selected = model.provider == provider, modifier = Modifier.weight(1f)) { model.pick(provider) }
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(stringResource(R.string.online_username), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
            OutlinedTextField(
                value = model.username,
                onValueChange = { model.username = it },
                placeholder = {
                    Text(stringResource(if (model.provider == OnlineProvider.Lichess) R.string.online_placeholder_lichess else R.string.online_placeholder_chesscom),
                        color = Palette.textTertiary)
                },
                singleLine = true,
                textStyle = androidx.compose.ui.text.TextStyle(fontSize = 18.sp, fontWeight = FontWeight.Medium, color = Palette.textPrimary),
                keyboardOptions = KeyboardOptions(
                    capitalization = androidx.compose.ui.text.input.KeyboardCapitalization.None, autoCorrectEnabled = false,
                    imeAction = ImeAction.Search,
                ),
                keyboardActions = KeyboardActions(onSearch = { model.search() }),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = tint, unfocusedBorderColor = Palette.stroke,
                    focusedContainerColor = Palette.surfaceElevated, unfocusedContainerColor = Palette.surfaceElevated,
                    cursorColor = tint,
                ),
                shape = RoundedCornerShape(14.dp),
                modifier = Modifier.fillMaxWidth().testTag("en-ligne-pseudo"),
            )
            model.error?.let { error ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Icon(Icons.Default.ErrorOutline, null, tint = Palette.warning, modifier = Modifier.size(16.dp))
                    Text(errorText(error, model.provider), fontSize = 13.sp, color = Palette.warning, modifier = Modifier.testTag("en-ligne-erreur"))
                }
            }
        }
        val loading = model.phase == OnlineImportPhase.Loading
        Row(
            Modifier.fillMaxWidth().clip(CircleShape).background(tintGradient(tint))
                .clickable(enabled = model.canSearch) { model.search() }
                .padding(vertical = 15.dp).testTag("en-ligne-chercher"),
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            val alpha = if (model.canSearch || loading) 1f else 0.4f
            if (loading) {
                CircularProgressIndicator(Modifier.size(18.dp), color = Palette.background, strokeWidth = 2.dp)
            } else {
                Icon(Icons.Default.Search, null, tint = Palette.background.copy(alpha = alpha), modifier = Modifier.size(20.dp))
            }
            Spacer(Modifier.width(8.dp))
            Text(
                stringResource(if (loading) R.string.online_searching else R.string.online_search),
                fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.background.copy(alpha = alpha),
            )
        }
        // La promesse, dite avant le geste : ce qui part, et vers qui.
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.Top) {
            Icon(Icons.Default.Lock, null, tint = Palette.textTertiary, modifier = Modifier.size(14.dp).padding(top = 2.dp))
            Text(stringResource(R.string.online_notice, model.provider.host), fontSize = 12.sp, color = Palette.textTertiary)
        }
    }
}

@Composable
private fun errorText(error: OnlineGamesError, provider: OnlineProvider): String = when (error) {
    OnlineGamesError.InvalidUsername -> stringResource(R.string.online_err_invalid)
    OnlineGamesError.NotFound -> stringResource(R.string.online_err_notfound, provider.displayName)
    OnlineGamesError.RateLimited -> stringResource(R.string.online_err_rate)
    OnlineGamesError.Unreachable -> stringResource(R.string.online_err_unreachable, provider.displayName)
    OnlineGamesError.NoGames -> stringResource(R.string.online_err_nogames)
}

@Composable
private fun ProviderCard(provider: OnlineProvider, selected: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val color = provider.tint()
    Column(
        modifier
            .clip(RoundedCornerShape(20.dp))
            .background(if (selected) color.copy(alpha = 0.12f) else Palette.surface)
            .border(BorderStroke(if (selected) 2.dp else 1.dp, if (selected) color else Palette.stroke), RoundedCornerShape(20.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 18.dp)
            .testTag(if (provider == OnlineProvider.Lichess) "en-ligne-lichess" else "en-ligne-chesscom"),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Box(
            Modifier.size(56.dp).clip(RoundedCornerShape(17.dp))
                .then(if (selected) Modifier.background(tintGradient(color)) else Modifier.background(color.copy(alpha = 0.14f))),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                if (provider == OnlineProvider.Lichess) "♞" else "♟︎", fontSize = 30.sp,
                color = if (selected) Palette.background else color,
            )
        }
        Text(provider.displayName, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
    }
}

// ---- Liste

@Composable
private fun ListPage(model: OnlineImportViewModel) {
    val tint = model.provider.tint()
    Column(Modifier.fillMaxSize()) {
        ReadableColumn(Modifier.weight(1f)) {
            LazyColumn(
                Modifier.fillMaxSize().padding(horizontal = 20.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                item { Spacer(Modifier.height(2.dp)); Filters(model, tint) }
                item {
                    Row(Modifier.fillMaxWidth().padding(top = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("${model.provider.displayName} · ${model.username}", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
                        Spacer(Modifier.weight(1f))
                        val all = model.selectedCount == model.selectableCount
                        Text(
                            stringResource(if (all) R.string.online_select_none else R.string.online_select_all),
                            fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = tint,
                            modifier = Modifier.clickable { model.selectAll(!all) }.padding(4.dp).testTag("en-ligne-tout"),
                        )
                    }
                }
                items(model.visible, key = { it.id }) { game -> GameRow(game, model, tint) }
                if (model.visible.isEmpty()) {
                    item {
                        Text(stringResource(R.string.online_no_match), fontSize = 14.sp, color = Palette.textSecondary,
                            modifier = Modifier.fillMaxWidth().padding(top = 30.dp), textAlign = TextAlign.Center)
                    }
                }
                item { Spacer(Modifier.height(8.dp)) }
            }
        }
        Column(
            Modifier.fillMaxWidth().background(Palette.background).padding(horizontal = 20.dp, vertical = 10.dp),
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            val enabled = model.canImport
            Text(
                stringResource(R.string.online_import_n, model.selectedCount),
                fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.background.copy(alpha = if (enabled) 1f else 0.4f),
                textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().clip(CircleShape).background(tintGradient(tint))
                    .clickable(enabled = enabled) { model.importSelection() }.padding(vertical = 15.dp).testTag("en-ligne-importer"),
            )
            Text(stringResource(R.string.online_change_user), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Palette.textSecondary,
                modifier = Modifier.clickable { model.backToForm() }.padding(4.dp))
        }
    }
}

@Composable
private fun Filters(model: OnlineImportViewModel, tint: Color) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            ChipButton(stringResource(R.string.online_all), model.filter.speed == null, tint = tint) { model.setSpeed(null) }
            OnlineSpeed.entries.forEach { speed ->
                ChipButton(stringResource(speed.labelRes), model.filter.speed == speed, tint = tint, icon = speed.icon) {
                    model.setSpeed(if (model.filter.speed == speed) null else speed)
                }
            }
        }
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            ChipButton(stringResource(R.string.online_all_results), model.filter.outcome == null, tint = tint) { model.setOutcome(null) }
            OnlineOutcome.entries.forEach { outcome ->
                ChipButton(stringResource(outcome.labelRes), model.filter.outcome == outcome, tint = outcome.tint()) {
                    model.setOutcome(if (model.filter.outcome == outcome) null else outcome)
                }
            }
        }
    }
}

@Composable
private fun GameRow(game: OnlineGame, model: OnlineImportViewModel, tint: Color) {
    val isKnown = game.id in model.known
    val isOn = game.id in model.selected
    Row(
        Modifier.fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(if (isOn) tint.copy(alpha = 0.10f) else Palette.surface)
            .border(1.dp, if (isOn) tint.copy(alpha = 0.6f) else Palette.stroke, RoundedCornerShape(16.dp))
            .clickable { model.toggle(game) }
            .padding(12.dp)
            .testTag("en-ligne-partie"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        // Le côté qu'on jouait : un disque de la couleur de ses pièces.
        Box(Modifier.size(22.dp).clip(CircleShape).background(if (game.userIsWhite) Color.White else Color.Black).border(1.dp, Palette.stroke, CircleShape))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(game.opponent, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                color = if (isKnown) Palette.textTertiary else Palette.textPrimary)
            Text(subtitle(game), fontSize = 12.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        game.outcome?.let { outcome ->
            Text(
                outcome.symbol, fontSize = 15.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace,
                color = outcome.tint(), textAlign = TextAlign.Center,
                modifier = Modifier.width(30.dp).clip(CircleShape).background(outcome.tint().copy(alpha = 0.16f)).padding(vertical = 3.dp),
            )
        }
        if (isKnown) {
            Icon(Icons.Default.CheckCircle, stringResource(R.string.online_already), tint = Palette.textTertiary)
        } else {
            Icon(if (isOn) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked, null, tint = if (isOn) tint else Palette.textTertiary)
        }
    }
}

/** « Blitz · 30 nov. · Sicilian Defense ». */
@Composable
private fun subtitle(game: OnlineGame): String {
    val parts = mutableListOf<String>()
    game.speed?.let { parts += stringResource(it.labelRes) }
    game.dateMs?.let { parts += SimpleDateFormat("d MMM", Locale.getDefault()).format(Date(it)) }
    game.opening?.let { parts += it }
    return parts.joinToString(" · ")
}

private val OnlineSpeed.labelRes: Int
    get() = when (this) {
        OnlineSpeed.Bullet -> R.string.online_bullet
        OnlineSpeed.Blitz -> R.string.online_blitz
        OnlineSpeed.Rapid -> R.string.online_rapid
        OnlineSpeed.Classical -> R.string.online_classical
    }

private val OnlineSpeed.icon: androidx.compose.ui.graphics.vector.ImageVector
    get() = when (this) {
        OnlineSpeed.Bullet -> Icons.Default.Bolt
        OnlineSpeed.Blitz -> Icons.Default.LocalFireDepartment
        OnlineSpeed.Rapid -> Icons.Default.Timer
        OnlineSpeed.Classical -> Icons.Default.HourglassBottom
    }

private val OnlineOutcome.labelRes: Int
    get() = when (this) {
        OnlineOutcome.Win -> R.string.online_wins
        OnlineOutcome.Draw -> R.string.online_draws
        OnlineOutcome.Loss -> R.string.online_losses
    }

private val OnlineOutcome.symbol: String
    get() = when (this) {
        OnlineOutcome.Win -> "+"
        OnlineOutcome.Draw -> "="
        OnlineOutcome.Loss -> "−"
    }

private fun OnlineOutcome.tint(): Color = when (this) {
    OnlineOutcome.Win -> Palette.accent
    OnlineOutcome.Draw -> Palette.warning
    OnlineOutcome.Loss -> Palette.danger
}

// ---- Bilan

@Composable
private fun DonePage(model: OnlineImportViewModel, onOpenLibrary: () -> Unit, onAnalyze: (String) -> Unit) {
    ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(22.dp, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(Icons.Default.CheckCircle, null, tint = Palette.accent, modifier = Modifier.size(64.dp))
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(stringResource(R.string.online_added, model.added), fontSize = 20.sp, fontWeight = FontWeight.Bold,
                color = Palette.textPrimary, modifier = Modifier.testTag("en-ligne-ajoutees"))
            if (model.duplicates > 0) {
                Text(stringResource(R.string.online_duplicates, model.duplicates), fontSize = 14.sp, color = Palette.textSecondary)
            }
            Text(stringResource(R.string.online_done_hint), fontSize = 13.sp, color = Palette.textTertiary,
                textAlign = TextAlign.Center, modifier = Modifier.padding(top = 6.dp))
        }
        Column(verticalArrangement = Arrangement.spacedBy(10.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            val pgn = model.newestPgn
            if (pgn != null && model.added > 0) {
                Row(
                    Modifier.fillMaxWidth().clip(CircleShape).background(accentGradient).clickable { onAnalyze(pgn) }
                        .padding(vertical = 15.dp).testTag("en-ligne-analyser"),
                    horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Default.ShowChart, null, tint = Palette.background, modifier = Modifier.size(20.dp))
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(R.string.online_analyze_newest), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.background)
                }
            }
            Row(
                Modifier.fillMaxWidth().clip(CircleShape).background(Palette.surfaceElevated).border(1.dp, Palette.stroke, CircleShape)
                    .clickable(onClick = onOpenLibrary).padding(vertical = 15.dp).testTag("en-ligne-bibliotheque"),
                horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Default.MenuBook, null, tint = Palette.textPrimary, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.online_open_library), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
            }
            Text(stringResource(R.string.online_import_more), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Palette.textSecondary,
                modifier = Modifier.clickable { model.backToForm() }.padding(6.dp))
        }
    }
}
