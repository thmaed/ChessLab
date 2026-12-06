package com.chesslab.analysis

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import android.app.Application
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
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
import androidx.compose.material.icons.filled.AllInclusive
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Contrast
import androidx.compose.material.icons.filled.DragHandle
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.EventAvailable
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.expandHorizontally
import androidx.compose.animation.shrinkHorizontally
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.RemoveCircle
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.FileDownload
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
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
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
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.expandVertically
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.shrinkVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material.icons.filled.Verified
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Tune
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.scale
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Dp
import kotlinx.coroutines.delay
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
    /** Les critères de la recherche : période, cadences, camp, adversaire, taille d'une page. Retenus d'une fois à l'autre. */
    var query by mutableStateOf(OnlineQuery()); private set
    /** Où reprendre pour charger plus ancien ; `null` : on a tout vu. */
    var next by mutableStateOf<OnlineCursor?>(null); private set
    var loadingMore by mutableStateOf(false); private set
    /** Chess.com se lit mois par mois : (faits, à faire, parties trouvées) pour le chargement. */
    var monthProgress by mutableStateOf<Triple<Int, Int, Int>?>(null); private set
    private var searchJob: kotlinx.coroutines.Job? = null
    /** Cache les parties déjà en bibliothèque : sur un compte de milliers de parties, on ne veut voir que le nouveau. */
    var hideKnown by mutableStateOf(false); private set
    private var existing: Set<String> = emptySet()

    private val prefs = app.getSharedPreferences("online_import", android.content.Context.MODE_PRIVATE)
    private val service = OnlineGamesService()

    init { username = remembered(OnlineProvider.Lichess); query = loadQuery() }

    private fun remembered(provider: OnlineProvider) = prefs.getString("username.${provider.name}", "").orEmpty()

    private fun loadQuery(): OnlineQuery {
        val parts = prefs.getString("query", "").orEmpty().split("|")
        if (parts.size != 4 && parts.size != 6) return OnlineQuery()
        val defaults = OnlineQuery()
        return OnlineQuery(
            period = OnlinePeriod.entries.firstOrNull { it.name == parts[0] } ?: OnlinePeriod.Quarter,
            speeds = parts[1].split(",").mapNotNull { n -> OnlineSpeed.entries.firstOrNull { it.name == n } }.toSet(),
            color = OnlineColor.entries.firstOrNull { it.name == parts[2] },
            pageSize = parts[3].toIntOrNull()?.takeIf { it in OnlineQuery.PAGE_SIZES } ?: 100,
            from = parts.getOrNull(4)?.toLongOrNull() ?: defaults.from,
            to = parts.getOrNull(5)?.toLongOrNull() ?: defaults.to,
        )
    }

    private fun update(change: (OnlineQuery) -> OnlineQuery) {
        query = change(query)
        prefs.edit().putString("query", "${query.period.name}|${query.speeds.joinToString(",") { it.name }}|${query.color?.name.orEmpty()}|${query.pageSize}|${query.from}|${query.to}").apply()
    }

    fun setPeriod(period: OnlinePeriod) = update { it.copy(period = period) }
    fun setQueryDates(from: Long, to: Long) = update { it.copy(from = from, to = to) }
    fun toggleSpeedCriterion(speed: OnlineSpeed) = update { it.copy(speeds = if (speed in it.speeds) it.speeds - speed else it.speeds + speed) }
    fun setColor(color: OnlineColor?) = update { it.copy(color = color) }
    fun setOpponent(text: String) = update { it.copy(opponent = text) }
    fun setPageSize(size: Int) = update { it.copy(pageSize = size) }
    fun toggleHideKnown() { hideKnown = !hideKnown; resetSelection() }

    val visible: List<OnlineGame> get() = filter.apply(if (hideKnown) games.filter { it.id !in known } else games)
    /** Gagnées, nulles, perdues parmi TOUTES les parties trouvées : la jauge de l'en-tête de la liste. */
    val tally: Triple<Int, Int, Int>
        get() = Triple(games.count { it.outcome == OnlineOutcome.Win }, games.count { it.outcome == OnlineOutcome.Draw }, games.count { it.outcome == OnlineOutcome.Loss })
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

    /** La liste, rangée par mois (du plus récent au plus ancien). */
    val visibleGroups: List<OnlineMonthGroup> get() = OnlineGrouping.byMonth(visible)

    fun setDates(from: Long?, to: Long?) { filter = filter.copy(from = from, to = to); resetSelection() }

    /** Les parties nouvelles d'un mois : celles qu'on peut cocher. */
    fun selectable(group: OnlineMonthGroup): List<OnlineGame> = group.games.filter { it.id !in known }
    fun selectedCount(group: OnlineMonthGroup): Int = selectable(group).count { it.id in selected }

    /** Un toucher sur l'en-tête d'un mois : tout cocher, ou tout décocher si tout l'est déjà. */
    fun toggle(group: OnlineMonthGroup) {
        val games = selectable(group)
        if (games.isEmpty()) return
        val ids = games.map { it.id }.toSet()
        selected = if (games.all { it.id in selected }) selected - ids else selected + ids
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
        monthProgress = null
        searchJob = viewModelScope.launch {
            try {
                existing = withContext(Dispatchers.IO) {
                    LibraryDatabase.get(getApplication()).games().allOnce().mapNotNull { GameSignature.of(it.pgn) }.toSet()
                }
                val page = service.page(provider, name, query) { done, total, found -> monthProgress = Triple(done, total, found) }
                receive(page.games, existing)
                next = page.next
            } catch (e: OnlineGamesException) {
                error = e.error
                phase = OnlineImportPhase.Form
            }
            monthProgress = null
        }
    }

    /** Charge la page plus ancienne et l'ajoute au bas de la liste : les parties déjà vues ne reviennent pas. */
    fun loadMore() {
        val cursor = next ?: return
        if (loadingMore) return
        loadingMore = true
        monthProgress = null
        viewModelScope.launch {
            try {
                val page = service.page(provider, username.trim(), query, cursor) { done, total, found -> monthProgress = Triple(done, total, found) }
                append(page.games)
                next = page.next
            } catch (e: OnlineGamesException) {
                error = e.error
            } finally {
                loadingMore = false
                monthProgress = null
            }
        }
    }

    /** Ajoute des parties plus anciennes ; les nouvelles sont cochées, le reste de la sélection ne bouge pas. */
    fun append(more: List<OnlineGame>) {
        val seen = games.map { it.id }.toSet()
        val fresh = more.filter { it.id !in seen }
        games = games + fresh
        known = known + fresh.filter { game -> GameSignature.of(PgnSanitizer.sanitize(game.pgn))?.let { it in existing } == true }.map { it.id }
        selected = selected + fresh.filter { it.id !in known && filter.apply(listOf(it)).isNotEmpty() }.map { it.id }
    }

    /** Les parties trouvées : celles dont la signature est déjà en bibliothèque ne se cochent pas. */
    fun receive(found: List<OnlineGame>, existing: Set<String>) {
        this.existing = existing
        next = null
        games = found
        known = found.filter { game -> GameSignature.of(PgnSanitizer.sanitize(game.pgn))?.let { it in existing } == true }.map { it.id }.toSet()
        filter = OnlineGameFilter()
        // Les parties DÉJÀ dans la bibliothèque ne se cochent pas : mêlées aux autres, elles faisaient des lignes sombres inertes
        // (03/12/2026). Masquées d'emblée dès qu'il y en a ; la puce « Nouvelles seulement » les rend.
        hideKnown = known.isNotEmpty() && known.size < found.size
        prefs.edit().putString("username.${provider.name}", username.trim()).apply()
        resetSelection()
        phase = OnlineImportPhase.List
    }

    fun backToForm() { phase = OnlineImportPhase.Form; error = null }

    /** Annule la recherche en cours : retour aux critères, rien n'est gardé. */
    fun cancelSearch() { searchJob?.cancel(); searchJob = null; monthProgress = null; phase = OnlineImportPhase.Form }

    /** La flèche REVIENT D'UNE ÉTAPE (liste → critères) ; seul le formulaire quitte l'écran. Pendant d'iOS. */
    fun stepBack() { if (phase == OnlineImportPhase.Loading) cancelSearch() else backToForm() }

    /** Le dossier où les parties viennent d'arriver : le compte du site (ou le site entier si le compte reste inconnu). */
    val libraryScope: com.chesslab.library.LibraryScope
        get() {
            val source = if (provider == OnlineProvider.Lichess) com.chesslab.library.GameSource.Lichess else com.chesslab.library.GameSource.ChessCom
            val first = games.firstOrNull() ?: return com.chesslab.library.LibraryScope.Source(source)
            return com.chesslab.library.LibraryScope.Account(source, if (first.userIsWhite) first.white else first.black)
        }

    /** Les tests et les captures posent l'écran dans un état donné, sans réseau. */
    @androidx.annotation.VisibleForTesting
    fun showForTest(phase: OnlineImportPhase, added: Int = 0, duplicates: Int = 0) {
        this.phase = phase; this.added = added; this.duplicates = duplicates
        if (phase == OnlineImportPhase.Done) newestPgn = "1. e4 e5"
    }

    fun importSelection() {
        val chosen = visible.filter { it.id in selected }
        if (chosen.isEmpty() || importing) return
        importing = true
        // Le pseudo est retenu : le camp de chaque partie importée se reconnaît ensuite sans question.
        PlayerIdentity.addName(getApplication(), username.trim())
        viewModelScope.launch {
            val outcome = withContext(Dispatchers.IO) {
                importPgnText(chosen.joinToString("\n\n") { it.pgn }, LibraryDatabase.get(getApplication()).games(), account = username.trim(), knownNames = PlayerIdentity.names(getApplication()))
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
    onOpenLibrary: (com.chesslab.library.LibraryScope) -> Unit,
    onAnalyze: (String) -> Unit,
    model: OnlineImportViewModel = viewModel(),
) {
    val tint by animateColorAsState(model.provider.tint(), tween(600), label = "teinte")
    // Le retour (barre ou geste) revient d'une étape : liste → critères. Il ne quitte l'écran qu'au formulaire.
    androidx.activity.compose.BackHandler(enabled = model.phase != OnlineImportPhase.Form) { model.stepBack() }
    Box(Modifier.fillMaxSize()) {
        // Une lueur de la couleur du site en haut de l'écran : elle change en fondu quand on change de site.
        Box(
            Modifier.fillMaxWidth().height(420.dp).background(
                Brush.radialGradient(listOf(tint.copy(alpha = 0.34f), tint.copy(alpha = 0.08f), Color.Transparent), center = Offset(540f, 0f), radius = 1100f)
            )
        )
        AnimatedContent(
            targetState = model.phase,
            transitionSpec = { (fadeIn(tween(350)) + scaleIn(tween(350), initialScale = 0.97f)).togetherWith(fadeOut(tween(200))) },
            label = "phase",
        ) { phase ->
            when (phase) {
                OnlineImportPhase.Form -> FormPage(model, tint)
                OnlineImportPhase.Loading -> LoadingPage(model, tint)
                OnlineImportPhase.List -> ListPage(model, tint)
                OnlineImportPhase.Done -> DonePage(model, tint, { onOpenLibrary(model.libraryScope) }, onAnalyze)
            }
        }
    }
}

// ---- Éléments animés

/** Le disque du joueur : son initiale sur un dégradé de la couleur du site, une coche quand le pseudo est valide. */
@Composable
internal fun Avatar(name: String, tint: Color, size: Dp, valid: Boolean = false, pulses: Boolean = false) {
    val scale = if (pulses) {
        val transition = rememberInfiniteTransition(label = "pouls")
        transition.animateFloat(1f, 1.1f, infiniteRepeatable(tween(900), RepeatMode.Reverse), label = "echelle").value
    } else 1f
    Box(Modifier.size(size).scale(scale), contentAlignment = Alignment.Center) {
        Box(Modifier.fillMaxSize().clip(CircleShape).background(tintGradient(tint)), contentAlignment = Alignment.Center) {
            Text(
                name.firstOrNull()?.uppercase() ?: "?", fontSize = (size.value * 0.46f).sp, fontWeight = FontWeight.Bold,
                color = Palette.background,
            )
        }
        androidx.compose.animation.AnimatedVisibility(
            visible = valid, modifier = Modifier.align(Alignment.BottomEnd),
            enter = scaleIn(spring(Spring.DampingRatioMediumBouncy)) + fadeIn(), exit = fadeOut(),
        ) {
            Icon(
                Icons.Default.CheckCircle, null, tint = Palette.accent,
                modifier = Modifier.size(size * 0.36f).clip(CircleShape).background(Palette.background),
            )
        }
    }
}

/** La jauge gagnées / nulles / perdues : trois tronçons qui se déploient à l'apparition. */
@Composable
private fun ResultGauge(wins: Int, draws: Int, losses: Int, caption: String) {
    val grown = remember { Animatable(0f) }
    LaunchedEffect(Unit) { delay(150); grown.animateTo(1f, spring(Spring.DampingRatioLowBouncy, Spring.StiffnessLow)) }
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(Modifier.fillMaxWidth().height(8.dp).clip(CircleShape), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
            listOf(wins to Palette.accent, draws to Palette.warning, losses to Palette.danger).filter { it.first > 0 }.forEach { (count, color) ->
                Box(Modifier.weight(count * grown.value.coerceAtLeast(0.02f)).fillMaxHeight().clip(CircleShape).background(color))
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            listOf(Triple("+", wins, Palette.accent), Triple("=", draws, Palette.warning), Triple("−", losses, Palette.danger)).forEach { (symbol, count, color) ->
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(symbol, fontSize = 12.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace, color = color)
                    Text("$count", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
                }
            }
            Spacer(Modifier.weight(1f))
            Text(caption, fontSize = 12.sp, color = Palette.textTertiary)
        }
    }
}

// ---- Formulaire

@Composable
private fun FormPage(model: OnlineImportViewModel, tint: Color) {
    val name = model.username.trim()
    val valid = model.provider.isValid(name)
    var focused by remember { mutableStateOf(false) }
    // Le geste principal reste sous le pouce (UX 03/12/2026) : il était sous le pli. Le formulaire défile derrière, sous un fondu.
    Box(Modifier.fillMaxSize()) {
    ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(start = 20.dp, end = 20.dp, top = 20.dp, bottom = 96.dp),
        verticalArrangement = Arrangement.spacedBy(22.dp),
    ) {
        Row(Modifier.padding(top = 8.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            OnlineProvider.entries.forEach { provider ->
                ProviderCard(provider, selected = model.provider == provider, modifier = Modifier.weight(1f)) { model.pick(provider) }
            }
        }
        // Le pseudo, avec son avatar : l'initiale apparaît dès qu'on tape, et se pare d'une coche quand le pseudo est valide.
        val border by animateColorAsState(if (focused) tint else Palette.stroke, tween(200), label = "bord")
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Palette.surface)
                .border(if (focused) 2.dp else 1.dp, border, RoundedCornerShape(22.dp)).padding(14.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Avatar(name, tint, 54.dp, valid)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(stringResource(R.string.online_username), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
                androidx.compose.foundation.text.BasicTextField(
                    value = model.username,
                    onValueChange = { model.username = it },
                    singleLine = true,
                    textStyle = androidx.compose.ui.text.TextStyle(fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary),
                    cursorBrush = androidx.compose.ui.graphics.SolidColor(tint),
                    keyboardOptions = KeyboardOptions(
                        capitalization = androidx.compose.ui.text.input.KeyboardCapitalization.None, autoCorrectEnabled = false,
                        imeAction = ImeAction.Search,
                    ),
                    keyboardActions = KeyboardActions(onSearch = { model.search() }),
                    modifier = Modifier.fillMaxWidth().onFocusChanged { focused = it.isFocused }.testTag("en-ligne-pseudo"),
                    decorationBox = { inner ->
                        if (model.username.isEmpty()) {
                            Text(
                                stringResource(if (model.provider == OnlineProvider.Lichess) R.string.online_placeholder_lichess else R.string.online_placeholder_chesscom),
                                fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary,
                            )
                        }
                        inner()
                    },
                )
            }
        }
        androidx.compose.animation.AnimatedVisibility(model.error != null, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            val error = model.error
            if (error != null) {
                Row(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(14.dp)).background(Palette.warning.copy(alpha = 0.12f)).padding(horizontal = 14.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(Icons.Default.ErrorOutline, null, tint = Palette.warning, modifier = Modifier.size(18.dp))
                    Text(errorText(error, model.provider), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Palette.warning, modifier = Modifier.testTag("en-ligne-erreur"))
                }
            }
        }
        CriteriaCard(model, tint)
        // La promesse, dite avant le geste, en pastille discrète.
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(tint.copy(alpha = 0.08f)).padding(12.dp),
            horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.Top,
        ) {
            Icon(Icons.Default.Lock, null, tint = tint, modifier = Modifier.size(16.dp).padding(top = 2.dp))
            Text(stringResource(R.string.online_notice, model.provider.host), fontSize = 12.sp, color = Palette.textSecondary)
        }
    }
    SearchBar(model, tint, Modifier.align(Alignment.BottomCenter))
    }
}

