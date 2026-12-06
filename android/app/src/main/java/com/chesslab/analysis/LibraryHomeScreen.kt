package com.chesslab.analysis

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.LibraryBooks
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.CloudDownload
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.FileDownload
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.NoteAdd
import androidx.compose.material.icons.filled.People
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.library.GameSource
import com.chesslab.library.LibraryDatabase
import com.chesslab.library.LibraryFolder
import com.chesslab.library.LibraryFolders
import com.chesslab.library.LibraryScope
import com.chesslab.library.toEntry
import com.chesslab.ui.IconBadge
import com.chesslab.ui.Palette
import com.chesslab.ui.ReadableColumn
import com.chesslab.ui.TopBarActions
import com.chesslab.ui.cardGradient
import com.chesslab.ui.tintGradient
import java.text.DateFormat
import java.util.Date
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * L'entrée de la bibliothèque (02/12/2026) : des DOSSIERS plutôt qu'une liste — un par site d'où l'on a importé (Chess.com,
 * Lichess), l'ordinateur, deux joueurs, les fichiers. Un site s'ouvre sur ses COMPTES (le pseudo avec lequel on a joué), un
 * compte sur ses parties rangées par mois ou par adversaire. Pendant de `LibraryHomeView` (iOS).
 */
@Composable
fun LibraryHomeScreen(onOpenFolder: (LibraryScope) -> Unit, onOpenOnlineImport: () -> Unit) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val dao = remember { LibraryDatabase.get(context).games() }
    val records by dao.all().collectAsState(initial = emptyList())
    val entries = remember(records) { records.map { it.toEntry() } }
    var menu by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }
    val unreadable = stringResource(R.string.library_import_failed)
    val importer = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val outcome = withContext(Dispatchers.IO) { importPgn(context, uri, dao) }
            val res = context.resources
            message = if (outcome == null) unreadable else listOfNotNull(
                outcome.added.takeIf { it > 0 }?.let { res.getQuantityString(R.plurals.library_imported, it, it) },
                outcome.duplicates.takeIf { it > 0 }?.let { res.getQuantityString(R.plurals.library_duplicates, it, it) },
            ).joinToString(" ").ifBlank { unreadable }
        }
    }
    // Une fois : les parties importées avant les dossiers reçoivent leur source et leur compte.
    LaunchedEffect(Unit) {
        withContext(Dispatchers.IO) {
            GameSource.backfill(context, dao)
            GameSource.backfillAccounts(context, dao, PlayerIdentity.names(context))
        }
    }

    TopBarActions {
        Box {
            IconButton(onClick = { menu = true }, modifier = Modifier.testTag("importer-pgn")) {
                Icon(Icons.Default.FileDownload, stringResource(R.string.lib_import_menu), tint = Palette.accent)
            }
            DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.lib_import_online), color = Palette.textPrimary) },
                    leadingIcon = { Icon(Icons.Default.CloudDownload, null, tint = Palette.violet) },
                    onClick = { menu = false; onOpenOnlineImport() }, modifier = Modifier.testTag("importer-en-ligne"),
                )
                DropdownMenuItem(
                    text = { Text(stringResource(R.string.lib_import_file), color = Palette.textPrimary) },
                    leadingIcon = { Icon(Icons.Default.NoteAdd, null, tint = Palette.teal) },
                    onClick = { menu = false; importer.launch(arrayOf("*/*")) },
                )
            }
        }
    }

    if (records.isEmpty()) {
        EmptyFolders(onOpenOnlineImport) { importer.launch(arrayOf("*/*")) }
    } else {
        ReadableColumn(
            Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            val roots = LibraryFolders.roots(entries)
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(cardGradient)
                    .border(1.dp, Palette.stroke, RoundedCornerShape(20.dp))
                    .clickable { onOpenFolder(LibraryScope.All) }.padding(14.dp).testTag("dossier-toutes"),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    IconBadge(Icons.Default.MenuBook, Palette.accent, 44.dp, true)
                    Column(Modifier.weight(1f)) {
                        Text(stringResource(R.string.lib_all_games), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
                        Text(pluralStringResource(R.plurals.library_games, records.size, records.size), fontSize = 12.sp, color = Palette.textSecondary)
                    }
                    Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary)
                }
                DistributionBar(roots)
            }
            // Autant de colonnes que la place le permet : deux sur un téléphone, trois ou quatre sur tablette ou écran déplié.
            androidx.compose.foundation.layout.BoxWithConstraints(Modifier.fillMaxWidth()) {
                val columns = maxOf(2, (maxWidth / 165.dp).toInt())
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    roots.chunked(columns).forEachIndexed { rowIndex, group ->
                        // Des clés : un dossier qui apparaît (le rattrapage des sources) ne doit pas décaler les autres cartes.
                        androidx.compose.runtime.key(group.joinToString("|") { it.scope.title }) {
                            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                group.forEachIndexed { column, folder ->
                                    androidx.compose.runtime.key(folder.scope.title) {
                                        FolderCard(folder, rowIndex * columns + column, Modifier.weight(1f)) { onOpenFolder(folder.scope) }
                                    }
                                }
                                repeat(columns - group.size) { Spacer(Modifier.weight(1f)) }
                            }
                        }
                    }
                }
            }
        }
    }

    message?.let { text ->
        AlertDialog(
            onDismissRequest = { message = null },
            text = { Text(text, color = Palette.textPrimary) },
            confirmButton = { TextButton(onClick = { message = null }) { Text(stringResource(android.R.string.ok), color = Palette.accent) } },
            containerColor = Palette.surface,
        )
    }
}

