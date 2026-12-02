package com.chesslab.analysis

import com.chesslab.library.PlayerName

import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.FileDownload
import androidx.compose.material.icons.filled.ViewAgenda
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Layers
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Sell
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.library.GameRecord
import com.chesslab.library.LibraryFolders
import com.chesslab.library.LibraryScope
import com.chesslab.library.toEntry
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.BasicTextFieldWithPlaceholder
import com.chesslab.ui.CardShape
import com.chesslab.ui.ChipButton
import com.chesslab.ui.GameResultPill
import com.chesslab.ui.Palette
import com.chesslab.ui.subtleBorder
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import java.text.DateFormat
import java.util.Date

/**
 * La bibliothèque des parties. Pendant d'`AnalysisLibraryView`.
 *
 * Elle n'était qu'une liste de huit lignes coincée sous l'écran d'analyse :
 * on ne pouvait ni chercher, ni filtrer, ni étiqueter, ni supprimer, ni
 * importer. Une bibliothèque de parties, c'est un CLASSEUR — sans quoi elle
 * ne sert qu'à retrouver la dernière partie jouée, ce que l'accueil fait déjà.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun AnalysisLibraryScreen(
    /** Le dossier ouvert (02/12/2026) : tout, un site, un compte, l'ordinateur… La liste n'en montre que les parties. */
    folder: LibraryScope = LibraryScope.All,
    onOpen: (String) -> Unit,
    /** « Deviner les coups » (28/11/2026) : la partie ouverte dans « Devinez le coup ». Pendant d'iOS (`onGuess`). */
    onGuess: ((String) -> Unit)? = null,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val dao = remember { LibraryDatabase.get(context).games() }
    val allRecords by dao.all().collectAsState(initial = emptyList())
    // Les parties du dossier ouvert.
    val records = remember(allRecords, folder) { if (folder == LibraryScope.All) allRecords else allRecords.filter { folder.contains(it.toEntry()) } }
    // Un dossier de site ou de compte range par mois d'emblée : des milliers de parties ne se lisent pas en liste plate.
    var grouping by remember(folder) { mutableStateOf(if (folder is LibraryScope.Account || folder is LibraryScope.SourceGames) Grouping.Month else Grouping.None) }

    var query by remember { mutableStateOf("") }
    var mode by remember { mutableStateOf<String?>(null) }
    var result by remember { mutableStateOf(ResultFilter.all) }
    var tag by remember { mutableStateOf<String?>(null) }
    // Lichess ou Chess.com : filtre par la source d'import (02/12/2026), posée en étiquette à l'import.
    var source by remember { mutableStateOf<com.chesslab.library.GameSource?>(null) }
    var selecting by remember { mutableStateOf(false) }
    var selection by remember { mutableStateOf(setOf<Long>()) }
    var editing by remember { mutableStateOf<GameRecord?>(null) }
    var deleting by remember { mutableStateOf<GameRecord?>(null) }
    var confirmBatch by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }

    val importedOne = stringResource(R.string.library_imported_none)
    val importFailed = stringResource(R.string.library_import_failed)
    val importer = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val outcome = withContext(Dispatchers.IO) { importPgn(context, uri, dao) }
            val res = context.resources
            message = when {
                outcome == null -> importFailed
                outcome.added == 0 && outcome.duplicates == 0 -> importedOne
                else -> listOfNotNull(
                    outcome.added.takeIf { it > 0 }
                        ?.let { res.getQuantityString(R.plurals.library_imported, it, it) },
                    // Comme iOS : ce qui était déjà là est DIT, pas tu.
                    outcome.duplicates.takeIf { it > 0 }
                        ?.let { res.getQuantityString(R.plurals.library_duplicates, it, it) },
                ).joinToString(" ")
            }
        }
    }

    val tags = remember(records) {
        // Les étiquettes de SOURCE (Lichess, Chess.com) ont leur propre rangée et leur badge : pas de doublon ici.
        records.flatMap { com.chesslab.library.GameSource.split(it.tagList).second }.distinctBy { it.lowercase() }.sortedBy { it.lowercase() }
    }
    val filtered = remember(records, query, mode, result, tag, source) {
        filter(records, query, mode, result, tag) { PlayerName.display(context, it) }
            .filter { record -> source == null || record.tagList.any { it.equals(source?.tag, ignoreCase = true) } }
    }
    // Une fois : les parties importées avant l'étiquette de source reçoivent la leur.
    androidx.compose.runtime.LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) { com.chesslab.library.GameSource.backfill(context, dao) }
    }

    Column(Modifier.fillMaxSize()) {
        if (records.isEmpty()) {
            EmptyLibrary(onImport = { importer.launch(arrayOf("*/*")) })
            return@Column
        }

        Column(Modifier.padding(horizontal = 16.dp, vertical = 10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    pluralStringResource(R.plurals.library_games, records.size, records.size),
                    fontSize = 12.sp, color = Palette.textTertiary, modifier = Modifier.weight(1f),
                )
                TextButton(
                    onClick = { importer.launch(arrayOf("*/*")) },
                    modifier = Modifier.testTag("importer-pgn"),
                ) {
                    Icon(Icons.Default.FileDownload, null, tint = Palette.accent, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text(stringResource(R.string.library_import), color = Palette.accent, fontSize = 12.sp)
                }
            }
            Spacer(Modifier.height(4.dp))
            BasicTextFieldWithPlaceholder(
                value = query,
                placeholder = stringResource(R.string.library_search),
                tag = "recherche",
            ) { query = it }
            Spacer(Modifier.height(10.dp))

            // Où l'on est : « ♟ Chess.com › » au-dessus d'un compte.
            (folder as? LibraryScope.Account)?.let { account ->
                val brand = if (account.source == com.chesslab.library.GameSource.Lichess) Palette.info else Palette.accent
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text(if (account.source == com.chesslab.library.GameSource.Lichess) "♞" else "♟\uFE0E", fontSize = 12.sp, color = brand)
                    Text(account.source.tag, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = brand)
                    Icon(Icons.Default.ChevronRight, null, tint = brand, modifier = Modifier.size(14.dp))
                }
                Spacer(Modifier.height(6.dp))
            }
            // UNE rangée de menus au lieu de quatre rangées de puces (02/12/2026) : chaque critère est un menu qui montre sa
            // valeur quand il est actif ; la croix les remet tous à zéro. Pendant d'iOS (`filterBar`).
            val sources = com.chesslab.library.GameSource.entries
                .filter { entry -> records.any { r -> r.tagList.any { it.equals(entry.tag, ignoreCase = true) } } }
            val modeLabel = when (mode) {
                "engine" -> stringResource(R.string.route_play)
                "twoPlayer" -> stringResource(R.string.route_two_players)
                "imported" -> stringResource(R.string.library_imported_filter)
                else -> null
            }
            val active = mode != null || source != null || result != ResultFilter.all || tag != null
            Row(
                Modifier.horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (folder == LibraryScope.All) FilterMenu(stringResource(R.string.library_filter_mode), modeLabel, Palette.accent, Icons.Default.Layers, "filtre-mode") { close ->
                    MenuOption(stringResource(R.string.library_all_modes), mode == null, "mode-tous") { mode = null; close() }
                    MenuOption(stringResource(R.string.route_play), mode == "engine", "mode-engine") { mode = "engine"; close() }
                    MenuOption(stringResource(R.string.route_two_players), mode == "twoPlayer", "mode-twoPlayer") { mode = "twoPlayer"; close() }
                    if (records.any { it.source == "imported" }) {
                        MenuOption(stringResource(R.string.library_imported_filter), mode == "imported", "mode-imported") { mode = "imported"; close() }
                    }
                }
                // Le site d'où l'on a importé (Lichess, Chess.com) : seulement s'il y en a.
                if (folder == LibraryScope.All && sources.isNotEmpty()) {
                    FilterMenu(stringResource(R.string.library_filter_source), source?.tag, Palette.warning, Icons.Default.FileDownload, "filtre-source") { close ->
                        MenuOption(stringResource(R.string.online_all), source == null, "source-toutes") { source = null; close() }
                        sources.forEach { entry ->
                            MenuOption(entry.tag, source == entry, "source-${entry.name}") { source = entry; close() }
                        }
                    }
                }
                FilterMenu(
                    stringResource(R.string.library_filter_result),
                    if (result == ResultFilter.all) null else stringResource(result.label), Palette.info, Icons.Default.EmojiEvents, "filtre-resultat",
                ) { close ->
                    ResultFilter.entries.forEach { value ->
                        MenuOption(stringResource(value.label), result == value, "resultat-${value.name}") { result = value; close() }
                    }
                }
                if (tags.isNotEmpty()) {
                    FilterMenu(stringResource(R.string.library_filter_tag), tag, Palette.violet, Icons.Default.Sell, "filtre-etiquette") { close ->
                        MenuOption(stringResource(R.string.library_all_tags), tag == null, "etiquette-toutes") { tag = null; close() }
                        tags.forEach { value ->
                            MenuOption(value, tag.equals(value, ignoreCase = true), "etiquette-$value") { tag = value; close() }
                        }
                    }
                }
                // Ranger la liste : par mois ou par adversaire (dossiers de site et de compte surtout).
                FilterMenu(
                    stringResource(R.string.lib_group),
                    when (grouping) { Grouping.None -> null; Grouping.Month -> stringResource(R.string.lib_group_month); Grouping.Opponent -> stringResource(R.string.lib_group_opponent) },
                    Palette.teal, Icons.Default.ViewAgenda, "filtre-groupe",
                ) { close ->
                    MenuOption(stringResource(R.string.lib_group_none), grouping == Grouping.None, "groupe-aucun") { grouping = Grouping.None; close() }
                    MenuOption(stringResource(R.string.lib_group_month), grouping == Grouping.Month, "groupe-mois") { grouping = Grouping.Month; close() }
                    MenuOption(stringResource(R.string.lib_group_opponent), grouping == Grouping.Opponent, "groupe-adversaire") { grouping = Grouping.Opponent; close() }
                }
                androidx.compose.animation.AnimatedVisibility(active, enter = androidx.compose.animation.scaleIn() + androidx.compose.animation.fadeIn(), exit = androidx.compose.animation.fadeOut()) {
                    Icon(
                        Icons.Default.Cancel, stringResource(R.string.library_filter_reset), tint = Palette.textTertiary,
                        modifier = Modifier.size(26.dp).clip(CircleShape).clickable { mode = null; source = null; result = ResultFilter.all; tag = null }
                            .testTag("filtre-reinit"),
                    )
                }
            }
        }

        if (filtered.isEmpty()) {
            Box(Modifier.fillMaxWidth().padding(40.dp), Alignment.Center) {
                Text(
                    stringResource(R.string.library_no_match),
                    fontSize = 13.sp, color = Palette.textSecondary,
                    modifier = Modifier.testTag("aucun-resultat"),
                )
            }
            return@Column
        }

        LazyColumn(
            Modifier.weight(1f),
            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 4.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            val groups: List<Pair<String?, List<GameRecord>>> = when (grouping) {
                Grouping.None -> listOf(null to filtered)
                Grouping.Month -> {
                    val format = java.text.SimpleDateFormat("LLLL yyyy", java.util.Locale.getDefault())
                    filtered.groupBy { format.format(Date(it.playedAt)).replaceFirstChar { c -> c.uppercase() } }.toList()
                }
                Grouping.Opponent -> filtered.groupBy { record ->
                    val account = com.chesslab.library.GameSource.account(record.tagList) ?: if (record.source == "engine") "Vous" else null
                    account?.let { LibraryFolders.opponent(record.toEntry(), it) }?.let { PlayerName.display(context, it) } ?: "?"
                }.toList().sortedWith(compareByDescending<Pair<String?, List<GameRecord>>> { it.second.size }.thenBy { it.first })
            }
            groups.forEach { (title, group) ->
                if (title != null) {
                    stickyHeader(key = "groupe-$title") { GroupHeader(title, group.size) }
                }
                items(group, key = { it.id }) { record ->
                    RecordRow(
                        record = record,
                        selecting = selecting,
                        checked = record.id in selection,
                        onGuess = onGuess?.takeIf { record.pgn.isNotBlank() && record.variant == null }?.let { guess -> { guess(record.pgn) } },
                        onTap = {
                            if (selecting) {
                                selection = if (record.id in selection) selection - record.id
                                else selection + record.id
                            } else if (record.pgn.isNotBlank()) onOpen(record.pgn)
                        },
                        // L'appui LONG ouvre le menu de la ligne : c'est le geste
                        // Android pour « et sinon, quoi d'autre ? », là où iOS
                        // pose un menu contextuel au même endroit.
                        onEditTags = { editing = record },
                        onDelete = { deleting = record },
                        onStartSelection = { selecting = true; selection = setOf(record.id) },
                    )
                }
            }
        }

        // La barre de sélection est ANCRÉE EN BAS, toujours visible : sans
        // elle, il fallait remonter toute la liste après avoir coché la
        // dernière partie.
        if (selecting) {
            Row(
                Modifier
                    .fillMaxWidth()
                    .background(Palette.surfaceElevated)
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                TextButton(onClick = {
                    selection = if (selection.size == filtered.size) emptySet()
                    else filtered.map { it.id }.toSet()
                }) {
                    Text(
                        stringResource(
                            if (selection.size == filtered.size) R.string.library_select_none
                            else R.string.library_select_all
                        ),
                        color = Palette.accent, fontSize = 13.sp,
                    )
                }
                Spacer(Modifier.weight(1f))
                TextButton(
                    onClick = { confirmBatch = true },
                    enabled = selection.isNotEmpty(),
                    modifier = Modifier.testTag("supprimer-selection"),
                ) {
                    Text(
                        stringResource(R.string.library_delete_selected, selection.size),
                        color = if (selection.isEmpty()) Palette.textTertiary else Palette.danger,
                        fontSize = 13.sp,
                    )
                }
                TextButton(onClick = { selecting = false; selection = emptySet() }) {
                    Text(stringResource(R.string.cancel), color = Palette.textSecondary, fontSize = 13.sp)
                }
            }
        }
    }

    editing?.let { record ->
        TagsEditor(record, onDismiss = { editing = null }) { newTags ->
            // La source n'est pas une étiquette qu'on édite : elle reste posée, l'éditeur ne la montre pas.
            val merged = (com.chesslab.library.GameSource.managedTags(record.tagList) + listOfNotNull(newTags)).joinToString(",").ifEmpty { null }
            scope.launch { withContext(Dispatchers.IO) { dao.setTags(record.id, merged) } }
            editing = null
        }
    }

    deleting?.let { record ->
        AlertDialog(
            onDismissRequest = { deleting = null },
            title = { Text(stringResource(R.string.library_delete_title), color = Palette.textPrimary) },
            text = {
                Text(
                    recordTitle(record),
                    color = Palette.textSecondary,
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        scope.launch { withContext(Dispatchers.IO) { dao.delete(record.id) } }
                        deleting = null
                    },
                    modifier = Modifier.testTag("supprimer-oui"),
                ) { Text(stringResource(R.string.library_delete), color = Palette.danger) }
            },
            dismissButton = {
                TextButton(onClick = { deleting = null }) {
                    Text(stringResource(R.string.cancel), color = Palette.textSecondary)
                }
            },
            containerColor = Palette.surface,
        )
    }

    if (confirmBatch) {
        AlertDialog(
            onDismissRequest = { confirmBatch = false },
            title = {
                Text(
                    pluralStringResource(R.plurals.library_delete_many, selection.size, selection.size),
                    color = Palette.textPrimary,
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val ids = selection.toList()
                        scope.launch { withContext(Dispatchers.IO) { dao.deleteAll(ids) } }
                        confirmBatch = false
                        selecting = false
                        selection = emptySet()
                    },
                    modifier = Modifier.testTag("supprimer-lot-oui"),
                ) { Text(stringResource(R.string.library_delete), color = Palette.danger) }
            },
            dismissButton = {
                TextButton(onClick = { confirmBatch = false }) {
                    Text(stringResource(R.string.cancel), color = Palette.textSecondary)
                }
            },
            containerColor = Palette.surface,
        )
    }

    message?.let { text ->
        AlertDialog(
            onDismissRequest = { message = null },
            text = { Text(text, color = Palette.textPrimary, modifier = Modifier.testTag("import-resume")) },
            confirmButton = {
                TextButton(onClick = { message = null }) {
                    Text(stringResource(android.R.string.ok), color = Palette.accent)
                }
            },
            containerColor = Palette.surface,
        )
    }
}

