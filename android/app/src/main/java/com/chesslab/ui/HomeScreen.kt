package com.chesslab.ui

import com.chesslab.library.PlayerName

import androidx.annotation.StringRes
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material.icons.filled.Casino
import androidx.compose.material.icons.filled.Visibility
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.LocalFireDepartment
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Science
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material.icons.filled.TrendingUp
import androidx.compose.material.icons.filled.WorkspacePremium
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.R
import com.chesslab.discovery.DiscoverySpot
import com.chesslab.discovery.discoveryAnchor
import com.chesslab.library.GameRecord
import com.chesslab.library.LibraryDatabase
import com.chesslab.nav.Route
import androidx.compose.material.icons.filled.ChevronRight
import java.text.DateFormat
import java.util.Date

/**
 * Une tuile de mode. Pendant de `ModeCard` (`HomeView.swift`).
 *
 * [shortTitle] et [shortSubtitle] : sur un téléphone à deux colonnes, une
 * tuile fait environ 160 dp — « Contre l'ordinateur » y finissait en points de
 * suspension. Le titre long reste pour les écrans larges.
 */
data class Mode(
    val route: Route,
    /** Le repère des tests : stable, et indépendant de la langue. */
    val tag: String,
    @StringRes val title: Int,
    @StringRes val shortTitle: Int,
    @StringRes val subtitle: Int,
    @StringRes val shortSubtitle: Int,
    val icon: ImageVector,
    val tint: Color,
    val enabled: Boolean = true,
    /** La cible de la visite guidée que porte cette tuile, s'il y en a une. */
    val spot: DiscoverySpot? = null,
)

// Les TEINTES (01/12/2026, comme iOS) : deux tuiles qui se touchent — côte à côte ou l'une au-dessus de l'autre,
// d'un étage à l'autre compris — n'ont jamais des teintes voisines. Coup de maître garde l'or de tout son module ;
// Finales prend le rose de l'étape « Une finale » de la séance. Chaque teinte revient au plus deux fois, loin de son
// double.
private val modes = listOf(
    // Les quatre grandes tuiles : jouer, puzzles, ouvertures, analyser.
    Mode(Route.NewGame(), "play", R.string.route_play, R.string.home_play_short,
        R.string.home_play_long, R.string.home_play_sub, Icons.Default.Memory, Palette.accent,
        spot = DiscoverySpot.playTile),
    Mode(Route.PuzzleQueue, "puzzles", R.string.route_puzzles, R.string.route_puzzles,
        R.string.home_puzzles_long, R.string.home_puzzles_sub, Icons.Default.Extension, Palette.violet,
        spot = DiscoverySpot.puzzlesTile),
    Mode(Route.Openings, "openings", R.string.route_openings, R.string.route_openings,
        R.string.home_openings_long, R.string.home_openings_sub, Icons.Default.MenuBook, Palette.info),
    Mode(Route.Analysis, "analysis", R.string.route_analysis, R.string.route_analysis,
        R.string.home_analysis_long, R.string.home_analysis_sub, Icons.Default.ShowChart, Palette.warning),
    // « Plus » dans l'ordre d'iOS (01/12/2026) : une rangée par usage — s'entraîner (Coup de maître, la nouveauté, en
    // tête ; Finales ; Visualisation), puis jouer autrement (2 joueurs ; Variantes ; Laboratoire, l'outil d'expert,
    // en dernier).
    Mode(Route.GuessTheMove(), "guessTheMove", R.string.guess_title, R.string.guess_title,
        R.string.guess_title, R.string.guess_title, MasterstrokeIcon, Palette.gold,
        spot = DiscoverySpot.guessTile),
    Mode(Route.Endgames, "endgames", R.string.route_endgames, R.string.route_endgames,
        R.string.home_endgames_long, R.string.home_endgames_sub, CrownIcon, Palette.rose),
    Mode(Route.Visualization(), "visualization", R.string.route_visualization, R.string.route_visualization,
        R.string.route_visualization, R.string.route_visualization, Icons.Default.Visibility, Palette.teal),
    Mode(Route.TwoPlayerSetup(), "two", R.string.route_two_players, R.string.home_two_short,
        R.string.home_two_long, R.string.home_two_sub, Icons.Default.People, Palette.info),
    Mode(Route.Variants, "variants", R.string.route_variants, R.string.route_variants,
        R.string.home_variants_long, R.string.home_variants_sub, Icons.Default.Casino, Palette.accent,
        spot = DiscoverySpot.variantsTile),
    Mode(Route.Laboratory(), "lab", R.string.route_lab, R.string.route_lab,
        R.string.home_lab_long, R.string.home_lab_sub, Icons.Default.Science, Palette.violet),
)