@Composable
private fun EmptyFolders(onOnline: () -> Unit, onFile: () -> Unit) {
    Column(Modifier.fillMaxSize(), verticalArrangement = Arrangement.Center, horizontalAlignment = Alignment.CenterHorizontally) {
        com.chesslab.ui.EmptyStateBlock(Icons.Default.LibraryBooks, stringResource(R.string.library_empty_title), stringResource(R.string.library_empty_body)) {
            Text(
                stringResource(R.string.lib_import_online), fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = Palette.background,
                modifier = Modifier.clip(CircleShape).background(tintGradient(Palette.accent)).clickable(onClick = onOnline).padding(horizontal = 22.dp, vertical = 12.dp),
            )
            Text(stringResource(R.string.lib_import_file), fontSize = 14.sp, color = Palette.textSecondary, modifier = Modifier.clickable(onClick = onFile).padding(8.dp))
        }
    }
}

/** Le style d'un dossier : sa couleur. */
internal val LibraryScope.tint: Color
    get() = when (this) {
        is LibraryScope.Source -> if (source == GameSource.Lichess) Palette.info else Palette.accent
        is LibraryScope.SourceGames -> if (source == GameSource.Lichess) Palette.info else Palette.accent
        is LibraryScope.Account -> if (source == GameSource.Lichess) Palette.info else Palette.accent
        is LibraryScope.Mode -> if (mode == "engine") Palette.teal else Palette.rose
        LibraryScope.Files -> Palette.violet
        LibraryScope.All -> Palette.accent
    }

/** Les sites portent la marque de l'écran d'import (♞ Lichess, ♟ Chess.com) ; les autres, une icône. */
@Composable
internal fun FolderBadge(scope: LibraryScope, size: Dp) {
    val site = when (scope) {
        is LibraryScope.Source -> scope.source
        is LibraryScope.SourceGames -> scope.source
        is LibraryScope.Account -> scope.source
        else -> null
    }
    if (site != null) {
        Box(Modifier.size(size).clip(RoundedCornerShape(size * 0.3f)).background(tintGradient(scope.tint)), contentAlignment = Alignment.Center) {
            Text(if (site == GameSource.Lichess) "♞" else "♟︎", fontSize = (size.value * 0.52f).sp, color = Palette.background)
        }
    } else {
        val icon = when (scope) {
            is LibraryScope.Mode -> if (scope.mode == "engine") Icons.Default.Memory else Icons.Default.People
            LibraryScope.Files -> Icons.Default.Description
            else -> Icons.Default.MenuBook
        }
        IconBadge(icon, scope.tint, size, true)
    }
}

@Composable
private fun folderTitle(scope: LibraryScope): String = when (scope) {
    LibraryScope.All -> stringResource(R.string.lib_all_games)
    is LibraryScope.Mode -> stringResource(if (scope.mode == "engine") R.string.route_play else R.string.route_two_players)
    LibraryScope.Files -> stringResource(R.string.lib_files)
    else -> scope.title
}

/** Entrée en cascade : la carte glisse et se fond après un petit délai qui croît avec son rang. */
@Composable
private fun rememberStagger(index: Int): Animatable<Float, *> {
    val shown = remember { Animatable(0f) }
    LaunchedEffect(Unit) { delay(minOf(index, 8) * 50L); shown.animateTo(1f, spring(Spring.DampingRatioLowBouncy, Spring.StiffnessMediumLow)) }
    return shown
}

/** La répartition des parties entre les dossiers : une barre, un tronçon par dossier, de la couleur de sa carte. */
@Composable
private fun DistributionBar(folders: List<LibraryFolder>) {
    val grown = remember { Animatable(0f) }
    LaunchedEffect(Unit) { delay(200); grown.animateTo(1f, spring(Spring.DampingRatioLowBouncy, Spring.StiffnessLow)) }
    Row(Modifier.fillMaxWidth().height(8.dp).clip(CircleShape), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        folders.forEach { folder ->
            Box(Modifier.weight(folder.count * grown.value.coerceAtLeast(0.02f)).height(8.dp).clip(CircleShape).background(folder.scope.tint))
        }
    }
}

