package com.chesslab.guess

import android.content.Context
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.QuestionMark
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.Star
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.courses.FilterMenu
import com.chesslab.courses.MenuOption
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.*

/**
 * L'entrée de « Devinez le coup » : un EXPLORATEUR plutôt qu'une liste. Sans filtre, il présente les parties
 * célèbres, les grands maîtres et vos parties importées ; dès qu'on cherche ou filtre, il montre les parties
 * qui correspondent. Toucher une partie ouvre ses réglages. Pendant de `GuessTheMoveExplorerView.swift`.
 */
@Composable
fun GuessTheMoveExplorerScreen(
    initialPgn: String? = null,
    onStart: (String, GuessTheMove.Settings) -> Unit,
) {
    val context = LocalContext.current
    val games = remember { MasterGameLibrary.games(context.assets) }
    val players = remember(games) { MasterGameLibrary.players(games) }
    // Les parties à surnom traduit d'abord (« La partie immortelle »), puis les autres, chacune par année. Comme iOS.
    val famous = remember(games) {
        games.filter { it.isFamous }.sortedWith(compareBy({ if (it.nickname == null) 1 else 0 }, { it.year ?: 0 }))
    }
    val records by remember { LibraryDatabase.get(context).games().all() }.collectAsState(initial = emptyList())
    val imported = records.filter { it.source == "imported" && it.variant == null && it.pgn.isNotBlank() }

    var filter by remember { mutableStateOf(MasterGameLibrary.Filter()) }
    var setup by remember { mutableStateOf<SetupRequest?>(initialPgn?.let { SetupRequest.of(it, context) }) }
    val results = remember(filter, games) { games.filter(filter::matches) }

    LazyColumn(
        Modifier.fillMaxSize().testTag("deviner-explorateur"),
        contentPadding = PaddingValues(vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            Row(Modifier.padding(horizontal = 16.dp), verticalAlignment = Alignment.Top) {
                IconBadge(Icons.Default.QuestionMark, Palette.gold, size = 40.dp)
                Spacer(Modifier.width(12.dp))
                Text(stringResource(R.string.guess_intro), fontSize = 14.sp, color = Palette.textSecondary)
            }
        }
        item {
            Row(
                Modifier.padding(horizontal = 16.dp).fillMaxWidth().clip(RoundedCornerShape(12.dp))
                    .background(Palette.surface).padding(horizontal = 12.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Default.Search, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                BasicTextFieldWithPlaceholder(
                    filter.query, stringResource(R.string.guess_search_hint), Modifier.weight(1f), tag = "deviner-recherche",
                ) { filter = filter.copy(query = it) }
                if (filter.query.isNotEmpty()) {
                    Icon(Icons.Default.Close, stringResource(R.string.guess_clear), tint = Palette.textTertiary,
                        modifier = Modifier.size(18.dp).clickable { filter = filter.copy(query = "") })
                }
            }
        }
        item { Filters(filter) { filter = it } }

        if (filter.isEmpty) {
            if (famous.isNotEmpty()) {
                item { SectionHeader(stringResource(R.string.guess_famous), Modifier.padding(horizontal = 16.dp), icon = Icons.Default.Star, tint = Palette.gold) }
                item {
                    LazyRow(contentPadding = PaddingValues(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        items(famous, key = { it.id }) { game ->
                            FamousCard(game) { setup = SetupRequest.of(game, context) }
                        }
                    }
                }
            }
            item { SectionHeader(stringResource(R.string.guess_masters), Modifier.padding(horizontal = 16.dp), icon = Icons.Default.Person, tint = Palette.accent) }
            items(players.chunked(2)) { pair ->
                Row(Modifier.padding(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    pair.forEach { player ->
                        PlayerCard(player, Modifier.weight(1f)) { filter = filter.copy(player = player.name, era = null) }
                    }
                    if (pair.size == 1) Spacer(Modifier.weight(1f))
                }
            }
            if (imported.isNotEmpty()) {
                item { SectionHeader(stringResource(R.string.guess_imported), Modifier.padding(horizontal = 16.dp), icon = Icons.Default.Download, tint = Palette.info) }
                items(imported.take(30), key = { "imp-${it.id}" }) { record ->
                    GameRow("${record.white} – ${record.black}", record.result, null, Modifier.padding(horizontal = 16.dp), "importee-${record.id}") {
                        setup = SetupRequest.of(record.pgn, context)
                    }
                }
                item {
                    Text(stringResource(R.string.guess_import_hint), fontSize = 12.sp, color = Palette.textTertiary,
                        modifier = Modifier.padding(horizontal = 16.dp))
                }
            }
        } else {
            item {
                Row(Modifier.padding(horizontal = 16.dp).fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(stringResource(R.string.guess_games_count, results.size), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                        color = Palette.textSecondary, modifier = Modifier.weight(1f).testTag("deviner-nombre"))
                    TextButton(onClick = { filter = MasterGameLibrary.Filter() }) {
                        Text(stringResource(R.string.guess_clear_all), color = Palette.accent)
                    }
                }
            }
            if (results.isEmpty()) {
                item { Text(stringResource(R.string.guess_no_match), color = Palette.textTertiary, modifier = Modifier.padding(horizontal = 16.dp)) }
            }
            items(results, key = { it.id }) { game ->
                GameRow(
                    "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}",
                    subtitle(game, context), game.nickname, Modifier.padding(horizontal = 16.dp), "partie-${game.id}",
                    famous = game.isFamous,
                ) { setup = SetupRequest.of(game, context) }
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

@Composable
private fun Filters(filter: MasterGameLibrary.Filter, onChange: (MasterGameLibrary.Filter) -> Unit) {
    Row(
        Modifier.horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        filter.player?.let { player ->
            Row(
                Modifier.heightIn(min = 36.dp).clip(CircleShape).background(tintGradient(Palette.gold))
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
            MenuOption(stringResource(R.string.guess_era_all), era == null, Palette.gold, "epoque-toutes", icon = Icons.Default.Schedule) { onChange(filter.copy(era = null)) },
            MenuOption(stringResource(R.string.guess_era_romantic), era == MasterGameLibrary.Era.romantic, Palette.gold, "epoque-romantique", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.romantic)) },
            MenuOption(stringResource(R.string.guess_era_classical), era == MasterGameLibrary.Era.classical, Palette.gold, "epoque-classique", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.classical)) },
            MenuOption(stringResource(R.string.guess_era_modern), era == MasterGameLibrary.Era.modern, Palette.gold, "epoque-moderne", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.modern)) },
            MenuOption(stringResource(R.string.guess_era_contemporary), era == MasterGameLibrary.Era.contemporary, Palette.gold, "epoque-contemporaine", icon = Icons.Default.Schedule) { onChange(filter.copy(era = MasterGameLibrary.Era.contemporary)) },
        ), tag = "menu-epoque")
        val family = filter.family
        val familyLabels = listOf(R.string.guess_eco_a, R.string.guess_eco_b, R.string.guess_eco_c, R.string.guess_eco_d, R.string.guess_eco_e)
        FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_eco_all), family == null, Palette.warning, "eco-toutes", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = null)) },
        ) + MasterGameLibrary.EcoFamily.entries.mapIndexed { i, f ->
            MenuOption(stringResource(familyLabels[i]), family == f, Palette.warning, "eco-${f.letter}", icon = Icons.Default.MenuBook) { onChange(filter.copy(family = f)) }
        }, tag = "menu-eco")
        val result = filter.result
        FilterMenu(listOf(
            MenuOption(stringResource(R.string.guess_result_all), result == null, Palette.info, "resultat-tous", icon = Icons.Default.Flag) { onChange(filter.copy(result = null)) },
            MenuOption(stringResource(R.string.guess_result_white), result == "1-0", Palette.info, "resultat-blancs", disc = Color.White) { onChange(filter.copy(result = "1-0")) },
            MenuOption(stringResource(R.string.guess_result_black), result == "0-1", Palette.info, "resultat-noirs", disc = Color.Black) { onChange(filter.copy(result = "0-1")) },
            MenuOption(stringResource(R.string.guess_result_draw), result == "1/2-1/2", Palette.info, "resultat-nulle", icon = Icons.Default.Flag) { onChange(filter.copy(result = "1/2-1/2")) },
        ), tag = "menu-resultat")
        ChipButton(
            stringResource(R.string.guess_miniatures), filter.miniaturesOnly, Modifier.testTag("miniatures"),
            icon = Icons.Default.Bolt, tint = Palette.rose,
        ) { onChange(filter.copy(miniaturesOnly = !filter.miniaturesOnly)) }
    }
}