/** Les filtres de résultat, DU POINT DE VUE de l'utilisateur. */
/** Un critère de filtre : une puce qui ouvre un menu. Au repos elle dit le critère ; active, elle se remplit et dit la VALEUR. */
@Composable
private fun FilterMenu(
    title: String, value: String?, tint: androidx.compose.ui.graphics.Color,
    icon: androidx.compose.ui.graphics.vector.ImageVector, tag: String,
    content: @Composable (close: () -> Unit) -> Unit,
) {
    var open by remember { mutableStateOf(false) }
    Box {
        ChipButton(value ?: title, value != null, Modifier.testTag(tag), icon = icon, tint = tint) { open = true }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) { content { open = false } }
    }
}

@Composable
private fun MenuOption(label: String, selected: Boolean, tag: String, onClick: () -> Unit) {
    DropdownMenuItem(
        text = { Text(label, color = Palette.textPrimary) },
        trailingIcon = if (selected) {{ Icon(Icons.Default.Check, null, tint = Palette.accent) }} else null,
        onClick = onClick,
        modifier = Modifier.testTag(tag),
    )
}


/** L'en-tête d'une section de la liste : son titre, le nombre de parties, un filet. */
@Composable
private fun GroupHeader(title: String, count: Int) {
    Row(
        Modifier.fillMaxWidth().background(Palette.background.copy(alpha = 0.92f)).padding(top = 10.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text(title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
        Text("$count", fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary,
            modifier = Modifier.clip(CircleShape).background(Palette.surfaceElevated).padding(horizontal = 7.dp, vertical = 2.dp))
        Box(Modifier.weight(1f).height(1.dp).background(Palette.stroke))
    }
}

/** Comment ranger la liste d'un dossier : par mois, ou par adversaire (02/12/2026). */
enum class Grouping { None, Month, Opponent }

enum class ResultFilter(val label: Int) {
    all(R.string.library_all_results),
    wins(R.string.library_wins),
    draws(R.string.library_draws),
    losses(R.string.library_losses),
}

/**
 * Le tri, en fonction PURE pour être vérifiable sans écran.
 *
 * « Vous » est écrit littéralement par l'enregistreur du mode Jouer, ce qui le
 * rend reconnaissable quelle que soit la langue d'affichage — c'est ce qui
 * permet de dire « gagnée » ou « perdue » plutôt que « 1-0 ».
 */
fun filter(
    records: List<GameRecord>,
    query: String,
    mode: String?,
    result: ResultFilter,
    tag: String?,
    /**
     * Le nom tel qu'il s'AFFICHE, pour que la recherche trouve ce qu'on lit
     * à l'écran (« You », ou le nom qu'on s'est donné) et pas seulement la
     * sentinelle rangée en base. Par défaut rien : la fonction reste pure et
     * se teste sans contexte Android.
     */
    displayName: (String) -> String? = { null },
): List<GameRecord> {
    val needle = query.trim().lowercase()
    return records.filter { record ->
        if (mode != null && record.source != mode) return@filter false
        if (result != ResultFilter.all && userResult(record) != result) return@filter false
        if (tag != null && record.tagList.none { it.equals(tag, ignoreCase = true) }) return@filter false
        if (needle.isEmpty()) return@filter true
        val haystack = (listOfNotNull(
            record.white, record.black, record.result,
            displayName(record.white), displayName(record.black),
        ) + record.tagList)
            .joinToString(" ") { it.lowercase() }
        haystack.contains(needle)
    }
}

/** Le résultat vu par l'utilisateur ; neutre quand il n'a pas joué la partie. */
fun userResult(record: GameRecord): ResultFilter {
    if (record.result == "1/2-1/2") return ResultFilter.draws
    // Une partie importée dont on connaît le COMPTE : gagnée ou perdue de son point de vue.
    com.chesslab.library.GameSource.account(record.tagList)?.let { account ->
        when (com.chesslab.library.LibraryFolders.outcome(record.toEntry(), account)) {
            com.chesslab.analysis.OnlineOutcome.Win -> return ResultFilter.wins
            com.chesslab.analysis.OnlineOutcome.Loss -> return ResultFilter.losses
            else -> {}
        }
    }
    val userIsWhite = record.engineColor == "black"
    val userIsBlack = record.engineColor == "white"
    return when {
        userIsWhite && record.result == "1-0" -> ResultFilter.wins
        userIsBlack && record.result == "0-1" -> ResultFilter.wins
        userIsWhite && record.result == "0-1" -> ResultFilter.losses
        userIsBlack && record.result == "1-0" -> ResultFilter.losses
        else -> ResultFilter.all
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun RecordRow(
    record: GameRecord,
    selecting: Boolean,
    checked: Boolean,
    onGuess: (() -> Unit)? = null,
    onTap: () -> Unit,
    onEditTags: () -> Unit,
    onDelete: () -> Unit,
    onStartSelection: () -> Unit,
) {
    var menu by remember { mutableStateOf(false) }
    Row(
        Modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(Palette.surface)
            .subtleBorder(CardShape)
            .combinedClickable(
                onClick = onTap,
                onLongClick = { menu = true },
            )
            .padding(horizontal = 12.dp, vertical = 10.dp)
            .testTag("partie-${record.id}"),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (selecting) {
            Icon(
                if (checked) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked,
                null,
                tint = if (checked) Palette.accent else Palette.textTertiary,
                modifier = Modifier.size(22.dp),
            )
            Spacer(Modifier.width(10.dp))
        }
        Column(Modifier.weight(1f)) {
            Text(
                recordTitle(record),
                fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
            )
            Spacer(Modifier.height(4.dp))
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                GameResultPill(record.result)
                Text(
                    DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT)
                        .format(Date(record.playedAt)),
                    fontSize = 11.sp, color = Palette.textSecondary,
                )
                Text(
                    pluralStringResource(R.plurals.analysis_move_count, record.moveCount, record.moveCount),
                    fontSize = 11.sp, color = Palette.textTertiary,
                )
            }
            // La précision, quand la partie a été analysée : c'est le chiffre
            // qu'on cherche en rouvrant une partie, et il était recalculé de
            // zéro à chaque fois.
            val white = record.whiteAccuracy
            val black = record.blackAccuracy
            if (white != null && black != null) {
                Spacer(Modifier.height(3.dp))
                Text(
                    stringResource(R.string.library_accuracy, white.toInt(), black.toInt()),
                    fontSize = 11.sp, color = Palette.teal,
                    modifier = Modifier.testTag("precision-${record.id}"),
                )
            }
            val userTags = com.chesslab.library.GameSource.split(record.tagList).second
            if (userTags.isNotEmpty()) {
                Spacer(Modifier.height(4.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    userTags.take(4).forEach { value ->
                        Text(
                            value,
                            fontSize = 10.sp, fontWeight = FontWeight.Medium, color = Palette.violet,
                            modifier = Modifier
                                .clip(CircleShape)
                                .background(Palette.violet.copy(alpha = 0.14f))
                                .padding(horizontal = 8.dp, vertical = 2.dp),
                        )
                    }
                }
            }
        }
        // Une partie importée de Lichess ou Chess.com porte la marque de son site (celle de l'écran d'import).
        com.chesslab.library.GameSource.split(record.tagList).first?.let { source ->
            val brand = if (source == com.chesslab.library.GameSource.Lichess) Palette.info else Palette.accent
            Box(
                Modifier.padding(end = 8.dp).size(30.dp).clip(RoundedCornerShape(9.dp)).background(com.chesslab.ui.tintGradient(brand))
                    .semantics { contentDescription = source.tag },
                contentAlignment = Alignment.Center,
            ) {
                Text(if (source == com.chesslab.library.GameSource.Lichess) "♞" else "♟\uFE0E", fontSize = 17.sp, color = Palette.background)
            }
        }
        Icon(Icons.Default.ChevronRight, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
    }

    DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
        if (onGuess != null) {
            DropdownMenuItem(
                text = { Text(stringResource(R.string.guess_library_action), color = Palette.textPrimary) },
                leadingIcon = {
                    Icon(com.chesslab.ui.MasterstrokeIcon, null, tint = Palette.gold,
                        modifier = Modifier.size(24.dp * com.chesslab.ui.MASTERSTROKE_SCALE))
                },
                onClick = { menu = false; onGuess() },
                modifier = Modifier.testTag("deviner-${record.id}"),
            )
        }
        DropdownMenuItem(
            text = { Text(stringResource(R.string.library_edit_tags), color = Palette.textPrimary) },
            leadingIcon = { Icon(Icons.Default.Sell, null, tint = Palette.violet) },
            onClick = { menu = false; onEditTags() },
            modifier = Modifier.testTag("etiqueter-${record.id}"),
        )
        DropdownMenuItem(
            text = { Text(stringResource(R.string.library_select), color = Palette.textPrimary) },
            leadingIcon = { Icon(Icons.Default.CheckCircle, null, tint = Palette.accent) },
            onClick = { menu = false; onStartSelection() },
        )
        DropdownMenuItem(
            text = { Text(stringResource(R.string.library_delete), color = Palette.danger) },
            leadingIcon = { Icon(Icons.Default.Delete, null, tint = Palette.danger) },
            onClick = { menu = false; onDelete() },
            modifier = Modifier.testTag("supprimer-${record.id}"),
        )
    }
}

/** Les étiquettes d'une partie, séparées par des virgules. */
@Composable
private fun TagsEditor(record: GameRecord, onDismiss: () -> Unit, onSave: (String?) -> Unit) {
    var text by remember { mutableStateOf(com.chesslab.library.GameSource.split(record.tagList).second.joinToString(", ")) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(stringResource(R.string.library_edit_tags), color = Palette.textPrimary) },
        text = {
            Column {
                Text(
                    stringResource(R.string.library_tags_hint),
                    fontSize = 12.sp, color = Palette.textSecondary,
                )
                Spacer(Modifier.height(8.dp))
                BasicTextFieldWithPlaceholder(
                    value = text,
                    placeholder = stringResource(R.string.library_tags_placeholder),
                    tag = "etiquettes",
                ) { text = it }
            }
        },
        confirmButton = {
            TextButton(
                onClick = { onSave(text.trim().ifEmpty { null }) },
                modifier = Modifier.testTag("etiquettes-ok"),
            ) { Text(stringResource(R.string.save), color = Palette.accent) }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text(stringResource(R.string.cancel), color = Palette.textSecondary)
            }
        },
        containerColor = Palette.surface,
    )
}

@Composable
private fun EmptyLibrary(onImport: () -> Unit) {
    Column(
        Modifier.fillMaxSize().padding(32.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            stringResource(R.string.library_empty_title),
            fontSize = 16.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
        )
        Spacer(Modifier.height(6.dp))
        Text(
            stringResource(R.string.library_empty_body),
            fontSize = 13.sp, color = Palette.textSecondary,
        )
        Spacer(Modifier.height(16.dp))
        // Une bibliothèque vide est justement le moment où l'on veut importer :
        // ne pas obliger à trouver l'icône.
        Text(
            stringResource(R.string.library_import),
            fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.background,
            modifier = Modifier
                .clip(CircleShape)
                .background(Palette.accent)
                .clickable(onClick = onImport)
                .padding(horizontal = 18.dp, vertical = 10.dp)
                .testTag("importer-pgn"),
        )
    }
}

/** Ce qu'un import a fait : ajouté, et écarté parce que déjà présent. */
internal data class ImportOutcome(val added: Int, val duplicates: Int)

/**
 * Importe un fichier PGN — une partie, ou cent. `null` si le fichier est
 * illisible.
 *
 * Les parties DÉJÀ rangées sont écartées, reconnues par leurs joueurs et leurs
 * coups ([com.chesslab.library.GameSignature]) — et le même ensemble reçoit
 * celles du lot en cours : un fichier qui contient deux fois la même partie
 * n'en range qu'une. Pendant d'`importPGNCollection` côté iOS.
 */
internal suspend fun importPgn(
    context: android.content.Context,
    uri: Uri,
    dao: com.chesslab.library.GameDao,
): ImportOutcome? = runCatching {
    val text = context.contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
        ?: return null
    return importPgnText(text, dao, knownNames = PlayerIdentity.names(context))
}.getOrNull()

/** Le même import, depuis un texte déjà lu — l'écran Analyser l'emploie pour un fichier de PLUSIEURS parties. */
/**
 * UN import à la fois (02/12/2026, comme iOS) : deux imports qui se chevauchent (un double toucher sur « Importer », un
 * partage reçu pendant un import) lisaient la bibliothèque avant que l'autre n'ait inséré, et rangeaient chacun la même
 * partie. Le verrou couvre la lecture des parties déjà rangées ET les insertions.
 */
private val importMutex = kotlinx.coroutines.sync.Mutex()

internal suspend fun importPgnText(
    text: String, dao: com.chesslab.library.GameDao, account: String? = null, knownNames: List<String> = emptyList(),
): ImportOutcome? = importMutex.withLock { importPgnTextLocked(text, dao, account, knownNames) }

private suspend fun importPgnTextLocked(text: String, dao: com.chesslab.library.GameDao, account: String?, knownNames: List<String>): ImportOutcome? = runCatching {
    // DÉCOUPER d'abord, nettoyer CHAQUE partie ensuite, comme iOS (`importPGNCollection`). Nettoyer le fichier
    // entier avant de le découper ne gardait qu'UNE ligne vide pour tout le fichier : les parties 2, 3… perdaient
    // la séparation tags/coups et ChessKit les refusait (« invalidMove: Event ») — un fichier de trois parties
    // n'en rangeait qu'une. Défaut Android d'avant la 2.3, relevé sur Galaxy le 14/11.
    val games = PgnSanitizer.cleanGames(text)
    val seen = dao.allOnce().mapNotNull { com.chesslab.library.GameSignature.of(it.pgn) }.toMutableSet()
    var added = 0
    var duplicates = 0
    for (pgn in games) {
        val parsed = runCatching { chesskit.PgnParser.parse(pgn) }.getOrNull() ?: continue
        val plies = parsed.moves.indices
            .count { it.variation == chesskit.MoveTree.Index.MAIN_VARIATION }
        if (plies == 0) continue
        val signature = com.chesslab.library.GameSignature.of(pgn)
        if (signature != null && !seen.add(signature)) {
            duplicates++
            continue
        }
        val inserted = dao.insert(
            GameRecord(
                playedAt = System.currentTimeMillis(),
                white = parsed.tags.white.ifEmpty { "?" },
                black = parsed.tags.black.ifEmpty { "?" },
                result = parsed.tags.result.ifEmpty { "*" },
                source = "imported",
                moveCount = plies,
                pgn = pgn,
                // La source (Lichess, Chess.com) et le compte, lus dans les en-têtes : des étiquettes, pour les dossiers de la bibliothèque.
                tags = com.chesslab.library.GameSource.autoTags(pgn, account, knownNames).joinToString(",").ifEmpty { null },
            )
        )
        if (inserted > 0) added++
    }
    ImportOutcome(added, duplicates)
}.getOrNull()

/**
 * « Blancs — Noirs », traduits À L'AFFICHAGE par [PlayerName] : la base range
 * le nom du joueur dans la langue du jour de la partie, et cette ligne le
 * montrait tel quel — « Vous » dans une interface passée en anglais.
 */
@Composable
private fun recordTitle(record: GameRecord): String {
    val context = LocalContext.current
    val white = PlayerName.display(context, record.white, PlayerName.white(context))
    val black = PlayerName.display(context, record.black, PlayerName.black(context))
    return "$white — $black"
}
