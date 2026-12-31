package com.chesslab.guess

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import android.content.Context
import android.graphics.BitmapFactory
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.material.icons.filled.VisibilityOff
import androidx.compose.material.icons.filled.Shuffle
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.DragHandle
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.courses.FilterMenu
import com.chesslab.courses.MenuOption
import com.chesslab.library.GameRecord
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.FileDownload
import androidx.compose.material.icons.filled.Timer
import androidx.compose.material.icons.filled.EmojiEvents
import com.chesslab.analysis.OnlineSpeed
import com.chesslab.analysis.OnlineOutcome
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.text.Normalizer

/** Les onglets de l'explorateur (pendant de `GuessTheMoveExplorerView.Tab`), retenus d'une visite à l'autre. */
enum class GuessExplorerTab(val key: String, val title: Int) {
    famous("famous", R.string.guess_tab_famous),
    masters("masters", R.string.guess_tab_masters),
    all("all", R.string.guess_tab_all),
    yours("yours", R.string.guess_tab_yours),
}

/** Ce que l'explorateur retient (pendant des `@AppStorage` iOS `guess.explorerTab` et `guess.hidePlayed`). */
object GuessExplorerPrefs {
    const val FILE = "guess"
    const val TAB = "explorerTab"
    const val HIDE_PLAYED = "hidePlayed"
}

/**
 * L'entrée de « Coup de maître » : de quoi jouer TOUT DE SUITE, et une bibliothèque rangée en onglets. Pendant de
 * `GuessTheMoveExplorerView.swift` (refonte iOS du 29/11/2026, « moderne, épuré, efficace », portée le 30/11/2026) :
 * la carte « À jouer » (la partie à la une, ou une autre tirée d'un geste), la recherche, puis UN onglet à la fois —
 * Célèbres, Maîtres, Toutes (avec les filtres), Les vôtres — au lieu de carrousels empilés. Les parties déjà jouées
 * sont MASQUÉES par défaut : la pastille « Masquer les jouées » au-dessus de chaque liste, d'un toucher, retenue.
 * UNE couleur d'accent, l'or du module ; contenu centré et borné en largeur (tablettes). Écart de FORME assumé
 * (29/11, Galaxy A16) : vignette de la carte 104 au lieu de 124, médaillons 56 au lieu de 60.
 */