/** « Chercher mes parties », fixé en bas du formulaire, sur un fondu vers le fond. */
@Composable
private fun SearchBar(model: OnlineImportViewModel, tint: Color, modifier: Modifier = Modifier) {
    val searchAlpha by animateFloatAsState(if (model.canSearch) 1f else 0.4f, tween(250), label = "bouton")
    ReadableColumn(
        modifier.fillMaxWidth()
            .background(Brush.verticalGradient(listOf(Palette.background.copy(alpha = 0f), Palette.background.copy(alpha = 0.94f), Palette.background)))
            .padding(start = 20.dp, end = 20.dp, top = 24.dp, bottom = 10.dp),
    ) {
        Row(
            Modifier.fillMaxWidth().alpha(searchAlpha).clip(CircleShape).background(tintGradient(tint))
                .clickable(enabled = model.canSearch) { model.search() }
                .padding(vertical = 16.dp).testTag("en-ligne-chercher"),
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Default.Search, null, tint = Palette.background, modifier = Modifier.size(22.dp))
            Spacer(Modifier.width(10.dp))
            Text(stringResource(R.string.online_search), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.background)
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
    val scale by animateFloatAsState(if (selected) 1.03f else 0.97f, spring(Spring.DampingRatioMediumBouncy), label = "echelle")
    val tilt by animateFloatAsState(if (selected) 0f else -6f, spring(Spring.DampingRatioMediumBouncy), label = "inclinaison")
    Column(
        modifier
            .scale(scale)
            .clip(RoundedCornerShape(24.dp))
            .background(if (selected) color.copy(alpha = 0.14f) else Palette.surface)
            .border(BorderStroke(if (selected) 2.dp else 1.dp, if (selected) color else Palette.stroke), RoundedCornerShape(24.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 20.dp)
            .testTag(if (provider == OnlineProvider.Lichess) "en-ligne-lichess" else "en-ligne-chesscom"),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(
            Modifier.size(64.dp).rotate(tilt).clip(RoundedCornerShape(20.dp))
                .then(if (selected) Modifier.background(tintGradient(color)) else Modifier.background(color.copy(alpha = 0.14f))),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                if (provider == OnlineProvider.Lichess) "♞" else "♟︎", fontSize = 34.sp,
                color = if (selected) Palette.background else color,
            )
        }
        Text(provider.displayName, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = if (selected) Palette.textPrimary else Palette.textSecondary)
    }
}

// ---- Critères

/** Ce qu'on demande avant de chercher : sur un compte de milliers de parties, on cible (période, cadence, camp) puis on charge page par page. */
@Composable
private fun CriteriaCard(model: OnlineImportViewModel, tint: Color) {
    var more by remember { mutableStateOf(false) }
    val query = model.query
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(Palette.surface)
            .border(1.dp, Palette.stroke, RoundedCornerShape(22.dp)).padding(16.dp).testTag("en-ligne-criteres"),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Icon(Icons.Default.Tune, null, tint = tint, modifier = Modifier.size(20.dp))
            Text(stringResource(R.string.online_criteria), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
        }
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Text(stringResource(R.string.online_period), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
            // Sur deux lignes plutôt qu'en défilement : la puce « Dates » ouverte ne sort jamais de l'écran.
            @OptIn(ExperimentalLayoutApi::class)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OnlinePeriod.PRESETS.forEach { period ->
                    if (period == OnlinePeriod.All) {
                        IconChip(stringResource(period.labelRes), query.period == period, tint, icon = Icons.Default.AllInclusive) { model.setPeriod(period) }
                    } else {
                        ChipButton(stringResource(period.labelRes), query.period == period, tint = tint) { model.setPeriod(period) }
                    }
                }
                IconChip(stringResource(R.string.online_period_custom), query.period == OnlinePeriod.Custom, tint, Modifier.testTag("en-ligne-dates-precises"),
                    icon = Icons.Default.CalendarMonth) { model.setPeriod(OnlinePeriod.Custom) }
            }
        }
        androidx.compose.animation.AnimatedVisibility(query.period == OnlinePeriod.Custom, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            DateRangeCard(query.from, query.to, tint, "en-ligne-date") { from, to -> model.setQueryDates(from, to) }
        }
        // « Cadence », puis le nom de ce qui est choisi : les puces réduites à leur icône se lisent sans les toucher.
        val chosenSpeeds = OnlineSpeed.entries.filter { it in query.speeds }.map { stringResource(it.labelRes) }
        val speedTitle = stringResource(R.string.online_speed).let { if (chosenSpeeds.isEmpty()) it else "$it · ${chosenSpeeds.joinToString(", ")}" }
        CriteriaRow(speedTitle) {
            OnlineSpeed.entries.forEach { speed ->
                IconChip(stringResource(speed.labelRes), speed in query.speeds, tint, icon = speed.icon) { model.toggleSpeedCriterion(speed) }
            }
        }
        CriteriaRow(stringResource(R.string.online_color)) {
            IconChip(stringResource(R.string.online_all), query.color == null, tint, icon = Icons.Default.Contrast) { model.setColor(null) }
            IconChip(stringResource(R.string.online_color_white), query.color == OnlineColor.White, tint, disc = Color.White) { model.setColor(OnlineColor.White) }
            IconChip(stringResource(R.string.online_color_black), query.color == OnlineColor.Black, tint, disc = Color.Black) { model.setColor(OnlineColor.Black) }
        }
        Row(
            Modifier.clickable { more = !more }.padding(vertical = 2.dp), verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = tint, modifier = Modifier.size(18.dp).rotate(if (more) 90f else 0f))
            Text(stringResource(if (more) R.string.online_less_criteria else R.string.online_more_criteria), fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = tint)
        }
        androidx.compose.animation.AnimatedVisibility(more, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                androidx.compose.foundation.text.BasicTextField(
                    value = query.opponent, onValueChange = { model.setOpponent(it) }, singleLine = true,
                    textStyle = androidx.compose.ui.text.TextStyle(fontSize = 14.sp, color = Palette.textPrimary),
                    cursorBrush = androidx.compose.ui.graphics.SolidColor(tint),
                    modifier = Modifier.fillMaxWidth().testTag("en-ligne-adversaire"),
                    decorationBox = { inner ->
                        Box(Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(Palette.surfaceElevated).padding(12.dp)) {
                            if (query.opponent.isEmpty()) Text(stringResource(R.string.online_opponent), fontSize = 14.sp, color = Palette.textTertiary)
                            inner()
                        }
                    },
                )
                CriteriaRow(stringResource(R.string.online_page_size)) {
                    OnlineQuery.PAGE_SIZES.forEach { size -> ChipButton("$size", query.pageSize == size, tint = tint) { model.setPageSize(size) } }
                }
            }
        }
    }
}

