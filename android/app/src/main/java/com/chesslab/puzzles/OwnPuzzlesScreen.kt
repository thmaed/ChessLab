package com.chesslab.puzzles

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.RadioButtonUnchecked
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.library.LibraryDatabase
import com.chesslab.ui.CardShape
import com.chesslab.ui.ChipButton
import com.chesslab.ui.EmptyStateBlock
import com.chesslab.ui.Metrics
import com.chesslab.ui.MiniBoard
import com.chesslab.ui.Palette
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.text.DateFormat
import java.util.Date

/**
 * « Tous mes puzzles » (18/12/2026, demande de Mohammed) : les puzzles tirés de vos parties, un par un. On les trie, on
 * marque d'une étoile ceux qu'on veut travailler (« Répéter les marqués », Woodpecker « Marqués seulement »), on
 * supprime ceux dont on ne veut plus — même geste que la bibliothèque de parties (appui long, « Sélectionner »).
 * Toucher une ligne REJOUE ce puzzle, seul et sans toucher à la répétition espacée (22/12/2026). Le puzzle, son
 * étoile et sa suppression voyagent dans le `.clab` (`TransferMerge.mergeOwnPuzzles`). Pendant de
 * `OwnPuzzlesView.swift`.
 */
@Composable
fun OwnPuzzlesScreen(onOpenPuzzle: (PuzzleFilter) -> Unit = {}) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val db = remember { LibraryDatabase.get(context) }
    var puzzles by remember { mutableStateOf<Map<String, OwnPuzzle>?>(null) }
    var progress by remember { mutableStateOf<Map<String, PuzzleProgress>>(emptyMap()) }
    var sortName by rememberSaveable { mutableStateOf(OwnPuzzleSort.recent.name) }
    var starredOnly by rememberSaveable { mutableStateOf(false) }
    var selecting by remember { mutableStateOf(false) }
    var selection by remember { mutableStateOf(emptySet<String>()) }
    var confirmBatch by remember { mutableStateOf(false) }
    var deleting by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            progress = runCatching { db.puzzleProgress().all() }.getOrDefault(emptyList()).associateBy { it.externalId }
            puzzles = runCatching { db.ownPuzzles().all() }.getOrDefault(emptyList()).associateBy { it.uid }
        }
    }
    val all = puzzles ?: return
    val sort = OwnPuzzleSort.valueOf(sortName)
    val entries = all.values.map { own ->
        OwnPuzzleEntry(own.uid, own.theme, own.createdAt, progress[own.uid]?.failureCount ?: 0, own.starred)
    }
    val shown = OwnPuzzleOrdering.ordered(entries, sort, starredOnly)

    fun toggleStar(uid: String) {
        val own = all[uid] ?: return
        val updated = own.copy(starred = !own.starred, starredAt = System.currentTimeMillis())
        puzzles = all + (uid to updated)
        scope.launch { withContext(Dispatchers.IO) { db.ownPuzzles().setStarred(uid, updated.starred, updated.starredAt) } }
    }

    fun delete(uids: List<String>) {
        // La trace de la suppression : sans elle, un `.clab` qui contient encore ces puzzles les ramènerait.
        val now = System.currentTimeMillis()
        val removals = uids.mapNotNull { all[it]?.fen }.distinct().map { OwnPuzzleRemoval(it, now) }
        puzzles = all - uids.toSet()
        selection = selection - uids.toSet()
        if (puzzles.isNullOrEmpty()) selecting = false
        // La progression part avec le puzzle : sinon il resterait compté comme dû et dans les statistiques.
        scope.launch {
            withContext(Dispatchers.IO) {
                db.ownPuzzles().putRemovals(removals)
                db.ownPuzzles().deleteAll(uids)
                db.puzzleProgress().deleteAll(uids)
            }
        }
    }

    if (all.isEmpty()) {
        Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
            EmptyStateBlock(Icons.Default.Extension, stringResource(R.string.own_puzzles_empty_title), stringResource(R.string.own_puzzles_empty_body))
        }
        return
    }

    Column(Modifier.fillMaxSize()) {
        LazyColumn(
            Modifier.weight(1f).fillMaxWidth().testTag("mes-puzzles"),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
            contentPadding = androidx.compose.foundation.layout.PaddingValues(20.dp),
        ) {
            item {
                Column(Modifier.widthIn(max = Metrics.readableWidth).fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OwnPuzzleSort.entries.forEach { value ->
                            ChipButton(stringResource(value.labelRes), sort == value, Modifier.testTag("tri-${value.name}")) {
                                sortName = value.name
                            }
                        }
                    }
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        ChipButton(
                            stringResource(R.string.puzzle_starred_only), starredOnly, Modifier.testTag("marques-seulement"),
                            icon = Icons.Default.Star, tint = Palette.warning,
                        ) { starredOnly = !starredOnly }
                        Spacer(Modifier.weight(1f))
                        Text("${entries.count { it.starred }} ★ · ${entries.size}", fontSize = 13.sp, color = Palette.textTertiary)
                        if (!selecting) {
                            TextButton(onClick = { selecting = true; selection = emptySet() }, modifier = Modifier.testTag("mes-puzzles-selectionner")) {
                                Text(stringResource(R.string.library_select), color = Palette.accent, fontSize = 13.sp)
                            }
                        }
                    }
                    if (shown.isEmpty()) {
                        Text(
                            stringResource(R.string.own_puzzles_no_starred), fontSize = 15.sp, color = Palette.textSecondary,
                            textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth().padding(top = 20.dp),
                        )
                    }
                }
            }
            items(shown, key = { it.id }) { entry ->
                val own = all[entry.id] ?: return@items
                Box(Modifier.widthIn(max = Metrics.readableWidth).fillMaxWidth()) {
                    PuzzleRow(
                        own, entry, progress[entry.id],
                        selecting = selecting, checked = entry.id in selection,
                        onTap = {
                            if (selecting) selection = if (entry.id in selection) selection - entry.id else selection + entry.id
                            else onOpenPuzzle(replayFilter(own.fen))
                        },
                        onReplay = { onOpenPuzzle(replayFilter(own.fen)) },
                        onStar = { toggleStar(entry.id) },
                        onDelete = { deleting = entry.id },
                        onStartSelection = { selecting = true; selection = setOf(entry.id) },
                    )
                }
            }
        }

        // La barre de sélection est ANCRÉE EN BAS, comme dans la bibliothèque de parties.
        if (selecting) {
            val ids = shown.map { it.id }
            val allSelected = ids.isNotEmpty() && selection.containsAll(ids)
            Row(
                Modifier.fillMaxWidth().background(Palette.surfaceElevated).padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                TextButton(onClick = { selection = if (allSelected) selection - ids.toSet() else selection + ids }) {
                    Text(
                        stringResource(if (allSelected) R.string.library_select_none else R.string.library_select_all),
                        color = Palette.accent, fontSize = 13.sp,
                    )
                }
                Spacer(Modifier.weight(1f))
                TextButton(
                    onClick = { confirmBatch = true },
                    enabled = selection.isNotEmpty(),
                    modifier = Modifier.testTag("mes-puzzles-supprimer"),
                ) {
                    Text(
                        stringResource(R.string.library_delete_selected, selection.size),
                        color = if (selection.isEmpty()) Palette.textTertiary else Palette.danger, fontSize = 13.sp,
                    )
                }
                TextButton(onClick = { selecting = false; selection = emptySet() }) {
                    Text(stringResource(R.string.cancel), color = Palette.textSecondary, fontSize = 13.sp)
                }
            }
        }
    }

    deleting?.let { uid ->
        DeleteDialog(
            title = stringResource(R.string.own_puzzles_delete_title),
            onConfirm = { delete(listOf(uid)); deleting = null },
            onDismiss = { deleting = null },
            confirmTag = "mes-puzzles-supprimer-oui",
        )
    }
    if (confirmBatch) {
        DeleteDialog(
            title = pluralStringResource(R.plurals.own_puzzles_delete_many, selection.size, selection.size),
            onConfirm = { delete(selection.toList()); confirmBatch = false; selecting = false; selection = emptySet() },
            onDismiss = { confirmBatch = false },
            confirmTag = "mes-puzzles-supprimer-lot-oui",
        )
    }
}

