package com.chesslab.guess

import android.content.Context
import android.graphics.BitmapFactory
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.DragHandle
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.PlayArrow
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
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.text.Normalizer

/**
 * L'entrée de « Devinez le coup » : une BIBLIOTHÈQUE à parcourir, pas une liste de tuiles. Pendant de
 * `GuessTheMoveExplorerView.swift` (refonte iOS du 28/11/2026, portée le 29/11/2026) : une partie à la une, un
 * carrousel de parties célèbres avec la vignette de leur position, les maîtres en médaillons DESSINÉS rangés par
 * époque, vos parties importées. Dès qu'on cherche ou qu'on filtre, la page devient une liste de parties à
 * vignette. UNE couleur d'accent, l'or du module ; le contenu est centré et borné en largeur (tablettes).
 */
@Composable
fun GuessTheMoveExplorerScreen(
    initialPgn: String? = null,
    onStart: (String, GuessTheMove.Settings) -> Unit,
) {
    val context = LocalContext.current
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
    // Vos essais (pendant iOS, 28/11/2026) : le meilleur score de chaque partie s'affiche sur sa carte.
    val attempts by remember { LibraryDatabase.get(context).guessAttempts().observeAll() }.collectAsState(initial = emptyList())
    val bestScores = remember(attempts) { GuessScores.best(attempts) }
    val guessStats = remember(attempts) { GuessStats.compute(attempts) }
    // La une : une partie pas encore jouée, célèbre d'abord ; elle change dès qu'on l'a jouée.
    val featured = remember(games, bestScores) { MasterGameLibrary.featured(games, bestScores) }
    fun best(pgn: String): GuessScores.Best? = if (bestScores.isEmpty() || pgn.isBlank()) null else bestScores[GuessScores.key(pgn)]
    val imported = records.filter { it.source == "imported" && it.variant == null && it.pgn.isNotBlank() }

    var filter by remember { mutableStateOf(MasterGameLibrary.Filter()) }
    // « Tout voir » de vos parties importées : la liste complète à la place de l'accueil de l'explorateur.
    var showsAllImported by remember { mutableStateOf(false) }
    var setup by remember { mutableStateOf<SetupRequest?>(initialPgn?.let { SetupRequest.of(it, context) }) }
    val results = remember(filter, games) { filter.results(games) }

    // Depuis les parties d'un maître, une recherche, des filtres ou la liste de vos parties, le retour (flèche de la
    // barre ou du téléphone) ramène à l'accueil de « Devinez le coup », pas à celui de l'app. Comme iOS.
    val isInSubpage = !filter.isEmpty || showsAllImported
    BackHandler(enabled = isInSubpage) {
        filter = MasterGameLibrary.Filter()
        showsAllImported = false
    }
    // Une autre liste (un maître touché, « Tout voir », une recherche, le retour à l'accueil) s'ouvre EN HAUT
    // (pendant iOS, 29/11/2026) : la page gardait la position de l'accueil — les maîtres sont tout en bas — et la
    // liste, plus courte, apparaissait comme un écran vide. Taper dans la recherche ne fait pas sauter la page :
    // seul le passage d'une recherche vide à une recherche commencée (ou l'inverse) compte, comme `isTyping` (iOS).
    val listState = rememberLazyListState()
    LaunchedEffect(filter.copy(query = ""), filter.query.isEmpty(), showsAllImported) { listState.scrollToItem(0) }
    fun open(game: MasterGame) { setup = SetupRequest.of(game, context) }
    fun open(record: GameRecord) { if (record.pgn.isNotBlank()) setup = SetupRequest.of(record.pgn, context) }

    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        LazyColumn(
            Modifier.widthIn(max = 880.dp).fillMaxSize().testTag("deviner-explorateur"),
            state = listState,
            contentPadding = PaddingValues(vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            item {
                Column(Modifier.padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(stringResource(R.string.guess_master_games_count, games.size).uppercase(), fontSize = 12.sp,
                        fontWeight = FontWeight.Black, letterSpacing = 1.1.sp, color = Palette.gold)
                    Text(stringResource(R.string.guess_intro), fontSize = 13.sp, lineHeight = 17.sp, color = Palette.textSecondary)
                    guessStats?.let { Box(Modifier.padding(top = 4.dp)) { StatsStrip(it) } }
                }
            }
            if (filter.isEmpty && featured != null) {
                item { Box(Modifier.padding(top = 12.dp)) { FeaturedCard(featured) { open(featured) } } }
            }
            item {
                Column(Modifier.padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    SearchField(filter.query) { filter = filter.copy(query = it) }
                    Filters(filter) { filter = it }
                }
            }

            if (showsAllImported) {
                item {
                    Row(Modifier.padding(horizontal = 16.dp).padding(top = 12.dp).fillMaxWidth(), verticalAlignment = Alignment.Bottom) {
                        Text(stringResource(R.string.guess_imported), fontSize = 18.sp, fontWeight = FontWeight.Bold,
                            color = Palette.textPrimary, modifier = Modifier.weight(1f))
                        Text(stringResource(R.string.guess_games_count, imported.size), fontSize = 15.sp, color = Palette.textTertiary)
                    }
                }
                items(imported, key = { "toutes-${it.id}" }) { record ->
                    GameRow(
                        thumb = { ImportedThumbnail(record.pgn, 46.dp) },
                        title = "${record.white} – ${record.black}", badge = null,
                        subtitle = importedSubtitle(record), result = null, score = best(record.pgn),
                        modifier = Modifier.padding(horizontal = 16.dp), tag = "importee-${record.id}",
                    ) { open(record) }
                }
            } else if (filter.isEmpty) {
                if (famous.isNotEmpty()) item {
                    Column(Modifier.padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        ExplorerSectionHeader(stringResource(R.string.guess_famous), famous.size) { filter = filter.copy(famousOnly = true) }
                        LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            items(famous, key = { it.id }) { game -> FamousCard(game, best(game.pgn)) { open(game) } }
                        }
                    }
                }
                item {
                    Column(Modifier.padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        ExplorerSectionHeader(stringResource(R.string.guess_masters), players.size, action = null)
                        MasterGameLibrary.Era.entries.forEach { era ->
                            val inEra = players.filter { it.era == era }
                            if (inEra.isNotEmpty()) Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text(stringResource(eraTitle(era)).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.Bold,
                                    letterSpacing = 0.8.sp, color = Palette.textTertiary, modifier = Modifier.padding(horizontal = 16.dp))
                                LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    items(inEra, key = { it.name }) { player ->
                                        Medallion(player) { filter = filter.copy(player = player.name, era = null) }
                                    }
                                }
                            }
                        }
                    }
                }
                if (imported.isNotEmpty()) item {
                    Column(Modifier.padding(top = 12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        ExplorerSectionHeader(stringResource(R.string.guess_imported), imported.size) { showsAllImported = true }
                        LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                            items(imported.take(15), key = { "imp-${it.id}" }) { record -> ImportedCard(record, best(record.pgn)) { open(record) } }
                        }
                        Text(stringResource(R.string.guess_import_hint), fontSize = 12.sp, color = Palette.textTertiary,
                            modifier = Modifier.padding(horizontal = 16.dp))
                    }
                }
            } else {
                item {
                    Row(Modifier.padding(horizontal = 16.dp).padding(top = 6.dp).fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Text(stringResource(R.string.guess_games_count, results.size), fontSize = 16.sp, fontWeight = FontWeight.SemiBold,
                            color = Palette.textPrimary, modifier = Modifier.weight(1f).testTag("deviner-nombre"))
                        // Une liste OUVERTE (« Tout voir » des célèbres, un maître touché) se ferme ; une recherche ou des
                        // filtres s'effacent (pendant iOS, 29/11/2026). Les deux ramènent à l'accueil du module.
                        TextButton(onClick = { filter = MasterGameLibrary.Filter() }, modifier = Modifier.testTag("deviner-fermer-liste")) {
                            Text(stringResource(if (MasterGameLibrary.isOpenedList(filter)) R.string.guess_close_list else R.string.guess_clear_all),
                                color = Palette.gold, fontWeight = FontWeight.SemiBold)
                        }
                    }
                    if (results.isEmpty()) {
                        Text(stringResource(R.string.guess_no_match), color = Palette.textTertiary, modifier = Modifier.padding(horizontal = 16.dp))
                    }
                }
                items(results, key = { it.id }) { game ->
                    GameRow(
                        thumb = { GuessThumbnail(game.thumbFen, 46.dp) },
                        title = "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}",
                        badge = if (game.isFamous) famousBadge(game) else null,
                        subtitle = subtitle(game, context), result = game.result, score = best(game.pgn),
                        modifier = Modifier.padding(horizontal = 16.dp), tag = "partie-${game.id}",
                    ) { open(game) }
                }
            }
        }
    }

    setup?.let { request ->
        GuessSetupSheet(request, onDismiss = { setup = null }) { settings ->
            setup = null
            onStart(request.pgn, settings)
        }
    }
}