@Composable
private fun CriteriaRow(title: String, content: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Text(title, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
        Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) { content() }
    }
}

private val OnlinePeriod.labelRes: Int
    get() = when (this) {
        OnlinePeriod.Month -> R.string.online_period_month
        OnlinePeriod.Quarter -> R.string.online_period_quarter
        OnlinePeriod.Half -> R.string.online_period_half
        OnlinePeriod.Year -> R.string.online_period_year
        OnlinePeriod.All -> R.string.online_period_all
        OnlinePeriod.Custom -> R.string.online_period_custom
    }

// ---- Chargement : un avatar qui pulse, une barre qui se remplit, le nombre de parties trouvées

@Composable
private fun LoadingPage(model: OnlineImportViewModel, tint: Color) {
    val progress = model.monthProgress?.takeIf { it.second > 0 }
    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        Avatar(model.username.trim(), tint, 88.dp, pulses = true)
        Spacer(Modifier.height(26.dp))
        Text(stringResource(R.string.online_searching_at, model.provider.displayName), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
        // Chess.com se lit mois par mois : on dit où l'on en est, et combien de parties sont déjà trouvées.
        progress?.let { (done, total, _) ->
            Spacer(Modifier.height(6.dp))
            Text(stringResource(R.string.online_months_progress, done, total), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Palette.textSecondary)
        }
        Spacer(Modifier.height(26.dp))
        SearchProgressBar(tint, progress?.let { it.first.toFloat() / it.second }, Modifier.width(260.dp).testTag("en-ligne-progression"))
        progress?.takeIf { it.third > 0 }?.let { (_, _, found) ->
            Spacer(Modifier.height(26.dp))
            Text(stringResource(R.string.online_found_n, found), fontSize = 20.sp, fontWeight = FontWeight.SemiBold, color = tint, modifier = Modifier.testTag("en-ligne-trouvees"))
        }
        Spacer(Modifier.height(26.dp))
        Text(
            stringResource(R.string.cancel), fontSize = 14.sp, fontWeight = FontWeight.Medium, color = Palette.textSecondary,
            modifier = Modifier.clickable { model.cancelSearch() }.padding(10.dp).testTag("en-ligne-annuler"),
        )
    }
}