/** Une carte de dossier, COMPACTE : sa marque et son nombre de parties en haut, son nom et sa dernière partie dessous. */
@Composable
private fun FolderCard(folder: LibraryFolder, index: Int, modifier: Modifier, onClick: () -> Unit) {
    val shown = rememberStagger(index)
    val tint = folder.scope.tint
    Column(
        modifier
            .graphicsLayer { alpha = shown.value; translationY = (1f - shown.value) * 40f }
            .clip(RoundedCornerShape(20.dp))
            .background(cardGradient)
            .background(Brush.linearGradient(listOf(tint.copy(alpha = 0.22f), tint.copy(alpha = 0.03f))))
            .border(1.dp, tint.copy(alpha = 0.35f), RoundedCornerShape(20.dp))
            .clickable(onClick = onClick)
            .padding(14.dp)
            .testTag("dossier-${folder.scope.title}"),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            FolderBadge(folder.scope, 40.dp)
            Spacer(Modifier.weight(1f))
            Text("${folder.count}", fontSize = 30.sp, fontWeight = FontWeight.Bold, color = tint)
        }
        Column(verticalArrangement = Arrangement.spacedBy(1.dp)) {
            Text(folderTitle(folder.scope), fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            folder.lastPlayed?.let {
                Text(DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(it)), fontSize = 11.sp, color = Palette.textTertiary)
            }
        }
    }
}

/** Un site : ses comptes. S'il n'y en a qu'un (ou aucun de connu), on entre directement dans les parties. */
@Composable
fun LibraryFolderScreen(
    folder: LibraryScope,
    onOpen: (String) -> Unit,
    onGuess: ((String) -> Unit)?,
    onOpenFolder: (LibraryScope) -> Unit,
) {
    val context = LocalContext.current
    val records by remember { LibraryDatabase.get(context).games().all() }.collectAsState(initial = null)
    val all = records ?: return
    if (folder is LibraryScope.Source) {
        val (accounts, _) = LibraryFolders.accounts(all.map { it.toEntry() }, folder.source)
        if (accounts.size > 1) {
            LibraryAccountsScreen(folder.source, accounts, all.count { LibraryScope.SourceGames(folder.source).contains(it.toEntry()) }, onOpenFolder)
        } else {
            AnalysisLibraryScreen(accounts.firstOrNull()?.scope ?: LibraryScope.SourceGames(folder.source), onOpen, onGuess)
        }
    } else {
        AnalysisLibraryScreen(folder, onOpen, onGuess)
    }
}

/** Les comptes d'un site : une carte par pseudo, avec sa jauge gagnées / nulles / perdues. */
@Composable
private fun LibraryAccountsScreen(source: GameSource, folders: List<LibraryFolder>, total: Int, onOpen: (LibraryScope) -> Unit) {
    val tint = if (source == GameSource.Lichess) Palette.info else Palette.accent
    ReadableColumn(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Row(
            Modifier.fillMaxWidth().clip(RoundedCornerShape(20.dp)).background(cardGradient).border(1.dp, Palette.stroke, RoundedCornerShape(20.dp))
                .clickable { onOpen(LibraryScope.SourceGames(source)) }.padding(14.dp).testTag("dossier-toutes-site"),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            FolderBadge(LibraryScope.Source(source), 44.dp)
            Column(Modifier.weight(1f)) {
                Text(stringResource(R.string.lib_all_games), fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary)
                Text(pluralStringResource(R.plurals.library_games, total, total), fontSize = 12.sp, color = Palette.textSecondary)
            }
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary)
        }
        Text(
            stringResource(R.string.lib_accounts).uppercase(), fontSize = 12.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.4.sp,
            color = Palette.textSecondary, modifier = Modifier.padding(top = 6.dp),
        )
        folders.forEachIndexed { index, folder ->
            val shown = rememberStagger(index)
            Row(
                Modifier.fillMaxWidth()
                    .graphicsLayer { alpha = shown.value; translationY = (1f - shown.value) * 40f }
                    .clip(RoundedCornerShape(22.dp)).background(tint.copy(alpha = 0.08f))
                    .border(1.dp, tint.copy(alpha = 0.3f), RoundedCornerShape(22.dp))
                    .clickable { onOpen(folder.scope) }.padding(14.dp).testTag("compte-${folder.scope.title}"),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Avatar(folder.scope.title, tint, 52.dp)
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.Bottom) {
                        Text(folder.scope.title, fontSize = 17.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                        Text(pluralStringResource(R.plurals.library_games, folder.count, folder.count), fontSize = 12.sp, color = Palette.textTertiary)
                    }
                    GaugeBar(folder.wins, folder.draws, folder.losses)
                    folder.lastPlayed?.let {
                        Text(stringResource(R.string.lib_last_game, DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(it))), fontSize = 11.sp, color = Palette.textTertiary)
                    }
                }
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary)
            }
        }
    }
}

/** Une barre gagnées / nulles / perdues, sans légende : le dossier la montre en un coup d'œil. */
@Composable
internal fun GaugeBar(wins: Int, draws: Int, losses: Int) {
    val grown = remember { Animatable(0f) }
    LaunchedEffect(Unit) { delay(100); grown.animateTo(1f, spring(Spring.DampingRatioLowBouncy, Spring.StiffnessLow)) }
    Row(Modifier.fillMaxWidth().height(7.dp).clip(CircleShape), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        listOf(wins to Palette.accent, draws to Palette.warning, losses to Palette.danger).filter { it.first > 0 }.forEach { (count, color) ->
            Box(Modifier.weight(count * grown.value.coerceAtLeast(0.02f)).height(7.dp).clip(CircleShape).background(color))
        }
    }
}