/** Le puzzle seul, en répétition libre : ni échéance, ni maîtrise, ni compteurs ne bougent (comme « Répéter »). */
internal fun replayFilter(fen: String, attempt: Long = System.currentTimeMillis()): PuzzleFilter =
    PuzzleFilter(source = PuzzleSource.ownGames, drill = true, onlyFen = fen, attempt = attempt)

@Composable
private fun DeleteDialog(title: String, onConfirm: () -> Unit, onDismiss: () -> Unit, confirmTag: String) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title, color = Palette.textPrimary) },
        text = { Text(stringResource(R.string.own_puzzles_delete_body), color = Palette.textSecondary) },
        confirmButton = {
            TextButton(onClick = onConfirm, modifier = Modifier.testTag(confirmTag)) {
                Text(stringResource(R.string.library_delete), color = Palette.danger)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text(stringResource(R.string.cancel), color = Palette.textSecondary) }
        },
        containerColor = Palette.surface,
    )
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun PuzzleRow(
    own: OwnPuzzle,
    entry: OwnPuzzleEntry,
    progress: PuzzleProgress?,
    selecting: Boolean,
    checked: Boolean,
    onTap: () -> Unit,
    onReplay: () -> Unit,
    onStar: () -> Unit,
    onDelete: () -> Unit,
    onStartSelection: () -> Unit,
) {
    var menu by remember { mutableStateOf(false) }
    val theme = PuzzleThemeKind.entries.firstOrNull { it.raw == own.theme } ?: PuzzleThemeKind.tactic
    val phase = GamePhase.entries.firstOrNull { it.raw == GamePhase.classify(own.fen).raw } ?: GamePhase.middlegame
    val state = OwnPuzzleState.of(progress?.repetitions ?: 0, progress?.dueAt, System.currentTimeMillis())
    val stateTint = when (state) {
        OwnPuzzleState.acquired -> Palette.accent
        OwnPuzzleState.due -> Palette.warning
        OwnPuzzleState.waiting -> Palette.violet
    }
    val players = remember(own.sourcePgn) { OwnPuzzleOrdering.players(own.sourcePgn) }
    Box {
        Row(
            Modifier
                .fillMaxWidth()
                .clip(CardShape)
                .background(Palette.surface)
                .border(if (checked) 1.5.dp else 1.dp, if (checked) Palette.accent else Palette.stroke, CardShape)
                .combinedClickable(onClick = onTap, onLongClick = { menu = true })
                .padding(12.dp)
                .testTag("mon-puzzle-${own.uid}"),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (selecting) {
                Icon(
                    if (checked) Icons.Default.CheckCircle else Icons.Default.RadioButtonUnchecked, null,
                    tint = if (checked) Palette.accent else Palette.textTertiary, modifier = Modifier.size(22.dp),
                )
            }
            MiniBoard(own.fen, flipped = own.fen.split(" ").getOrNull(1) == "b", modifier = Modifier.size(64.dp))
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Icon(theme.icon, null, tint = Palette.violet, modifier = Modifier.size(14.dp))
                    Text(
                        stringResource(theme.labelRes) + " · " + stringResource(phase.labelRes),
                        fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                        maxLines = 1, overflow = TextOverflow.Ellipsis,
                    )
                }
                if (own.playedSan.isNotBlank()) {
                    Text(stringResource(R.string.own_puzzles_played, com.chesslab.ui.sanText(own.playedSan)), fontSize = 13.sp, color = Palette.textSecondary)
                }
                players?.let { Text(it, fontSize = 12.sp, color = Palette.textTertiary, maxLines = 1, overflow = TextOverflow.Ellipsis) }
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        stringResource(state.labelRes), fontSize = 11.sp, fontWeight = FontWeight.Bold, color = stateTint,
                        modifier = Modifier.clip(CircleShape).background(stateTint.copy(alpha = 0.15f)).padding(horizontal = 7.dp, vertical = 2.dp),
                    )
                    if (entry.failures > 0) {
                        val missed = stringResource(R.string.own_puzzles_missed, entry.failures)
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            modifier = Modifier.semantics(mergeDescendants = true) { contentDescription = missed },
                        ) {
                            Icon(Icons.Default.Close, null, tint = Palette.textTertiary, modifier = Modifier.size(12.dp))
                            Text("${entry.failures}", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Palette.textTertiary)
                        }
                    }
                    Text(
                        DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(own.createdAt)),
                        fontSize = 11.sp, color = Palette.textTertiary,
                    )
                }
            }
            if (!selecting) {
                IconButton(onClick = onStar, modifier = Modifier.testTag("etoile-${own.uid}")) {
                    Icon(
                        if (own.starred) Icons.Default.Star else Icons.Outlined.StarBorder,
                        stringResource(if (own.starred) R.string.own_puzzles_unstar else R.string.own_puzzles_star),
                        tint = if (own.starred) Palette.warning else Palette.textTertiary,
                    )
                }
            }
        }
        DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
            DropdownMenuItem(
                text = { Text(stringResource(R.string.own_puzzles_replay), color = Palette.textPrimary) },
                leadingIcon = { Icon(Icons.Default.PlayArrow, null, tint = Palette.accent) },
                onClick = { menu = false; onReplay() },
            )
            DropdownMenuItem(
                text = { Text(stringResource(if (own.starred) R.string.own_puzzles_unstar else R.string.own_puzzles_star), color = Palette.textPrimary) },
                leadingIcon = { Icon(if (own.starred) Icons.Outlined.StarBorder else Icons.Default.Star, null, tint = Palette.warning) },
                onClick = { menu = false; onStar() },
            )
            DropdownMenuItem(
                text = { Text(stringResource(R.string.library_select), color = Palette.textPrimary) },
                leadingIcon = { Icon(Icons.Default.CheckCircle, null, tint = Palette.accent) },
                onClick = { menu = false; onStartSelection() },
            )
            DropdownMenuItem(
                text = { Text(stringResource(R.string.own_puzzles_delete), color = Palette.danger) },
                leadingIcon = { Icon(Icons.Default.Delete, null, tint = Palette.danger) },
                onClick = { menu = false; onDelete() },
                modifier = Modifier.testTag("supprimer-puzzle-${own.uid}"),
            )
        }
    }
}
