package com.chesslab.ui

import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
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
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material3.Icon
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.animation.core.animateFloat
import kotlinx.coroutines.launch
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.draw.drawBehind
import androidx.compose.animation.togetherWith
import androidx.compose.material.icons.filled.Download
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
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
    /** Le petit film de la grande tuile (01/12/2026) ; `null` pour les petites. */
    val film: ModeFilmKind? = null,
    /**
     * Un second visage (icône, nom) qui alterne avec le premier toutes les ~2,8 s (02/12/2026) : « Analyser » puis
     * « Importer ». Sans mouvement réduit seulement ; le nom d'accessibilité reste celui du premier visage.
     */
    val alternate: Pair<ImageVector, Int>? = null,
)

// Les TEINTES (01/12/2026, comme iOS) : deux tuiles qui se touchent — côte à côte ou l'une au-dessus de l'autre,
// d'un étage à l'autre compris — n'ont jamais des teintes voisines. Coup de maître garde l'or de tout son module ;
// Finales prend le rose de l'étape « Une finale » de la séance. Chaque teinte revient au plus deux fois, loin de son
// double.
private val modes = listOf(
    // Les quatre grandes tuiles : jouer, puzzles, ouvertures, Coup de maître (à la place d'Analyser depuis le 01/12/2026, comme
    // iOS : la nouveauté de la 2.5 ; l'analyse s'ouvre depuis la fin de partie et « Parties récentes », et passe en tête de « Plus »).
    Mode(Route.NewGame(), "play", R.string.route_play, R.string.home_play_short,
        R.string.home_play_long, R.string.home_play_sub, Icons.Default.Memory, Palette.accent,
        spot = DiscoverySpot.playTile, film = ModeFilmKind.Play),
    Mode(Route.PuzzleQueue, "puzzles", R.string.route_puzzles, R.string.route_puzzles,
        R.string.home_puzzles_long, R.string.home_puzzles_sub, Icons.Default.Extension, Palette.violet,
        spot = DiscoverySpot.puzzlesTile, film = ModeFilmKind.Puzzles),
    Mode(Route.Openings, "openings", R.string.route_openings, R.string.route_openings,
        R.string.home_openings_long, R.string.home_openings_sub, Icons.Default.MenuBook, Palette.info,
        film = ModeFilmKind.Openings),
    Mode(Route.GuessTheMove(), "guessTheMove", R.string.guess_title, R.string.guess_title,
        R.string.home_guess_tagline, R.string.home_guess_tagline, MasterstrokeIcon, Palette.gold,
        spot = DiscoverySpot.guessTile, film = ModeFilmKind.Masterstroke),
    // « Plus » dans l'ordre d'iOS : une rangée par usage — analyser et s'entraîner (Analyser en tête : on le cherche ici ;
    // Finales ; Visualisation), puis jouer autrement (2 joueurs ; Variantes ; Laboratoire, l'outil d'expert, en dernier).
    Mode(Route.Analysis, "analysis", R.string.route_analysis, R.string.route_analysis,
        R.string.home_analysis_long, R.string.home_analysis_sub, Icons.Default.ShowChart, Palette.warning,
        alternate = Icons.Default.Download to R.string.import_confirm),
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
        // Les tailles des tuiles suivent la PLACE de la zone d'accueil, pas l'appareil : iPhone, écran extérieur d'un
        // pliant, tablette reçoivent la même règle. Pendant de `HomeTileMetrics` (iOS, 01/12/2026).
        val metrics = HomeTileMetrics.make(maxWidth.value, maxHeight.value)
        val short = maxHeight.value <= HomeTileMetrics.SHORT_HEIGHT
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .testTag("accueil"),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
        Column(
            Modifier
                .widthIn(max = Metrics.readableWidth)
                .padding(start = 20.dp, end = 20.dp, top = if (short) 6.dp else 10.dp, bottom = 20.dp),
            verticalArrangement = Arrangement.spacedBy(if (short) 10.dp else 14.dp),
        ) {
            Header(onOpen, liveInfo, compact = short)

            // « Aujourd'hui » (01/12/2026, comme iOS) : la partie à reprendre et la séance du jour dans UNE carte, sans
            // étiquette de section — la carte se nomme elle-même. Les puzzles nouveaux ont migré sur la tuile Puzzles.
            TodayCard(autosaves.maxByOrNull { it.savedAt }, onOpen)
            SectionHeader(stringResource(R.string.home_modes), Modifier.padding(top = if (short) 0.dp else 4.dp))
            // L'accueil en DEUX ÉTAGES (2.3, comme iOS) : quatre grandes tuiles — jouer, puzzles, ouvertures,
            // analyser — puis « Plus », des tuiles basses pour le reste. Deux colonnes partout.
            val (primary, secondary) = modes.partition { it.tag in PRIMARY_MODE_TAGS }
            val context = LocalContext.current
            primary.chunked(2).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                    row.forEach { mode ->
                        Box(Modifier.weight(1f)) {
                            ModeCard(
                                mode,
                                { route ->
                                    // Les puzzles nouveaux de la dernière partie s'annoncent sur la tuile ; l'ouvrir les acquitte.
                                    if (mode.tag == "puzzles") com.chesslab.analysis.AnalysisFollowUpService.acknowledgeNewPuzzles(context)
                                    onOpen(route)
                                },
                                metrics, liveSubtitle(mode.tag, liveInfo),
                            )
                        }
                    }
                }
            }
            SectionHeader(stringResource(R.string.home_more), Modifier.padding(top = 2.dp))
            // Six tuiles, icône au-dessus du nom : trois colonnes, ou les six sur UNE rangée quand la zone d'accueil a
            // 560 dp ou plus ([HomeTileMetrics]).
            secondary.chunked(metrics.plusColumns).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(if (short) 9.dp else 12.dp)) {
                    row.forEach { mode ->
                        Box(Modifier.weight(1f)) { CompactModeCard(mode, onOpen, metrics.miniHeight) }
                    }
                    repeat(metrics.plusColumns - row.size) { Spacer(Modifier.weight(1f)) }
                }
            }
            if (recent.isNotEmpty()) RecentGames(recent, onOpen)
            Spacer(Modifier.height(8.dp))
        }
        }
    }
}