@Composable
fun GuessTheMoveExplorerScreen(
    initialPgn: String? = null,
    onStart: (String, GuessTheMove.Settings) -> Unit,
    /** Reprendre une partie interrompue (01/12/2026), avec ses propres réglages. */
    onResume: (GuessProgress) -> Unit = {},
    /** Les statistiques détaillées (01/12/2026), en touchant les chiffres de l'en-tête. */
    onOpenStats: () -> Unit = {},
) {
    val context = LocalContext.current
    // Ouvert une fois : la tuile de l'accueil perd sa pastille « Nouveau » (01/12/2026, comme iOS).
    LaunchedEffect(Unit) { com.chesslab.ui.HomeLiveInfo.markGuessSeen(context) }
    // Le recueil se lit HORS du fil de l'interface (29/11/2026 : lu à l'ouverture, il figeait l'écran du Galaxy
    // A16 une douzaine de secondes, jusqu'au « ne répond pas »). Déjà lu, il est là tout de suite.
    val loaded by produceState(MasterGameLibrary.gamesIfLoaded()) {
        if (value == null) value = withContext(Dispatchers.Default) { MasterGameLibrary.games(context.assets) }
    }
    // Le précalcul Stockfish, lu à part et en tâche de fond : la première partie ouverte le trouve prêt.
    LaunchedEffect(Unit) { withContext(Dispatchers.Default) { MasterEngineTable.entries(context.assets) } }
    val games = loaded ?: run {
        Box(Modifier.fillMaxSize().testTag("deviner-chargement"), contentAlignment = Alignment.Center) {
            CircularProgressIndicator(color = Palette.gold)
        }
        return
    }
    val players = remember(games) { MasterGameLibrary.players(games) }
    // Les parties à surnom traduit d'abord (« La partie immortelle »), puis les autres, chacune par année. Comme iOS.
    val famous = remember(games) {
        games.filter { it.isFamous }.sortedWith(compareBy({ if (it.nickname == null) 1 else 0 }, { it.year ?: 0 }))
    }
    val records by remember { LibraryDatabase.get(context).games().all() }.collectAsState(initial = emptyList())
    // Vos essais : le meilleur score de chaque partie, et la MÉMOIRE des parties jouées.
    val attempts by remember { LibraryDatabase.get(context).guessAttempts().observeAll() }.collectAsState(initial = emptyList())
    val bestScores = remember(attempts) { GuessScores.best(attempts) }
    val guessStats = remember(attempts) { GuessStats.compute(attempts) }
    fun best(game: MasterGame): GuessScores.Best? = if (bestScores.isEmpty()) null else bestScores[MasterGameLibrary.scoreKey(game)]
    fun best(pgn: String): GuessScores.Best? = if (bestScores.isEmpty() || pgn.isBlank()) null else bestScores[GuessScores.key(pgn)]
    val imported = records.filter { it.source == "imported" && it.variant == null && it.pgn.isNotBlank() }
    // Les filtres de « Vos parties » (02/12/2026) : source, compte, résultat, cadence, ouverture ; la recherche d'en haut les complète.
    var ownFilter by remember { mutableStateOf(OwnGamesFilter()) }
    val ownInfos = remember(imported) { imported.associate { it.id to OwnGameInfo.of(it) } }
    // Les parties interrompues (01/12/2026), propres à l'appareil.
    val progressStore = remember { GuessProgressStore.get(context) }
    val inProgress = progressStore.entries
    var showsAllInProgress by remember { mutableStateOf(false) }
    // Une partie en cours dont l'abandon attend confirmation (02/12/2026), ou toutes d'un coup.
    var confirmsAbandonAll by remember { mutableStateOf(false) }
    val gamesByKey = remember(games) { games.associateBy { MasterGameLibrary.scoreKey(it) } }
    fun inProgress(key: String): Boolean = inProgress.any { it.key == key }

    val prefs = remember { context.getSharedPreferences(GuessExplorerPrefs.FILE, Context.MODE_PRIVATE) }
    var tab by remember {
        mutableStateOf(GuessExplorerTab.entries.firstOrNull { it.key == prefs.getString(GuessExplorerPrefs.TAB, null) } ?: GuessExplorerTab.famous)
    }
    // Ne plus proposer les parties déjà jouées (29/11/2026, demande de l'utilisateur) : masquées des listes.
    var hidePlayed by remember { mutableStateOf(prefs.getBoolean(GuessExplorerPrefs.HIDE_PLAYED, true)) }
    fun chooseTab(choice: GuessExplorerTab) {
        tab = choice
        prefs.edit().putString(GuessExplorerPrefs.TAB, choice.key).apply()
    }
    fun toggleHidePlayed() {
        hidePlayed = !hidePlayed
        prefs.edit().putBoolean(GuessExplorerPrefs.HIDE_PLAYED, hidePlayed).apply()
    }

    // La une : jamais une partie déjà jouée ; « Une autre » en tire une au sort à sa place.
    val featured = remember(games, bestScores) { MasterGameLibrary.featured(games, bestScores) }
    var drawn by remember { mutableStateOf<MasterGame?>(null) }
    var filter by remember { mutableStateOf(MasterGameLibrary.Filter()) }
    var setup by remember { mutableStateOf<SetupRequest?>(initialPgn?.let { SetupRequest.of(it, context) }) }
    val results = remember(filter, games) { filter.results(games) }

    // Une sous-page : une recherche tapée ou un maître touché (les filtres de l'onglet « Toutes » n'en font pas une).
    // Le retour (flèche de la barre ou du téléphone) ramène à l'accueil du module, pas à celui de l'app. Comme iOS.
    val isInSubpage = filter.query.isNotEmpty() || filter.player != null
    BackHandler(enabled = isInSubpage) { filter = filter.copy(query = "", player = null) }
    // Une autre liste s'ouvre EN HAUT ; taper dans la recherche ne fait pas sauter la page (`isTyping`, iOS).
    val listState = rememberLazyListState()
    LaunchedEffect(filter.copy(query = ""), filter.query.isEmpty()) { listState.scrollToItem(0) }
    fun open(game: MasterGame) { setup = SetupRequest.of(game, context) }
    fun open(record: GameRecord) { if (record.pgn.isNotBlank()) setup = SetupRequest.of(record.pgn, context) }

    /** Une liste de parties à vignette ; les parties jouées masquées si le réglage le demande. */
    fun LazyListScope.gameList(list: List<MasterGame>) {
        val shown = if (hidePlayed) list.filter { best(it) == null } else list
        val hidden = list.size - shown.size
        item(key = "entete-liste") {
            Column(Modifier.padding(top = 4.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                ListHeader(shown.size, hidePlayed, ::toggleHidePlayed)
                if (shown.isEmpty()) {
                    Text(stringResource(if (hidden > 0) R.string.guess_all_played else R.string.guess_no_match),
                        fontSize = 14.sp, color = Palette.textTertiary, modifier = Modifier.padding(horizontal = 20.dp))
                }
            }
        }
        items(shown, key = { it.id }) { game ->
            GameRow(
                thumb = { GuessThumbnail(game.thumbFen, 52.dp) },
                title = gameTitle(game), subtitle = rowSubtitle(game), result = game.result, score = best(game),
                inProgress = inProgress(MasterGameLibrary.scoreKey(game)),
                modifier = Modifier.padding(horizontal = 16.dp),
                tag = game.nickname?.let { "celebre-$it" } ?: "partie-${game.id}",
            ) { open(game) }
        }
    }

    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        LazyColumn(
            Modifier.widthIn(max = 720.dp).fillMaxSize().testTag("deviner-explorateur"),
            state = listState,
            contentPadding = PaddingValues(vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            if (isInSubpage) {
                item(key = "recherche") {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        SearchField(filter.query) { filter = filter.copy(query = it) }
                        Filters(filter) { filter = it }
                    }
                }
                gameList(results)
            } else {
                item(key = "entete") { ExplorerHeader(guessStats, onOpenStats) }
                (drawn ?: featured)?.let { game ->
                    item(key = "a-jouer") {
                        Box(Modifier.padding(top = 12.dp)) {
                            PlayNowCard(game, isDrawn = drawn != null, onPlay = { open(game) }) {
                                drawn = MasterGameLibrary.suggestion(games, bestScores, excluding = game)
                            }
                        }
                    }
                }
                if (inProgress.isNotEmpty()) {
                    // Trois d'abord, pour ne pas repousser la bibliothèque ; les autres d'un toucher. Comme iOS.
                    item(key = "en-cours-titre") {
                        Row(Modifier.fillMaxWidth().padding(start = 20.dp, end = 20.dp, top = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(stringResource(R.string.guess_in_progress).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.Bold,
                                letterSpacing = 0.8.sp, color = Palette.textTertiary, modifier = Modifier.weight(1f))
                            // Plusieurs parties qui s'accumulent : de quoi les abandonner d'un geste.
                            if (inProgress.size > 1) {
                                Text(stringResource(R.string.guess_abandon_all), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.danger,
                                    modifier = Modifier.clickable { confirmsAbandonAll = true }.padding(4.dp).testTag("deviner-tout-abandonner"))
                            }
                        }
                    }
                    items(if (showsAllInProgress) inProgress else inProgress.take(IN_PROGRESS_SHOWN), key = { "en-cours-${it.key}" }) { progress ->
                        InProgressRow(progress, gamesByKey[progress.key], Modifier.padding(horizontal = 16.dp),
                            onAbandon = { progressStore.remove(progress.key) }) { onResume(progress) }
                    }
                    if (inProgress.size > IN_PROGRESS_SHOWN && !showsAllInProgress) {
                        item(key = "en-cours-tout") {
                            TextButton(onClick = { showsAllInProgress = true },
                                modifier = Modifier.fillMaxWidth().testTag("deviner-en-cours-tout")) {
                                Text(stringResource(R.string.guess_in_progress_all, inProgress.size),
                                    color = Palette.gold, fontWeight = FontWeight.SemiBold)
                            }
                        }
                    }
                }
                item(key = "recherche") {
                    Column(Modifier.padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        SearchField(filter.query) { filter = filter.copy(query = it) }
                        TabBar(tab, ::chooseTab)
                    }
                }
                when (tab) {
                    GuessExplorerTab.famous -> gameList(famous)
                    GuessExplorerTab.masters -> item(key = "maitres") {
                        MastersGrid(players) { player -> filter = filter.copy(player = player.name, era = null) }
                    }
                    GuessExplorerTab.all -> {
                        item(key = "filtres") { Filters(filter) { filter = it } }
                        gameList(results)
                    }
                    GuessExplorerTab.yours -> {
                        val active = ownFilter.copy(query = filter.query)
                        val matching = imported.filter { ownInfos[it.id]?.let(active::matches) ?: true }
                        val shown = if (hidePlayed) matching.filter { best(it.pgn) == null } else matching
                        if (imported.isNotEmpty()) item(key = "filtres-vos-parties") {
                            OwnFilters(ownInfos.values.toList(), ownFilter) { ownFilter = it }
                        }
                        item(key = "vos-parties") {
                            Column(Modifier.padding(top = 4.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                if (imported.isEmpty()) {
                                    Column(Modifier.padding(horizontal = 20.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Text(stringResource(R.string.guess_no_imported), fontSize = 14.sp,
                                            fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
                                        Text(stringResource(R.string.guess_import_hint), fontSize = 14.sp, color = Palette.textTertiary)
                                    }
                                } else {
                                    ListHeader(shown.size, hidePlayed, ::toggleHidePlayed)
                                    if (shown.isEmpty()) {
                                        Text(stringResource(R.string.guess_no_match), fontSize = 14.sp, color = Palette.textTertiary,
                                            modifier = Modifier.padding(horizontal = 20.dp))
                                    }
                                }
                            }
                        }
                        items(shown, key = { "importee-${it.id}" }) { record ->
                            GameRow(
                                thumb = { ImportedThumbnail(record.pgn, 52.dp) },
                                title = "${MasterGameLibrary.surname(record.white.ifEmpty { "?" })} – ${MasterGameLibrary.surname(record.black.ifEmpty { "?" })}",
                                subtitle = importedSubtitle(record), result = null, score = best(record.pgn),
                                inProgress = inProgress(GuessScores.key(record.pgn)),
                                modifier = Modifier.padding(horizontal = 16.dp), tag = "importee-${record.id}",
                            ) { open(record) }
                        }
                    }
                }
            }
        }
    }

    if (confirmsAbandonAll) {
        androidx.compose.material3.AlertDialog(
            onDismissRequest = { confirmsAbandonAll = false },
            title = { Text(stringResource(R.string.guess_abandon_all_title, inProgress.size), color = Palette.textPrimary) },
            text = { Text(stringResource(R.string.guess_abandon_note), color = Palette.textSecondary) },
            confirmButton = {
                TextButton(onClick = { progressStore.removeAll(); confirmsAbandonAll = false }, modifier = Modifier.testTag("deviner-abandon-tout-oui")) {
                    Text(stringResource(R.string.guess_abandon_all), color = Palette.danger)
                }
            },
            dismissButton = { TextButton(onClick = { confirmsAbandonAll = false }) { Text(stringResource(R.string.cancel), color = Palette.textSecondary) } },
            containerColor = Palette.surface,
        )
    }

    setup?.let { request ->
        GuessSetupSheet(request, onDismiss = { setup = null },
            progress = progressStore.progress(GuessScores.key(request.pgn)),
            onResume = { progress -> setup = null; onResume(progress) }) { settings ->
            setup = null
            drawn = null
            onStart(request.pgn, settings)
        }
    }
}

/** Vos chiffres dès la première partie (le détail est dans Progression) ; avant, une phrase pour dire le jeu. */
@Composable
private fun ExplorerHeader(stats: GuessStats?, onOpenStats: () -> Unit) {
    if (stats != null) {
        Box(Modifier.padding(horizontal = 16.dp)) { StatsStrip(stats, onOpenStats) }
    } else {
        Text(stringResource(R.string.guess_intro), fontSize = 14.sp, lineHeight = 18.sp, color = Palette.textSecondary,
            modifier = Modifier.padding(horizontal = 20.dp))
    }
}

/** De quoi jouer tout de suite : la partie à la une (jamais une partie déjà jouée), ou une autre tirée au sort. */
@Composable
private fun PlayNowCard(game: MasterGame, isDrawn: Boolean, onPlay: () -> Unit, onShuffle: () -> Unit) {
    val shape = RoundedCornerShape(20.dp)
    Row(
        Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(shape).background(Palette.surface)
            .border(1.dp, Palette.gold.copy(alpha = 0.30f), shape).padding(14.dp).testTag("deviner-une"),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Box(Modifier.clip(RoundedCornerShape(8.dp)).clickable(onClick = onPlay)) { GuessThumbnail(game.thumbFen, 104.dp) }
        Column(Modifier.weight(1f).heightIn(min = 104.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(stringResource(if (isDrawn) R.string.guess_suggestion else R.string.guess_featured_short).uppercase(),
                fontSize = 11.sp, fontWeight = FontWeight.Black, letterSpacing = 1.2.sp, color = Palette.gold)
            Text(gameTitle(game), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary,
                maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 20.sp)
            // Sous un surnom, les joueurs ; sinon le titre les donne déjà : le tournoi.
            val players = "${MasterGameLibrary.displayName(game.white)} – ${MasterGameLibrary.displayName(game.black)}"
            Text(if (game.nickname != null) players else game.event ?: players,
                fontSize = 13.sp, color = Palette.textSecondary, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Text(gamePlace(game), fontSize = 12.sp, color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Spacer(Modifier.weight(1f).heightIn(min = 6.dp))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(
                    Modifier.clip(CircleShape).background(tintGradient(Palette.gold)).clickable(onClick = onPlay)
                        .padding(horizontal = 16.dp, vertical = 8.dp).testTag("deviner-jouer"),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Default.PlayArrow, null, tint = Palette.background, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(stringResource(R.string.guess_play), fontSize = 14.sp, fontWeight = FontWeight.Bold,
                        color = Palette.background, maxLines = 1)
                }
                val another = stringResource(R.string.guess_another)
                Box(
                    Modifier.size(38.dp).clip(CircleShape).background(Palette.gold.copy(alpha = 0.14f)).clickable(onClick = onShuffle)
                        .semantics { contentDescription = another }.testTag("deviner-une-autre"),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Default.Shuffle, null, tint = Palette.gold, modifier = Modifier.size(18.dp))
                }
            }
        }
    }
}

/** Les onglets : une pastille d'or sous l'onglet choisi. */
@Composable
private fun TabBar(selected: GuessExplorerTab, onSelect: (GuessExplorerTab) -> Unit) {
    Row(
        Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(CircleShape).background(Palette.surface)
            .border(1.dp, Palette.stroke, CircleShape).padding(4.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        GuessExplorerTab.entries.forEach { item ->
            val isSelected = item == selected
            Box(
                Modifier.weight(1f).clip(CircleShape)
                    .then(if (isSelected) Modifier.background(tintGradient(Palette.gold)) else Modifier)
                    .clickable { onSelect(item) }.padding(vertical = 8.dp)
                    .semantics { this.selected = isSelected }.testTag("onglet-${item.key}"),
                contentAlignment = Alignment.Center,
            ) {
                Text(stringResource(item.title), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, maxLines = 1,
                    overflow = TextOverflow.Ellipsis, color = if (isSelected) Palette.background else Palette.textSecondary)
            }
        }
    }
}

/** Au-dessus de chaque liste : combien de parties, et la pastille qui masque (ou montre) les parties jouées. */
@Composable
private fun ListHeader(count: Int, hidePlayed: Boolean, onToggle: () -> Unit) {
    Row(Modifier.padding(horizontal = 20.dp).fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(stringResource(R.string.guess_games_count, count), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
            color = Palette.textSecondary, modifier = Modifier.weight(1f).testTag("deviner-nombre"))
        ChipButton(
            stringResource(R.string.guess_hide_played), hidePlayed, Modifier.testTag("masquer-jouees"),
            icon = Icons.Default.VisibilityOff, tint = Palette.gold, onClick = onToggle,
        )
    }
}

/** Les maîtres en grille de médaillons, par époque (grille adaptative, 78 dp au moins par médaillon, comme iOS). */
@Composable
private fun MastersGrid(players: List<MasterGameLibrary.Player>, onSelect: (MasterGameLibrary.Player) -> Unit) {
    Column(Modifier.padding(top = 4.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
        MasterGameLibrary.Era.entries.forEach { era ->
            val inEra = players.filter { it.era == era }
            if (inEra.isNotEmpty()) Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text(stringResource(eraTitle(era)).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.Bold,
                    letterSpacing = 0.8.sp, color = Palette.textTertiary, modifier = Modifier.padding(horizontal = 20.dp))
                BoxWithConstraints(Modifier.padding(horizontal = 16.dp).fillMaxWidth()) {
                    val columns = maxOf(1, ((maxWidth + 8.dp) / (78.dp + 8.dp)).toInt())
                    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
                        inEra.chunked(columns).forEach { row ->
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                row.forEach { player -> Medallion(player, Modifier.weight(1f)) { onSelect(player) } }
                                repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                            }
                        }
                    }
                }
            }
        }
    }
}

private fun eraTitle(era: MasterGameLibrary.Era): Int = when (era) {
    MasterGameLibrary.Era.romantic -> R.string.guess_era_romantic
    MasterGameLibrary.Era.classical -> R.string.guess_era_classical
    MasterGameLibrary.Era.modern -> R.string.guess_era_modern
    MasterGameLibrary.Era.contemporary -> R.string.guess_era_contemporary
}

/** Un surnom traduit quand il y en a un (« La partie immortelle »), sinon les joueurs. Pendant de `GuessGameTitle`. */
@Composable
private fun gameTitle(game: MasterGame): String =
    game.nickname?.let { GuessTheMoveNames.nickname(LocalContext.current, it) }
        ?: "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}"

/** Les joueurs sous un surnom, le tournoi sinon. */
private fun gameSubtitle(game: MasterGame): String =
    if (game.nickname != null) "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}"
    else game.event ?: game.site ?: ""

/** La ligne de détails d'une ligne de liste : les joueurs sous un surnom, le lieu sinon ; puis l'année. Pendant de
 *  `GuessGameTitle.rowSubtitle`. */
private fun rowSubtitle(game: MasterGame): String =
    listOfNotNull(gameSubtitle(game), game.year?.toString()).filter { it.isNotEmpty() }.joinToString(" · ")

private fun gamePlace(game: MasterGame): String = listOfNotNull(game.site ?: game.event, game.year?.toString()).joinToString(" · ")

@Composable
private fun SearchField(query: String, onChange: (String) -> Unit) {
    Row(
        Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(CircleShape).background(Palette.surface)
            .border(1.dp, Palette.stroke, CircleShape).padding(horizontal = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Default.Search, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(8.dp))
        BasicTextFieldWithPlaceholder(query, stringResource(R.string.guess_search_hint), Modifier.weight(1f), tag = "deviner-recherche", onChange = onChange)
        if (query.isNotEmpty()) {
            Icon(Icons.Default.Close, stringResource(R.string.guess_clear), tint = Palette.textTertiary,
                modifier = Modifier.size(18.dp).clickable { onChange("") })
        }
    }
}

/** Recherche et filtres : un seul style, une seule teinte — l'or du module, comme iOS. */
@Composable
private fun Filters(filter: MasterGameLibrary.Filter, onChange: (MasterGameLibrary.Filter) -> Unit) {
    val gold = Palette.gold
    Row(
        Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        filter.player?.let { player ->
            Row(
                Modifier.heightIn(min = 36.dp).clip(CircleShape).background(tintGradient(gold))
                    .clickable { onChange(filter.copy(player = null)) }.padding(horizontal = 12.dp).testTag("deviner-joueur-choisi"),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(MasterGameLibrary.displayName(player), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.background)
                Spacer(Modifier.width(6.dp))
                Icon(Icons.Default.Close, null, tint = Palette.background, modifier = Modifier.size(14.dp))
            }
        }
        // Un maître appartient à UNE époque : pas de menu « Époque » avec lui (pendant iOS, 28/11/2026).
        val era = filter.era
        if (filter.player == null) FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_era_all), era == null, gold, "epoque-toutes", icon = Icons.Default.Schedule) { onChange(filter.copy(era = null)) },
            MenuOption(stringResource(R.string.guess_era_romantic), era == MasterGameLibrary.Era.romantic, gold, "epoque-romantique", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.romantic)) },
            MenuOption(stringResource(R.string.guess_era_classical), era == MasterGameLibrary.Era.classical, gold, "epoque-classique", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.classical)) },
            MenuOption(stringResource(R.string.guess_era_modern), era == MasterGameLibrary.Era.modern, gold, "epoque-moderne", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.modern)) },
            MenuOption(stringResource(R.string.guess_era_contemporary), era == MasterGameLibrary.Era.contemporary, gold, "epoque-contemporaine", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.contemporary)) },
        ), tag = "menu-epoque", iconOnlyWhenIdle = true)
        val family = filter.family
        val familyLabels = listOf(R.string.guess_eco_a, R.string.guess_eco_b, R.string.guess_eco_c, R.string.guess_eco_d, R.string.guess_eco_e)
        FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_eco_all), family == null, gold, "eco-toutes", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = null)) },
        ) + MasterGameLibrary.EcoFamily.entries.mapIndexed { i, f ->
            MenuOption(stringResource(familyLabels[i]), family == f, gold, "eco-${f.letter}", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = f)) }
        }, tag = "menu-eco", iconOnlyWhenIdle = true)
        val result = filter.result
        FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_result_all), result == null, gold, "resultat-tous", icon = Icons.Default.Flag) { onChange(filter.copy(result = null)) },
            MenuOption(stringResource(R.string.guess_result_white), result == "1-0", gold, "resultat-blancs", disc = Color.White) { onChange(filter.copy(result = "1-0")) },
            MenuOption(stringResource(R.string.guess_result_black), result == "0-1", gold, "resultat-noirs", disc = Color.Black) { onChange(filter.copy(result = "0-1")) },
            MenuOption(stringResource(R.string.guess_result_draw), result == "1/2-1/2", gold, "resultat-nulle", icon = Icons.Default.DragHandle) { onChange(filter.copy(result = "1/2-1/2")) },
        ), tag = "menu-resultat", iconOnlyWhenIdle = true)
        ChipButton(
            stringResource(R.string.guess_miniatures), filter.miniaturesOnly, Modifier.testTag("miniatures"),
            icon = Icons.Default.Bolt, tint = gold,
        ) { onChange(filter.copy(miniaturesOnly = !filter.miniaturesOnly)) }
        if (filter.era != null || filter.family != null || filter.result != null || filter.miniaturesOnly) {
            TextButton(
                onClick = { onChange(filter.copy(era = null, family = null, result = null, miniaturesOnly = false)) },
                modifier = Modifier.testTag("deviner-tout-effacer"),
            ) { Text(stringResource(R.string.guess_clear_all), color = gold, fontWeight = FontWeight.SemiBold) }
        }
    }
}

