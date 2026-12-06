package com.chesslab.courses

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.foundation.layout.widthIn
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.FilterList
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.filled.GridView
import androidx.compose.material.icons.filled.VerifiedUser
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.MoreHoriz
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.GridOn
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.VerticalAlignBottom
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.discovery.discoveryAnchor
import com.chesslab.ui.*
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import com.chesslab.ui.QuickSwitchMenu
import com.chesslab.ui.TopBarActions

/**
 * La liste des cours — ouvertures ou finales selon [endgames].
 *
 * Pendant d'`OpeningListView` et `EndgameListView`. Le grand titre, la carte
 * d'introduction, la barre de filtres et le regroupement par camp viennent de
 * là : ce sont eux qui font qu'une liste de 136 entrées reste parcourable.
 */
@Composable
fun CourseListScreen(
    endgames: Boolean,
    onTrain: (kind: String) -> Unit = {},
    /**
     * Les bascules de la liste ne portent AUCUNE position : il n'y en a pas
     * d'affichée. Elles ouvrent simplement le mode, comme les tuiles de
     * l'accueil — c'est ce que fait iOS sur ses deux écrans de liste.
     */
    onPlayVsEngine: () -> Unit = {},
    onOpenTwoPlayer: () -> Unit = {},
    onOpenLab: () -> Unit = {},
    /** L'ajout d'un répertoire personnel — pour les ouvertures seulement. */
    onImport: () -> Unit = {},
    /** Ouvrir l'éditeur d'arbre d'un répertoire personnel. */
    onEdit: (id: String, name: String) -> Unit = { _, _ -> },
    onOpen: (String) -> Unit,
) {
    val context = LocalContext.current

    TopBarActions {
        if (!endgames) {
            CircleIconButton(Icons.Default.Add, stringResource(R.string.import_add), Palette.accent, "ajouter-repertoire", onClick = onImport)
            Spacer(Modifier.width(8.dp))
        }
        QuickSwitchMenu(
            onPlayVsEngine = onPlayVsEngine,
            onOpenTwoPlayer = onOpenTwoPlayer,
            onOpenLab = onOpenLab,
        )
    }
    var entries by remember { mutableStateOf<List<CatalogEntry>?>(null) }
    // Le magasin des répertoires change à chaque import ou suppression : la
    // liste se relit alors d'elle-même.
    val storeVersion by UserOpeningStore.version.collectAsState()
    var pendingDeletion by remember { mutableStateOf<CatalogEntry?>(null) }
    var query by remember { mutableStateOf("") }
    var sideFilter by remember { mutableStateOf<String?>(null) }
    var levelFilter by remember { mutableStateOf<String?>(null) }
    var classicsOnly by remember { mutableStateOf(false) }
    var due by remember { mutableStateOf(0) }
    var hard by remember { mutableStateOf(0) }
    // C5 : vignette et maîtrise de chaque cours, lues hors du dessin.
    var cardInfos by remember { mutableStateOf<Map<String, CourseCardInfo>>(emptyMap()) }

    LaunchedEffect(entries) {
        entries?.let { cardInfos = CourseCardInfo.load(context, it) }
    }

    LaunchedEffect(endgames, storeVersion) {
        val dao = com.chesslab.library.LibraryDatabase.get(context).training()
        val all = withContext(Dispatchers.IO) { dao.allProgress() }
        val now = System.currentTimeMillis()
        due = all.count { it.dueAt != null && it.dueAt <= now }
        hard = all.count { com.chesslab.training.TrainingQueue.isHard(it.snapshot) }
        entries = withContext(Dispatchers.IO) {
            runCatching { CourseRepository.catalog(context.assets) }
                .getOrDefault(emptyList())
                .filter { it.isEndgame == endgames }
                .sortedBy { it.name }
        }
    }

    val list = entries
    if (list == null) {
        Box(Modifier.fillMaxSize(), Alignment.Center) { CircularProgressIndicator(color = Palette.accent) }
        return
    }

    val tint = if (endgames) Palette.gold else Palette.warning
    val filtered = list.filter { entry ->
        // Le nom d'ORIGINE compte aussi : dans une app en français, taper
        // « Sicilian » doit trouver la Sicilienne. Même règle qu'iOS.
        (query.isBlank() || entry.name.contains(query, true) ||
            entry.originalName.contains(query, true) || entry.summary.contains(query, true) ||
            entry.eco.any { it.contains(query, true) }) &&
            (sideFilter == null || entry.side == sideFilter) &&
            // Les répertoires IMPORTÉS échappent au filtre de niveau : ils n'en
            // portent pas de significatif, et ce que l'utilisateur a apporté
            // ne doit pas disparaître derrière un filtre qu'il n'a pas renseigné.
            (levelFilter == null || entry.level == levelFilter || UserOpeningStore.isUserCourse(entry.id)) &&
            (!classicsOnly || entry.id in CourseRepository.CLASSIC_IDS || UserOpeningStore.isUserCourse(entry.id))
    }

    Box(Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        LazyColumn(
            // BORNÉE à la mesure de lecture : une liste de 136 entrées étirée
            // sur toute la largeur d'une tablette met le titre à un bout et le
            // compte de positions à l'autre, avec un mètre de vide entre. iOS
            // borne ainsi tous ses écrans qui se LISENT (`Theme.readableWidth`) ;
            // il ne met pas ces listes en deux colonnes, et nous non plus.
            Modifier.widthIn(max = com.chesslab.ui.Metrics.readableWidth).fillMaxSize(),
            contentPadding = PaddingValues(start = 20.dp, end = 20.dp, top = 4.dp, bottom = 90.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item(key = "titre") {
                Text(
                    stringResource(if (endgames) R.string.route_endgames else R.string.route_openings),
                    fontSize = 34.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary,
                )
            }
            // Le bloc d'introduction ne reste que pour les finales : sur les ouvertures il
            // mangeait le haut de l'écran avant même la première carte (comme sur iOS).
            if (endgames) item(key = "intro") {
                IntroCard(
                    if (endgames) com.chesslab.ui.CrownIcon else Icons.Default.MenuBook, tint,
                    stringResource(if (endgames) R.string.courses_intro_endgames_title else R.string.courses_intro_openings_title),
                    stringResource(if (endgames) R.string.courses_intro_endgames_body else R.string.courses_intro_openings_body),
                )
            }
            item(key = "seances") {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    SessionChip(
                        stringResource(R.string.train_daily),
                        if (due > 0) stringResource(R.string.train_daily_due, due) else stringResource(R.string.train_daily_new),
                        Palette.warning, "seance-quotidienne", Modifier.weight(1f),
                    ) { onTrain("daily") }
                    SessionChip(
                        stringResource(R.string.train_hardest),
                        if (hard > 0) stringResource(R.string.train_hard_count, hard) else stringResource(R.string.train_hard_none),
                        Palette.danger, "seance-difficiles", Modifier.weight(1f),
                    ) { onTrain("hardest") }
                }
            }
            item(key = "filtres") {
                FilterBar(
                    tint, sideFilter, levelFilter,
                    classics = if (endgames) null else classicsOnly,
                    onClassics = { classicsOnly = !classicsOnly },
                    onAll = { sideFilter = null; levelFilter = null; classicsOnly = false },
                    onSide = { sideFilter = if (sideFilter == it) null else it },
                    onLevel = { levelFilter = if (levelFilter == it) null else it },
                )
            }

            // Les répertoires PERSONNELS ont leur section, en tête : rangés
            // alphabétiquement au milieu de cinquante-huit ouvertures, ils
            // étaient introuvables, et rien ne disait qu'un import avait marché.
            val mine = filtered.filter { UserOpeningStore.isUserCourse(it.id) }
            if (mine.isNotEmpty()) {
                item(key = "entete-miens") { GroupHeader(stringResource(R.string.courses_my_repertoires)) }
                items(mine, key = { it.id }) { entry ->
                    CourseRow(entry, onOpen, cardInfos[entry.id], onEdit = { onEdit(entry.id, entry.name) }, onDelete = { pendingDeletion = entry }, onShare = {
                        // Le presse-papiers EN PLUS du partage, comme partout :
                        // la feuille dépend des apps installées, pas lui.
                        UserOpeningStore.exportJson(entry.id)?.let { json ->
                            val send = android.content.Intent(android.content.Intent.ACTION_SEND).apply {
                                type = "application/json"
                                putExtra(android.content.Intent.EXTRA_TEXT, json)
                                putExtra(android.content.Intent.EXTRA_SUBJECT, "${entry.name}.json")
                            }
                            runCatching { context.startActivity(android.content.Intent.createChooser(send, entry.name)) }
                        }
                    })
                }
            }
            // Regroupé par CAMP, comme sur iOS : un répertoire blanc et un
            // répertoire noir ne se mélangent pas dans la tête.
            val white = filtered.filter { it.side == "white" && !UserOpeningStore.isUserCourse(it.id) }
            val black = filtered.filter { it.side != "white" && !UserOpeningStore.isUserCourse(it.id) }
            if (white.isNotEmpty()) {
                item(key = "entete-blancs") { GroupHeader(stringResource(R.string.courses_white_repertoire)) }
                items(white, key = { it.id }) { CourseRow(it, onOpen, cardInfos[it.id]) }
            }
            if (black.isNotEmpty()) {
                item(key = "entete-noirs") { GroupHeader(stringResource(R.string.courses_black_repertoire)) }
                items(black, key = { it.id }) { CourseRow(it, onOpen, cardInfos[it.id]) }
            }
            if (filtered.isEmpty()) {
                item(key = "vide") {
                    Text(stringResource(R.string.courses_none), fontSize = 13.sp, color = Palette.textSecondary)
                }
            }
            // L'ENGAGEMENT de la maison, en pied de liste : c'est lui qui dit
            // ce que ces cours valent, et pourquoi on peut les suivre les yeux
            // fermés. iOS le porte au même endroit.
            if (endgames && filtered.isNotEmpty()) {
                item(key = "engagement") {
                    Row(
                        Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 4.dp),
                        verticalAlignment = Alignment.Top,
                    ) {
                        Icon(
                            Icons.Default.VerifiedUser, null,
                            tint = Palette.textTertiary, modifier = Modifier.size(14.dp),
                        )
                        Spacer(Modifier.width(8.dp))
                        Text(
                            stringResource(R.string.endgame_proven_footer),
                            fontSize = 11.sp, color = Palette.textTertiary,
                            modifier = Modifier.testTag("engagement-syzygy"),
                        )
                    }
                }
            }
        }

        pendingDeletion?.let { entry ->
            AlertDialog(
                onDismissRequest = { pendingDeletion = null },
                title = { Text(stringResource(R.string.import_delete_title), color = Palette.textPrimary) },
                text = { Text(stringResource(R.string.import_delete_body), color = Palette.textSecondary) },
                confirmButton = {
                    TextButton(onClick = { UserOpeningStore.delete(entry.id); pendingDeletion = null },
                        modifier = Modifier.testTag("supprimer-confirmer")) {
                        Text(stringResource(R.string.import_delete), color = Palette.danger)
                    }
                },
                dismissButton = {
                    TextButton(onClick = { pendingDeletion = null }) {
                        Text(stringResource(R.string.cancel), color = Palette.textSecondary)
                    }
                },
                containerColor = Palette.surfaceElevated,
            )
        }

        // La recherche EN BAS, à portée de pouce : c'est le geste qu'on répète
        // dans une liste de 136 entrées.
        SearchField(
            query, endgames, filtered.size,
            // Bornée comme la liste qu'elle filtre : un champ de recherche
            // étiré sur toute la largeur d'une tablette, sous une liste
            // bornée, se lit comme un élément d'un autre écran.
            Modifier.align(Alignment.BottomCenter).imePadding()
                .widthIn(max = com.chesslab.ui.Metrics.readableWidth)
                .padding(horizontal = 20.dp, vertical = 14.dp),
        ) { query = it }
    }
}