@Composable
private fun FamousCard(game: MasterGame, onClick: () -> Unit) {
    Column(
        Modifier.width(170.dp).height(116.dp).clip(RoundedCornerShape(14.dp)).background(Palette.surface)
            .border(1.dp, Palette.gold.copy(alpha = 0.35f), RoundedCornerShape(14.dp))
            .clickable(onClick = onClick).padding(12.dp).testTag("celebre-${game.nickname ?: "partie${game.id}"}"),
    ) {
        // Un surnom traduit quand il y en a un ; sinon les joueurs, puis le tournoi. Comme iOS.
        val players = "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}"
        val title = game.nickname?.let { GuessTheMoveNames.nickname(LocalContext.current, it) } ?: players
        val second = if (game.nickname != null) players else (game.event ?: game.site ?: "")
        Text(title, fontSize = 14.sp, fontWeight = FontWeight.Bold,
            color = Palette.textPrimary, maxLines = 2, overflow = TextOverflow.Ellipsis)
        Spacer(Modifier.height(4.dp))
        Text(second, fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold, color = Palette.gold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Spacer(Modifier.weight(1f))
        Text(listOfNotNull(game.site ?: game.event, game.year?.toString()).joinToString(" · "), fontSize = 11.sp,
            color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
private fun PlayerCard(player: MasterGameLibrary.Player, modifier: Modifier, onClick: () -> Unit) {
    Column(
        modifier.clip(RoundedCornerShape(12.dp)).background(Palette.surface).clickable(onClick = onClick)
            .padding(12.dp).testTag("maitre-${MasterGameLibrary.surname(player.name)}"),
    ) {
        Text(player.displayName, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
        val years = if (player.firstYear != null && player.lastYear != null) {
            if (player.firstYear == player.lastYear) "${player.firstYear}" else "${player.firstYear}–${player.lastYear}"
        } else null
        Text(listOfNotNull(years, stringResource(R.string.guess_games_count, player.gameCount)).joinToString(" · "),
            fontSize = 12.sp, color = Palette.textTertiary)
    }
}

@Composable
private fun GameRow(
    title: String, subtitle: String, nickname: String?, modifier: Modifier, tag: String,
    famous: Boolean = false, onClick: () -> Unit,
) {
    Row(
        modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(Palette.surface).clickable(onClick = onClick)
            .padding(12.dp).testTag(tag),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            if (nickname != null) {
                Text(GuessTheMoveNames.nickname(LocalContext.current, nickname), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                    color = Palette.gold, maxLines = 1)
            } else if (famous) {
                Text("★ " + stringResource(R.string.guess_famous_game), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                    color = Palette.gold, maxLines = 1)
            }
            Text(subtitle, fontSize = 12.sp, color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
        Icon(Icons.Default.ChevronRight, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
    }
}

internal fun subtitle(game: MasterGame, context: Context): String =
    listOfNotNull(game.site ?: game.event, game.year?.toString(), game.eco, game.result,
        context.getString(R.string.guess_moves_count, game.moveCount))
        .filter { it.isNotEmpty() }.joinToString(" · ")

/** Une partie dont on ouvre les réglages. */
data class SetupRequest(val pgn: String, val title: String, val subtitle: String, val moveCount: Int) {
    companion object {
        fun of(game: MasterGame, context: Context) = SetupRequest(
            game.pgn, "${MasterGameLibrary.surname(game.white)} – ${MasterGameLibrary.surname(game.black)}",
            subtitle(game, context), game.moveCount,
        )

        fun of(pgn: String, context: Context): SetupRequest {
            val h = MasterGameLibrary.headers(pgn)
            return SetupRequest(
                pgn, "${MasterGameLibrary.surname(h["White"] ?: "?")} – ${MasterGameLibrary.surname(h["Black"] ?: "?")}",
                listOfNotNull(h["Event"], h["Date"]?.take(4), h["Result"]).filter { it.isNotEmpty() && !it.startsWith("?") }.joinToString(" · "),
                (MasterGameLibrary.movetext(pgn).size + 1) / 2,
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
    ModalBottomSheet(onDismissRequest = onDismiss, containerColor = Palette.background) {
        Column(Modifier.padding(horizontal = 20.dp).padding(bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Column {
                Text(request.title, fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
                if (request.subtitle.isNotEmpty()) Text(request.subtitle, fontSize = 14.sp, color = Palette.textSecondary)
            }
            Text(stringResource(R.string.guess_side), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textSecondary)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf(GuessTheMove.Side.white to R.string.guess_side_white, GuessTheMove.Side.black to R.string.guess_side_black,
                    GuessTheMove.Side.both to R.string.guess_side_both).forEach { (value, label) ->
                    ChipButton(stringResource(label), side == value, Modifier.testTag("camp-${value.name}")) { side = value }
                }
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
                    prefs.edit().putString("side", side.name).putInt("startMove", chosen).apply()
                    onStart(GuessTheMove.Settings(side, chosen))
                },
                colors = ButtonDefaults.buttonColors(containerColor = Palette.accent, contentColor = Palette.background),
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