private fun eraTitle(era: MasterGameLibrary.Era): Int = when (era) {
    MasterGameLibrary.Era.romantic -> R.string.guess_era_romantic
    MasterGameLibrary.Era.classical -> R.string.guess_era_classical
    MasterGameLibrary.Era.modern -> R.string.guess_era_modern
    MasterGameLibrary.Era.contemporary -> R.string.guess_era_contemporary
}

/** Le surnom traduit d'une partie célèbre, « Partie célèbre » pour celles qui n'en ont pas. */
@Composable
private fun famousBadge(game: MasterGame): String =
    game.nickname?.let { GuessTheMoveNames.nickname(LocalContext.current, it) } ?: stringResource(R.string.guess_famous_game)

/** Un surnom traduit quand il y en a un (« La partie immortelle »), sinon les joueurs. Pendant de `GuessGameTitle`. */
@Composable
private fun gameTitle(game: MasterGame): String =
    game.nickname?.let { GuessTheMoveNames.nickname(LocalContext.current, it) }
        ?: "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}"

/** Les joueurs sous un surnom, le tournoi sinon. */
private fun gameSubtitle(game: MasterGame): String =
    if (game.nickname != null) "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}"
    else game.event ?: game.site ?: ""

private fun gamePlace(game: MasterGame): String = listOfNotNull(game.site ?: game.event, game.year?.toString()).joinToString(" · ")