/** Un maître : son portrait dessiné quand il y en a un (tools/master-portraits), ses initiales sinon. */
@Composable
private fun Medallion(player: MasterGameLibrary.Player, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(
        modifier.clip(RoundedCornerShape(12.dp)).clickable(onClick = onClick)
            .testTag("maitre-${MasterGameLibrary.surname(player.name)}"),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(3.dp),
    ) {
        val portrait = rememberPortrait(player.name)
        Box(Modifier.size(56.dp), contentAlignment = Alignment.Center) {
            if (portrait != null) {
                Image(portrait, null, contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize().clip(CircleShape))
            } else {
                Box(Modifier.fillMaxSize().clip(CircleShape)
                    .background(Brush.verticalGradient(listOf(Palette.surfaceElevated, Palette.surface))))
                Text(MasterGameLibrary.initials(player.name), fontSize = 17.sp, fontWeight = FontWeight.Bold,
                    fontFamily = FontFamily.Serif, color = Palette.gold)
            }
            Box(Modifier.fillMaxSize().border(2.dp, Palette.gold.copy(alpha = 0.55f), CircleShape))
        }
        Text(MasterGameLibrary.surname(player.name), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
            color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(stringResource(R.string.guess_games_count, player.gameCount), fontSize = 11.sp, color = Palette.textTertiary,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** Les filtres de « Vos parties » : une rangée de menus, qui ne propose que ce que la bibliothèque contient. Pendant d'iOS (`ownFiltersBar`). */
@Composable
private fun OwnFilters(infos: List<OwnGameInfo>, filter: OwnGamesFilter, onChange: (OwnGamesFilter) -> Unit) {
    val gold = Palette.gold
    val sources = OwnSource.entries.filter { s -> infos.any { it.source == s } }
    val accounts = OwnGamesFilter.accounts(infos, filter.source)
    val speeds = OnlineSpeed.entries.filter { s -> infos.any { it.speed == s } }
    val families = MasterGameLibrary.EcoFamily.entries.filter { f -> infos.any { it.family == f } }
    val familyLabels = listOf(R.string.guess_eco_a, R.string.guess_eco_b, R.string.guess_eco_c, R.string.guess_eco_d, R.string.guess_eco_e)
    Row(
        Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        if (sources.size > 1) FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_all_sources), filter.source == null, gold, "vp-source-toutes", icon = Icons.Default.FileDownload) { onChange(filter.copy(source = null)) },
        ) + sources.map { s ->
            MenuOption(when (s) { OwnSource.Lichess -> "Lichess"; OwnSource.ChessCom -> "Chess.com"; OwnSource.Other -> stringResource(R.string.lib_files) },
                filter.source == s, gold, "vp-source-${s.name}", icon = Icons.Default.FileDownload) { onChange(filter.copy(source = s)) }
        }, tag = "menu-vp-source", iconOnlyWhenIdle = true)
        if (accounts.isNotEmpty()) FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_all_accounts), filter.account == null, gold, "vp-compte-tous", icon = Icons.Default.Person) { onChange(filter.copy(account = null)) },
        ) + accounts.map { name ->
            MenuOption(name, filter.account.equals(name, ignoreCase = true), gold, "vp-compte-$name", icon = Icons.Default.Person) { onChange(filter.copy(account = name)) }
        }, tag = "menu-vp-compte", iconOnlyWhenIdle = true)
        FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_result_all), filter.outcome == null, gold, "vp-resultat-tous", icon = Icons.Default.Flag) { onChange(filter.copy(outcome = null)) },
            MenuOption(stringResource(R.string.online_wins), filter.outcome == OnlineOutcome.Win, gold, "vp-resultat-gagnees", icon = Icons.Default.EmojiEvents) { onChange(filter.copy(outcome = OnlineOutcome.Win)) },
            MenuOption(stringResource(R.string.online_draws), filter.outcome == OnlineOutcome.Draw, gold, "vp-resultat-nulles", icon = Icons.Default.DragHandle) { onChange(filter.copy(outcome = OnlineOutcome.Draw)) },
            MenuOption(stringResource(R.string.online_losses), filter.outcome == OnlineOutcome.Loss, gold, "vp-resultat-perdues", icon = Icons.Default.Flag) { onChange(filter.copy(outcome = OnlineOutcome.Loss)) },
        ), tag = "menu-vp-resultat", iconOnlyWhenIdle = true)
        if (speeds.isNotEmpty()) FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_all_speeds), filter.speed == null, gold, "vp-cadence-toutes", icon = Icons.Default.Timer) { onChange(filter.copy(speed = null)) },
        ) + speeds.map { s ->
            MenuOption(stringResource(when (s) {
                OnlineSpeed.Bullet -> R.string.online_bullet; OnlineSpeed.Blitz -> R.string.online_blitz
                OnlineSpeed.Rapid -> R.string.online_rapid; OnlineSpeed.Classical -> R.string.online_classical
            }), filter.speed == s, gold, "vp-cadence-${s.name}", icon = Icons.Default.Timer) { onChange(filter.copy(speed = s)) }
        }, tag = "menu-vp-cadence", iconOnlyWhenIdle = true)
        if (families.isNotEmpty()) FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_eco_all), filter.family == null, gold, "vp-eco-toutes", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = null)) },
        ) + families.map { f ->
            MenuOption(stringResource(familyLabels[MasterGameLibrary.EcoFamily.entries.indexOf(f)]), filter.family == f, gold, "vp-eco-${f.letter}", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = f)) }
        }, tag = "menu-vp-eco", iconOnlyWhenIdle = true)
        if (filter.isActive) {
            TextButton(onClick = { onChange(OwnGamesFilter(query = filter.query)) }, modifier = Modifier.testTag("vp-tout-effacer")) {
                Text(stringResource(R.string.guess_clear_all), color = gold, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

/** « Blitz · 2026 · 0-1 · Sicilian Defense ». Pendant de `GuessTheMoveExplorerView.importedSubtitle`. */
@Composable
private fun importedSubtitle(record: GameRecord): String {
    val headers = com.chesslab.analysis.OnlineGameParser.tags(record.pgn)
    val year = headers["Date"]?.take(4)?.takeIf { !it.startsWith("?") }
    val speed = OnlineSpeed.of(headers["TimeControl"])?.let {
        stringResource(when (it) {
            OnlineSpeed.Bullet -> R.string.online_bullet; OnlineSpeed.Blitz -> R.string.online_blitz
            OnlineSpeed.Rapid -> R.string.online_rapid; OnlineSpeed.Classical -> R.string.online_classical
        })
    }
    val opening = headers["Opening"] ?: headers["ECOUrl"]?.let { com.chesslab.analysis.OnlineGameParser.openingName(it) }
    // La cadence, l'année, le résultat, puis l'ouverture (la plus longue, donc la seule que la ligne tronque).
    return listOfNotNull(speed, year, record.result.replace("1/2", "½"), opening).filter { it.isNotEmpty() }.joinToString(" · ")
}

/** Une ligne de partie : vignette, titre, une ligne de détails, votre score ou le résultat. Pendant de `GuessGameRow`. */
@Composable
private fun GameRow(
    thumb: @Composable () -> Unit, title: String, subtitle: String, result: String?,
    score: GuessScores.Best?, modifier: Modifier, tag: String, inProgress: Boolean = false, onClick: () -> Unit,
) {
    val shape = RoundedCornerShape(14.dp)
    Row(
        modifier.fillMaxWidth().clip(shape).background(Palette.surface)
            .clickable(onClick = onClick).padding(horizontal = 10.dp, vertical = 8.dp).testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        thumb()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (subtitle.isNotEmpty()) Text(subtitle, fontSize = 12.sp, color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        if (inProgress) InProgressBadge()
        if (score != null) {
            ScoreBadge(score)
        } else if (!inProgress && !result.isNullOrEmpty()) {
            Text(result.replace("1/2", "½"), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
        }
    }
}

private const val IN_PROGRESS_SHOWN = 3

/** Une partie interrompue, à reprendre (pendant de `GuessInProgressBadge`, 01/12/2026). */
@Composable
private fun InProgressBadge() {
    Text(
        stringResource(R.string.guess_in_progress), fontSize = 11.sp, fontWeight = FontWeight.Black, color = Palette.gold,
        modifier = Modifier.border(1.dp, Palette.gold.copy(alpha = 0.6f), RoundedCornerShape(50))
            .padding(horizontal = 7.dp, vertical = 3.dp).testTag("deviner-en-cours-pastille"),
    )
}

/** Où en est une partie interrompue : « Coup 18 · 21/27 pts » (pendant de `GuessProgressText`). */
@Composable
internal fun progressStatus(progress: GuessProgress): String =
    progress.nextMoveNumber?.let { stringResource(R.string.guess_progress_status, it, progress.points, progress.maxPoints) }
        ?: stringResource(R.string.guess_progress_summary, progress.points, progress.maxPoints)

/** Une partie interrompue : un toucher la reprend, un appui long propose de l'abandonner (pendant de la ligne iOS). */
@OptIn(androidx.compose.foundation.ExperimentalFoundationApi::class)
@Composable
private fun InProgressRow(progress: GuessProgress, game: MasterGame?, modifier: Modifier, onAbandon: () -> Unit, onResume: () -> Unit) {
    val shape = RoundedCornerShape(14.dp)
    var menu by remember { mutableStateOf(false) }
    Box(modifier) {
        Row(
            Modifier.fillMaxWidth().clip(shape).background(Palette.surface).border(1.dp, Palette.gold.copy(alpha = 0.30f), shape)
                .combinedClickable(onClick = onResume, onLongClick = { menu = true })
                .padding(horizontal = 10.dp, vertical = 8.dp).testTag("deviner-en-cours"),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (game != null) GuessThumbnail(game.thumbFen, 52.dp) else ImportedThumbnail(progress.pgn, 52.dp)
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                val title = game?.let { gameTitle(it) } ?: MasterGameLibrary.headers(progress.pgn).let { h ->
                    "${MasterGameLibrary.surname(h["White"] ?: "?")} – ${MasterGameLibrary.surname(h["Black"] ?: "?")}"
                }
                Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
                Text(progressStatus(progress), fontSize = 12.sp, color = Palette.textTertiary, maxLines = 1)
            }
            Box(Modifier.size(30.dp).clip(CircleShape).background(Palette.gold), contentAlignment = Alignment.Center) {
                Icon(Icons.Default.PlayArrow, null, tint = Palette.background, modifier = Modifier.size(18.dp))
            }
            // Une croix VISIBLE, à DEUX temps : le premier toucher l'arme (rouge plein, croix blanche, plus grande), le second
            // abandonne — sans menu. Elle se désarme seule au bout de trois secondes. Pendant de iOS.
            var armed by remember { mutableStateOf(false) }
            androidx.compose.runtime.LaunchedEffect(armed) { if (armed) { kotlinx.coroutines.delay(3_000); armed = false } }
            val size by androidx.compose.animation.core.animateDpAsState(
                if (armed) 40.dp else 30.dp, androidx.compose.animation.core.spring(dampingRatio = 0.6f), label = "croix")
            Box(
                Modifier.size(size).clip(CircleShape)
                    .background(if (armed) Palette.danger else Palette.danger.copy(alpha = 0.14f))
                    .border(if (armed) 2.dp else 1.dp, if (armed) Color.White.copy(alpha = 0.85f) else Palette.danger.copy(alpha = 0.35f), CircleShape)
                    .clickable { if (armed) { armed = false; onAbandon() } else armed = true }
                    .testTag(if (armed) "deviner-abandonner-confirmer" else "deviner-abandonner-croix"),
                contentAlignment = Alignment.Center,
            ) {
                Icon(Icons.Default.Close, stringResource(R.string.guess_abandon), tint = if (armed) Color.White else Palette.danger,
                    modifier = Modifier.size(if (armed) 20.dp else 14.dp))
            }
        }
        DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
            DropdownMenuItem(
                text = { Text(stringResource(R.string.guess_abandon)) },
                onClick = { menu = false; onAbandon() },
                modifier = Modifier.testTag("deviner-abandonner"),
            )
        }
    }
}

/** Votre meilleur score sur une partie : « ★ 83 % », l'or plein dès 90 % (pendant de `GuessScoreBadge`). */
@Composable
private fun ScoreBadge(best: GuessScores.Best) {
    val top = best.percent >= 90
    Text(
        "★ ${best.percent} %", fontSize = 11.sp, fontWeight = FontWeight.Black,
        color = if (top) Palette.background else Palette.gold,
        modifier = Modifier.clip(RoundedCornerShape(50)).background(if (top) Palette.gold else Palette.background.copy(alpha = 0.85f))
            .border(1.dp, Palette.gold.copy(alpha = 0.6f), RoundedCornerShape(50))
            .padding(horizontal = 7.dp, vertical = 3.dp).testTag("meilleur-score"),
    )
}

/** La vignette d'une partie : sa position au 12e coup, sur le mini-plateau de l'app. Pendant de `GuessThumbnail`. */
@Composable
internal fun GuessThumbnail(fen: String?, size: Dp) {
    val shape = RoundedCornerShape(maxOf(6.dp, size * 0.06f))
    Box(Modifier.size(size).shadow(6.dp, shape).clip(shape).background(Palette.surfaceElevated)) {
        if (fen != null) MiniBoard(fen, modifier = Modifier.fillMaxSize())
    }
}

/** La vignette d'une partie IMPORTÉE : calculée à l'affichage, hors du fil principal (le recueil l'a dans son en-tête). */
@Composable
private fun ImportedThumbnail(pgn: String, size: Dp) {
    val fen by produceState<String?>(null, pgn) { value = withContext(Dispatchers.Default) { GuessTheMove.thumbnailFen(pgn) } }
    GuessThumbnail(fen, size)
}

/** Les portraits dessinés des maîtres (`master_portraits/<nom>.jpg`, recopiés depuis l'app iOS au build). */
internal object MasterPortraits {
    private val cache = java.util.concurrent.ConcurrentHashMap<String, ImageBitmap>()
    private val missing = java.util.Collections.newSetFromMap(java.util.concurrent.ConcurrentHashMap<String, Boolean>())

    private val marks = Regex("\\p{M}+")

    /** « Vachier-Lagrave, Maxime » → « vachier-lagrave » : le nom de famille sans accents, comme iOS. */
    fun key(name: String): String =
        Normalizer.normalize(MasterGameLibrary.surname(name), Normalizer.Form.NFD).replace(marks, "")
            .lowercase().replace(" ", "-")

    fun cached(name: String): ImageBitmap? = cache[key(name)]

    fun load(context: Context, name: String): ImageBitmap? {
        val key = key(name)
        cache[key]?.let { return it }
        if (key in missing) return null
        val image = runCatching {
            context.assets.open("master_portraits/$key.jpg").use { BitmapFactory.decodeStream(it) }?.asImageBitmap()
        }.getOrNull()
        if (image == null) missing += key else cache[key] = image
        return image
    }
}

@Composable
internal fun rememberPortrait(name: String): ImageBitmap? {
    val context = LocalContext.current
    val image by produceState(MasterPortraits.cached(name), name) {
        if (value == null) value = withContext(Dispatchers.IO) { MasterPortraits.load(context, name) }
    }
    return image
}

internal fun subtitle(game: MasterGame, context: Context): String =
    listOfNotNull(game.site ?: game.event, game.year?.toString(), game.eco,
        context.getString(R.string.guess_moves_count, game.moveCount))
        .filter { it.isNotEmpty() }.joinToString(" · ")

/** Une partie dont on ouvre les réglages : sa vignette et son surnom quand elle en a (pendant de `SetupRequest`). */
/** [isFromRecueil] : le précalcul existe, les moments clés aussi. */
data class SetupRequest(
    val pgn: String, val title: String, val subtitle: String, val moveCount: Int,
    val thumbFen: String? = null, val badge: String? = null,
    val isFromRecueil: Boolean = false, val result: String? = null,
) {
    companion object {
        fun of(game: MasterGame, context: Context) = SetupRequest(
            game.pgn, "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}",
            subtitle(game, context), game.moveCount, game.thumbFen,
            if (!game.isFamous) null
            else game.nickname?.let { GuessTheMoveNames.nickname(context, it) } ?: context.getString(R.string.guess_famous_game),
            isFromRecueil = true, result = game.result,
        )

        fun of(pgn: String, context: Context): SetupRequest {
            val h = MasterGameLibrary.headers(pgn)
            return SetupRequest(
                pgn, "${MasterGameLibrary.surname(h["White"] ?: "?")} – ${MasterGameLibrary.surname(h["Black"] ?: "?")}",
                listOfNotNull(h["Event"], h["Date"]?.take(4), h["Result"]).filter { it.isNotEmpty() && !it.startsWith("?") }.joinToString(" · "),
                (MasterGameLibrary.movetext(pgn).size + 1) / 2,
                GuessTheMove.thumbnailFen(pgn),
                result = h["Result"],
            )
        }
    }
}

/** Les réglages d'une partie : le camp à deviner et le coup de départ, retenus d'une partie à l'autre. */
@OptIn(ExperimentalMaterial3Api::class, ExperimentalLayoutApi::class)
@Composable
fun GuessSetupSheet(
    request: SetupRequest, onDismiss: () -> Unit,
    /** Une partie interrompue de cette partie (01/12/2026) : « Reprendre » passe devant, « Commencer » devient
     *  « Recommencer » et l'abandonne. Pendant iOS. */
    progress: GuessProgress? = null, onResume: (GuessProgress) -> Unit = {},
    onStart: (GuessTheMove.Settings) -> Unit,
) {
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("guess", Context.MODE_PRIVATE) }
    var side by remember { mutableStateOf(runCatching { GuessTheMove.Side.valueOf(prefs.getString("side", null) ?: "both") }.getOrDefault(GuessTheMove.Side.both)) }
    val maxStart = maxOf(1, request.moveCount)
    var start by remember { mutableIntStateOf(prefs.getInt("startMove", GuessTheMove.DEFAULT_START_MOVE)) }
    var keyMoments by remember { mutableStateOf(prefs.getBoolean("keyMoments", false)) }
    // Déployée d'emblée : à mi-hauteur (l'état par défaut de Material), la feuille était plus courte que son
    // contenu et « Commencer » dépassait de l'écran, à moitié sous les boutons du système — un toucher en son centre
    // tombait sur « Accueil » (Galaxy A16, 31/12/2026). iOS lui donne une hauteur calculée sur son contenu.
    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = androidx.compose.material3.rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Palette.background,
    ) {
        Column(Modifier.padding(horizontal = 16.dp).padding(bottom = 20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                request.thumbFen?.let { GuessThumbnail(it, 72.dp) }
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    request.badge?.let {
                        Text(it.uppercase(), fontSize = 12.sp, fontWeight = FontWeight.Black, letterSpacing = 0.8.sp,
                            color = Palette.gold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    Text(request.title, fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                    if (request.subtitle.isNotEmpty()) Text(request.subtitle, fontSize = 14.sp, color = Palette.textSecondary)
                }
            }
            Text(stringResource(R.string.guess_side), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
            // Chaque puce à SA largeur, et la rangée passe à la ligne s'il le faut : en quatre cases égales, la
            // plus longue se rognait (« Vainque », 384 dp, 31/12/2026). iOS a un sélecteur segmenté, qui ajuste son
            // texte ; les puces de Compose ne le font pas.
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf(GuessTheMove.Side.white to R.string.guess_side_white, GuessTheMove.Side.black to R.string.guess_side_black,
                    GuessTheMove.Side.both to R.string.guess_side_both, GuessTheMove.Side.winner to R.string.guess_side_winner).forEach { (value, label) ->
                    ChipButton(stringResource(label), side == value, Modifier.testTag("camp-${value.name}")) { side = value }
                }
            }
            if (side == GuessTheMove.Side.winner && side.resolved(request.result) == GuessTheMove.Side.both) {
                Text(stringResource(R.string.guess_side_winner_draw), fontSize = 12.sp, color = Palette.textTertiary)
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(stringResource(R.string.guess_key_moments), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                        color = if (request.isFromRecueil) Palette.textPrimary else Palette.textTertiary)
                    Text(
                        stringResource(if (request.isFromRecueil) R.string.guess_key_moments_note else R.string.guess_key_moments_recueil_only),
                        fontSize = 12.sp, color = Palette.textTertiary,
                    )
                }
                androidx.compose.material3.Switch(
                    checked = keyMoments && request.isFromRecueil, enabled = request.isFromRecueil,
                    onCheckedChange = { keyMoments = it },
                    colors = androidx.compose.material3.SwitchDefaults.colors(checkedTrackColor = Palette.gold),
                    modifier = Modifier.testTag("moments-cles"),
                )
            }
            // Un curseur, pas deux boutons « − » « + » : monter au coup 22 demandait 21 appuis (UX 03/12/2026).
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(stringResource(R.string.guess_start_from, minOf(start, maxStart)), fontSize = 14.sp,
                    fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, modifier = Modifier.testTag("coup-depart"))
                Text(stringResource(R.string.guess_start_note), fontSize = 12.sp, color = Palette.textTertiary)
                if (maxStart > 1) {
                    androidx.compose.material3.Slider(
                        value = minOf(start, maxStart).toFloat(), onValueChange = { start = it.toInt() },
                        valueRange = 1f..maxStart.toFloat(), steps = maxOf(0, maxStart - 2),
                        colors = androidx.compose.material3.SliderDefaults.colors(
                            thumbColor = Palette.gold, activeTrackColor = Palette.gold, inactiveTrackColor = Palette.surfaceElevated,
                            activeTickColor = Color.Transparent, inactiveTickColor = Color.Transparent,
                        ),
                        modifier = Modifier.testTag("coup-curseur"),
                    )
                }
            }
            if (progress != null) {
                Button(
                    onClick = { onResume(progress) },
                    colors = ButtonDefaults.buttonColors(containerColor = Palette.gold, contentColor = Palette.background),
                    modifier = Modifier.fillMaxWidth().height(56.dp).testTag("deviner-reprendre"),
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Default.PlayArrow, null)
                            Spacer(Modifier.width(8.dp))
                            Text(stringResource(R.string.guess_resume), fontWeight = FontWeight.Bold)
                        }
                        Text(progressStatus(progress), fontSize = 12.sp)
                    }
                }
            }
            val startNew = {
                val chosen = minOf(start, maxStart)
                prefs.edit().putString("side", side.name).putInt("startMove", chosen).putBoolean("keyMoments", keyMoments).apply()
                onStart(GuessTheMove.Settings(side, chosen, keyMomentsOnly = keyMoments && request.isFromRecueil))
            }
            if (progress == null) {
                Button(
                    onClick = startNew,
                    colors = ButtonDefaults.buttonColors(containerColor = Palette.gold, contentColor = Palette.background),
                    modifier = Modifier.fillMaxWidth().height(48.dp).testTag("deviner-commencer"),
                ) {
                    Icon(Icons.Default.PlayArrow, null)
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(R.string.guess_start), fontWeight = FontWeight.Bold)
                }
            } else {
                OutlinedButton(
                    onClick = startNew,
                    border = androidx.compose.foundation.BorderStroke(1.5.dp, Palette.gold.copy(alpha = 0.6f)),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = Palette.gold),
                    modifier = Modifier.fillMaxWidth().height(48.dp).testTag("deviner-commencer"),
                ) {
                    Icon(Icons.Default.Refresh, null)
                    Spacer(Modifier.width(8.dp))
                    Text(stringResource(R.string.guess_start_over), fontWeight = FontWeight.Bold)
                }
            }
        }
    }
}