@Composable
private fun Header(onOpen: (Route) -> Unit, info: HomeLiveInfo, compact: Boolean = false) {
    // UNE rangée (01/12/2026, comme iOS) : le logo, le nom et la ligne de série à gauche, les trois boutons ronds
    // neutres dans une capsule à droite — ils occupaient une rangée à eux, au-dessus.
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        // L'illustration porte DÉJÀ son cadre et son fond : elle remplace la pastille au lieu d'être posée dessus.
        Image(
            painterResource(R.drawable.app_logo), null,
            modifier = Modifier
                .size(if (compact) 34.dp else 38.dp)
                .clip(RoundedCornerShape(12.dp))
                .border(1.dp, Color.White.copy(alpha = 0.12f), RoundedCornerShape(12.dp)),
        )
        Spacer(Modifier.width(11.dp))
        Column(Modifier.weight(1f)) {
            Text(
                buildAnnotatedString {
                    withStyle(SpanStyle(color = Palette.textPrimary)) { append("Chess") }
                    withStyle(SpanStyle(brush = accentGradient)) { append("Lab") }
                },
                fontWeight = FontWeight.Bold, letterSpacing = 0.2.sp,
                maxLines = 1,
                // Les trois boutons de 48 dp ont pris 44 dp à ce bloc (30/12/2026) : sur un écran étroit ou à grande
                // taille de police, le nom se réduit (jusqu'à 0,75, comme iOS) plutôt que d'être rogné.
                autoSize = (if (compact) 21 else 23).let {
                    TextAutoSize.StepBased(minFontSize = (it * 0.75f).sp, maxFontSize = it.sp, stepSize = 0.5.sp)
                },
            )
            HeaderSubline(info)
        }
        Spacer(Modifier.width(8.dp))
        // Chaque bouton occupe 48 × 48 dp, la zone de toucher que Material recommande : un rond de 42 dans une case
        // de 48, les cases jointives, la capsule épousant ces cases (30/12/2026, retour de NauKlau : à 30 dp espacés
        // de 2, on visait à côté). iOS fait de même à 44 points, la mesure d'Apple.
        Row(
            Modifier
                .clip(CircleShape)
                .background(Color.White.copy(alpha = 0.07f))
                .border(1.dp, Palette.stroke, CircleShape),
        ) {
            CircleIconButton(Icons.AutoMirrored.Filled.HelpOutline,
                stringResource(R.string.route_help), null, "aide",
                modifier = Modifier.discoveryAnchor(DiscoverySpot.helpButton), size = 42.dp, hitSize = 48.dp) { onOpen(Route.Help) }
            // Le graphique en BARRES d'iOS (`chart.bar.xaxis`), et non une courbe : la tuile « Analyser », juste dessous,
            // porte déjà une courbe — deux glyphes jumeaux pour deux fonctions (31/12/2026).
            CircleIconButton(Icons.Default.BarChart,
                stringResource(R.string.route_progress), null, "progression", size = 42.dp, hitSize = 48.dp) { onOpen(Route.Progression) }
            CircleIconButton(Icons.Default.Settings,
                stringResource(R.string.route_settings), null, "reglages", size = 42.dp, hitSize = 48.dp) { onOpen(Route.Settings) }
        }
    }
}