/** La progression d'une recherche : une barre qui se remplit, ou — sans mesure possible (Lichess répond d'un bloc) — un reflet qui va et vient. */
@Composable
private fun SearchProgressBar(tint: Color, fraction: Float?, modifier: Modifier = Modifier) {
    val sweep by rememberInfiniteTransition(label = "balayage").animateFloat(
        0f, 0.65f, infiniteRepeatable(tween(1000, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "x",
    )
    val filled by animateFloatAsState(fraction ?: 0f, tween(300), label = "remplie")
    Box(modifier.height(8.dp).clip(CircleShape).background(Palette.surfaceElevated)) {
        if (fraction != null) {
            Box(Modifier.fillMaxHeight().fillMaxWidth(filled.coerceAtLeast(0.04f)).clip(CircleShape).background(tint))
        } else {
            Row(Modifier.fillMaxSize()) {
                Spacer(Modifier.weight(sweep.coerceAtLeast(0.001f)))
                Box(Modifier.weight(0.35f).fillMaxHeight().clip(CircleShape).background(tint))
                Spacer(Modifier.weight((0.65f - sweep).coerceAtLeast(0.001f)))
            }
        }
    }
}

// ---- Liste

@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
private fun ListPage(model: OnlineImportViewModel, tint: Color) {
    // Les lignes défilent DERRIÈRE le bouton, sous un fondu : plus de coupure franche au-dessus de lui.
    Box(Modifier.fillMaxSize()) {
        ReadableColumn(Modifier.fillMaxSize()) {
            LazyColumn(
                Modifier.fillMaxSize().padding(horizontal = 20.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                item { Spacer(Modifier.height(2.dp)); SummaryCard(model, tint) }
                item { Filters(model, tint) }
                item { CounterRow(model, tint) }
                // Rangées par mois : un toucher sur l'en-tête coche ou décoche tout le mois (en-tête collé en haut au défilement).
                model.visibleGroups.forEachIndexed { groupIndex, group ->
                    stickyHeader(key = "mois-${group.id}") { MonthHeader(group, model, tint) }
                    // Seules les premières lignes du premier mois s'animent à l'arrivée (une ligne créée en défilant apparaîtrait d'abord invisible).
                    itemsIndexed(group.games, key = { _, game -> game.id }) { index, game -> GameRow(game, if (groupIndex == 0) index else Int.MAX_VALUE, model, tint) }
                }
                item { LoadMoreFooter(model, tint) }
                if (model.visible.isEmpty()) {
                    item {
                        Text(stringResource(R.string.online_no_match), fontSize = 14.sp, color = Palette.textSecondary,
                            modifier = Modifier.fillMaxWidth().padding(top = 30.dp), textAlign = TextAlign.Center)
                    }
                }
                item { Spacer(Modifier.height(112.dp)) }
            }
        }
        ImportBar(model, tint, Modifier.align(Alignment.BottomCenter))
    }
}

/** Le bas de la liste : charger plus ancien (jamais sans le geste), ou dire que tout est là. */
@Composable
private fun LoadMoreFooter(model: OnlineImportViewModel, tint: Color) {
    if (model.next != null) {
        Row(
            Modifier.fillMaxWidth().padding(top = 6.dp).clip(RoundedCornerShape(16.dp)).background(tint.copy(alpha = 0.10f))
                .border(1.dp, tint.copy(alpha = 0.35f), RoundedCornerShape(16.dp))
                .clickable(enabled = !model.loadingMore) { model.loadMore() }.padding(vertical = 14.dp).testTag("en-ligne-plus"),
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            if (model.loadingMore) {
                CircularProgressIndicator(Modifier.size(16.dp), color = tint, strokeWidth = 2.dp)
                Spacer(Modifier.width(8.dp))
                val months = model.monthProgress?.takeIf { it.second > 0 }
                Text(
                    if (months != null) stringResource(R.string.online_months_progress, months.first, months.second)
                    else stringResource(R.string.online_searching_at, model.provider.displayName),
                    fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tint,
                )
            } else {
                Icon(Icons.Default.History, null, tint = tint, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.online_load_more), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tint)
            }
        }
    } else if (model.games.isNotEmpty()) {
        Text(stringResource(R.string.online_end_of_list), fontSize = 12.sp, color = Palette.textTertiary,
            modifier = Modifier.fillMaxWidth().padding(top = 10.dp), textAlign = TextAlign.Center)
    }
}

/** L'en-tête d'un mois : son nom, ses parties, combien sont cochées ; un toucher coche ou décoche le mois. */
@Composable
private fun MonthHeader(group: OnlineMonthGroup, model: OnlineImportViewModel, tint: Color) {
    val selectable = model.selectable(group).size
    val picked = model.selectedCount(group)
    val title = group.startMs?.let { SimpleDateFormat("LLLL yyyy", Locale.getDefault()).format(Date(it)).replaceFirstChar { c -> c.titlecase() } }
        ?: stringResource(R.string.online_unknown_date)
    val shape = RoundedCornerShape(14.dp)
    // Opaque (les lignes passent dessous quand l'en-tête reste collé en haut), mais teintée du site : pas de barre noire.
    Box(Modifier.fillMaxWidth()) {
        Row(
            Modifier.fillMaxWidth().clip(shape).background(Palette.surface).background(tint.copy(alpha = 0.16f)).border(1.dp, tint.copy(alpha = 0.4f), shape)
                .clickable(enabled = selectable > 0) { model.toggle(group) }.padding(horizontal = 14.dp, vertical = 9.dp).testTag("en-ligne-mois"),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
            // Un seul mois : « 6 » et « 6 / 6 » disaient la même chose, la pastille s'efface.
            if (model.visibleGroups.size > 1) {
                Text("${group.games.size}", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary,
                    modifier = Modifier.clip(CircleShape).background(Palette.surfaceElevated).padding(horizontal = 8.dp, vertical = 2.dp))
            }
            Spacer(Modifier.weight(1f))
            if (selectable > 0) {
                Text("$picked / $selectable", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = if (picked > 0) tint else Palette.textTertiary)
                Icon(
                    when { picked == 0 -> Icons.Default.RadioButtonUnchecked; picked == selectable -> Icons.Default.CheckCircle; else -> Icons.Default.RemoveCircle },
                    null, tint = if (picked > 0) tint else Palette.textTertiary, modifier = Modifier.size(24.dp),
                )
            }
        }
    }
}

/** L'en-tête de la liste : l'avatar, le pseudo, le site, le nombre de parties et la jauge gagnées / nulles / perdues. */
@Composable
private fun SummaryCard(model: OnlineImportViewModel, tint: Color) {
    val (wins, draws, losses) = model.tally
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).background(tint.copy(alpha = 0.10f))
            .border(1.dp, tint.copy(alpha = 0.35f), RoundedCornerShape(22.dp)).padding(14.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Avatar(model.username, tint, 56.dp, valid = true)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Text(model.username, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f, fill = false))
                Text(model.provider.displayName, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = tint)
            }
            ResultGauge(wins, draws, losses, stringResource(R.string.online_games_count, model.games.size))
        }
    }
}

