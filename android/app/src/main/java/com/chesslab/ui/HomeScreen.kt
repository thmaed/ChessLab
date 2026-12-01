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
import androidx.compose.material.icons.filled.EmojiEvents
import androidx.compose.material.icons.filled.Extension
import androidx.compose.material.icons.filled.Replay
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.NorthEast
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Science
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.ShowChart
import androidx.compose.material.icons.filled.TrendingUp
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

private val modes = listOf(
    Mode(Route.NewGame(), "play", R.string.route_play, R.string.home_play_short,
        R.string.home_play_long, R.string.home_play_sub, Icons.Default.Memory, Palette.accent,
        spot = DiscoverySpot.playTile),
    Mode(Route.TwoPlayerSetup(), "two", R.string.route_two_players, R.string.home_two_short,
        R.string.home_two_long, R.string.home_two_sub, Icons.Default.People, Palette.info),
    Mode(Route.PuzzleQueue, "puzzles", R.string.route_puzzles, R.string.route_puzzles,
        R.string.home_puzzles_long, R.string.home_puzzles_sub, Icons.Default.Extension, Palette.violet,
        spot = DiscoverySpot.puzzlesTile),
    Mode(Route.Openings, "openings", R.string.route_openings, R.string.route_openings,
        R.string.home_openings_long, R.string.home_openings_sub, Icons.Default.MenuBook, Palette.warning),
    Mode(Route.Endgames, "endgames", R.string.route_endgames, R.string.route_endgames,
        R.string.home_endgames_long, R.string.home_endgames_sub, Icons.Default.EmojiEvents, Palette.gold),
    Mode(Route.Analysis, "analysis", R.string.route_analysis, R.string.route_analysis,
        R.string.home_analysis_long, R.string.home_analysis_sub, Icons.Default.ShowChart, Palette.teal),
    // « Plus » dans l'ordre d'iOS : 2 joueurs, Finales, Visualisation, Variantes, Laboratoire (18/11/2026 —
    // Laboratoire passait avant Variantes).
    Mode(Route.Visualization(), "visualization", R.string.route_visualization, R.string.route_visualization,
        R.string.route_visualization, R.string.route_visualization, Icons.Default.Visibility, Palette.teal),
    // « Coup de maître » (28/11/2026, renommé le 29/11) : après Visualisation, comme sur iOS. Pas de titre court.
    Mode(Route.GuessTheMove(), "guessTheMove", R.string.guess_title, R.string.guess_title,
        R.string.guess_title, R.string.guess_title, MasterstrokeIcon, Palette.gold,
        spot = DiscoverySpot.guessTile),
    Mode(Route.Variants, "variants", R.string.route_variants, R.string.route_variants,
        R.string.home_variants_long, R.string.home_variants_sub, Icons.Default.Casino, Palette.violet,
        spot = DiscoverySpot.variantsTile),
    Mode(Route.Laboratory(), "lab", R.string.route_lab, R.string.route_lab,
        R.string.home_lab_long, R.string.home_lab_sub, Icons.Default.Science, Palette.rose),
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
            Header(onOpen)

            // La plus RÉCENTE des parties interrompues, quel que soit son
            // mode : celle qu'on a quittée en dernier est celle qu'on veut
            // reprendre. Les proposer toutes ferait deux bandes concurrentes
            // pour un seul geste.
            autosaves.maxByOrNull { it.savedAt }?.let { save ->
                Banner(
                    Icons.Default.PlayArrow,
                    stringResource(R.string.home_resume_title),
                    // Où en est la partie, comme iOS — pas le nom de
                    // l'adversaire, qu'on retrouve en l'ouvrant.
                    pluralStringResource(
                        R.plurals.home_resume_moves,
                        save.moveList.size,
                        save.moveList.size,
                    ),
                    Palette.accent, "reprendre",
                ) {
                    onOpen(
                        if (save.mode == "twoPlayer") Route.TwoPlayer(resume = true)
                        else Route.PlayVsEngine(resume = true)
                    )
                }
            }
            // C7 / A5 (2.0) : la séance du jour en tête de l'accueil. « 1 position de votre répertoire à revoir »
            // n'est plus une carte de plus : une ligne DANS la séance (21/11/2026, comme iOS — l'accueil empilait
            // quatre cartes). La position est déjà dans les révisions de la séance ; l'ouvrir acquitte l'invitation.
            com.chesslab.dailysession.DailySessionCard(
                Modifier.discoveryAnchor(DiscoverySpot.dailySession),
                repertoireExits = com.chesslab.analysis.AnalysisFollowUpService.repertoireExitCount,
            ) {
                com.chesslab.analysis.AnalysisFollowUpService.acknowledgeRepertoireExits(context)
                onOpen(Route.DailySession)
            }
            // A2 (2.0) : « 2 nouveaux puzzles de votre dernière partie ». Un tap
            // ouvre les puzzles et efface la pastille.
            val newPuzzles = com.chesslab.analysis.AnalysisFollowUpService.newPuzzleCount
            if (newPuzzles > 0) {
                Banner(
                    Icons.Default.Extension,
                    pluralStringResource(R.plurals.home_new_puzzles, newPuzzles, newPuzzles),
                    "", Palette.violet, "nouveaux-puzzles",
                ) {
                    com.chesslab.analysis.AnalysisFollowUpService.acknowledgeNewPuzzles(context)
                    onOpen(Route.PuzzleQueue)
                }
            }
            SectionHeader(stringResource(R.string.home_modes), Modifier.padding(top = 8.dp))
            // L'accueil en DEUX ÉTAGES (2.3, comme iOS) : quatre grandes tuiles — jouer, puzzles, ouvertures,
            // analyser — puis « Plus », des tuiles basses pour le reste. Deux colonnes partout : quatre tuiles
            // sur trois colonnes se rangeaient en 3 + 1.
            val (primary, secondary) = modes.partition { it.tag in PRIMARY_MODE_TAGS }
            primary.chunked(perRow).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    row.forEach { mode -> Box(Modifier.weight(1f)) { ModeCard(mode, onOpen, low = wideLow) } }
                }
            }
            SectionHeader(stringResource(R.string.home_more), Modifier.padding(top = 6.dp))
            // Cinq tuiles depuis Visualisation (18/11/2026, comme iOS) : trois colonnes (une rangée de trois, une de
            // deux) plutôt qu'une tuile seule sur sa ligne ; sur téléphone, icône au-dessus du nom pour tenir dans un
            // tiers. Fenêtre large et basse : les cinq sur une rangée.
            val morePerRow = if (wideLow) 5 else 3
            val stacked = !wideLow && largeur < 600.dp
            secondary.chunked(morePerRow).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(14.dp)) {
                    row.forEach { mode -> Box(Modifier.weight(1f)) { CompactModeCard(mode, onOpen, stacked) } }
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
private fun Header(onOpen: (Route) -> Unit) {
    Column {
        // Les trois boutons ronds, en haut à droite : une couleur par
        // fonction — vert pour l'aide, bleu pour la progression comme ses
        // courbes, doré pour les réglages.
        Row(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.End,
        ) {
            CircleIconButton(Icons.AutoMirrored.Filled.HelpOutline,
                stringResource(R.string.route_help), Palette.accent, "aide",
                modifier = Modifier.discoveryAnchor(DiscoverySpot.helpButton)) { onOpen(Route.Help) }
            Spacer(Modifier.width(8.dp))
            CircleIconButton(Icons.Default.TrendingUp,
                stringResource(R.string.route_progress), Palette.info, "progression") { onOpen(Route.Progression) }
            Spacer(Modifier.width(8.dp))
            CircleIconButton(Icons.Default.Settings,
                stringResource(R.string.route_settings), Palette.gold, "reglages") { onOpen(Route.Settings) }
        }

        Spacer(Modifier.height(14.dp))
        Row(verticalAlignment = Alignment.CenterVertically) {
            // L'illustration porte DÉJÀ son cadre et son fond : elle remplace
            // la pastille au lieu d'être posée dessus.
            Image(
                painterResource(R.drawable.app_logo), null,
                modifier = Modifier
                    .size(56.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .border(1.dp, Color.White.copy(alpha = 0.12f), RoundedCornerShape(16.dp)),
            )
            Spacer(Modifier.width(14.dp))
            Column {
                Text(
                    buildAnnotatedString {
                        withStyle(SpanStyle(color = Palette.textPrimary)) { append("Chess") }
                        withStyle(SpanStyle(brush = accentGradient)) { append("Lab") }
                    },
                    fontSize = 32.sp, fontWeight = FontWeight.Bold, letterSpacing = 0.2.sp,
                )
                Text(
                    stringResource(R.string.home_tagline),
                    fontSize = 14.sp, color = Palette.textSecondary,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}

/** Une bande d'appel pleine largeur : reprendre, réviser. */
@Composable
private fun Banner(
    icon: ImageVector, title: String, subtitle: String,
    tint: Color, tag: String, onClick: () -> Unit,
) {
    Row(
        Modifier
            .fillMaxWidth()
            .testTag(tag)
            .clip(ControlShape)
            .background(tint.copy(alpha = 0.12f))
            .tintedCardBorder(tint, shape = ControlShape)
            .clickable(onClick = onClick)
            .padding(14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, null, tint = tint, modifier = Modifier.size(22.dp * iconScale(icon)))
        Spacer(Modifier.width(10.dp))
        Column(Modifier.weight(1f)) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tint)
            if (subtitle.isNotEmpty()) Text(subtitle, fontSize = 11.sp, color = Palette.textSecondary)
        }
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
private fun CompactModeCard(mode: Mode, onOpen: (Route) -> Unit, stacked: Boolean = false) {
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
private fun ModeCard(mode: Mode, onOpen: (Route) -> Unit, low: Boolean = false) {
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
            tint = mode.tint.copy(alpha = if (mode.enabled) 0.14f else 0.03f),
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .offset(x = 28.dp, y = 22.dp)
                .size(96.dp),
        )

        // La flèche de lancement : dit « ceci ouvre un espace » d'un coup d'œil.
        if (mode.enabled) {
            Icon(
                Icons.Default.NorthEast, null,
                tint = mode.tint.copy(alpha = 0.6f),
                modifier = Modifier.align(Alignment.TopEnd).padding(13.dp).size(14.dp),
            )
        }

        Column(Modifier.fillMaxSize().padding(16.dp)) {
            IconBadge(mode.icon, mode.tint, enabled = mode.enabled)
            Spacer(Modifier.weight(1f))
            Text(
                stringResource(mode.shortTitle),
                fontSize = 16.sp, fontWeight = FontWeight.SemiBold,
                color = if (mode.enabled) Palette.textPrimary else Palette.textTertiary,
                maxLines = if (low) 1 else 2, overflow = TextOverflow.Ellipsis,
            )
            Text(
                stringResource(if (mode.enabled) mode.shortSubtitle else R.string.soon_label),
                fontSize = 12.sp, color = Palette.textSecondary,
                modifier = Modifier.padding(top = 2.dp),
                maxLines = if (low) 1 else 2, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}