@Composable
private fun IntroCard(icon: ImageVector, tint: Color, title: String, body: String) {
    Row(
        Modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(cardGradient)
            .subtleBorder()
            .padding(14.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        IconBadge(icon, tint, 36.dp)
        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = Palette.textPrimary)
            Text(body, fontSize = 12.sp, color = Palette.textSecondary)
        }
    }
}

/**
 * Deux menus repliés sur UNE ligne : le CAMP (qui on joue) et le NIVEAU
 * (quelles ouvertures montrer). Chacun affiche son choix courant et se teinte
 * dès qu'il filtre. Pendant de `FilterMenu` (iOS).
 */
@Composable
private fun FilterBar(
    tint: Color,
    side: String?,
    level: String?,
    classics: Boolean?,
    onClassics: () -> Unit,
    onAll: () -> Unit,
    onSide: (String) -> Unit,
    onLevel: (String) -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().discoveryAnchor(com.chesslab.discovery.DiscoverySpot.openingFilters),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        FilterMenu(
            options = listOf(
                MenuOption(stringResource(R.string.filter_all_sides), side == null, tint, "filtre-tous", icon = Icons.Default.GridView) {
                    if (side != null) onSide(side)
                },
                MenuOption(stringResource(R.string.filter_white), side == "white", tint, "filtre-blancs", disc = Color.White) { if (side != "white") onSide("white") },
                MenuOption(stringResource(R.string.filter_black), side == "black", tint, "filtre-noirs", disc = Color.Black) { if (side != "black") onSide("black") },
            ),
            tag = "menu-camp",
        )
        FilterMenu(
            options = listOfNotNull(
                MenuOption(stringResource(R.string.filter_all_levels), level == null && classics != true, Palette.accent, "filtre-niveau-tous", icon = Icons.Default.FilterList) {
                    if (classics == true) onClassics()
                    if (level != null) onLevel(level)
                },
                if (classics != null) MenuOption(
                    stringResource(R.string.filter_classics), classics, Palette.violet, "filtre-classiques", icon = Icons.Default.Star,
                ) {
                    if (level != null) onLevel(level)
                    if (!classics) onClassics()
                } else null,
                MenuOption(stringResource(R.string.level_club), level == "club", Palette.accent, "filtre-club", icon = Icons.Default.People) {
                    if (classics == true) onClassics()
                    if (level != "club") onLevel("club")
                },
                MenuOption(stringResource(R.string.level_advanced), level == "advanced", Palette.rose, "filtre-avance", icon = Icons.Default.LocalFireDepartment) {
                    if (classics == true) onClassics()
                    if (level != "advanced") onLevel("advanced")
                },
            ),
            tag = "menu-niveau",
        )
    }
}