/** Sous le nom : « 🔥 12 jours de suite » ; rien encore (premier lancement) : le slogan. Comme iOS (la cote n'est plus ici, 02/12/2026). */
@Composable
private fun HeaderSubline(info: HomeLiveInfo) {
    if (info.streak > 0) {
        Row(Modifier.testTag("entete-stats"), verticalAlignment = Alignment.CenterVertically) {
            if (info.streak > 0) {
                // La médaille gagnée remplace la flamme, dans sa couleur (comme l'écran de la séance).
                val medal = com.chesslab.dailysession.StreakMedal.earned(info.streak)
                if (medal == null) Icon(Icons.Default.LocalFireDepartment, null, tint = Palette.warning, modifier = Modifier.size(15.dp))
                else com.chesslab.dailysession.MedalBadge(medal, size = 15.dp)
                Spacer(Modifier.width(4.dp))
                Text(
                    pluralStringResource(R.plurals.daily_streak_days, info.streak, info.streak),
                    fontSize = 14.sp, color = Palette.textSecondary, maxLines = 1,
                )
            }
        }
    } else {
        // Deux lignes permises au slogan seul (30/12/2026, comme iOS) : depuis que les trois boutons de l'en-tête
        // font 48 dp, il ne tient plus sur une ligne — « Jouez, analysez, prog… » sur le Galaxy.
        Text(
            stringResource(R.string.home_tagline),
            fontSize = 14.sp, color = Palette.textSecondary,
            maxLines = 2, overflow = TextOverflow.Ellipsis,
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
    }
}

/** Le bandeau d'accent « Reprendre la partie », en tête de la carte « Aujourd'hui » — d'UNE ligne, comme iOS. */
@Composable
private fun ResumeBand(subtitle: String, onClick: () -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .testTag("reprendre")
            .background(accentGradient)
            .clickable(onClick = onClick)
            .padding(horizontal = 12.dp, vertical = 5.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            Modifier.size(26.dp).clip(RoundedCornerShape(50)).background(Palette.background.copy(alpha = 0.20f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(Icons.Default.PlayArrow, null, tint = Palette.background, modifier = Modifier.size(15.dp))
        }
        Spacer(Modifier.width(10.dp))
        Text(
            buildAnnotatedString {
                withStyle(SpanStyle(fontWeight = FontWeight.Bold, fontSize = 14.5.sp)) { append(stringResource(R.string.home_resume_short)) }
                withStyle(SpanStyle(fontSize = 12.5.sp, color = Palette.background.copy(alpha = 0.72f))) { append("  $subtitle") }
            },
            color = Palette.background, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f),
        )
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.background.copy(alpha = 0.85f), modifier = Modifier.size(18.dp))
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
    // Les nouveaux puzzles de la dernière partie (ils avaient une ligne à eux dans la carte « Aujourd'hui »), puis ceux à
    // retenter ; la cote est dans l'en-tête. Rien à dire : l'accroche fixe. Pendant de `puzzlesSubtitle` (iOS).
    "puzzles" -> {
        val fresh = com.chesslab.analysis.AnalysisFollowUpService.newPuzzleCount
        listOfNotNull(
            fresh.takeIf { it > 0 }?.let { pluralStringResource(R.plurals.home_live_new, it, it) },
            info.missedPuzzles.takeIf { it > 0 }?.let { stringResource(R.string.home_live_retry, it) },
        ).takeIf { it.isNotEmpty() }?.joinToString(" · ")
    }
    "openings" -> info.openingsDue.takeIf { it > 0 }?.let { stringResource(R.string.home_live_openings_due, it) }
    // « 2 parties en cours », ou « Nouveau · Devinez le coup » tant que le mode n'a jamais été ouvert. Pendant de `guessSubtitle` (iOS).
    "guessTheMove" -> when {
        info.guessInProgress > 0 -> pluralStringResource(R.plurals.home_guess_in_progress, info.guessInProgress, info.guessInProgress)
        info.guessIsNew -> stringResource(R.string.home_badge_new) + " · " + stringResource(R.string.home_guess_tagline)
        else -> null
    }
    else -> null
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
                    .clickable { onOpen(Route.AnalysisLibrary) }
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
        Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = Palette.textTertiary, modifier = Modifier.size(16.dp))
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
private val PRIMARY_MODE_TAGS = setOf("play", "puzzles", "openings", "guessTheMove")

/** Tuile de l'étage « Plus » : icône au-dessus du nom. Pendant de `CompactModeCard` (iOS). */
@Composable
private fun CompactModeCard(mode: Mode, onOpen: (Route) -> Unit, height: Float = 82f) {
    CompactModeCardBody(mode, onOpen, height)
}

@Composable
private fun CompactModeCardBody(mode: Mode, onOpen: (Route) -> Unit, height: Float) {
    val tight = height <= 72f
    // Le second visage (02/12/2026) : « Analyser » puis « Importer », l'icône qui change avec le nom. La carte se RETOURNE à chaque
    // cycle, un reflet la traverse, l'icône saute, et la face flotte doucement entre deux retournements.
    val reduceMotion = rememberReduceMotion()
    val floats = mode.alternate != null && !reduceMotion
    var showAlternate by remember { mutableStateOf(false) }
    val angle = remember { androidx.compose.animation.core.Animatable(0f) }
    val shine = remember { androidx.compose.animation.core.Animatable(-1f) }
    val hop = remember { androidx.compose.animation.core.Animatable(0f) }
    val bob by androidx.compose.animation.core.rememberInfiniteTransition(label = "flottement").animateFloat(
        -2f, 2f,
        androidx.compose.animation.core.infiniteRepeatable(androidx.compose.animation.core.tween(1600), androidx.compose.animation.core.RepeatMode.Reverse),
        label = "bob",
    )
    LaunchedEffect(floats) {
        if (!floats) { showAlternate = false; angle.snapTo(0f); return@LaunchedEffect }
        while (true) {
            kotlinx.coroutines.delay(2_600)
            // Un quart de tour, on change de visage à plat, puis un ressort le remet de face.
            angle.animateTo(90f, androidx.compose.animation.core.tween(200, easing = androidx.compose.animation.core.FastOutLinearInEasing))
            showAlternate = !showAlternate
            angle.snapTo(-90f)
            launch { shine.snapTo(-0.6f); shine.animateTo(1.6f, androidx.compose.animation.core.tween(1000, easing = androidx.compose.animation.core.FastOutSlowInEasing)) }
            launch { hop.snapTo(0f); hop.animateTo(1f, androidx.compose.animation.core.tween(520)) }
            angle.animateTo(0f, androidx.compose.animation.core.spring(0.6f, 220f))
        }
    }
    val name = stringResource(mode.shortTitle)
    val density = androidx.compose.ui.platform.LocalDensity.current.density
    Box(
        Modifier
            .testTag("mode-${mode.tag}")
            .then(if (mode.spot != null) Modifier.discoveryAnchor(mode.spot) else Modifier)
            .fillMaxWidth()
            .height(height.dp)
            .clip(CardShape)
            .background(cardGradient)
            .background(Brush.verticalGradient(listOf(mode.tint.copy(alpha = 0.24f), mode.tint.copy(alpha = 0.04f))))
            .drawBehind {
                // Le reflet : une bande claire qui traverse la tuile après chaque retournement.
                if (floats) drawRect(Brush.linearGradient(
                    listOf(Color.Transparent, Color.White.copy(alpha = 0.20f), Color.Transparent),
                    start = Offset(size.width * (shine.value - 0.3f), 0f), end = Offset(size.width * (shine.value + 0.3f), size.height),
                ))
            }
            .tintedCardBorder(mode.tint, mode.enabled)
            .clickable(enabled = mode.enabled) { onOpen(mode.route) }
            .semantics(mergeDescendants = true) { contentDescription = name }
            .padding(horizontal = 6.dp),
        contentAlignment = Alignment.Center,
    ) {
        val face = mode.alternate?.takeIf { showAlternate }
        Column(
            Modifier.graphicsLayer {
                rotationY = angle.value
                cameraDistance = 12f * density
                translationY = if (floats) bob * density else 0f
            },
            horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center,
        ) {
            Box(Modifier.graphicsLayer { translationY = -kotlin.math.sin(Math.PI * hop.value).toFloat() * 7f * density }) {
                // L'icône grandit un peu (03/12/2026) et porte un léger halo de sa teinte : 38 dp ; zone courte (écran extérieur d'un
                // pliant) : 32 dp, halo plus serré. Pendant de `CompactModeCard` (iOS).
                Box(if (!mode.enabled) Modifier else Modifier.shadow(if (tight) 6.dp else 8.dp, RoundedCornerShape(11.dp), ambientColor = mode.tint.copy(alpha = 0.35f), spotColor = mode.tint.copy(alpha = 0.35f))) {
                    IconBadge(face?.first ?: mode.icon, mode.tint, size = if (tight) 32.dp else 38.dp, enabled = mode.enabled)
                }
            }
            Spacer(Modifier.height(if (tight) 3.dp else 8.dp))
            // Un nom plus long rapetisse jusqu'à 70 % plutôt que d'être coupé — `minimumScaleFactor(0.7)` d'iOS
            // (29/11/2026 : « Coup de maître », « Mossa da maestro »).
            androidx.compose.foundation.text.BasicText(
                stringResource(face?.second ?: mode.shortTitle),
                style = androidx.compose.ui.text.TextStyle(fontWeight = FontWeight.SemiBold, color = Palette.textPrimary),
                maxLines = 1,
                autoSize = androidx.compose.foundation.text.TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = 13.sp),
            )
        }
    }
}