/**
 * UNE rangée au lieu de deux (UX 03/12/2026 : les filtres tenaient la moitié de l'écran avant la première partie) : les
 * cadences, un filet, les résultats. Retoucher la puce choisie la relâche — plus de puces « Toutes ». « Nouvelles seulement »
 * et « Dates » passent sur la ligne du compteur (``CounterRow``).
 */
@Composable
private fun Filters(model: OnlineImportViewModel, tint: Color) {
    Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        OnlineSpeed.entries.forEach { speed ->
            IconChip(stringResource(speed.labelRes), model.filter.speed == speed, tint, icon = speed.icon) {
                model.setSpeed(if (model.filter.speed == speed) null else speed)
            }
        }
        Box(Modifier.padding(horizontal = 2.dp).size(width = 1.dp, height = 22.dp).background(Palette.stroke))
        OnlineOutcome.entries.forEach { outcome ->
            IconChip(stringResource(outcome.labelRes), model.filter.outcome == outcome, outcome.tint(), icon = outcome.icon) {
                model.setOutcome(if (model.filter.outcome == outcome) null else outcome)
            }
        }
    }
}

/** Le compteur, « Nouvelles seulement » et « Dates » (appliquées à ce qui est déjà chargé : la puce se déploie en « 12 mars – 4 déc. »), puis « Aucune » / « Tout sélectionner ». */
@Composable
private fun CounterRow(model: OnlineImportViewModel, tint: Color) {
    var dialog by remember { mutableStateOf(false) }
    val label = if (!model.filter.hasDates) stringResource(R.string.online_dates) else {
        val format = SimpleDateFormat("d MMM", Locale.getDefault())
        "${model.filter.from?.let { format.format(Date(it)) } ?: "…"} – ${model.filter.to?.let { format.format(Date(it)) } ?: "…"}"
    }
    val all = model.selectedCount == model.selectableCount
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Text("${model.visible.size} / ${model.games.size}", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
        Row(Modifier.weight(1f).horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            // Sur un compte de milliers de parties : ne montrer que ce qui n'est pas encore en bibliothèque.
            IconChip(stringResource(R.string.online_hide_known), model.hideKnown, Palette.gold, Modifier.testTag("en-ligne-nouvelles"), icon = Icons.Default.AutoAwesome) {
                model.toggleHideKnown()
            }
            IconChip(label, model.filter.hasDates, tint, Modifier.testTag("en-ligne-filtre-dates"), icon = Icons.Default.CalendarMonth) { dialog = true }
        }
        Text(
            stringResource(if (all) R.string.online_select_none else R.string.online_select_all),
            fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = tint, maxLines = 1, softWrap = false,
            modifier = Modifier.clickable { model.selectAll(!all) }.padding(4.dp).testTag("en-ligne-tout"),
        )
    }
    if (dialog) DatesDialog(model.filter.from, model.filter.to, tint, onDismiss = { dialog = false }) { from, to -> model.setDates(from, to); dialog = false }
}