/** Une entrée de [FilterMenu] — partagée avec « Devinez le coup » (28/11/2026). */
internal class MenuOption(
    val label: String,
    val selected: Boolean,
    val tint: Color,
    val tag: String,
    val icon: ImageVector? = null,
    val disc: Color? = null,
    val onClick: () -> Unit,
)

/** Un filtre « un parmi n » replié en capsule : le choix courant, et un menu pour changer. */
@Composable
internal fun FilterMenu(options: List<MenuOption>, tag: String, iconOnlyWhenIdle: Boolean = false) {
    var open by remember { mutableStateOf(false) }
    val current = options.firstOrNull { it.selected } ?: options.first()
    val active = current !== options.first()
    val ink = if (active) Palette.background else Palette.textPrimary
    // Au repos, la capsule se réduit à son icône et à la flèche ; le libellé n'apparaît que lorsqu'un choix est actif (03/12/2026).
    val showsLabel = !iconOnlyWhenIdle || active
    Box {
        Row(
            Modifier
                .heightIn(min = 36.dp)
                .then(if (showsLabel) Modifier else Modifier.widthIn(min = 46.dp))
                .clip(CircleShape)
                .then(
                    if (active) Modifier.background(com.chesslab.ui.tintGradient(current.tint))
                    else Modifier.background(current.tint.copy(alpha = 0.10f)).border(1.dp, current.tint.copy(alpha = 0.28f), CircleShape)
                )
                .clickable { open = true }
                .padding(horizontal = if (showsLabel) 12.dp else 10.dp)
                .semantics { contentDescription = current.label }
                .testTag(tag),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = if (showsLabel) Arrangement.Start else Arrangement.Center,
        ) {
            MenuGlyph(current, ink, trailingSpace = showsLabel)
            if (showsLabel) Text(current.label, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = ink, maxLines = 1)
            Icon(Icons.Default.KeyboardArrowDown, null, tint = ink.copy(alpha = 0.7f), modifier = Modifier.size(16.dp))
        }
        androidx.compose.material3.DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            options.forEach { option ->
                androidx.compose.material3.DropdownMenuItem(
                    text = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            MenuGlyph(option, Palette.textPrimary)
                            Text(option.label, fontWeight = if (option.selected) FontWeight.Bold else FontWeight.Normal)
                        }
                    },
                    onClick = { open = false; option.onClick() },
                    modifier = Modifier.testTag(option.tag),
                )
            }
        }
    }
}