@Composable
private fun ExplorerSectionHeader(title: String, count: Int, action: (() -> Unit)?) {
    Row(Modifier.padding(horizontal = 16.dp).fillMaxWidth(), verticalAlignment = Alignment.Bottom) {
        Text(title, fontSize = 18.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
        Spacer(Modifier.width(8.dp))
        Text("$count", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary,
            modifier = Modifier.padding(bottom = 2.dp))
        Spacer(Modifier.weight(1f))
        if (action != null) {
            Text(stringResource(R.string.guess_see_all), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.gold,
                modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable(onClick = action).padding(4.dp).testTag("tout-voir"))
        }
    }
}

/** La partie à la une : une partie célèbre, la même toute la journée (et la même que sur l'iPhone). */
@Composable
private fun FeaturedCard(game: MasterGame, onClick: () -> Unit) {
    val shape = RoundedCornerShape(22.dp)
    Row(
        Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(shape)
            .background(Brush.linearGradient(listOf(Palette.gold.copy(alpha = 0.20f), Palette.surface)))
            .border(1.dp, Palette.gold.copy(alpha = 0.35f), shape)
            .clickable(onClick = onClick).padding(12.dp).testTag("deviner-une"),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        GuessThumbnail(game.thumbFen, 104.dp)
        Column(Modifier.weight(1f).heightIn(min = 104.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(stringResource(R.string.guess_featured).uppercase(), fontSize = 11.sp, fontWeight = FontWeight.Black,
                letterSpacing = 1.2.sp, color = Palette.gold)
            Text(gameTitle(game), fontSize = 17.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary,
                maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 20.sp)
            Text("${MasterGameLibrary.displayName(game.white)} – ${MasterGameLibrary.displayName(game.black)}",
                fontSize = 13.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(gamePlace(game), fontSize = 12.sp, color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Spacer(Modifier.weight(1f))
            Row(
                Modifier.clip(CircleShape).background(tintGradient(Palette.gold)).padding(horizontal = 12.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Default.PlayArrow, null, tint = Palette.background, modifier = Modifier.size(15.dp))
                Spacer(Modifier.width(6.dp))
                Text(stringResource(R.string.guess_play_featured), fontSize = 14.sp, fontWeight = FontWeight.Bold,
                    color = Palette.background, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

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
        ), tag = "menu-epoque")
        val family = filter.family
        val familyLabels = listOf(R.string.guess_eco_a, R.string.guess_eco_b, R.string.guess_eco_c, R.string.guess_eco_d, R.string.guess_eco_e)
        FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_eco_all), family == null, gold, "eco-toutes", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = null)) },
        ) + MasterGameLibrary.EcoFamily.entries.mapIndexed { i, f ->
            MenuOption(stringResource(familyLabels[i]), family == f, gold, "eco-${f.letter}", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = f)) }
        }, tag = "menu-eco")
        val result = filter.result
        FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_result_all), result == null, gold, "resultat-tous", icon = Icons.Default.Flag) { onChange(filter.copy(result = null)) },
            MenuOption(stringResource(R.string.guess_result_white), result == "1-0", gold, "resultat-blancs", disc = Color.White) { onChange(filter.copy(result = "1-0")) },
            MenuOption(stringResource(R.string.guess_result_black), result == "0-1", gold, "resultat-noirs", disc = Color.Black) { onChange(filter.copy(result = "0-1")) },
            MenuOption(stringResource(R.string.guess_result_draw), result == "1/2-1/2", gold, "resultat-nulle", icon = Icons.Default.DragHandle) { onChange(filter.copy(result = "1/2-1/2")) },
        ), tag = "menu-resultat")
        ChipButton(
            stringResource(R.string.guess_miniatures), filter.miniaturesOnly, Modifier.testTag("miniatures"),
            icon = Icons.Default.Bolt, tint = gold,
        ) { onChange(filter.copy(miniaturesOnly = !filter.miniaturesOnly)) }
    }
}