/**
 * Une grande tuile : l'icône en haut à gauche, le petit film du mode en haut à droite, le titre et la nouvelle en bas.
 * Pendant de `ModeCard` avec film (iOS, 01/12/2026) ; hauteur et film donnés par la place ([HomeTileMetrics]).
 */
@Composable
private fun ModeCard(mode: Mode, onOpen: (Route) -> Unit, metrics: HomeTileMetrics, liveSubtitle: String? = null) {
    val height = metrics.tileHeight
    val big = height >= 172f
    val short = height <= 124f
    Box(
        Modifier
            .testTag("mode-${mode.tag}")
            .then(if (mode.spot != null) Modifier.discoveryAnchor(mode.spot) else Modifier)
            .height(height.dp)
            .clip(CardShape)
            .background(cardGradient)
            // Voile de la TEINTE du mode sur toute la carte (C1, 24/10/2026), comme l'accueil iOS : plus dense en haut
            // à gauche, il s'efface vers le coin opposé ; le texte reste lisible.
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
        mode.film?.let { film ->
            ModeFilm(
                film, mode.tint,
                Modifier.align(Alignment.TopEnd).padding(top = if (short) 4.dp else 8.dp, end = 4.dp).width(metrics.filmWidth.dp),
            )
        }
        Column(Modifier.fillMaxSize().padding(if (short) 11.dp else if (big) 16.dp else 13.dp)) {
            IconBadge(mode.icon, mode.tint, size = if (short) 36.dp else if (big) 44.dp else 40.dp, enabled = mode.enabled)
            Spacer(Modifier.weight(1f))
            Text(
                stringResource(mode.shortTitle),
                fontSize = if (big) 19.sp else 17.sp, fontWeight = FontWeight.Bold,
                color = if (mode.enabled) Palette.textPrimary else Palette.textTertiary,
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            // La nouvelle de la tuile (HomeLiveInfo), en texte plus clair que l'accroche — pas dans la teinte du mode :
            // « Défaite contre Maia » en vert se lisait comme une réussite.
            Text(
                liveSubtitle ?: stringResource(if (mode.enabled) mode.shortSubtitle else R.string.soon_label),
                fontSize = if (big) 13.5.sp else 12.5.sp,
                color = if (liveSubtitle != null) Palette.textPrimary.copy(alpha = 0.88f) else Palette.textSecondary,
                modifier = Modifier.padding(top = 2.dp),
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}