/** Les noms des parties célèbres, traduits. Pendant de `GuessTheMoveNames` (iOS). */
object GuessTheMoveNames {
    fun nickname(context: Context, id: String): String {
        val res = when (id) {
            "immortal" -> R.string.guess_nick_immortal
            "evergreen" -> R.string.guess_nick_evergreen
            "opera" -> R.string.guess_nick_opera
            "lasker-bauer" -> R.string.guess_nick_lasker_bauer
            "steinitz-bardeleben" -> R.string.guess_nick_steinitz_bardeleben
            "pillsbury-lasker" -> R.string.guess_nick_pillsbury_lasker
            "rubinstein-immortal" -> R.string.guess_nick_rubinstein_immortal
            "gold-coins" -> R.string.guess_nick_gold_coins
            "king-hunt" -> R.string.guess_nick_king_hunt
            "st-petersburg-1914" -> R.string.guess_nick_st_petersburg_1914
            "marshall-attack" -> R.string.guess_nick_marshall_attack
            "adams-torre" -> R.string.guess_nick_adams_torre
            "alekhine-hastings-1922" -> R.string.guess_nick_alekhine_hastings_1922
            "immortal-zugzwang" -> R.string.guess_nick_immortal_zugzwang
            "reti-bogoljubov" -> R.string.guess_nick_reti_bogoljubov
            "avro-1938" -> R.string.guess_nick_avro_1938
            "game-of-the-century" -> R.string.guess_nick_game_of_the_century
            "nezhmetdinov" -> R.string.guess_nick_nezhmetdinov
            "spassky-bronstein-1960" -> R.string.guess_nick_spassky_bronstein_1960
            "byrne-fischer-1963" -> R.string.guess_nick_byrne_fischer_1963
            "botvinnik-portisch" -> R.string.guess_nick_botvinnik_portisch
            "reykjavik-1972-game-6" -> R.string.guess_nick_reykjavik_1972_game_6
            "kasparov-immortal" -> R.string.guess_nick_kasparov_immortal
            "anand-immortal" -> R.string.guess_nick_anand_immortal
            "deep-blue-1997" -> R.string.guess_nick_deep_blue_1997
            else -> return id
        }
        return context.getString(res)
    }
}