/** Le filtre de dates de la liste : du … au … (jours inclus), appliqué aux parties déjà chargées. */
@Composable
private fun DatesDialog(from: Long?, to: Long?, tint: Color, onDismiss: () -> Unit, onApply: (Long?, Long?) -> Unit) {
    val now = System.currentTimeMillis()
    var low by remember { mutableStateOf(from ?: (now - 30 * 86_400_000L)) }
    var high by remember { mutableStateOf(to ?: now) }
    androidx.compose.material3.AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(Icons.Default.CalendarMonth, null, tint = tint)
                Text(stringResource(R.string.online_dates), color = Palette.textPrimary)
            }
        },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                DateRangeCard(low, high, tint, "en-ligne-feuille") { a, b -> low = a; high = b }
            }
        },
        confirmButton = {
            androidx.compose.material3.TextButton(onClick = { onApply(minOf(low, high), maxOf(low, high)) }, modifier = Modifier.testTag("en-ligne-feuille-appliquer")) {
                Icon(Icons.Default.CheckCircle, null, tint = tint, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.online_apply), color = tint)
            }
        },
        dismissButton = {
            androidx.compose.material3.TextButton(onClick = { onApply(null, null) }, modifier = Modifier.testTag("en-ligne-feuille-effacer")) {
                Icon(Icons.Default.Close, stringResource(R.string.online_clear), tint = Palette.textSecondary, modifier = Modifier.size(20.dp))
            }
        },
        containerColor = Palette.surface,
    )
}

/**
 * Une puce qui se RÉDUIT À SON ICÔNE tant qu'elle n'est pas choisie et se déploie avec son nom quand elle l'est : une rangée de filtres
 * tient sur l'écran et se lit d'un coup d'œil (03/12/2026). Le nom reste la description d'accessibilité. Pendant d'`OnlineIconChip` (iOS).
 */
@Composable
private fun IconChip(
    label: String, selected: Boolean, tint: Color, modifier: Modifier = Modifier,
    icon: androidx.compose.ui.graphics.vector.ImageVector? = null, disc: Color? = null, onClick: () -> Unit,
) {
    Row(
        modifier.defaultMinSize(minWidth = 42.dp, minHeight = 38.dp).clip(CircleShape)
            .then(if (selected) Modifier.background(tintGradient(tint)) else Modifier.background(tint.copy(alpha = 0.12f)).border(1.dp, tint.copy(alpha = 0.3f), CircleShape))
            .clickable(onClick = onClick)
            .semantics(mergeDescendants = true) { contentDescription = label; role = Role.Button; this.selected = selected }
            .animateContentSize(spring(Spring.DampingRatioLowBouncy, Spring.StiffnessMedium))
            .padding(horizontal = if (selected) 14.dp else 11.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.Center,
    ) {
        if (disc != null) {
            Box(Modifier.size(16.dp).clip(CircleShape).background(disc).border(1.dp, Color.White.copy(alpha = 0.75f), CircleShape))
        } else if (icon != null) {
            Icon(icon, null, tint = if (selected) Palette.background else tint, modifier = Modifier.size(18.dp))
        }
        androidx.compose.animation.AnimatedVisibility(selected, enter = fadeIn() + expandHorizontally(), exit = fadeOut() + shrinkHorizontally()) {
            Text(label, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.background, maxLines = 1, softWrap = false, modifier = Modifier.padding(start = 7.dp))
        }
    }
}

/**
 * La période en deux tuiles — jour en grand, mois et année dessous — reliées par une flèche qui dit combien de jours elles couvrent.
 * Un toucher sur une tuile déplie le calendrier dessous ; choisir « Du » passe à « Au », choisir « Au » referme. Pendant de `OnlineDateRangeCard` (iOS).
 */
@OptIn(androidx.compose.material3.ExperimentalMaterial3Api::class)
@Composable
internal fun DateRangeCard(from: Long, to: Long, tint: Color, tagPrefix: String, onChange: (Long, Long) -> Unit) {
    var editing by remember { mutableStateOf<Int?>(null) } // 0 : « Du », 1 : « Au »
    val low = OnlineQuery.startOfDay(minOf(from, to))
    val high = OnlineQuery.startOfDay(maxOf(from, to))
    val days = Math.round((high - low) / 86_400_000.0).toInt() + 1
    Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            DateTile(stringResource(R.string.online_from), Icons.Default.CalendarMonth, from, tint, editing == 0, Modifier.weight(1f).testTag("$tagPrefix-du")) { editing = if (editing == 0) null else 0 }
            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Box(Modifier.size(30.dp).clip(CircleShape).background(tintGradient(tint)), contentAlignment = Alignment.Center) {
                    Icon(Icons.AutoMirrored.Filled.ArrowForward, null, tint = Palette.background, modifier = Modifier.size(16.dp))
                }
                Text(stringResource(R.string.online_days_n, days), fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tint, maxLines = 1, softWrap = false)
            }
            DateTile(stringResource(R.string.online_to), Icons.Default.EventAvailable, to, tint, editing == 1, Modifier.weight(1f).testTag("$tagPrefix-au")) { editing = if (editing == 1) null else 1 }
        }
        androidx.compose.animation.AnimatedVisibility(editing != null, enter = fadeIn() + expandVertically(), exit = fadeOut() + shrinkVertically()) {
            val which = editing ?: 0
            androidx.compose.runtime.key(which) {
                val value = if (which == 0) from else to
                val initial = localDayToPicker(value)
                val state = androidx.compose.material3.rememberDatePickerState(initialSelectedDateMillis = initial, yearRange = 2000..java.util.Calendar.getInstance().get(java.util.Calendar.YEAR))
                // Un jour choisi : « Du » enchaîne sur « Au », « Au » referme.
                LaunchedEffect(state.selectedDateMillis) {
                    val picked = state.selectedDateMillis ?: return@LaunchedEffect
                    if (picked == initial) return@LaunchedEffect
                    val day = pickerToLocalDay(picked)
                    if (which == 0) { onChange(day, to); editing = 1 } else { onChange(from, day); editing = null }
                }
                androidx.compose.material3.DatePicker(
                    state, Modifier.clip(RoundedCornerShape(18.dp)).testTag("$tagPrefix-calendrier"),
                    title = null, headline = null, showModeToggle = false,
                    colors = androidx.compose.material3.DatePickerDefaults.colors(
                        containerColor = Palette.surfaceElevated, weekdayContentColor = Palette.textSecondary, subheadContentColor = Palette.textSecondary,
                        navigationContentColor = tint, yearContentColor = Palette.textPrimary, currentYearContentColor = tint,
                        selectedYearContentColor = Palette.background, selectedYearContainerColor = tint, dayContentColor = Palette.textPrimary,
                        selectedDayContentColor = Palette.background, selectedDayContainerColor = tint, todayContentColor = tint, todayDateBorderColor = tint,
                        disabledDayContentColor = Palette.textTertiary,
                    ),
                )
            }
        }
    }
}