@Composable
private fun FamousCard(game: MasterGame, score: GuessScores.Best?, onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Column(
        Modifier.clip(shape).background(Palette.surface).border(1.dp, Palette.stroke, shape)
            .clickable(onClick = onClick).padding(8.dp).width(124.dp)
            .testTag("celebre-${game.nickname ?: "partie${game.id}"}"),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(contentAlignment = Alignment.TopEnd) {
            GuessThumbnail(game.thumbFen, 124.dp)
            score?.let { Box(Modifier.padding(6.dp)) { ScoreBadge(it) } }
        }
        Text(gameTitle(game), fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary,
            maxLines = 2, overflow = TextOverflow.Ellipsis, lineHeight = 17.sp, modifier = Modifier.height(34.dp))
        Text(gameSubtitle(game), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.gold,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(game.year?.toString() ?: "", fontSize = 11.sp, color = Palette.textTertiary)
    }
}

/** Un maître : son portrait dessiné quand il y en a un (tools/master-portraits), ses initiales sinon. */
@Composable
private fun Medallion(player: MasterGameLibrary.Player, onClick: () -> Unit) {
    Column(
        Modifier.width(70.dp).clip(RoundedCornerShape(12.dp)).clickable(onClick = onClick)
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
        Text(stringResource(R.string.guess_games_count, player.gameCount), fontSize = 11.sp, color = Palette.textTertiary, maxLines = 1)
    }
}

@Composable
private fun ImportedCard(record: GameRecord, score: GuessScores.Best?, onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Column(
        Modifier.clip(shape).background(Palette.surface).border(1.dp, Palette.stroke, shape)
            .clickable(onClick = onClick).padding(8.dp).width(100.dp).testTag("importee-${record.id}"),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(contentAlignment = Alignment.TopEnd) {
            ImportedThumbnail(record.pgn, 100.dp)
            score?.let { Box(Modifier.padding(5.dp)) { ScoreBadge(it) } }
        }
        Text("${MasterGameLibrary.surname(record.white.ifEmpty { "?" })} – ${MasterGameLibrary.surname(record.black.ifEmpty { "?" })}",
            fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary, maxLines = 2,
            overflow = TextOverflow.Ellipsis, lineHeight = 17.sp, modifier = Modifier.height(34.dp))
        Text(importedSubtitle(record), fontSize = 11.sp, color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

private fun importedSubtitle(record: GameRecord): String {
    val year = MasterGameLibrary.headers(record.pgn)["Date"]?.take(4)?.takeIf { !it.startsWith("?") }
    return listOfNotNull(year, record.result.replace("1/2", "½")).filter { it.isNotEmpty() }.joinToString(" · ")
}

@Composable
private fun GameRow(
    thumb: @Composable () -> Unit, title: String, badge: String?, subtitle: String, result: String?,
    score: GuessScores.Best?, modifier: Modifier, tag: String, onClick: () -> Unit,
) {
    val shape = RoundedCornerShape(16.dp)
    Row(
        modifier.fillMaxWidth().clip(shape).background(Palette.surface).border(1.dp, Palette.stroke, shape)
            .clickable(onClick = onClick).padding(8.dp).testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        thumb()
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (badge != null) Row(verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Default.Star, null, tint = Palette.gold, modifier = Modifier.size(12.dp))
                Spacer(Modifier.width(4.dp))
                Text(badge, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.gold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            if (subtitle.isNotEmpty()) Text(subtitle, fontSize = 12.sp, color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        score?.let { ScoreBadge(it) }
        if (!result.isNullOrEmpty()) {
            Text(result.replace("1/2", "½"), fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Palette.textSecondary,
                modifier = Modifier.clip(CircleShape).background(Palette.surfaceElevated).padding(horizontal = 8.dp, vertical = 4.dp))
        } else {
            Icon(Icons.Default.ChevronRight, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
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
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GuessSetupSheet(request: SetupRequest, onDismiss: () -> Unit, onStart: (GuessTheMove.Settings) -> Unit) {
    val context = LocalContext.current
    val prefs = remember { context.getSharedPreferences("guess", Context.MODE_PRIVATE) }
    var side by remember { mutableStateOf(runCatching { GuessTheMove.Side.valueOf(prefs.getString("side", null) ?: "both") }.getOrDefault(GuessTheMove.Side.both)) }
    val maxStart = maxOf(1, request.moveCount)
    var start by remember { mutableIntStateOf(prefs.getInt("startMove", GuessTheMove.DEFAULT_START_MOVE)) }
    var keyMoments by remember { mutableStateOf(prefs.getBoolean("keyMoments", false)) }
    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Palette.background) {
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
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                listOf(GuessTheMove.Side.white to R.string.guess_side_white, GuessTheMove.Side.black to R.string.guess_side_black,
                    GuessTheMove.Side.both to R.string.guess_side_both, GuessTheMove.Side.winner to R.string.guess_side_winner).forEach { (value, label) ->
                    ChipButton(stringResource(label), side == value, Modifier.weight(1f).testTag("camp-${value.name}")) { side = value }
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
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(stringResource(R.string.guess_start_from, minOf(start, maxStart)), fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, modifier = Modifier.testTag("coup-depart"))
                    Text(stringResource(R.string.guess_start_note), fontSize = 12.sp, color = Palette.textTertiary)
                }
                OutlinedButton(onClick = { start = (minOf(start, maxStart) - 1).coerceAtLeast(1) }, modifier = Modifier.testTag("coup-moins")) { Text("−") }
                Spacer(Modifier.width(6.dp))
                OutlinedButton(onClick = { start = (start + 1).coerceAtMost(maxStart) }, modifier = Modifier.testTag("coup-plus")) { Text("+") }
            }
            Button(
                onClick = {
                    val chosen = minOf(start, maxStart)
                    prefs.edit().putString("side", side.name).putInt("startMove", chosen).putBoolean("keyMoments", keyMoments).apply()
                    onStart(GuessTheMove.Settings(side, chosen, keyMomentsOnly = keyMoments && request.isFromRecueil))
                },
                colors = ButtonDefaults.buttonColors(containerColor = Palette.gold, contentColor = Palette.background),
                modifier = Modifier.fillMaxWidth().height(48.dp).testTag("deviner-commencer"),
            ) {
                Icon(Icons.Default.PlayArrow, null)
                Spacer(Modifier.width(8.dp))
                Text(stringResource(R.string.guess_start), fontWeight = FontWeight.Bold)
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
private fun StatsStrip(stats: GuessStats) {
    val shape = RoundedCornerShape(14.dp)
    Row(
        Modifier.fillMaxWidth().background(Palette.surface.copy(alpha = 0.7f), shape)
            .border(1.dp, Palette.gold.copy(alpha = 0.25f), shape).padding(vertical = 8.dp).testTag("deviner-statistiques"),
    ) {
        StatFigure("${stats.games}", pluralStringResource(R.plurals.guess_stats_games, stats.games))
        StatFigure("${stats.moves}", stringResource(R.string.guess_stats_moves))
        StatFigure("${stats.percent} %", stringResource(R.string.guess_stats_points))
        stats.record?.let { StatFigure("$it %", stringResource(R.string.guess_stats_record)) }
    }
}

@Composable
private fun RowScope.StatFigure(value: String, label: String) {
    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
        Text(value, fontSize = 16.sp, fontWeight = FontWeight.Bold, color = Palette.gold, maxLines = 1)
        Text(label, fontSize = 11.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}
