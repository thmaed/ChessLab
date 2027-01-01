package com.chesslab

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.nestedscroll.nestedScroll
import com.chesslab.ui.LargeTitleBar
import com.chesslab.ui.LargeTitleHeight
import com.chesslab.ui.TitleCollapse
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.chesslab.analysis.AnalysisEntryScreen
import com.chesslab.analysis.AnalysisScreen
import com.chesslab.lab.LabScreen
import com.chesslab.nav.Route
import com.chesslab.play.NewGameSetupRoute
import com.chesslab.play.PlayScreen
import com.chesslab.courses.CourseListScreen
import com.chesslab.courses.CourseRepository
import com.chesslab.courses.CourseScreen
import com.chesslab.training.TrainMode
import com.chesslab.training.TrainScreen
import com.chesslab.editor.PositionEditorScreen
import com.chesslab.help.HelpScreen
import com.chesslab.progression.ProgressionScreen
import com.chesslab.puzzles.PuzzleScreen
import com.chesslab.scanner.ScannerScreen
import com.chesslab.settings.SettingsScreen
import com.chesslab.twoplayer.TwoPlayerScreen
import com.chesslab.ui.HomeScreen
import com.chesslab.variants.VariantCatalog
import com.chesslab.variants.VariantListScreen
import com.chesslab.variants.VariantPlayScreen
import com.chesslab.ui.AppBackground
import com.chesslab.ui.LocalTopBarSlot
import com.chesslab.ui.Palette
import com.chesslab.ui.TopBarSlot
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.platform.LocalContext
import com.chesslab.R
import androidx.compose.ui.res.stringResource
import androidx.compose.runtime.LaunchedEffect
import com.chesslab.discovery.DiscoveryAnchors
import com.chesslab.discovery.DiscoveryDestination
import com.chesslab.discovery.DiscoveryTourController
import com.chesslab.discovery.DiscoveryTourMemory
import com.chesslab.discovery.DiscoveryTourOverlay
import com.chesslab.discovery.LocalDiscoveryAnchors
import com.chesslab.discovery.LocalDiscoveryTour
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first

class MainActivity : ComponentActivity() {
    /** Le choix de langue s'applique avant toute résolution de ressource. */
    override fun attachBaseContext(newBase: android.content.Context) {
        super.attachBaseContext(com.chesslab.settings.AppLanguage.wrap(newBase))
    }

    /** Une image partagée PENDANT que l'app tourne (voir [onNewIntent]), en attente d'être ouverte. */
    private var incomingImage by mutableStateOf<android.net.Uri?>(null)

    /** Une partie (PGN) reçue par « Partager » ou ouverte depuis un fichier, en attente d'être analysée (01/12/2026). */
    private var incomingPgn by mutableStateOf<com.chesslab.analysis.SharedPgn?>(null)

    /**
     * « Partager › ChessLab » alors que l'app est déjà ouverte : `singleTask` fait arriver l'image ICI,
     * dans l'activité existante, au lieu d'en créer une seconde — avec ses propres moteurs, alors que
     * l'app n'en tient qu'un à la fois (revue du 08/11/2026).
     */
    public override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        com.chesslab.scanner.SharedImage.from(intent)?.let { incomingImage = it }
        com.chesslab.analysis.SharedPgn.from(intent)?.let { incomingPgn = it }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        // La notation « Automatique » suit la langue affichée — y compris juste après l'avoir changée (recréation).
        com.chesslab.settings.SettingsStore.followLanguage(resources.configuration.locales[0].language)
        // Une image envoyée par « Partager » : l'app s'ouvre directement sur le scanner.
        val sharedImage = com.chesslab.scanner.SharedImage.from(intent)
        // …ou une partie : l'analyse s'ouvre dessus (App s'en charge dès la composition).
        if (savedInstanceState == null) incomingPgn = com.chesslab.analysis.SharedPgn.from(intent)
        setContent {
            MaterialTheme(
                colorScheme = darkColorScheme(
                    background = Palette.background,
                    surface = Palette.surface,
                    primary = Palette.accent,
                ),
                typography = com.chesslab.ui.ChessLabTypography,
            ) {
                // Le fond signature remplace la surface unie : c'est lui qui
                // donne à l'app son atmosphère, sur Android comme sur iOS.
                AppBackground { App(sharedImage, incomingImage, incomingPgn, { incomingPgn = null }) { incomingImage = null } }
            }
        }
    }
}