@Composable
private fun DateTile(title: String, icon: androidx.compose.ui.graphics.vector.ImageVector, millis: Long, tint: Color, active: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    val date = Date(millis)
    Column(
        modifier.clip(shape).background(tint.copy(alpha = if (active) 0.22f else 0.10f))
            .border(if (active) 2.dp else 1.dp, if (active) tint else tint.copy(alpha = 0.35f), shape)
            .clickable(onClick = onClick).padding(horizontal = 14.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
            Icon(icon, null, tint = tint, modifier = Modifier.size(15.dp))
            Text(title, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
        }
        Text(SimpleDateFormat("d", Locale.getDefault()).format(date), fontSize = 36.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
        Text(SimpleDateFormat("MMM yyyy", Locale.getDefault()).format(date).replaceFirstChar { it.titlecase() }, fontSize = 12.sp, fontWeight = FontWeight.Medium, color = Palette.textSecondary)
    }
}

/** Midi, heure de l'appareil, du jour que le sélecteur désigne (minuit UTC) — et le chemin inverse. */
internal fun pickerToLocalDay(utcMidnight: Long): Long {
    val utc = java.util.Calendar.getInstance(java.util.TimeZone.getTimeZone("UTC")).apply { timeInMillis = utcMidnight }
    return java.util.Calendar.getInstance().apply { clear(); set(utc.get(java.util.Calendar.YEAR), utc.get(java.util.Calendar.MONTH), utc.get(java.util.Calendar.DAY_OF_MONTH), 12, 0) }.timeInMillis
}

internal fun localDayToPicker(millis: Long): Long {
    val local = java.util.Calendar.getInstance().apply { timeInMillis = millis }
    return java.util.Calendar.getInstance(java.util.TimeZone.getTimeZone("UTC")).apply { clear(); set(local.get(java.util.Calendar.YEAR), local.get(java.util.Calendar.MONTH), local.get(java.util.Calendar.DAY_OF_MONTH)) }.timeInMillis
}

@Composable
private fun GameRow(game: OnlineGame, index: Int, model: OnlineImportViewModel, tint: Color) {
    val isKnown = game.id in model.known
    val isOn = game.id in model.selected
    val outcomeTint = game.outcome?.tint() ?: Palette.textTertiary
    // Entrée en cascade : la ligne glisse et se fond après un petit délai qui croît avec son rang (les premières seulement).
    val animated = index < 8
    val shown = remember { Animatable(if (animated) 0f else 1f) }
    LaunchedEffect(Unit) { if (animated) { delay(index * 45L); shown.animateTo(1f, spring(Spring.DampingRatioLowBouncy, Spring.StiffnessMediumLow)) } }
    val scale by animateFloatAsState(if (isOn) 1f else 0.985f, spring(Spring.DampingRatioMediumBouncy), label = "echelle")
    val fill by animateColorAsState(if (isOn) tint.copy(alpha = 0.12f) else Palette.surface, tween(200), label = "fond")
    val edge by animateColorAsState(if (isOn) tint.copy(alpha = 0.6f) else Palette.stroke, tween(200), label = "bord")
    Row(
        Modifier.fillMaxWidth()
            .graphicsLayer { alpha = shown.value; translationY = (1f - shown.value) * 48f; scaleX = scale; scaleY = scale }
            .alpha(if (isKnown) 0.55f else 1f)
            .clip(RoundedCornerShape(18.dp))
            .background(fill)
            .border(1.dp, edge, RoundedCornerShape(18.dp))
            .clickable { model.toggle(game) }
            .drawBehind {
                // Un liseré de la couleur du résultat sur le bord gauche.
                drawRoundRect(outcomeTint.copy(alpha = if (isKnown) 0.3f else 0.9f), Offset(9f, 40f), androidx.compose.ui.geometry.Size(11f, size.height - 80f), androidx.compose.ui.geometry.CornerRadius(6f))
            }
            .padding(start = 16.dp, top = 12.dp, end = 12.dp, bottom = 12.dp)
            .testTag("en-ligne-partie"),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        // La cadence en pastille ronde, tintée par le résultat : on lit « blitz gagné » d'un coup d'œil.
        Box(Modifier.size(38.dp).clip(CircleShape).background(outcomeTint.copy(alpha = 0.16f)), contentAlignment = Alignment.Center) {
            Icon(game.speed?.icon ?: Icons.Default.HourglassBottom, null, tint = outcomeTint, modifier = Modifier.size(18.dp))
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(7.dp)) {
                Box(Modifier.size(11.dp).clip(CircleShape).background(if (game.userIsWhite) Color.White else Color.Black).border(1.dp, Palette.stroke, CircleShape))
                Text(game.opponent, fontSize = 16.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    color = if (isKnown) Palette.textTertiary else Palette.textPrimary)
            }
            Text(subtitle(game), fontSize = 12.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        game.outcome?.let { outcome ->
            Text(outcome.symbol, fontSize = 15.sp, fontWeight = FontWeight.Bold, fontFamily = FontFamily.Monospace, color = outcome.tint())
        }
        if (isKnown) {
            Icon(Icons.Default.Verified, stringResource(R.string.online_already), tint = Palette.textTertiary)
        } else {
            Icon(if (isOn) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked, null, tint = if (isOn) tint else Palette.textTertiary)
        }
    }
}

@Composable
private fun ImportBar(model: OnlineImportViewModel, tint: Color, modifier: Modifier = Modifier) {
    Column(
        modifier.fillMaxWidth()
            .background(Brush.verticalGradient(listOf(Palette.background.copy(alpha = 0f), Palette.background.copy(alpha = 0.94f), Palette.background)))
            .padding(horizontal = 20.dp).padding(top = 28.dp, bottom = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        val enabled = model.canImport
        Row(
            Modifier.fillMaxWidth().height(54.dp).clip(CircleShape)
                .background(tintGradient(tint)).alpha(if (enabled || model.importing) 1f else 0.4f)
                .clickable(enabled = enabled) { model.importSelection() }.testTag("en-ligne-importer"),
            horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically,
        ) {
            if (model.importing) {
                CircularProgressIndicator(Modifier.size(18.dp), color = Palette.background, strokeWidth = 2.dp)
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.online_importing), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.background)
            } else {
                Icon(Icons.Default.FileDownload, null, tint = Palette.background, modifier = Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.online_import_n, model.selectedCount), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.background)
            }
        }
        Text(stringResource(R.string.online_change_user), fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Palette.textSecondary,
            modifier = Modifier.clickable { model.backToForm() }.padding(4.dp))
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

private val OnlineOutcome.icon: androidx.compose.ui.graphics.vector.ImageVector
    get() = when (this) {
        OnlineOutcome.Win -> Icons.Default.EmojiEvents
        OnlineOutcome.Draw -> Icons.Default.DragHandle
        OnlineOutcome.Loss -> Icons.Default.Flag
    }

private fun OnlineOutcome.tint(): Color = when (this) {
    OnlineOutcome.Win -> Palette.accent
    OnlineOutcome.Draw -> Palette.warning
    OnlineOutcome.Loss -> Palette.danger
}

// ---- Bilan : une coche qui se dessine, deux nombres qui montent, des boutons qui arrivent l'un après l'autre

@Composable
private fun DonePage(model: OnlineImportViewModel, tint: Color, onOpenLibrary: () -> Unit, onAnalyze: (String) -> Unit) {
    val drawn = remember { Animatable(0f) }
    var shownAdded by remember { mutableStateOf(0) }
    var shownDuplicates by remember { mutableStateOf(0) }
    val buttons = remember { Animatable(0f) }
    LaunchedEffect(Unit) {
        launch { drawn.animateTo(1f, tween(700, easing = FastOutSlowInEasing)) }
        // Les nombres montent d'un trait, au rythme d'un compteur.
        val steps = maxOf(minOf(model.added, 24), 1)
        for (step in 1..steps) {
            delay(35)
            shownAdded = model.added * step / steps
            shownDuplicates = model.duplicates * step / steps
        }
        shownAdded = model.added; shownDuplicates = model.duplicates
        buttons.animateTo(1f, spring(Spring.DampingRatioLowBouncy, Spring.StiffnessMediumLow))
    }
    ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24.dp),
        verticalArrangement = Arrangement.spacedBy(26.dp, Alignment.CenterVertically),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(Modifier.size(132.dp), contentAlignment = Alignment.Center) {
            Canvas(Modifier.fillMaxSize()) {
                val accent = Palette.accent
                drawCircle(accent.copy(alpha = 0.14f), radius = size.minDimension / 2 * drawn.value.coerceAtLeast(0.4f))
                val ring = size.minDimension * 0.85f
                drawArc(accent, -90f, 360f * drawn.value, false, Offset((size.width - ring) / 2, (size.height - ring) / 2),
                    androidx.compose.ui.geometry.Size(ring, ring), style = Stroke(width = 6.dp.toPx(), cap = StrokeCap.Round))
                // La coche, tracée par morceaux : d'abord la petite branche, puis la grande.
                val w = size.width * 0.38f; val h = size.height * 0.28f
                val x0 = (size.width - w) / 2; val y0 = (size.height - h) / 2
                val p1 = Offset(x0, y0 + h * 0.55f); val p2 = Offset(x0 + w * 0.38f, y0 + h); val p3 = Offset(x0 + w, y0)
                val t = ((drawn.value - 0.3f) / 0.7f).coerceIn(0f, 1f)
                val path = Path().apply {
                    moveTo(p1.x, p1.y)
                    val first = (t * 2f).coerceAtMost(1f)
                    lineTo(p1.x + (p2.x - p1.x) * first, p1.y + (p2.y - p1.y) * first)
                    if (t > 0.5f) {
                        val second = (t - 0.5f) * 2f
                        lineTo(p2.x + (p3.x - p2.x) * second, p2.y + (p3.y - p2.y) * second)
                    }
                }
                drawPath(path, accent, style = Stroke(width = 8.dp.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            StatCard(shownAdded, stringResource(R.string.online_added_label), Palette.accent, Modifier.weight(1f).testTag("en-ligne-ajoutees"))
            if (model.duplicates > 0) StatCard(shownDuplicates, stringResource(R.string.online_dups_label), Palette.textSecondary, Modifier.weight(1f))
        }
        Text(stringResource(R.string.online_done_hint), fontSize = 13.sp, color = Palette.textTertiary, textAlign = TextAlign.Center,
            modifier = Modifier.alpha(buttons.value))
        Column(
            Modifier.graphicsLayer { alpha = buttons.value; translationY = (1f - buttons.value) * 60f },
            verticalArrangement = Arrangement.spacedBy(10.dp), horizontalAlignment = Alignment.CenterHorizontally,
        ) {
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

@Composable
private fun StatCard(value: Int, label: String, tint: Color, modifier: Modifier) {
    Column(
        modifier.clip(RoundedCornerShape(20.dp)).background(Palette.surface).border(1.dp, tint.copy(alpha = 0.35f), RoundedCornerShape(20.dp)).padding(vertical = 14.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        Text("$value", fontSize = 44.sp, fontWeight = FontWeight.Bold, color = tint)
        Text(label, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = Palette.textSecondary)
    }
}