/**
 * Vos statistiques générales (29/11/2026), dès la première partie jouée : parties, coups devinés, part des points,
 * record. Le détail (justes, coups du maître, tendance) est dans Progression. Pendant de `statsStrip` (iOS).
 */
@Composable
private fun StatsStrip(stats: GuessStats, onOpenStats: () -> Unit) {
    val shape = RoundedCornerShape(16.dp)
    // Une CARTE TEINTE, comme une tuile de l'accueil (01/12/2026, comme iOS) : voile et liseré de l'or, chiffres en or clair,
    // chevron dans un rond plein. Le seul indice était un petit chevron gris ; la couleur dit « touchez-moi » sans texte.
    Row(
        Modifier.fillMaxWidth().clip(shape)
            .background(cardGradient)
            .background(Brush.linearGradient(listOf(Palette.gold.copy(alpha = 0.30f), Palette.gold.copy(alpha = 0.06f))))
            .tintedCardBorder(Palette.gold, shape = shape)
            .clickable(onClick = onOpenStats)
            .padding(vertical = 12.dp).padding(start = 6.dp, end = 10.dp).testTag("deviner-statistiques"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        StatFigure("${stats.games}", pluralStringResource(R.plurals.guess_stats_games, stats.games))
        StatFigure("${stats.moves}", stringResource(R.string.guess_stats_moves))
        StatFigure("${stats.percent} %", stringResource(R.string.guess_stats_points))
        stats.record?.let { StatFigure("$it %", stringResource(R.string.guess_stats_record)) }
        Box(
            Modifier.padding(start = 6.dp).size(30.dp).clip(CircleShape).background(Palette.gold),
            contentAlignment = Alignment.Center,
        ) {
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, stringResource(R.string.guess_stats_all), tint = Palette.background, modifier = Modifier.size(18.dp))
        }
    }
}

@Composable
private fun RowScope.StatFigure(value: String, label: String) {
    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = androidx.compose.ui.graphics.lerp(Palette.gold, Color.White, 0.45f), maxLines = 1)
        Text(label, fontSize = 11.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}