@Composable
internal fun MenuGlyph(option: MenuOption, ink: Color, trailingSpace: Boolean = true) {
    when {
        option.disc != null -> {
            Box(Modifier.size(12.dp).clip(CircleShape).background(option.disc).border(1.dp, Color.White.copy(alpha = 0.7f), CircleShape))
            if (trailingSpace) Spacer(Modifier.width(6.dp))
        }
        option.icon != null -> {
            Icon(option.icon, null, tint = ink, modifier = Modifier.size(14.dp))
            if (trailingSpace) Spacer(Modifier.width(6.dp))
        }
    }
}

@Composable
private fun FilterChip(label: String, selected: Boolean, tint: Color, tag: String, onClick: () -> Unit) {
    Text(
        label, fontSize = 14.sp, fontWeight = FontWeight.Medium,
        color = if (selected) Palette.background else Palette.textPrimary,
        modifier = Modifier
            .clip(CircleShape)
            .background(if (selected) tint else Palette.surfaceElevated)
            .border(1.dp, if (selected) Color.Transparent else Palette.stroke, CircleShape)
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 9.dp)
            .testTag(tag),
    )
}

/** La puce d'un camp : la figurine dit le répertoire mieux qu'un mot. */
@Composable
private fun GlyphFilterChip(glyph: String, selected: Boolean, tint: Color, tag: String, onClick: () -> Unit) {
    Text(
        glyph, fontSize = 16.sp,
        color = if (selected) Palette.background else Palette.textPrimary,
        modifier = Modifier
            .clip(CircleShape)
            .background(if (selected) tint else Palette.surfaceElevated)
            .border(1.dp, if (selected) Color.Transparent else Palette.stroke, CircleShape)
            .clickable(onClick = onClick)
            .padding(horizontal = 16.dp, vertical = 7.dp)
            .testTag(tag),
    )
}