@Composable
fun HomeScreen(onOpen: (Route) -> Unit) {
    val context = LocalContext.current
    val autosaves by remember { LibraryDatabase.get(context).autosaves().all() }
        .collectAsState(initial = emptyList())

    // Les quatre dernières parties, comme sur iOS : un tap ouvre leur
    // analyse sans passer par la bibliothèque.
    val games by remember { LibraryDatabase.get(context).games().all() }
        .collectAsState(initial = emptyList())
    val recent = games.take(4)

    // Ce que les tuiles disent de vous (01/12/2026, comme iOS) : relu à chaque retour sur l'accueil, et quand la
    // bibliothèque de parties change (une partie vient de se terminer).
    var liveInfo by remember { mutableStateOf(HomeLiveInfo()) }
    LaunchedEffect(games.firstOrNull()?.id) { liveInfo = HomeLiveInfo.load(context) }

    // Une grille SIMPLE, pas paresseuse. Huit tuiles ne valent pas la peine
    // d'être recyclées, et la version paresseuse plantait
    // (« Index 10, size 10 ») dès qu'une bande apparaissait pendant qu'elle
    // mesurait : le nombre d'éléments changeait sous ses pieds. Ici tout est
    // composé, donc rien ne change de nombre.
    BoxWithConstraints(Modifier.fillMaxSize()) {
        // BORNÉE À LA MESURE DE LECTURE, et centrée. Sans cette borne, une
        // tablette étalait les huit tuiles sur une rangée de sept plus une
        // orpheline, et laissait les deux tiers du bas vides. iOS borne de la
        // même façon (`Theme.readableWidth`).
        val largeur = minOf(maxWidth, Metrics.readableWidth)
        // Fenêtre LARGE et BASSE (pliable déplié en paysage, tablette basse) : les quatre grandes tuiles
        // prenaient toute la hauteur et « Plus » passait sous le pli. On élargit la colonne et l'on range
        // chaque étage sur UNE rangée de tuiles basses. Pendant de `isWideLowDashboard` (iOS, 16/11/2026).
        val wideLow = maxWidth >= 860.dp && maxHeight < 760.dp
        val perRow = if (wideLow) 4 else 2
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .testTag("accueil"),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
        Column(
            Modifier.widthIn(max = if (wideLow) 900.dp else Metrics.readableWidth).padding(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Header(onOpen, liveInfo)

            // « Aujourd'hui » (01/12/2026, comme iOS) : la partie à reprendre, la séance du jour et les puzzles
            // nouveaux dans UNE carte — l'accueil en empilait jusqu'à trois, chacune de sa couleur, avant la première
            // tuile.
            TodayCard(autosaves.maxByOrNull { it.savedAt }, onOpen)
            SectionHeader(stringResource(R.string.home_modes), Modifier.padding(top = 8.dp))
            // L'accueil en DEUX ÉTAGES (2.3, comme iOS) : quatre grandes tuiles — jouer, puzzles, ouvertures,
            // analyser — puis « Plus », des tuiles basses pour le reste. Deux colonnes partout : quatre tuiles
            // sur trois colonnes se rangeaient en 3 + 1.
            val (primary, secondary) = modes.partition { it.tag in PRIMARY_MODE_TAGS }
            primary.chunked(perRow).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    row.forEach { mode ->
                        Box(Modifier.weight(1f)) { ModeCard(mode, onOpen, low = wideLow, liveSubtitle = liveSubtitle(mode.tag, liveInfo)) }
                    }
                }
            }
            SectionHeader(stringResource(R.string.home_more), Modifier.padding(top = 6.dp))
            // Six tuiles, trois colonnes (comme iOS) ; sur téléphone, icône au-dessus du nom pour tenir dans un tiers.
            // Fenêtre large et basse : les SIX sur une rangée (cinq jusqu'au 01/12/2026, qui laissaient Laboratoire
            // seul sur la sienne depuis l'arrivée de Coup de maître).
            val morePerRow = if (wideLow) 6 else 3
            val stacked = !wideLow && largeur < 600.dp
            secondary.chunked(morePerRow).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    row.forEach { mode ->
                        val badge = if (mode.tag == "guessTheMove") guessBadge(liveInfo) else null
                        Box(Modifier.weight(1f)) { CompactModeCard(mode, onOpen, stacked, badge) }
                    }
                    repeat(morePerRow - row.size) { Spacer(Modifier.weight(1f)) }
                }
            }
            if (recent.isNotEmpty()) RecentGames(recent, onOpen)
            Spacer(Modifier.height(8.dp))
        }
        }
    }
}