/**
 * La navigation de l'app : une pile explicite plutôt qu'une bibliothèque.
 * Le comportement du bouton « retour » se lit d'un coup d'œil, et rien
 * n'est empilé en double.
 */
@Composable
private fun App(
    sharedImage: android.net.Uri? = null,
    incomingImage: android.net.Uri? = null,
    incomingPgn: com.chesslab.analysis.SharedPgn? = null,
    onPgnConsumed: () -> Unit = {},
    onIncomingConsumed: () -> Unit = {},
) {
    // Accueil dessous : « retour » depuis le scanner y ramène, comme partout.
    val stack = remember {
        mutableStateListOf<Route>(Route.Home).also {
            if (sharedImage != null) it.add(Route.Scanner(sharedImage = sharedImage))
        }
    }
    // Une image partagée pendant que l'app tourne : le scanner s'ouvre par-dessus l'écran courant.
    androidx.compose.runtime.LaunchedEffect(incomingImage) {
        incomingImage?.let {
            stack.add(Route.Scanner(sharedImage = it))
            onIncomingConsumed()
        }
    }
    val current = stack.last()
    val context = LocalContext.current
    // Une partie reçue (01/12/2026) : rangée dans la bibliothèque, puis l'analyse s'ouvre dessus — ou la bibliothèque,
    // si c'est un fichier de plusieurs parties. Comme iOS (`openSharedPGNIfAny`).
    androidx.compose.runtime.LaunchedEffect(incomingPgn) {
        val shared = incomingPgn ?: return@LaunchedEffect
        onPgnConsumed()
        val text = shared.read(context)
        val games = text?.let { com.chesslab.analysis.SharedPgn.games(it) }.orEmpty()
        if (text == null || games.isEmpty()) {
            android.widget.Toast.makeText(context, context.getString(R.string.shared_pgn_unreadable), android.widget.Toast.LENGTH_LONG).show()
            return@LaunchedEffect
        }
        com.chesslab.analysis.SharedPgn.store(context, text)
        stack.add(if (games.size > 1) Route.AnalysisLibrary else Route.AnalysisBoard(pgn = games.first()))
    }
    // Les écrans sont composés SOUS la barre : ils y déposent leurs boutons
    // par ce relais plutôt que de la reconstruire chacun pour soi.
    val topBar = remember { TopBarSlot() }

    BackHandler(enabled = stack.size > 1) { stack.removeAt(stack.lastIndex) }
    // La flèche de la barre passe par le MÊME circuit que le retour du téléphone : un écran qui pose son propre
    // `BackHandler` (Visualisation : d'une série, on revient à ses réglages — 18/11/2026) intercepte les deux.
    val dispatcher = androidx.activity.compose.LocalOnBackPressedDispatcherOwner.current?.onBackPressedDispatcher
    val barBack: () -> Unit = { dispatcher?.onBackPressed() ?: stack.removeAt(stack.lastIndex) }

    // La visite guidée. Une NOUVELLE installation la montre, une seconde
    // après l'accueil — jamais par-dessus une reprise proposée. L'empreinte
    // est `firstInstallTime`, pas un booléen : voir `DiscoveryTourMemory`.
    // Le crochet `discoveryStep` (extra d'intent, builds débogables
    // seulement) saute à une étape sans attendre : captures et outillage.
    val tour = remember {
        DiscoveryTourController(
            onSeen = { DiscoveryTourMemory.markSeen(context) },
            onWhatsNewSeen = { DiscoveryTourMemory.markWhatsNewSeen(context) },
        )
    }
    val anchors = remember { DiscoveryAnchors() }
    LaunchedEffect(Unit) {
        val debuggable = (context.applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0
        val requested = (context as? android.app.Activity)?.intent?.getIntExtra("discoveryStep", -1) ?: -1
        if (debuggable && (context as? android.app.Activity)?.intent?.getBooleanExtra("discoveryWhatsNew", false) == true) {
            tour.startWhatsNew()
            return@LaunchedEffect
        }
        if (debuggable && requested >= 0) {
            tour.start(requested)
            return@LaunchedEffect
        }
        // Une image partagée attend dans le scanner : ni visite ni reprise par-dessus.
        if (sharedImage != null) return@LaunchedEffect
        delay(1000)
        val resumable = com.chesslab.library.LibraryDatabase.get(context).autosaves().all().first()
        if (resumable.isEmpty() && !tour.isActive) {
            if (DiscoveryTourMemory.shouldOffer(context)) tour.start()
            // Une MISE À JOUR : le court parcours des nouveautés — réduit à ce que l'on n'a pas encore vu (2.9 seule après celui de la 2.8).
            else if (DiscoveryTourMemory.shouldOfferWhatsNew(context)) tour.startWhatsNew(DiscoveryTourMemory.lastWhatsNewSeen(context))
        }
    }
    // La visite PILOTE la navigation : chaque étape déclare son écran, et la
    // bascule qui se joue sous les yeux EST l'explication.
    LaunchedEffect(tour.isActive, tour.currentStepIndex) {
        val step = tour.currentStep ?: return@LaunchedEffect
        val wanted: List<Route> = when (step.destination) {
            DiscoveryDestination.home -> listOf(Route.Home)
            DiscoveryDestination.newGame -> listOf(Route.Home, Route.NewGame())
            DiscoveryDestination.analysisEntry -> listOf(Route.Home, Route.Analysis)
            DiscoveryDestination.openings -> listOf(Route.Home, Route.Openings)
        }
        if (stack.toList() != wanted) {
            stack.clear()
            stack.addAll(wanted)
        }
    }

    // `systemBarsPadding` et non `safeDrawingPadding` : ce dernier inclut le
    // CLAVIER, si bien que son ouverture redimensionnait tout l'arbre de
    // l'écran. Combiné à un changement d'écran dans la même image, Compose
    // remesurait un nœud déjà détaché et plantait. Les écrans qui saisissent
    // du texte gèrent l'encart du clavier eux-mêmes.
    Box(Modifier.fillMaxSize()) {
    CompositionLocalProvider(LocalDiscoveryAnchors provides anchors, LocalDiscoveryTour provides tour) {
    // Les écrans de menu portent un GRAND titre qui se réduit au défilement,
    // comme iOS : l'état repart de zéro à chaque écran, et le défilement de
    // l'écran le pilote par `nestedScroll`, sans que l'écran le sache.
    val largeTitleHeightPx = with(androidx.compose.ui.platform.LocalDensity.current) { LargeTitleHeight.toPx() }
    val collapse = remember(current) { TitleCollapse(if (current.hasLargeTitle) largeTitleHeightPx else 0f) }
    Column(
        Modifier.fillMaxSize().systemBarsPadding()
            .then(if (current.hasLargeTitle) Modifier.nestedScroll(collapse.connection) else Modifier)
    ) {
        if (current != Route.Home) {
            if (current.hasLargeTitle) {
                LargeTitleBar(
                    title = current.title(context),
                    collapse = collapse,
                    actions = topBar.content,
                    onBack = barBack,
                )
            } else {
                TopBar(
                    title = if (current.hasOwnTitle) "" else current.title(context),
                    actions = topBar.content,
                    onBack = barBack,
                )
            }
        }
        CompositionLocalProvider(LocalTopBarSlot provides topBar) {
        when (current) {
            Route.Home -> HomeScreen { stack.add(it) }
            is Route.NewGame -> NewGameSetupRoute(
                startFen = current.startFen,
                onOpenEditor = { stack.add(Route.PositionEditor(forSetup = true)) },
                onOpenScanner = { stack.add(Route.Scanner(forSetup = true)) },
                // La partie en cours, depuis l'écran de réglages : elle remplace les réglages dans la pile.
                onResume = { stack[stack.lastIndex] = Route.PlayVsEngine(resume = true) },
            ) { settings ->
                // On REMPLACE la configuration dans la pile : revenir depuis
                // la partie doit ramener à l'accueil, pas à l'écran qu'on
                // vient de valider.
                stack[stack.lastIndex] = Route.PlayVsEngine(settings)
            }
            is Route.PlayVsEngine -> PlayScreen(
                settings = current.settings, resume = current.resume,
                startFen = current.startFen,
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup(startFen = it)) },
                onAnalyze = { stack.add(Route.AnalysisBoard(fen = it)) },
                onAnalyzeGame = { stack.add(Route.AnalysisBoard(pgn = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
                onHome = { stack.removeRange(1, stack.size) },
            )
            is Route.TwoPlayerSetup -> com.chesslab.twoplayer.TwoPlayerSetupScreen(
                startFen = current.startFen,
                // La partie à deux en cours, depuis l'écran de réglages : elle remplace les réglages dans la pile.
                onResume = { stack[stack.lastIndex] = Route.TwoPlayer(resume = true) },
            ) { settings ->
                // On REMPLACE la configuration dans la pile : revenir depuis la
                // partie doit ramener à l'accueil, pas à l'écran qu'on valide.
                stack[stack.lastIndex] = Route.TwoPlayer(settings = settings)
            }
            is Route.TwoPlayer -> TwoPlayerScreen(
                settings = current.settings,
                resume = current.resume,
                startFen = current.startFen,
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onAnalyze = { stack.add(Route.AnalysisBoard(fen = it)) },
                onAnalyzeGame = { stack.add(Route.AnalysisBoard(pgn = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
                onHome = { stack.removeRange(1, stack.size) },
                // La revanche REMPLACE la partie finie dans la pile : revenir
                // en arrière ne doit pas rouvrir celle qu'on vient de finir.
                onRematch = { stack[stack.lastIndex] = Route.TwoPlayer(settings = it) },
            )
            is Route.VariantAnalysis -> com.chesslab.variants.VariantAnalysisScreen(
                variantId = current.variantId,
                startFen = current.startFen,
                uciLog = current.uciLog,
                fenLog = current.fenLog,
                sanLog = current.sanLog,
                result = current.result,
            )
            Route.Analysis -> AnalysisEntryScreen(
                onScan = { stack.add(Route.Scanner()) },
                onLibrary = { stack.add(Route.AnalysisLibrary) },
                onLastGame = { pgn -> stack.add(Route.AnalysisBoard(pgn = pgn)) },
                // Le texte collé (ou lu dans un fichier) part avec la route :
                // l'écran d'analyse n'a plus de formulaire, il reçoit une
                // partie ou une position toute faite.
                onPaste = { text ->
                    if (chesskit.FenParser.parse(text.trim()) != null) {
                        stack.add(Route.AnalysisBoard(fen = text.trim()))
                    } else {
                        stack.add(Route.AnalysisBoard(pgn = text))
                    }
                },
                onEditor = { stack.add(Route.PositionEditor()) },
                onOnline = { stack.add(Route.OnlineImport) },
            )
            Route.OnlineImport -> com.chesslab.analysis.OnlineImportScreen(
                onOpenLibrary = { scope -> stack.add(Route.LibraryFolder(scope)) },
                onAnalyze = { pgn -> stack.add(Route.AnalysisBoard(pgn = pgn)) },
            )
            Route.AnalysisLibrary -> com.chesslab.analysis.LibraryHomeScreen(
                onOpenFolder = { scope -> stack.add(Route.LibraryFolder(scope)) },
                onOpenOnlineImport = { stack.add(Route.OnlineImport) },
            )
            is Route.LibraryFolder -> com.chesslab.analysis.LibraryFolderScreen(
                folder = current.scope,
                onOpen = { pgn -> stack.add(Route.AnalysisBoard(pgn = pgn)) },
                onGuess = { pgn -> stack.add(Route.GuessTheMove(initialPgn = pgn)) },
                onOpenFolder = { scope -> stack.add(Route.LibraryFolder(scope)) },
            )
            is Route.AnalysisBoard -> AnalysisScreen(
                initialFen = current.fen, initialPgn = current.pgn,
                findMissedMates = current.findMissedMates,
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
            )
            Route.PuzzleQueue -> com.chesslab.puzzles.PuzzleQueueScreen(
                onStart = { filter -> stack.add(Route.Puzzles(filter = filter)) },
                onPlayVsEngine = { stack.add(Route.NewGame()) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup()) },
                onOpenLab = { stack.add(Route.Laboratory()) },
                onOpenWoodpecker = { stack.add(Route.Woodpecker(it)) },
                onStartRush = { stack.add(Route.PuzzleRush()) },
                onOpenMistakes = { stack.add(Route.MyMistakes) },
            )
            Route.MyMistakes -> com.chesslab.puzzles.MyMistakesScreen(
                onStart = { filter -> stack.add(Route.Puzzles(filter = filter)) },
                onOpenList = { stack.add(Route.OwnPuzzles) },
            )
            Route.OwnPuzzles -> com.chesslab.puzzles.OwnPuzzlesScreen(
                onOpenPuzzle = { filter -> stack.add(Route.Puzzles(filter = filter)) },
            )
            is Route.Visualization -> com.chesslab.visualization.VisualizationScreen(session = current.session)
            is Route.GuessTheMove -> com.chesslab.guess.GuessTheMoveExplorerScreen(
                current.initialPgn,
                onStart = { pgn, settings ->
                    // Une partie interrompue de la même partie est abandonnée (« Commencer », pas « Reprendre »).
                    com.chesslab.guess.GuessProgressStore.get(context).remove(com.chesslab.guess.GuessScores.key(pgn))
                    stack.add(Route.GuessGame(pgn, settings))
                },
                onResume = { progress -> stack.add(Route.GuessGame(progress.pgn, progress.settings)) },
                onOpenStats = { stack.add(Route.GuessStats) },
            )
            Route.GuessStats -> com.chesslab.guess.GuessStatsScreen()
            is Route.GuessGame -> com.chesslab.guess.GuessTheMoveScreen(
                session = current.session, pgn = current.pgn, settings = current.settings,
                onAnalyze = { stack.add(Route.AnalysisBoard(pgn = it)) },
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup(startFen = it)) },
                onAnalyzePosition = { stack.add(Route.AnalysisBoard(fen = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
            )
            is Route.PuzzleRush -> com.chesslab.puzzles.PuzzleRushScreen(
                session = current.session,
                onExit = { stack.removeAt(stack.lastIndex) },
                onAnalyze = { stack.add(Route.AnalysisBoard(fen = it)) },
            )
            is Route.Woodpecker -> PuzzleScreen(
                woodpeckerId = current.id,
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup(startFen = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
                onAnalyzePosition = { stack.add(Route.AnalysisBoard(fen = it)) },
            )
            is Route.Puzzles -> PuzzleScreen(
                initialTheme = current.theme,
                filter = current.filter,
                onViewSourceGame = { stack.add(Route.AnalysisBoard(pgn = it)) },
                onAnalyzePosition = { stack.add(Route.AnalysisBoard(fen = it)) },
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup(startFen = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
            )
            Route.Openings -> CourseListScreen(
                endgames = false,
                onTrain = { kind -> stack.add(trainRoute(context, kind)) },
                onPlayVsEngine = { stack.add(Route.NewGame()) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup()) },
                onOpenLab = { stack.add(Route.Laboratory()) },
                onImport = { stack.add(Route.OpeningImport) },
                onEdit = { id, name -> stack.add(Route.OpeningEditor(id, name)) },
            ) { stack.add(reader(it)) }
            is Route.OpeningEditor -> com.chesslab.courses.OpeningEditorScreen(
                courseId = current.id,
                onBack = { stack.removeAt(stack.lastIndex) },
            )
            Route.OpeningImport -> com.chesslab.courses.OpeningImportScreen(
                onImported = { stack.removeAt(stack.lastIndex) },
            )
            Route.Endgames -> CourseListScreen(
                endgames = true,
                onTrain = { kind -> stack.add(trainRoute(context, kind)) },
                onPlayVsEngine = { stack.add(Route.NewGame()) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup()) },
                onOpenLab = { stack.add(Route.Laboratory()) },
            ) { stack.add(reader(it)) }
            is Route.CourseReader -> CourseScreen(
                courseId = current.id,
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup(startFen = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
                onFreeTrain = { id, name -> stack.add(Route.EndgameFree(id, name)) },
            ) { id, name, path ->
                stack.add(Route.Train("line", id, context.getString(R.string.route_train_named, name), path))
            }
            is Route.EndgameFree -> com.chesslab.training.EndgameFreeScreen(
                courseId = current.courseId,
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup(startFen = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
            )
            is Route.Train -> TrainScreen(
                mode = when (current.kind) {
                    "line" -> TrainMode.FullLine(current.courseId ?: "", current.path)
                    "hardest" -> TrainMode.Hardest
                    "session" -> TrainMode.Session(maxOf(1, com.chesslab.settings.SettingsStore.state.value.dailyOpeningsCap - com.chesslab.dailysession.TrainingDays.openingsReviewedToday(context)))
                    else -> TrainMode.Daily
                },
                onPlayVsEngine = { stack.add(Route.NewGame(startFen = it)) },
                onOpenTwoPlayer = { stack.add(Route.TwoPlayerSetup(startFen = it)) },
                onOpenLab = { stack.add(Route.Laboratory(it)) },
            )
            Route.Settings -> SettingsScreen(
                onOpenLicences = { stack.add(Route.Licences) },
                onOpenSources = { stack.add(Route.Sources) },
                onOpenHelp = { stack.add(Route.Help) },
            )
            Route.Sources -> com.chesslab.settings.SourcesScreen()
            Route.Licences -> com.chesslab.settings.LicencesScreen()
            is Route.Scanner -> ScannerScreen(
                sharedImage = current.sharedImage,
                // Comme iOS (`Exit.standalone`) : jouer, analyser ou partir du Laboratoire —
                // sauf depuis le réglage d'une partie, qui n'attend qu'une position.
                onPlay = if (current.forSetup) null else { fen -> stack.add(Route.NewGame(startFen = fen)) },
                onUseAsLabStart = if (current.forSetup) null else { fen -> stack.add(Route.Laboratory(fen)) },
            ) { fen ->
                // Le scanner appelé DEPUIS le réglage d'une partie y rapporte
                // sa position, au lieu de filer vers l'analyse.
                if (current.forSetup) {
                    stack.removeAt(stack.lastIndex)
                    if (stack.isNotEmpty()) stack[stack.lastIndex] = Route.NewGame(startFen = fen)
                } else {
                    stack.add(Route.AnalysisBoard(fen = fen))
                }
            }
            Route.DailySession -> com.chesslab.dailysession.DailySessionScreen(
                onOpenOpenings = { stack.add(trainRoute(context, "session")) },
                onOpenPuzzles = { filter -> stack.add(Route.Puzzles(filter = filter)) },
                onOpenEndgame = { id, name -> stack.add(Route.EndgameFree(id, name)) },
                onOpenWoodpecker = { id -> stack.add(Route.Woodpecker(id)) },
                onOpenMedals = { stack.add(Route.Medals) },
            )
            Route.Medals -> com.chesslab.dailysession.MedalsScreen()
            Route.Progression -> ProgressionScreen(
                onTrainTheme = { stack.add(Route.Puzzles(theme = it)) },
                onOpenGuessStats = { stack.add(Route.GuessStats) },
                onOpenMedals = { stack.add(Route.Medals) },
            )
            Route.Help -> HelpScreen(
                onReplayTour = { tour.start() },
                onReplayWhatsNew = { tour.startWhatsNew() },
                onOpen = { destination ->
                    stack.add(
                        when (destination) {
                            com.chesslab.help.HelpDestination.analysis -> Route.Analysis
                            com.chesslab.help.HelpDestination.positionEditor -> Route.PositionEditor()
                            com.chesslab.help.HelpDestination.puzzles -> Route.PuzzleQueue
                            com.chesslab.help.HelpDestination.settings -> Route.Settings
                        }
                    )
                },
            )
            is Route.PositionEditor -> PositionEditorScreen(
                confirmLabel = if (current.forSetup) R.string.setup_use_position else R.string.route_analysis,
                onPlay = if (current.forSetup) null else { fen -> stack.add(Route.NewGame(startFen = fen)) },
                onUseAsLabStart = if (current.forSetup) null else { fen -> stack.add(Route.Laboratory(fen)) },
            ) { fen ->
                if (current.forSetup) {
                    stack.removeAt(stack.lastIndex)
                    if (stack.isNotEmpty()) stack[stack.lastIndex] = Route.NewGame(startFen = fen)
                } else {
                    stack.add(Route.AnalysisBoard(fen = fen))
                }
            }
            is Route.Laboratory -> LabScreen(
                startFen = current.startFen,
                onAnalyze = { stack.add(Route.AnalysisBoard(pgn = it)) },
                onAnalyzeChess960 = { fen, log, result ->
                    stack.add(
                        Route.VariantAnalysis(
                            "chess960", fen, log,
                            variantName = context.getString(R.string.variant_chess960),
                            result = result,
                        )
                    )
                },
            )
            // TOUTES les variantes passent par un réglage : on y choisit son
            // camp, la force du moteur, la cadence et les aides — exactement
            // comme en « Contre l'ordinateur ». Sans lui, on tombait sur un
            // adversaire à pleine puissance, avec les Blancs et sans pendule.
            Route.Variants -> VariantListScreen { id ->
                stack.add(
                    Route.VariantSetup(
                        id,
                        VariantCatalog.byId(id)?.let { context.getString(it.titleRes) } ?: id,
                    )
                )
            }
            is Route.VariantSetup -> com.chesslab.variants.VariantSetupScreen(current.id) { settings ->
                val name = VariantCatalog.byId(current.id)?.let { context.getString(it.titleRes) } ?: current.id
                stack[stack.lastIndex] = when (current.id) {
                    "duck" -> Route.DuckGame(settings)
                    "stolenmove" -> Route.StolenMoveGame(settings)
                    else -> Route.VariantGame(
                        current.id, name,
                        chess960Number = settings.chess960Number,
                        twoPlayer = settings.twoPlayers,
                        settings = settings,
                    )
                }
            }
            is Route.DuckGame -> com.chesslab.variants.DuckChessScreen(
                settings = current.settings,
                onAnalyze = { stack.add(Route.AnalysisBoard(fen = it)) },
                onReviewGame = { fens, moves, sans, result ->
                    stack.add(
                        Route.VariantAnalysis(
                            "duck", fens.firstOrNull(), moves, fenLog = fens, sanLog = sans,
                            variantName = context.getString(R.string.variant_duck),
                            result = result,
                        )
                    )
                },
            )
            is Route.StolenMoveGame -> com.chesslab.variants.StolenMoveScreen(
                settings = current.settings,
                onAnalyze = { stack.add(Route.AnalysisBoard(fen = it)) },
                onReviewGame = { fens, moves, sans, result ->
                    stack.add(
                        Route.VariantAnalysis(
                            "stolenmove", fens.firstOrNull(), moves, fenLog = fens, sanLog = sans,
                            variantName = context.getString(R.string.variant_stolen),
                            result = result,
                        )
                    )
                },
            )
            is Route.VariantGame -> VariantPlayScreen(
                variantId = current.id,
                chess960Number = current.chess960Number,
                twoPlayer = current.twoPlayer,
                settings = current.settings,
                onReviewGame = { id, fen, log, result ->
                    stack.add(Route.VariantAnalysis(id, fen, log, variantName = current.name, result = result))
                },
                onAnalyze = { stack.add(Route.AnalysisBoard(fen = it)) },
            )
            else -> Placeholder(current.title(context))
        }
        }
    }
    }
    // Par-dessus les écrans ET leurs barres : à la racine, pas dans un écran.
    DiscoveryTourOverlay(tour, anchors)
    }
}

/** Le titre d'un cours vient du catalogue : la liste l'a déjà en mémoire. */
private fun trainRoute(context: android.content.Context, kind: String): Route.Train = Route.Train(
    kind,
    label = context.getString(if (kind == "hardest") R.string.train_hardest else R.string.train_daily),
)

private fun reader(id: String): Route.CourseReader =
    Route.CourseReader(id, CourseRepository.cachedName(id) ?: id)

@Composable
private fun TopBar(
    title: String,
    actions: (@Composable RowScope.() -> Unit)?,
    onBack: () -> Unit,
) {
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 4.dp, vertical = 2.dp),
        verticalAlignment = androidx.compose.ui.Alignment.CenterVertically,
    ) {
        IconButton(onClick = onBack, modifier = Modifier.testTag("retour")) {
            Icon(Icons.AutoMirrored.Filled.ArrowBack, androidx.compose.ui.res.stringResource(com.chesslab.R.string.back), tint = Palette.textPrimary)
        }
        // Le titre prend la place qui RESTE une fois les boutons mesurés, et se coupe (« … ») s'il est trop long —
        // comme la barre de navigation d'iOS. Sans poids, il était mesuré le premier et rognait les boutons : sur le
        // Galaxy, « Modes » se lisait « Mod » sous « Cavalier contre deux pions séparés » (26/12/2026).
        // DEUX lignes avant de couper (01/01/2027) : le nom d'un cours se lisait « La faille de la r… ». Deux lignes
        // de 20 sp tiennent dans les 48 dp de la rangée, qui ne grandit pas.
        Text(
            title, style = MaterialTheme.typography.titleMedium.copy(lineHeight = 20.sp), color = Palette.textPrimary,
            maxLines = 2, overflow = androidx.compose.ui.text.style.TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f).testTag("titre-barre"),
        )
        actions?.invoke(this)
    }
}

@Composable
private fun Placeholder(title: String) {
    Box(Modifier.fillMaxSize(), androidx.compose.ui.Alignment.Center) {
        Text(stringResource(R.string.soon, title), color = Palette.textSecondary)
    }
}