@Composable
private fun GroupHeader(title: String) {
    Text(
        title.uppercase(), fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
        letterSpacing = 0.4.sp, color = Palette.textSecondary,
        modifier = Modifier.padding(top = 6.dp),
    )
}

@Composable
private fun SessionChip(
    title: String, subtitle: String, tint: Color, tag: String,
    modifier: Modifier, onClick: () -> Unit,
) {
    Column(
        modifier
            .clip(ControlShape)
            .background(tint.copy(alpha = 0.12f))
            .border(1.dp, tint.copy(alpha = 0.35f), ControlShape)
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 10.dp)
            .testTag(tag),
    ) {
        Text(title, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = tint)
        Text(subtitle, fontSize = 11.sp, color = Palette.textSecondary)
    }
}

/** Une entrée : nom, code ECO, résumé, puis les trois pastilles de mesure. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun CourseRow(
    entry: CatalogEntry,
    onOpen: (String) -> Unit,
    info: CourseCardInfo? = null,
    /** Les actions d'un répertoire PERSONNEL, toujours visibles : une fonction qu'il faut deviner n'existe pas vraiment. */
    onEdit: (() -> Unit)? = null,
    onDelete: (() -> Unit)? = null,
    onShare: (() -> Unit)? = null,
) {
    var menu by remember { mutableStateOf(false) }
    Row(
        Modifier
            .fillMaxWidth()
            .clip(CardShape)
            .background(cardGradient)
            .subtleBorder()
            .clickable { onOpen(entry.id) }
            .padding(14.dp)
            .testTag("cours-${entry.id}"),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
    if (info != null) {
        com.chesslab.ui.MiniBoard(info.fen, flipped = entry.side == "black", modifier = Modifier.size(72.dp).clip(RoundedCornerShape(10.dp)).testTag("vignette-${entry.id}"))
    }
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(
                entry.name, fontSize = 15.sp, fontWeight = FontWeight.SemiBold,
                color = Palette.textPrimary, modifier = Modifier.weight(1f),
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            if (onDelete != null) {
                Box {
                    Icon(
                        Icons.Default.MoreHoriz, stringResource(R.string.import_actions), tint = Palette.textSecondary,
                        modifier = Modifier.size(22.dp).clickable { menu = true }.testTag("actions-${entry.id}"),
                    )
                    DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                        DropdownMenuItem(
                            text = { Text(stringResource(R.string.repedit_open)) },
                            onClick = { menu = false; onEdit?.invoke() },
                            modifier = Modifier.testTag("modifier-${entry.id}"),
                        )
                        DropdownMenuItem(
                            text = { Text(stringResource(R.string.import_share)) },
                            onClick = { menu = false; onShare?.invoke() },
                        )
                        DropdownMenuItem(
                            text = { Text(stringResource(R.string.import_delete), color = Palette.danger) },
                            onClick = { menu = false; onDelete() },
                            modifier = Modifier.testTag("supprimer-${entry.id}"),
                        )
                    }
                }
                Spacer(Modifier.width(4.dp))
            }
            if (!entry.isEndgame || entry.level == "advanced") {
                if (!UserOpeningStore.isUserCourse(entry.id)) {
                    val tint = if (entry.level == "advanced") Palette.rose else Palette.warning
                    Text(
                        stringResource(entry.levelLabel), fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tint,
                        modifier = Modifier
                            .clip(CircleShape)
                            .background(tint.copy(alpha = 0.16f))
                            .padding(horizontal = 7.dp, vertical = 2.dp),
                    )
                    Spacer(Modifier.width(6.dp))
                }
            }
            ecoLabel(entry)?.let { eco ->
                Text(
                    eco, fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
                    fontFamily = FontFamily.Monospace, color = Palette.teal,
                    modifier = Modifier
                        .clip(CircleShape)
                        .background(Palette.teal.copy(alpha = 0.14f))
                        .padding(horizontal = 6.dp, vertical = 2.dp),
                )
            }
            Spacer(Modifier.width(6.dp))
            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary, modifier = Modifier.size(16.dp))
        }
        if (entry.summary.isNotEmpty()) {
            Text(
                entry.summary, fontSize = 12.sp, color = Palette.textSecondary,
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
        }
        // UNE ligne de repères au lieu de trois à quatre pastilles (03/12/2026) : le camp en pastille ronde, puis « 139 positions · 11 coups ».
        val parts = buildList {
            if (UserOpeningStore.isUserCourse(entry.id)) add(stringResource(R.string.import_mine))
            add(stringResource(entry.sideLabel))
            if (entry.positionCount > 0) add(pluralStringResource(R.plurals.course_positions, entry.positionCount, entry.positionCount))
            entry.maxDepth?.let { add(pluralStringResource(R.plurals.course_moves, it / 2, it / 2)) }
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Box(
                Modifier.size(10.dp).clip(CircleShape).background(if (entry.side == "white") Color.White else Color.Black)
                    .border(1.dp, Color.White.copy(alpha = 0.5f), CircleShape),
            )
            Text(parts.joinToString(" · "), fontSize = 11.sp, fontWeight = FontWeight.Medium, color = Palette.textTertiary, maxLines = 1,
                overflow = TextOverflow.Ellipsis)
        }
        if (info != null && info.total > 0) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Box(Modifier.weight(1f).height(5.dp).clip(CircleShape).background(Palette.surfaceElevated)) {
                    Box(
                        Modifier.fillMaxWidth(if (info.progress > 0f) maxOf(info.progress, 0.02f) else 0f).height(5.dp)
                            .clip(CircleShape).background(if (entry.isEndgame) Palette.rose else Palette.accent)
                            .testTag("maitrise-${entry.id}"),
                    )
                }
                Text(stringResource(R.string.course_studied, info.studied, info.total), fontSize = 11.sp, color = Palette.textTertiary)
            }
        }
    }
    }
}