@Composable
private fun Header(onOpen: (Route) -> Unit, info: HomeLiveInfo) {
    Column {
        // Les trois boutons ronds, en haut à droite : NEUTRES depuis le 01/12/2026, comme iOS — leurs trois couleurs
        // faisaient concurrence aux tuiles, qui portent seules la couleur des modes.
        Row(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.End,
        ) {
            CircleIconButton(Icons.AutoMirrored.Filled.HelpOutline,
                stringResource(R.string.route_help), null, "aide",
                modifier = Modifier.discoveryAnchor(DiscoverySpot.helpButton)) { onOpen(Route.Help) }
            Spacer(Modifier.width(8.dp))
            CircleIconButton(Icons.Default.TrendingUp,
                stringResource(R.string.route_progress), null, "progression") { onOpen(Route.Progression) }
            Spacer(Modifier.width(8.dp))
            CircleIconButton(Icons.Default.Settings,
                stringResource(R.string.route_settings), null, "reglages") { onOpen(Route.Settings) }
        }

        // ALLÉGÉ le 01/12/2026, comme iOS : logo 46 dp (56 avant), nom 28 sp (32) ; le slogan cède la place à la série
        // et à la cote dès qu'il y a de quoi.
        Spacer(Modifier.height(10.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            // L'illustration porte DÉJÀ son cadre et son fond : elle remplace
            // la pastille au lieu d'être posée dessus.
            Image(
                painterResource(R.drawable.app_logo), null,
                modifier = Modifier
                    .size(46.dp)
                    .clip(RoundedCornerShape(13.dp))
                    .border(1.dp, Color.White.copy(alpha = 0.12f), RoundedCornerShape(13.dp)),
            )
            Spacer(Modifier.width(12.dp))
            Column {
                Text(
                    buildAnnotatedString {
                        withStyle(SpanStyle(color = Palette.textPrimary)) { append("Chess") }
                        withStyle(SpanStyle(brush = accentGradient)) { append("Lab") }
                    },
                    fontSize = 28.sp, fontWeight = FontWeight.Bold, letterSpacing = 0.2.sp,
                )
                HeaderSubline(info)
            }
        }
    }
}

/** Sous le nom : « 🔥 12 jours de suite · Cote 1480 » ; rien encore (premier lancement) : le slogan. Comme iOS. */
@Composable
private fun HeaderSubline(info: HomeLiveInfo) {
    val rating = info.puzzleRating?.let {
        stringResource(if (info.puzzleRatingSettled) R.string.home_live_rating else R.string.home_live_rating_approx, it)
    }
    if (info.streak > 0 || rating != null) {
        Row(Modifier.testTag("entete-stats"), verticalAlignment = Alignment.CenterVertically) {
            if (info.streak > 0) {
                // La médaille gagnée remplace la flamme, dans sa couleur (comme l'écran de la séance).
                val medal = com.chesslab.dailysession.StreakMedal.earned(info.streak)
                Icon(
                    if (medal == null) Icons.Default.LocalFireDepartment else Icons.Default.WorkspacePremium, null,
                    tint = medal?.color ?: Palette.warning, modifier = Modifier.size(15.dp),
                )
                Spacer(Modifier.width(4.dp))
                Text(
                    pluralStringResource(R.plurals.daily_streak_days, info.streak, info.streak),
                    fontSize = 14.sp, color = Palette.textSecondary, maxLines = 1,
                )
            }
            if (info.streak > 0 && rating != null) {
                Text(" · ", fontSize = 14.sp, color = Palette.textSecondary)
            }
            if (rating != null) {
                Text(rating, fontSize = 14.sp, color = Palette.textSecondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
        }
    } else {
        Text(
            stringResource(R.string.home_tagline),
            fontSize = 14.sp, color = Palette.textSecondary,
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
}

/**
 * La carte « Aujourd'hui ». Pendant de `todayCard(resume:)` (iOS) : la reprise en bandeau d'accent tout en haut quand
 * il y en a une, la séance toujours, les puzzles nouveaux quand il y en a.
 */
@Composable
private fun TodayCard(save: com.chesslab.library.Autosave?, onOpen: (Route) -> Unit) {
    val context = LocalContext.current
    Column(verticalArrangement = Arrangement.spacedBy(14.dp)) {
        SectionHeader(stringResource(R.string.home_today))
        Column(
            Modifier
                .fillMaxWidth()
                .clip(CardShape)
                .background(cardGradient)
                .subtleBorder(),
        ) {
            if (save != null) {
                ResumeBand(
                    // Où en est la partie, comme iOS — pas le nom de l'adversaire, qu'on retrouve en l'ouvrant.
                    pluralStringResource(R.plurals.home_resume_moves, save.moveList.size, save.moveList.size),
                ) {
                    onOpen(
                        if (save.mode == "twoPlayer") Route.TwoPlayer(resume = true)
                        else Route.PlayVsEngine(resume = true)
                    )
                }
            }
            // C7 / A5 (2.0) : la séance du jour. « 1 position de votre répertoire à revoir » est une ligne DANS la
            // séance (21/11/2026, comme iOS) ; l'ouvrir acquitte l'invitation.
            com.chesslab.dailysession.DailySessionCard(
                Modifier.discoveryAnchor(DiscoverySpot.dailySession),
                repertoireExits = com.chesslab.analysis.AnalysisFollowUpService.repertoireExitCount,
            ) {
                com.chesslab.analysis.AnalysisFollowUpService.acknowledgeRepertoireExits(context)
                onOpen(Route.DailySession)
            }
            // A2 (2.0) : « 2 nouveaux puzzles de votre dernière partie ». Un tap ouvre les puzzles et efface la ligne.
            val newPuzzles = com.chesslab.analysis.AnalysisFollowUpService.newPuzzleCount
            if (newPuzzles > 0) {
                Box(Modifier.fillMaxWidth().padding(start = 64.dp).height(1.dp).background(Palette.stroke))
                Row(
                    Modifier
                        .fillMaxWidth()
                        .testTag("nouveaux-puzzles")
                        .clickable {
                            com.chesslab.analysis.AnalysisFollowUpService.acknowledgeNewPuzzles(context)
                            onOpen(Route.PuzzleQueue)
                        }
                        .padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(Modifier.width(34.dp), contentAlignment = Alignment.Center) {
                        Icon(Icons.Default.Extension, null, tint = Palette.violet, modifier = Modifier.size(22.dp))
                    }
                    Spacer(Modifier.width(14.dp))
                    Text(
                        pluralStringResource(R.plurals.home_new_puzzles, newPuzzles, newPuzzles),
                        fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.textPrimary,
                        modifier = Modifier.weight(1f),
                    )
                    Icon(Icons.Default.ChevronRight, null, tint = Palette.textTertiary, modifier = Modifier.size(18.dp))
                }
            }
        }
    }
}

/** Le bandeau d'accent « Reprendre la partie en cours », en tête de la carte « Aujourd'hui » — comme iOS. */
@Composable
private fun ResumeBand(subtitle: String, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .testTag("reprendre")
            .background(accentGradient)
            .clickable(onClick = onClick)
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.size(42.dp).clip(RoundedCornerShape(50)).background(Palette.background.copy(alpha = 0.20f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(Icons.Default.PlayArrow, null, tint = Palette.background, modifier = Modifier.size(22.dp))
        }
        Spacer(Modifier.width(14.dp))
        Column(Modifier.weight(1f)) {
            Text(
                stringResource(R.string.home_resume_title), fontSize = 16.sp, fontWeight = FontWeight.SemiBold,
                color = Palette.background,
            )
            Text(subtitle, fontSize = 12.sp, color = Palette.background.copy(alpha = 0.72f))
        }
        Icon(Icons.Default.ChevronRight, null, tint = Palette.background.copy(alpha = 0.85f), modifier = Modifier.size(20.dp))
    }
}

/** « Victoire contre Maia », « Cote 1480 · 6 à retenter », « 12 position(s) à réviser » — voir [HomeLiveInfo]. */
@Composable
private fun liveSubtitle(tag: String, info: HomeLiveInfo): String? = when (tag) {
    "play" -> info.lastEngineGame?.let { last ->
        when (last.result) {
            com.chesslab.progression.ProgressionSummary.GameResult.win -> stringResource(R.string.home_live_win, last.opponent)
            com.chesslab.progression.ProgressionSummary.GameResult.draw -> stringResource(R.string.home_live_draw, last.opponent)
            com.chesslab.progression.ProgressionSummary.GameResult.loss -> stringResource(R.string.home_live_loss, last.opponent)
        }
    }
    "puzzles" -> listOfNotNull(
        info.puzzleRating?.let {
            stringResource(if (info.puzzleRatingSettled) R.string.home_live_rating else R.string.home_live_rating_approx, it)
        },
        info.missedPuzzles.takeIf { it > 0 }?.let { stringResource(R.string.home_live_retry, it) },
    ).takeIf { it.isNotEmpty() }?.joinToString(" · ")
    "openings" -> info.openingsDue.takeIf { it > 0 }?.let { stringResource(R.string.home_live_openings_due, it) }
    else -> null
}

/** La pastille du coin d'une tuile basse : « Nouveau », ou un compte de parties en cours. Pendant de `ModeBadge`. */
private sealed interface ModeBadge {
    data object New : ModeBadge
    data class InProgress(val count: Int) : ModeBadge
}

private fun guessBadge(info: HomeLiveInfo): ModeBadge? = when {
    info.guessIsNew -> ModeBadge.New
    info.guessInProgress > 0 -> ModeBadge.InProgress(info.guessInProgress)
    else -> null
}

@Composable
private fun ModeBadgeView(badge: ModeBadge, tint: Color, modifier: Modifier = Modifier) {
    val text = when (badge) {
        ModeBadge.New -> stringResource(R.string.home_badge_new).uppercase()
        is ModeBadge.InProgress -> "${badge.count}"
    }
    Box(
        modifier
            .testTag("pastille-mode")
            .defaultMinSize(minWidth = 18.dp, minHeight = 18.dp)
            .clip(RoundedCornerShape(50))
            .background(tint)
            .padding(horizontal = if (badge is ModeBadge.New) 6.dp else 4.dp, vertical = 1.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Palette.background)
    }
}

/**
 * Les parties récentes : l'en-tête, « Voir tout » vers la bibliothèque, puis
 * une ligne par partie qui ouvre directement son analyse. Pendant de
 * `recentGamesSection` (`HomeView.swift`).
 */
@Composable
private fun RecentGames(games: List<GameRecord>, onOpen: (Route) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(
            Modifier.fillMaxWidth().padding(top = 8.dp).discoveryAnchor(DiscoverySpot.recentGames),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            SectionHeader(stringResource(R.string.home_recent_games))
            Spacer(Modifier.weight(1f))
            Text(
                stringResource(R.string.home_see_all), fontSize = 13.sp, fontWeight = FontWeight.Medium,
                color = Palette.accent,
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .clickable { onOpen(Route.AnalysisBoard()) }
                    .padding(4.dp)
                    .testTag("voir-tout"),
            )
        }
        games.forEach { game ->
            RecentGameRow(game) { onOpen(Route.AnalysisBoard(pgn = game.pgn)) }
        }
    }
}

@Composable
private fun RecentGameRow(game: GameRecord, onOpen: () -> Unit) {
    val playable = game.pgn.isNotEmpty()
    Row(
        Modifier
            .fillMaxWidth()
            .testTag("recente-${game.id}")
            .clip(CardShape)
            .background(cardGradient)
            .subtleBorder()
            .clickable(enabled = playable, onClick = onOpen)
            .padding(14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        IconBadge(Icons.Default.ShowChart, Palette.teal, 40.dp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(
                recentGameTitle(game), fontSize = 14.sp, fontWeight = FontWeight.SemiBold,
                color = Palette.textPrimary, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                // La MÊME pastille que la bibliothèque : un seul langage pour
                // la même information.
                GameResultPill(game.result)
                Text(
                    DateFormat.getDateInstance(DateFormat.MEDIUM).format(Date(game.playedAt)),
                    fontSize = 11.sp, color = Palette.textSecondary,
                )
            }
        }
        Text(
            stringResource(R.string.route_analysis), fontSize = 11.sp, fontWeight = FontWeight.SemiBold,
            color = if (playable) Palette.accent else Palette.textTertiary,
        )
        Icon(Icons.Default.ChevronRight, null, tint = Palette.textTertiary, modifier = Modifier.size(16.dp))
    }
}

/**
 * Intitulé lisible : « Contre l'ordinateur » pour une partie moteur, sinon
 * les deux noms — traduits par [PlayerName], qui sait aussi rendre à
 * l'utilisateur le nom qu'il s'est choisi.
 */
@Composable
private fun recentGameTitle(game: GameRecord): String {
    if (game.source == "engine") return stringResource(R.string.route_play)
    val context = LocalContext.current
    val white = PlayerName.display(context, game.white, PlayerName.white(context))
    val black = PlayerName.display(context, game.black, PlayerName.black(context))
    return "$white – $black"
}

/** Les quatre modes du premier étage de l'accueil ; les autres vont sous « Plus ». */
private val PRIMARY_MODE_TAGS = setOf("play", "puzzles", "openings", "analysis")

/** Tuile BASSE de l'étage « Plus » : icône et titre sur une ligne. Pendant de `CompactModeCard` (iOS). */
@Composable
private fun CompactModeCard(mode: Mode, onOpen: (Route) -> Unit, stacked: Boolean = false, badge: ModeBadge? = null) {
    val badgeLabel = badge?.let {
        when (it) {
            ModeBadge.New -> stringResource(R.string.home_badge_new)
            is ModeBadge.InProgress -> pluralStringResource(R.plurals.home_guess_in_progress, it.count, it.count)
        }
    }
    Box(Modifier.then(if (badgeLabel != null) Modifier.semantics { stateDescription = badgeLabel } else Modifier)) {
        CompactModeCardBody(mode, onOpen, stacked)
        if (badge != null) ModeBadgeView(badge, mode.tint, Modifier.align(Alignment.TopEnd).padding(6.dp).clearAndSetSemantics { })
    }
}

@Composable
private fun CompactModeCardBody(mode: Mode, onOpen: (Route) -> Unit, stacked: Boolean) {
    if (stacked) {
        Column(
            Modifier
                .testTag("mode-${mode.tag}")
                .then(if (mode.spot != null) Modifier.discoveryAnchor(mode.spot) else Modifier)
                .fillMaxWidth()
                .height(82.dp)
                .clip(CardShape)
                .background(cardGradient)
                .background(Brush.verticalGradient(listOf(mode.tint.copy(alpha = 0.24f), mode.tint.copy(alpha = 0.04f))))
                .tintedCardBorder(mode.tint, mode.enabled)
                .clickable(enabled = mode.enabled) { onOpen(mode.route) }
                .padding(horizontal = 6.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            IconBadge(mode.icon, mode.tint, size = 32.dp, enabled = mode.enabled)
            Spacer(Modifier.height(8.dp))
            // Un nom plus long rapetisse jusqu'à 70 % plutôt que d'être coupé — `minimumScaleFactor(0.7)` d'iOS
            // (29/11/2026 : « Coup de maître », « Mossa da maestro »).
            androidx.compose.foundation.text.BasicText(
                stringResource(mode.shortTitle),
                style = androidx.compose.ui.text.TextStyle(fontWeight = FontWeight.SemiBold, color = Palette.textPrimary),
                maxLines = 1,
                autoSize = androidx.compose.foundation.text.TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = 13.sp),
            )
        }
        return
    }
    Row(
        Modifier
            .testTag("mode-${mode.tag}")
            .then(if (mode.spot != null) Modifier.discoveryAnchor(mode.spot) else Modifier)
            .fillMaxWidth()
            .height(56.dp)
            .clip(CardShape)
            .background(cardGradient)
            .background(Brush.horizontalGradient(listOf(mode.tint.copy(alpha = 0.24f), mode.tint.copy(alpha = 0.04f))))
            .tintedCardBorder(mode.tint, mode.enabled)
            .clickable(enabled = mode.enabled) { onOpen(mode.route) }
            .padding(horizontal = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        IconBadge(mode.icon, mode.tint, size = 32.dp, enabled = mode.enabled)
        Spacer(Modifier.width(10.dp))
        androidx.compose.foundation.text.BasicText(
            stringResource(mode.shortTitle),
            style = androidx.compose.ui.text.TextStyle(fontWeight = FontWeight.SemiBold, color = Palette.textPrimary),
            maxLines = 1,
            autoSize = androidx.compose.foundation.text.TextAutoSize.StepBased(minFontSize = 10.sp, maxFontSize = 14.sp),
        )
    }
}

@Composable
private fun ModeCard(mode: Mode, onOpen: (Route) -> Unit, low: Boolean = false, liveSubtitle: String? = null) {
    Box(
        Modifier
            .testTag("mode-${mode.tag}")
            .then(if (mode.spot != null) Modifier.discoveryAnchor(mode.spot) else Modifier)
            // Basse (118 comme iOS) quand quatre tuiles se partagent une rangée d'une fenêtre large et basse.
            .height(if (low) 118.dp else 132.dp)
            .clip(CardShape)
            .background(cardGradient)
            // Voile de la TEINTE du mode sur toute la carte (C1, 24/10/2026),
            // comme l'accueil iOS : plus dense en haut à gauche, il s'efface vers
            // le coin opposé ; le texte reste lisible.
            .background(
                Brush.linearGradient(
                    listOf(
                        mode.tint.copy(alpha = if (mode.enabled) 0.30f else 0.05f),
                        mode.tint.copy(alpha = if (mode.enabled) 0.05f else 0.01f),
                    )
                )
            )
            .tintedCardBorder(mode.tint, mode.enabled)
            .clickable(enabled = mode.enabled) { onOpen(mode.route) }
    ) {
        // L'icône « fantôme » du fond : la même forme, très pâle, débordant
        // dans le coin. Elle donne un caractère illustré sans image.
        Icon(
            mode.icon, null,
            // 0,08 (0,14 jusqu'au 01/12/2026, comme iOS) : le filigrane accompagne, il ne dispute plus la place au texte.
            tint = mode.tint.copy(alpha = if (mode.enabled) 0.08f else 0.03f),
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .offset(x = 28.dp, y = 22.dp)
                .size(96.dp),
        )

        // La petite flèche ↗ du coin est partie le 01/12/2026 (comme iOS) : elle évoquait un lien qui SORT de l'app.

        Column(Modifier.fillMaxSize().padding(16.dp)) {
            IconBadge(mode.icon, mode.tint, enabled = mode.enabled)
            Spacer(Modifier.weight(1f))
            Text(
                stringResource(mode.shortTitle),
                fontSize = 16.sp, fontWeight = FontWeight.SemiBold,
                color = if (mode.enabled) Palette.textPrimary else Palette.textTertiary,
                maxLines = if (low) 1 else 2, overflow = TextOverflow.Ellipsis,
            )
            // La nouvelle de la tuile (HomeLiveInfo), en texte plus clair que l'accroche — pas dans la teinte du mode :
            // « Défaite contre Maia » en vert se lisait comme une réussite.
            Text(
                liveSubtitle ?: stringResource(if (mode.enabled) mode.shortSubtitle else R.string.soon_label),
                fontSize = 12.sp,
                color = if (liveSubtitle != null) Palette.textPrimary.copy(alpha = 0.88f) else Palette.textSecondary,
                modifier = Modifier.padding(top = 2.dp),
                maxLines = if (low) 1 else 2, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}