@Composable
private fun Stat(label: String, glyph: String?, icon: ImageVector? = null) {
    Row(
        Modifier
            .clip(CircleShape)
            .background(Palette.surfaceElevated)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (glyph != null) Text(glyph, fontSize = 11.sp, color = Palette.textTertiary)
        else if (icon != null) Icon(icon, null, tint = Palette.textTertiary, modifier = Modifier.size(12.dp))
        Spacer(Modifier.width(5.dp))
        Text(label, fontSize = 11.sp, color = Palette.textSecondary)
    }
}

@Composable
private fun SearchField(
    query: String, endgames: Boolean, count: Int,
    modifier: Modifier, onChange: (String) -> Unit,
) {
    Row(
        modifier
            .fillMaxWidth()
            .clip(CircleShape)
            .background(Palette.surfaceElevated.copy(alpha = 0.96f))
            .border(1.dp, Palette.strokeStrong, CircleShape)
            .padding(horizontal = 16.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Default.Search, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
        Spacer(Modifier.width(10.dp))
        BasicTextFieldWithPlaceholder(
            query,
            stringResource(if (endgames) R.string.course_search_endgame else R.string.course_search_opening),
            Modifier.weight(1f),
            tag = "recherche",
            onChange = onChange,
        )
        Text("$count", fontSize = 12.sp, color = Palette.textTertiary, modifier = Modifier.testTag("compte"))
    }
}

/**
 * Le code ECO d'un cours : un intervalle quand le catalogue en donne deux
 * (« C60–C99 »), le code seul sinon.
 */
private fun ecoLabel(entry: CatalogEntry): String? {
    val first = entry.eco.firstOrNull() ?: return null
    val last = entry.eco.lastOrNull()
    return if (entry.eco.size > 1 && last != null && last != first) "$first–$last" else first
}
