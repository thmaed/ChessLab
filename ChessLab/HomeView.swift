import ChessKit
import SwiftData
import SwiftUI

/// Accueil : cartes de mode + reprise de la dernière activité.
///
/// "Contre l'ordinateur", "Deux joueurs", "Analyser", "Ouvertures" et
/// "Puzzles" sont actifs ; seul "Laboratoire" reste désactivé en
/// attendant son tour. "Contre l'ordinateur"/"Deux joueurs" menaient à un
/// écran de choix intermédiaire (``PlayModeChoiceView``) jusqu'à ce
/// qu'un retour utilisateur le juge superflu — ce sont maintenant deux
/// tuiles directes.
struct HomeView: View {
    @Environment(\.modelContext) private var modelContext
    /// Décide de l'ossature : `.regular` (iPad plein écran, Mac) → barre
    /// latérale + détail (``NavigationSplitView``) ; `.compact` (iPhone, iPad
    /// en multitâche étroit) → pile + grille de modes, inchangée.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    /// La visite guidée en coach marks — possédée ICI parce que l'overlay
    /// doit dessiner par-dessus les deux ossatures, barres comprises.
    @State private var discoveryTour = DiscoveryTourController()
    /// Mode sélectionné dans la barre latérale (iPad/Mac). `nil` = tableau de
    /// bord d'accueil (reprise, progression, parties récentes).
    /// `.home` au lancement : l'entrée « Accueil » surlignée, le tableau de bord affiché.
    @State private var sidebarSelection: SidebarItem? = .home
    @State private var resumableGame: ResumableGame?
    /// L'appareil où a été joué le dernier coup de la partie proposée, si ce n'est pas celui-ci
    /// (« Dernier coup joué sur votre iPad »).
    @State private var resumableOrigin: String?
    /// Synchro éteinte ici, allumée sur un autre appareil : la proposition (voir ``CloudDeviceRegistry``).
    @State private var syncInvitation: CloudDeviceRecord?
    @State private var showsSyncRestartSheet = false
    @AppStorage("cloudKitSyncEnabled") private var cloudSyncEnabled = false
    /// Bilan de progression compact du panneau iPad — recalculé à l'apparition.
    @State private var progressSummary: ProgressionSummary?
    /// Ce que les tuiles disent du joueur — relu avec le bilan, voir ``loadProgressSummary()``.
    @State private var liveInfo = HomeLiveInfo.empty
    @State private var path = NavigationPath()
    /// Colonnes visibles de l'ossature iPad/Mac — pilotée par
    /// ``BoardSidebarPolicy`` sur les écrans d'échiquier d'une fenêtre étroite.
    ///
    /// `.all` et non `.automatic` : une fois la visibilité LIÉE, le système
    /// résout `.automatic` en `.detailOnly` sur l'iPhone Duo ouvert, et la
    /// barre disparaissait aussi de l'accueil et des listes (constaté le
    /// 13/10/2026). `.all` est ce que montrait l'ossature avant la liaison.
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    /// La place du tableau de bord de détail (iPad, Mac, Duo déplié) — voir ``isWideLowDashboard``.
    @State private var dashboardSize: CGSize = .zero
    /// Vrai quand c'est NOUS qui avons replié la barre : on ne la rouvre en
    /// quittant l'échiquier que dans ce cas, jamais contre un choix de
    /// l'utilisateur.
    @State private var sidebarAutoCollapsed = false
    @State private var splitSize: CGSize?
    /// Dernier changement d'ossature (apparition, nouvelle taille) — voir
    /// ``splitBody`` : le système y réécrit la visibilité des colonnes.
    @State private var splitTransitionAt = Date.distantPast
    @State private var boardScreens = BoardScreenPresence()
    /// View models des écrans de session, détenus ICI — donc au-dessus du
    /// `if/else` d'ossature, qui détruirait sinon tout le sous-arbre et la
    /// partie en cours avec lui. Voir ``SessionStore``.
    @State private var sessionStore = SessionStore()
    /// Relais de la barre de menus macOS — voir ``MenuCommands``.
    @State private var menuCommands = MenuCommands.shared

    @State private var seedingState = PuzzleSeedingState.shared
    /// Santé de la persistance — la bannière « rien ne s'enregistre » en vit.
    @State private var persistenceHealth = PersistenceHealth.shared

    /// Les dernières parties terminées, pour un accès direct à leur analyse
    /// depuis l'accueil. `fetchLimit` borné : un joueur peut accumuler des
    /// centaines de parties, on n'en montre qu'une poignée. `GameRecord` est
    /// une petite table (rien à voir avec les puzzles Lichess).
    ///
    /// RELUES À LA MAIN (``loadRecentGames()``), plus par un `@Query` vivant (14/12/2026) : juste après
    /// l'activation d'iCloud, l'enregistrement de la fusion (``PuzzleProgressSync/reconcile(in:)``) faisait tomber
    /// l'app DANS l'abonnement du `@Query` — piège au cœur de SwiftData, sans message, vu sur iPhone 11 avec le
    /// build de test ET avec la 2.7 de l'App Store (rapport du 14/12 à 21:02). L'accueil se relit déjà aux
    /// mêmes moments que son bilan : à l'apparition, au retour d'un écran, à chaque fusion de données reçues.
    @State private var recentGames: [GameRecord] = []

    private static var recentGamesDescriptor: FetchDescriptor<GameRecord> {
        var descriptor = FetchDescriptor<GameRecord>(
            sortBy: [SortDescriptor(\.playedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 4
        return descriptor
    }

    private enum Route: Hashable {
        case newGame
        /// « Continuer contre Stockfish » depuis une ligne/un répertoire : on
        /// passe par l'écran de réglages (pré-rempli avec la position) pour
        /// que le joueur CHOISISSE l'Elo au lieu de repartir en silence aux
        /// derniers réglages. Porte le FEN atteint.
        case continueVsStockfish(String)
        case activeGame(PlayGameSettings)
        case resumedGame(PlayGameAutosave)
        case twoPlayerSetup
        /// Même écran, pré-rempli avec une position venue d'un autre mode
        /// (lecteur d'ouverture/finale, partie contre le moteur) — miroir de
        /// ``continueVsStockfish(_:)``.
        case continueTwoPlayer(String)
        case activeTwoPlayerGame(TwoPlayerGameSettings)
        case resumedTwoPlayerGame(TwoPlayerGameAutosave)
        case analysisEntry
        case analysisLibrary
        /// Un dossier de la bibliothèque (02/12/2026) : un site, un compte, l'ordinateur, tout.
        case libraryFolder(LibraryScope)
        /// Importer ses parties de Lichess ou de Chess.com (02/12/2026) : le seul écran qui parle au réseau.
        case onlineImport
        /// « Mes erreurs » (02/12/2026) : l'état des puzzles tirés de vos parties.
        case myMistakes
        /// « Tous mes puzzles » (18/12/2026) : la liste de ces puzzles, à trier, marquer, supprimer.
        case ownPuzzles
        case activeAnalysis(AnalysisSource)
        /// La même analyse, qui cherche d'elle-même les mats manqués dès
        /// qu'elle a fini de classer les coups — bouton « Mats manqués » de la
        /// fin de partie (voir ``PlayView``).
        case missedMates(String)
        case positionEditor(String?)
        case scanner
        case puzzleQueue
        case activePuzzleSession(PuzzleSessionFilter)
        /// « Contre la montre » : trois minutes, trois erreurs (17/11/2026).
        case puzzleRush
        /// Visualisation : voir l'échiquier dans sa tête, par marches (18/11/2026).
        case visualization
        /// « Devinez le coup » (28/11/2026) : l'explorateur des parties de maîtres. Un PGN = la partie à ouvrir
        /// d'emblée dans ses réglages (action de la bibliothèque d'Analyser).
        case guessTheMove(String?)
        /// Une partie à deviner, avec ses réglages.
        case guessPlay(pgn: String, settings: GuessTheMove.Settings)
        /// Les statistiques détaillées de « Coup de maître » (01/12/2026).
        case guessStats
        /// Un programme Woodpecker, repris là où il en est.
        case woodpecker(UUID)
        /// Liste des ouvertures — l'écran d'entrée du module.
        case openingList
        /// Module Finales : mêmes routes lecteur/entraîneur que les
        /// ouvertures, seule la LISTE est propre au module.
        case endgameList
        /// Entraînement LIBRE d'une finale (arbitré au verdict) — porte
        /// l'identifiant du cours.
        case endgameFreeTrain(String)
        /// Lecteur de FINALE, pas-à-pas. Les Ouvertures ont le leur
        /// (``openingLabsReader``) depuis le 23/08.
        case endgameReader(String)
        /// Éditeur d'arbre — répertoires PERSONNELS seulement (`user-…`).
        case openingEditor(String)
        /// Lecteur d'une ouverture : index des lignes en arbre, coups des
        /// maîtres, meilleurs coups du moteur.
        case openingLabsReader(String)
        case openingTrainDaily
        case openingTrainSession
        /// Entraînement d'une ligne : l'identifiant du cours et, quand le lecteur
        /// affichait une variante, ses coups UCI depuis la racine (vide = principale).
        case openingTrainLine(String, path: [String] = [])
        /// Réglages Labo, éventuellement pré-remplis avec une position de
        /// départ venue de l'éditeur ou du scanner.
        case labSetup(startFEN: String?)
        /// Hub des variantes d'échecs, puis le Chess960 : réglages et partie.
        case variantsHub
        case chess960Setup
        case activeChess960Game(Chess960Settings)
        /// Débranchement « Deux joueurs » depuis une partie Chess960 —
        /// la position affichée devient le départ d'une partie neuve, sans
        /// écran de réglages intermédiaire (même esprit que
        /// `continueTwoPlayer`, mais la variante n'a pas encore de réglages
        /// à choisir : noms et cadence restent ceux par défaut).
        case activeChess960TwoPlayerGame(Chess960TwoPlayerSettings)
        /// Analyse de fin de partie Chess960 — porte le PGN complet
        /// (tags Variant/SetUp/FEN compris), pas juste la FEN finale.
        case activeChess960Analysis(String)
        /// Roi de la colline / Trois échecs / Horde (Fairy-Stockfish) —
        /// réglages puis partie, même structure que Chess960.
        case fairyVariantSetup(String)
        case activeFairyVariantGame(variantID: String, settings: FairyVariantSettings)
        /// Course des rois / Antéchecs / Atomique — Fairy-Stockfish y est
        /// l'arbitre de légalité, pas seulement un conseiller (voir
        /// ``EngineLegalityVariant``) ; réglages puis partie séparés du lot
        /// ci-dessus, la vue-modèle de partie diffère trop pour les
        /// confondre dans une même route.
        case engineLegalitySetup(String)
        case activeEngineLegalityGame(variantID: String, settings: FairyVariantSettings)
        /// Analyse de fin de partie pour l'une des six variantes des lots A/B
        /// — porte directement les journaux de la partie SOURCE, pas de PGN
        /// intermédiaire (voir ``VariantAnalysisSeed``).
        case activeVariantAnalysis(VariantAnalysisSeed)
        /// Coup Volé — variante maison, réglages puis partie, hors des deux
        /// familles ci-dessus (Stockfish standard, aucune option UCI de
        /// variante ne correspond à son tour double).
        case stolenMoveSetup
        case activeStolenMoveGame(FairyVariantSettings)
        /// Duck Chess — réglages, partie, puis analyse. Aucun moteur ne sait
        /// ARBITRER cette variante (voir ``DuckChessRules``), mais Stockfish
        /// sait y jouer dès qu'on le borne aux coups que le canard autorise
        /// (voir ``DuckChessEngine``) : elle a donc les mêmes réglages que
        /// les autres — force, couleur, cadence, indice, alerte gaffe.
        case duckChessSetup
        case activeDuckChessGame(FairyVariantSettings)
        /// Analyse de fin de partie Duck Chess — journaux de la partie SOURCE,
        /// canard compris (voir ``DuckChessAnalysisSeed``).
        case activeDuckChessAnalysis(DuckChessAnalysisSeed)
        case activeLab(LabGameSettings)
        case resumedLab(LabSeriesState)
        case progression
        /// « Médailles » (2.8) : depuis Progression et la ligne de médaille de la séance du jour.
        case medals
        case dailySession
        case settings
        case help
        case licenses
        case openingsSources

        /// L'écran montre-t-il un échiquier ? Décide du repli de la barre
        /// latérale dans une fenêtre étroite (voir ``BoardSidebarPolicy``).
        /// Sans `default` : une route ajoutée devra se prononcer.
        var showsBoard: Bool {
            switch self {
            case .activeGame, .resumedGame, .activeTwoPlayerGame, .resumedTwoPlayerGame,
                 .activeAnalysis, .missedMates, .positionEditor, .activePuzzleSession, .puzzleRush, .visualization, .woodpecker, .guessPlay,
                 .endgameFreeTrain, .endgameReader, .openingEditor, .openingLabsReader,
                 .openingTrainDaily, .openingTrainSession, .openingTrainLine,
                 .activeChess960Game, .activeChess960TwoPlayerGame, .activeChess960Analysis,
                 .activeFairyVariantGame, .activeEngineLegalityGame, .activeVariantAnalysis,
                 .activeStolenMoveGame, .activeDuckChessGame, .activeDuckChessAnalysis,
                 .activeLab, .resumedLab:
                return true
            case .newGame, .continueVsStockfish, .twoPlayerSetup, .continueTwoPlayer,
                 .analysisEntry, .analysisLibrary, .libraryFolder, .onlineImport, .myMistakes, .ownPuzzles, .scanner, .puzzleQueue, .guessTheMove, .guessStats,
                 .openingList, .endgameList, .labSetup, .variantsHub, .chess960Setup,
                 .fairyVariantSetup, .engineLegalitySetup, .stolenMoveSetup, .duckChessSetup,
                 .progression, .medals, .dailySession, .settings, .help, .licenses, .openingsSources:
                return false
            }
        }
    }

    /// Entrées de la barre latérale iPad/Mac. Chacune enracine la colonne de
    /// détail sur l'écran d'entrée du mode correspondant (voir ``detailRoot``).
    enum SidebarItem: Hashable {
        /// Le tableau de bord. Sans cette entrée, choisir un mode dans la barre remplaçait l'accueil (séance du
        /// jour, progression, parties récentes) sans plus aucun chemin pour y revenir (retour du 16/11/2026).
        case home
        case vsEngine, twoPlayer, puzzles, openings, endgames, visualization, guessTheMove, analysis, laboratory, variants
        case progression, settings, help
    }

    /// Ouvre une destination demandée par la barre de menus. On repart de
    /// l'ACCUEIL plutôt que d'empiler : un menu déclenché depuis le fond
    /// d'une partie doit mener à l'écran demandé, pas l'enterrer sous trois
    /// niveaux dont on ne ressort qu'à coups de « retour ».
    private func open(_ destination: MenuDestination) {
        let item: SidebarItem
        let route: Route
        switch destination {
        case .newGame: item = .vsEngine; route = .newGame
        case .twoPlayer: item = .twoPlayer; route = .twoPlayerSetup
        case .analysis: item = .analysis; route = .analysisEntry
        case .puzzles: item = .puzzles; route = .puzzleQueue
        case .openings: item = .openings; route = .openingList
        case .endgames: item = .endgames; route = .endgameList
        case .variants: item = .variants; route = .variantsHub
        case .laboratory: item = .laboratory; route = .labSetup(startFEN: nil)
        case .progression: item = .progression; route = .progression
        case .settings: item = .settings; route = .settings
        case .help: item = .help; route = .help
        }
        // iPad/Mac : sélectionner le mode dans la barre latérale (la colonne
        // de détail s'enracine dessus). iPhone : empiler l'entrée sur la pile.
        if horizontalSizeClass == .regular {
            sidebarSelection = item
            path = NavigationPath()
        } else {
            path = NavigationPath()
            path.append(route)
        }
    }

    /// Marqueur invisible pour les tests UI (Lot 6.A) : combien de moteurs
    /// sont vivants, et combien ont été créés depuis le lancement.
    ///
    /// Sur l'ACCUEIL, parce que c'est là que la réponse doit être zéro : tout
    /// écran moteur a été quitté. Un contrôleur qui survit à son écran, c'est
    /// un Stockfish qui cherche derrière l'interface, invisible et vorace.
    private var engineInstanceMarker: some View {
        // Lit le MIROIR observable, pas le compteur brut : ce dernier mute sous
        // verrou (parfois depuis un `deinit`) sans rien dire à SwiftUI, et la
        // valeur d'accessibilité restait périmée. Le miroir force le re-rendu.
        Color.clear
            .accessibilityIdentifier("engineInstances")
            .accessibilityValue("\(EngineInstanceObserver.shared.alive)/\(EngineInstanceObserver.shared.created)")
    }

    /// Une seule bannière "Reprendre" à la fois : si les deux modes ont
    /// une autosauvegarde en attente (cas rare — abandon d'une partie
    /// dans un mode pendant qu'une autre restait en pause dans l'autre),
    /// on retient la plus récente plutôt que d'empiler deux bannières.
    private enum ResumableGame {
        case vsEngine(PlayGameAutosave)
        case twoPlayer(TwoPlayerGameAutosave)

        var savedAt: Date {
            switch self {
            case let .vsEngine(autosave): autosave.savedAt
            case let .twoPlayer(autosave): autosave.savedAt
            }
        }

        var moveCount: Int {
            switch self {
            case let .vsEngine(autosave): autosave.moveLANs.count
            case let .twoPlayer(autosave): autosave.moveLANs.count
            }
        }

        var mode: LocalizedStringKey {
            switch self {
            case .vsEngine: "Contre l'ordinateur"
            case .twoPlayer: "Deux joueurs"
            }
        }
    }

    #if DEBUG
    /// Ouvre un écran DÈS le lancement : `-openRoute <nom>`. Outil de capture,
    /// sur le modèle de `-skeletonToggle` et `-seedLibrarySample` — compilé en
    /// Debug seulement.
    ///
    /// Né le 13/10/2026 pour l'iPhone Duo : déplié, XCUITest y voit une fenêtre
    /// portrait de 669 pt alors qu'elle en fait 951 en largeur. Ses taps
    /// tombent à côté et ses captures sortent NOIRES. On ouvre donc l'écran
    /// par l'app elle-même, et on le photographie avec `simctl io screenshot`,
    /// qui voit juste.
    /// Le récapitulatif de fin d'analyse, pour les captures : `-openRoute puzzleOffer` l'ouvre en feuille.
    /// Un mat laissé filer et deux erreurs, sur des positions réelles.
    @State private var debugPuzzleOffer: PuzzleOffer?
    private static var debugOffer: PuzzleOffer {
        PuzzleOffer(key: "debug", candidates: [
            PuzzleCandidate(fen: "r5k1/5ppp/8/8/8/4R3/5PPP/4R1K1 w - - 0 23", playedSAN: "Ra3",
                            solutionLANs: ["e3e8", "a8e8", "e1e8"], themeRaw: PuzzleTheme.checkmate.rawValue,
                            isMate: true, moveNumber: 23, mover: .white),
            PuzzleCandidate(fen: "r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4", playedSAN: "d3",
                            solutionLANs: ["f3g5", "d7d5", "e4d5"], themeRaw: PuzzleTheme.fork.rawValue,
                            isMate: false, moveNumber: 4, mover: .white),
            PuzzleCandidate(fen: "r2q1rk1/ppp2ppp/2np1n2/2b1p1B1/2B1P1b1/2NP1N2/PPP2PPP/R2Q1RK1 w - - 0 8", playedSAN: "h3",
                            solutionLANs: ["g5f6", "g7f6", "c3d5"], themeRaw: PuzzleTheme.fork.rawValue,
                            isMate: false, moveNumber: 8, mover: .white),
        ])
    }

    private static var debugLaunchRoute: Route? {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "-openRoute"), index + 1 < args.count else { return nil }
        return debugRoute(named: args[index + 1])
    }

    /// Le parcours de l'aperçu iPhone Duo (`duoTour`) : l'app passe d'un écran à l'autre TOUTE SEULE, sans
    /// relance — relancer entre deux scènes montrait des flashs blancs. Un seul enregistrement continu.
    @MainActor
    private func runDuoTour() async {
        func pause(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
        await pause(5)
        // 2.1 : une prise de moins de 30 s (limite d'Apple), accueil compris — l'écran Puzzles refait, un
        // puzzle, les ouvertures, un cours de finale, les variantes. Le retour à la racine entre deux
        // scènes (0,6 s) garde les enchaînements vifs sans noir ni relance.
        let scenes: [(route: String?, seconds: Double)] = [
            (nil, 0), ("puzzles", 4.5), ("puzzleSession", 4.5), ("openings", 4), ("endgameReader", 4.5),
            ("variants", 4),
        ]
        for scene in scenes {
            if let name = scene.route {
                if name == "puzzleOffer" {
                    debugPuzzleOffer = Self.debugOffer
                    await pause(scene.seconds)
                    debugPuzzleOffer = nil
                    await pause(1.2)
                    continue
                }
                path = NavigationPath()
                await pause(0.6)
                if let route = Self.debugRoute(named: name) { path.append(route) }
                await pause(scene.seconds)
            }
        }
        path = NavigationPath()
    }

    private static func debugRoute(named name: String) -> Route? {
        switch name {
        case "newGame": return .newGame
        case "game": return .activeGame(PlayGameSettings())
        case "voiceGame":
            var settings = PlayGameSettings()
            settings.voiceMoves = true
            return .activeGame(settings)
        // Une partie ENTAMÉE (Italienne, 14 demi-coups, aux Blancs de jouer) :
        // les captures App Store veulent une liste de coups et une évaluation.
        case "gameInProgress":
            return .resumedGame(PlayGameAutosave(
                settings: PlayGameSettings(), resolvedUserColorRaw: "w",
                moveLANs: ["e2e4", "e7e5", "g1f3", "b8c6", "f1c4", "f8c5", "c2c3", "g8f6",
                           "d2d3", "d7d6", "e1g1", "e8g8", "b1d2", "a7a6"],
                whiteRemaining: nil, blackRemaining: nil, savedAt: .now
            ))
        // La partie signalée le 22/10/2026 : aux Noirs, plateau retourné, la
        // dame en h1 — la case d'ORIGINE du plateau — ne se sélectionnait plus.
        case "blackQueenOnOrigin":
            return .resumedGame(PlayGameAutosave(
                settings: PlayGameSettings(), resolvedUserColorRaw: "b",
                moveLANs: ["e2e4", "g8f6", "f1c4", "f6e4", "g1f3", "d7d5", "c4b3", "c8g4", "h2h3", "g4h5", "e1g1", "e4g5", "f1e1", "g5f3", "g2f3", "e7e6", "d2d3", "d8f6", "b1d2", "f6g5", "g1f1", "f8c5", "c2c4", "e8g8", "c4d5", "e6d5", "b3c2", "g5h4", "d3d4", "c5d4", "e1e2", "h4h3", "f1e1", "h3h1", "d2f1", "b8c6", "c2a4", "h5f3", "a4c6", "f3e2", "d1e2", "b7c6", "c1e3", "f8e8", "e2d3", "d4e3", "f2e3", "a8d8", "e1d2", "d5d4", "d2c2", "d4e3", "d3e2"],
                whiteRemaining: nil, blackRemaining: nil, savedAt: .now
            ))
        case "twoPlayerSetup": return .twoPlayerSetup
        case "twoPlayerGame": return .activeTwoPlayerGame(TwoPlayerGameSettings())
        case "analysisEntry": return .analysisEntry
        case "onlineImport": return .onlineImport
        case "analysisLibrary": return .analysisLibrary
        // Toute la bibliothèque, liste et champ de recherche compris : la revue d'écrans du 31/12/2026 en avait besoin.
        case "libraryAll": return .libraryFolder(.all)
        case "libraryFolderChessCom": return .libraryFolder(.source(.chessCom))
        case "libraryAccount": return .libraryFolder(.account(.chessCom, "madfly7"))
        case "myMistakes": return .myMistakes
        case "ownPuzzles": return .ownPuzzles
        case "analysis":
            return .activeAnalysis(.pgn("1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. Re1 b5 7. Bb3 d6 8. c3 O-O"))
        // La Fried Liver à l'envers : 5...Cxd5? est LA faute typique de ce niveau, celle que le Coach commente.
        // À ouvrir avec `-analysisPly 10`.
        case "analysisCoach":
            return .activeAnalysis(.pgn("1. e4 e5 2. Nf3 Nc6 3. Bc4 Nf6 4. Ng5 d5 5. exd5 Nxd5 6. Nxf7 Kxf7 7. Qf3+ Ke6 8. Nc3 Ncb4 9. O-O c6 10. d4 Bg4"))
        case "library": return .analysisLibrary
        // Les Blancs tenaient 1.Te8+ Txe8 2.Txe8# et ont joué 1.Ta3.
        case "missedMates":
            guard let start = Position(fen: "r5k1/5ppp/8/8/8/4R3/5PPP/4R1K1 w - - 0 23") else { return nil }
            var game = Game(startingWith: start)
            var index = game.startingIndex
            for san in ["Ra3", "Rxa3"] { index = game.make(move: san, from: index) }
            return .missedMates(PGNExport.pgn(for: game))
        case "puzzles": return .puzzleQueue
        case "puzzleSession": return .activePuzzleSession(PuzzleSessionFilter())
        case "openings": return .openingList
        case "openingReader": return .openingLabsReader("italian-game")
        case "endgames": return .endgameList
        case "lab": return .labSetup(startFEN: nil)
        case "labRun": return .activeLab(LabGameSettings())
        case "variants": return .variantsHub
        case "chess960": return .activeChess960Game(Chess960Settings())
        case "horde": return .activeFairyVariantGame(variantID: FairyVariant.horde.id, settings: FairyVariantSettings())
        case "duck": return .activeDuckChessGame(FairyVariantSettings())
        case "stolen": return .activeStolenMoveGame(FairyVariantSettings())
        case "chess960Analysis":
            return .activeChess960Analysis("[Variant \"Chess960\"]\n[SetUp \"1\"]\n[FEN \"bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1\"]\n\n1. e4 e5 2. Nc3 Nc6 3. Nf3 Nf6 *")
        case "endgameReader": return .endgameReader("eg-bahr-rule-flaw")
        case "endgameTrain": return .endgameFreeTrain("eg-bahr-rule-flaw")
        case "openingTrain": return .openingTrainLine("italian-game", path: [])
        case "crazyhouse": return .activeEngineLegalityGame(variantID: EngineLegalityVariant.crazyhouse.id, settings: FairyVariantSettings())
        case "chess960TwoPlayer": return .activeChess960TwoPlayerGame(Chess960TwoPlayerSettings(startFEN: "bbqnnrkr/pppppppp/8/8/8/8/PPPPPPPP/BBQNNRKR w KQkq - 0 1"))
        case "progression": return .progression
        case "medals": return .medals
        case "visualization": return .visualization
        case "guessTheMove": return .guessTheMove(nil)
        case "guessStats": return .guessStats
        case "guessImmortal":
            // Captures : la partie immortelle, côté Blancs, à partir du coup 15.
            return MasterGameLibrary.games.first { $0.nickname == "immortal" }
                .map { .guessPlay(pgn: $0.pgn, settings: .init(side: .white, startMove: 15)) }
        case "dailySession": return .dailySession
        case "settings": return .settings
        case "help": return .help
        default: return nil
        }
    }
    #endif

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                splitBody
            } else {
                stackBody
            }
        }
        // Injecté AUTOUR du `Group`, donc au-dessus de la branche : le coffre
        // appartient à `HomeView`, que la bascule d'ossature n'atteint pas.
        .environment(\.sessionStore, sessionStore)
        .environment(\.discoveryTour, discoveryTour)
        // Retour d'un changement de base (synchro allumée ou éteinte, voir StoreHost) : on rouvre les
        // Réglages, d'où l'on venait et où se lit le résultat.
        .onAppear {
            if StoreHost.shared.reopensSettings {
                StoreHost.shared.reopensSettings = false
                open(.settings)
            }
        }
        // « Rattraper » depuis l'échiquier ouvert : la partie telle que le nuage la porte (le rapprochement
        // l'adopte), rouverte par le même chemin qu'une reprise depuis l'accueil.
        .environment(\.remoteGameTakeOver, RemoteGameTakeOver(
            play: {
                guard let adopted = AutosaveStore.loadPlay() else { return }
                sessionStore.clear()
                path = NavigationPath()
                path.append(Route.resumedGame(adopted))
            },
            twoPlayer: {
                guard let adopted = AutosaveStore.loadTwoPlayer() else { return }
                sessionStore.clear()
                path = NavigationPath()
                path.append(Route.resumedTwoPlayerGame(adopted))
            }))
        // L'overlay vit à la RACINE : monté sur le Group, il dessine
        // par-dessus la barre latérale, la pile ET leurs barres — pas dans
        // un écran, qui ne pourrait couvrir que lui-même. C'est AUSSI ici
        // que se lisent les préférences d'ancrage : posées sur l'arbre qui
        // les écrit, pas dans l'overlay (qui lirait un dictionnaire vide).
        .overlayPreferenceValue(DiscoveryAnchorKey.self) { anchors in
            // Ce reader N'IGNORE PAS la zone sûre : il mesure les insets
            // réels et les passe à l'overlay, dont le propre reader plein
            // écran les voit à zéro.
            GeometryReader { safeGeo in
                DiscoveryTourOverlay(
                    tour: discoveryTour, anchors: anchors,
                    safeInsets: safeGeo.safeAreaInsets
                )
            }
        }
        #if DEBUG
        .task {
            if let route = Self.debugLaunchRoute, path.isEmpty { path.append(route) }
            if CommandLine.arguments.contains("puzzleOffer") { debugPuzzleOffer = Self.debugOffer }
            if CommandLine.arguments.contains("duoTour") { await runDuoTour() }
        }
        .sheet(item: $debugPuzzleOffer) { offer in
            PuzzleOfferSheet(offer: offer, onAccept: { debugPuzzleOffer = nil }, onDecline: { debugPuzzleOffer = nil })
                .presentationDetents([.large])
        }
        #endif
        // « Partager › ChessLab » depuis Photos : l'extension dépose l'image, et
        // l'app s'ouvre dessus à son réveil (ou au lancement à froid, d'où `initial`).
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                openSharedImageIfAny()
                openSharedPGNIfAny()
                // Une partie commencée sur un autre appareil a pu arriver pendant que l'app dormait.
                refreshResumableGame()
                KeyValueSyncSwitch.appBecameActive()
                refreshSyncInvitation()
            } else if phase == .background, modelContext.hasChanges {
                // Ce qui attend part AVANT qu'iOS suspende l'app : l'envoi vers iCloud suit
                // l'enregistrement, et l'autre appareil le reçoit sans attendre notre retour.
                PersistenceLog.save(modelContext)
            }
        }
        // Des données arrivées d'un autre appareil viennent d'être fusionnées : relire l'accueil.
        .onReceive(NotificationCenter.default.publisher(for: CloudImportResponder.didApply)) { _ in
            loadProgressSummary()
            refreshResumableGame()
        }
        .onReceive(NotificationCenter.default.publisher(for: CloudDevices.didChange)) { _ in
            refreshSyncInvitation()
        }
        .sheet(isPresented: $showsSyncRestartSheet) { CloudRestartSheet() }
        // …ou pendant que l'accueil était affiché : le magasin clé-valeur le dit en quelques secondes.
        .onReceive(NotificationCenter.default.publisher(for: AutosaveCloud.didChangeRemotely)) { _ in
            refreshResumableGame()
        }
        // Le scanner a disparu avant d'avoir lu l'image (pile refaite, écran
        // reconstruit) : elle est encore dans la boîte, on la lui rend.
        .onChange(of: path.isEmpty) { _, isEmpty in
            if isEmpty { openSharedImageIfAny(); openSharedPGNIfAny() }
        }
        .onChange(of: discoveryTour.currentStepIndex) { _, _ in
            applyDiscoveryDestination()
        }
        .onChange(of: discoveryTour.isActive) { _, active in
            if active { applyDiscoveryDestination() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .replayDiscoveryTour)) { _ in
            discoveryTour.start()
        }
        .onReceive(NotificationCenter.default.publisher(for: .replayWhatsNewTour)) { _ in
            discoveryTour.startWhatsNew()
        }
        .task {
            // Une NOUVELLE installation montre la visite — l'empreinte est la
            // date de création du conteneur Documents, pas un booléen
            // UserDefaults (qui voyage dans les sauvegardes et arriverait
            // déjà posé sur un appareil vierge). Jamais pendant le seeding,
            // jamais par-dessus une reprise proposée.
            #if DEBUG
            // Crochet de vérification : `-discoveryStep N` saute à l'étape N
            // sans attendre ni empreinte — captures d'écran et outillage.
            if UserDefaults.standard.bool(forKey: "discoveryWhatsNew") {
                discoveryTour.startWhatsNew()
                return
            }
            if UserDefaults.standard.object(forKey: "discoveryStep") != nil {
                discoveryTour.start(at: UserDefaults.standard.integer(forKey: "discoveryStep"))
                return
            }
            #endif
            try? await Task.sleep(for: .seconds(1))
            // Ni par-dessus une image partagée qui attend dans le scanner.
            guard !seedingState.isSeeding, resumableGame == nil, !discoveryTour.isActive,
                  !SharedImageInbox.hasPending(), !SharedImageRouting.scannerIsOpen else { return }
            if DiscoveryTourMemory.shouldOffer {
                discoveryTour.start()
            } else if DiscoveryTourMemory.shouldOfferWhatsNew() {
                // Une MISE À JOUR : le court parcours des nouveautés — réduit à ce que l'on n'a pas encore vu (2.9 seule après celui de la 2.8).
                discoveryTour.startWhatsNew(sinceSeen: DiscoveryTourMemory.lastWhatsNewSeen())
            }
        }
        .onChange(of: menuCommands.requested) { _, destination in
            guard let destination else { return }
            menuCommands.requested = nil
            open(destination)
        }
        .onAppear {
            // Le conteneur est-il retombé en mémoire au lancement ? Le
            // drapeau est posé AVANT le MainActor (voir SessionDegradation),
            // la bannière le lit ici.
            if SessionDegradation.isInMemory { persistenceHealth.isDegradedSession = true }
            refreshResumableGame()
            refreshSyncInvitation()
            // Fusionne la progression puzzles synchronisée (autres appareils)
            // dans les Puzzle locaux AVANT de calculer le bilan — voir
            // ``PuzzleProgressSync``. No-op si rien n'est encore synchronisé.
            // Les puzzles de vos parties venus d'un autre appareil d'abord (``OwnPuzzleSync``) : aucun puzzle n'est
            // ouvert sur l'accueil, les suppressions faites ailleurs s'appliquent ici.
            OwnPuzzleSync.sync(in: modelContext)
            PuzzleProgressSync.reconcileIfStale(in: modelContext)
            // Rend les collections de puzzles importées venues d'un autre appareil
            // (ou perdues avec un store détruit) — voir ``PuzzleCollectionSync``.
            Task { await PuzzleCollectionSync.sync(in: modelContext) }
            // Fusionne de même la progression d'ouvertures synchronisée : dédup
            // des enregistrements par clé FEN et recalcul de l'état FSRS en
            // rejouant le journal fusionné — voir ``OpeningProgressSync``. No-op
            // tant que rien n'a été révisé.
            OpeningProgressSync.reconcileIfStale(in: modelContext)
            loadProgressSummary()
            // Préchargement (ponctuel, au tout premier lancement) de la
            // bibliothèque Lichess : lancé en TÂCHE DE FOND par le seeder —
            // n'occupe jamais le fil principal.
            PuzzleLibrarySeeder.seedIfNeeded(container: modelContext.container)
            // Le recueil de « Devinez le coup » (1 142 parties), lu en tâche de fond : la première ouverture du
            // module ne l'attend plus sur le fil principal (29/11/2026).
            MasterGameLibrary.prewarm()
            MasterEngineTable.prewarm()
        }
        // Retour à l'accueil (pile vidée) — y compris par le bouton retour
        // SYSTÈME, qui ne passe PAS par les closures `onExit`. Sans ce
        // rafraîchissement, `resumableGame` gardait un instantané figé : la
        // reprise rouvrait une partie périmée avec un mauvais nombre de coups,
        // alors que l'autosave sur disque était pourtant à jour. On recharge
        // donc la reprise ET le bilan de progression (une partie vient
        // peut-être de se terminer).
        .onChange(of: path) { _, newPath in
            if newPath.isEmpty {
                // Retour à l'accueil : plus aucun écran de session n'est
                // monté, donc plus aucun view model à garder. Sans ce vidage,
                // un `PlayViewModel` survivrait à son écran — et avec lui un
                // Stockfish qui cherche derrière l'interface (c'est ce que
                // surveille `EngineLeakUITests`).
                sessionStore.clear()
                refreshResumableGame()
                loadProgressSummary()
            }
        }
    }

    /// La visite PILOTE la navigation : chaque étape déclare son écran, et la
    /// bascule qui se joue sous les yeux EST l'explication. Ossature selon la
    /// classe de taille — pile (route) ou colonnes (sélection latérale).
    private func applyDiscoveryDestination() {
        guard let step = discoveryTour.currentStep else { return }
        let route: Route?
        let item: SidebarItem?
        switch step.destination {
        case .home: route = nil; item = .home
        case .newGame: route = .newGame; item = .vsEngine
        case .analysisEntry: route = .analysisEntry; item = .analysis
        case .openings: route = .openingList; item = .openings
        }
        withAnimation(.easeInOut(duration: 0.3)) {
            if horizontalSizeClass == .regular {
                sidebarSelection = item
                path = NavigationPath()
            } else {
                var newPath = NavigationPath()
                if let route { newPath.append(route) }
                path = newPath
            }
        }
    }

    /// Une image reçue par le partage attend : le scanner s'ouvre dessus et la
    /// prend à son apparition (voir ``ScannerView``).
    private func openSharedImageIfAny() {
        guard SharedImageInbox.hasPending(), !SharedImageRouting.scannerIsOpen else { return }
        path.append(Route.scanner)
    }

    /// Une partie reçue par « Partager › ChessLab » attend (01/12/2026) : elle se range dans la bibliothèque et
    /// l'analyse s'ouvre dessus ; un fichier de PLUSIEURS parties est une base, la bibliothèque s'ouvre à la place.
    private func openSharedPGNIfAny() {
        guard SharedPGNInbox.hasPending(), let text = SharedPGNInbox.take() else { return }
        let games = PGNSanitizer.splitIntoGames(text)
        let container = modelContext.container
        Task.detached { _ = await GameLibraryService.importPGNCollection(text: text, container: container) }
        if games.count > 1 {
            path.append(Route.analysisLibrary)
        } else if let first = games.first {
            let candidate = PGNSanitizer.sanitize(first)
            if PGNLoader.game(from: candidate) != nil { path.append(Route.activeAnalysis(.pgn(candidate))) }
        }
    }

    // MARK: Ossature iPhone (pile + grille)

    /// iPhone (et iPad en multitâche étroit) : pile classique, grille de modes
    /// en racine — le header maison remplace le grand titre système.
    private var stackBody: some View {
        NavigationStack(path: $path) {
            iPhoneHome
                .appBackground()
                .scrollContentBackground(.hidden)
                .background(engineInstanceMarker)
                // Pas de barre de navigation à l'accueil (01/12/2026) : elle réservait une rangée entière pour trois
                // boutons que l'en-tête porte désormais à côté du logo (voir ``homeHeader(compact:tools:)``). Les
                // écrans empilés gardent la leur. Au passage, les boutons ne suivent plus la barre VERTICALE de
                // l'écran extérieur du Duo (constaté le 13/10/2026) : ils sont dans le contenu.
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { destination(for: $0) }
        }
    }

    // MARK: Ossature iPad / Mac (barre latérale + détail)

    /// iPad plein écran & Mac : barre latérale des modes (+ suivi) et une
    /// colonne de détail qui enracine le mode choisi et empile son flux. La
    /// grille de tuiles laisse place à une navigation persistante, mieux
    /// adaptée au grand écran (Axe A de la roadmap v2).
    private var splitBody: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebar
        } detail: {
            NavigationStack(path: $path) {
                detailRoot
                    .appBackground()
                    .scrollContentBackground(.hidden)
                    .navigationDestination(for: Route.self) { route in
                        destination(for: route)
                            .reportsBoardScreen(route.showsBoard, to: boardScreens)
                    }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newSize in
            splitSize = newSize
            splitTransitionAt = .now
        }
        .onAppear { splitTransitionAt = .now }
        .onChange(of: sidebarShouldCollapse, initial: true) { _, collapse in
            applySidebarPolicy(collapse: collapse)
        }
        // Pendant une transition d'ossature — lancement, iPhone Duo qu'on
        // ouvre (la pile compacte cède la place à la barre latérale), fenêtre
        // redimensionnée —, le système RÉÉCRIT la visibilité des colonnes
        // juste après notre repli, et la barre revenait sur un échiquier
        // serré : plateau retombé à ~350 pt en rouvrant le Duo sur une partie
        // (13/10/2026). Une réécriture dans la seconde qui suit une
        // transition est donc annulée, une fois. Un appui de l'utilisateur
        // sur le bouton de la barre arrive bien après, et reste respecté.
        .onChange(of: columnVisibility) { _, newValue in
            guard newValue != .detailOnly, sidebarShouldCollapse,
                  Date.now.timeIntervalSince(splitTransitionAt) < 1 else { return }
            splitTransitionAt = .distantPast
            columnVisibility = .detailOnly
            sidebarAutoCollapsed = true
        }
    }

    private var sidebarShouldCollapse: Bool {
        BoardSidebarPolicy.collapsesSidebar(showsBoard: boardScreens.showsBoard, size: splitSize)
    }

    /// Replie la barre en arrivant sur un échiquier trop serré, la rend en
    /// repartant — seulement si c'est nous qui l'avions repliée.
    private func applySidebarPolicy(collapse: Bool) {
        if collapse {
            guard columnVisibility != .detailOnly else { return }
            columnVisibility = .detailOnly
            sidebarAutoCollapsed = true
        } else if sidebarAutoCollapsed {
            sidebarAutoCollapsed = false
            columnVisibility = .all
        }
    }

    private var sidebar: some View {
        List(selection: $sidebarSelection) {
            Section {
                sidebarLabel(.home, "Accueil", "house.fill", Theme.accent, accessibilityID: "sidebar_home")
            }
            // Reprise EN HAUT et PERSISTANTE (au-dessus des modes) : sur iPad,
            // le tableau de bord de détail disparaît dès qu'on choisit un mode ;
            // la reprise, elle, doit rester accessible quoi qu'on regarde.
            if let resumableGame {
                Section {
                    Button {
                        // Vide la pile de détail puis montre la partie reprise
                        // (indépendant du mode éventuellement sélectionné).
                        path = NavigationPath()
                        switch resumableGame {
                        case let .vsEngine(autosave): path.append(Route.resumedGame(autosave))
                        case let .twoPlayer(autosave): path.append(Route.resumedTwoPlayerGame(autosave))
                        }
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Reprendre la partie en cours")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Text("\(resumableGame.moveCount) coup(s) joué(s)")
                                    .font(.caption)
                                    .foregroundStyle(Theme.textSecondary)
                                if let resumableOrigin {
                                    Text("Dernier coup joué sur votre \(resumableOrigin)")
                                        .font(.caption2)
                                        .foregroundStyle(Theme.textTertiary)
                                }
                            }
                        } icon: {
                            Image(systemName: "play.circle.fill")
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("resumeGame")
                }
            }
            Section("Modes") {
                sidebarLabel(.vsEngine, "Contre l'ordinateur", "cpu", Theme.accent, discoverySpot: .playTile)
                sidebarLabel(.twoPlayer, "Deux joueurs", "person.2.fill", Theme.info)
                sidebarLabel(.puzzles, "Puzzles", "puzzlepiece.fill", Theme.violet, discoverySpot: .puzzlesTile)
                sidebarLabel(
                    .openings, "Ouvertures", "books.vertical.fill", Theme.info,
                    accessibilityID: "sidebar_openings"
                )
                sidebarLabel(.endgames, "Finales", "crown.fill", Theme.rose)
                sidebarLabel(.visualization, "Visualisation", "eye", Theme.teal, accessibilityID: "sidebar_visualization")
                sidebarLabel(.guessTheMove, "Coup de maître", AppSymbol.masterstroke, Theme.gold, accessibilityID: "sidebar_guessTheMove", discoverySpot: .guessTile)
                sidebarLabel(.analysis, "Analyser", "chart.xyaxis.line", Theme.warning)
                sidebarLabel(.laboratory, "Laboratoire", "flask", Theme.violet)
                sidebarLabel(.variants, "Variantes", "die.face.5.fill", Theme.accent, accessibilityID: "sidebar_variants", discoverySpot: .variantsTile)
            }
            Section("Suivi") {
                // Mêmes teintes qu'en barre d'outils iPhone : le même bouton
                // portait deux couleurs selon l'appareil — Progression était
                // verte ici et grise là, l'aide l'inverse.
                sidebarLabel(.progression, "Progression", "chart.bar.xaxis", Theme.info)
                sidebarLabel(.settings, "Réglages", "gearshape.fill", Theme.gold)
                sidebarLabel(.help, "Aide", "questionmark.circle", Theme.accent, discoverySpot: .helpButton)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .background(engineInstanceMarker)
        .navigationTitle("ChessLab")
        // Changer de mode repart d'un flux neuf (la pile de détail est vidée) :
        // sélectionner « Puzzles » depuis une analyse ne doit pas laisser les
        // écrans d'analyse empilés dessous.
        .onChange(of: sidebarSelection) { _, _ in path = NavigationPath() }
    }

    private func sidebarLabel(
        _ item: SidebarItem, _ title: LocalizedStringKey, _ icon: String, _ tint: Color,
        accessibilityID: String? = nil, discoverySpot: DiscoverySpot? = nil
    ) -> some View {
        Label {
            Text(title)
        } icon: {
            // La barre latérale de l'iPad ne trouve pas un symbole de l'app passé par son nom (`Image(_:)`) : rien ne
            // s'affiche et le journal dit « No image named 'masterstroke' » (30/11/2026). On lui donne l'image toute faite.
            if AppSymbol.custom.contains(icon), let image = UIImage(named: icon) {
                Image(uiImage: image).renderingMode(.template).foregroundStyle(tint)
            } else {
                Image(symbol: icon).foregroundStyle(tint)
            }
        }
        .discoveryAnchor(ifPresent: discoverySpot)
        .tag(item)
        // Identifiant facultatif : les tests d'interface iPad n'ont pas de
        // tuile à viser (la grille laisse place à la barre latérale) et un
        // repérage par LIBELLÉ casserait au premier changement de langue.
        .accessibilityIdentifier(accessibilityID ?? "")
    }

    /// Racine de la colonne de détail selon la sélection — réutilise le mapping
    /// ``destination(for:)`` (l'écran d'entrée de chaque mode), ou le tableau de
    /// bord d'accueil quand rien n'est sélectionné.
    @ViewBuilder
    private var detailRoot: some View {
        switch sidebarSelection {
        case .vsEngine: destination(for: .newGame)
        case .twoPlayer: destination(for: .twoPlayerSetup)
        case .puzzles: destination(for: .puzzleQueue)
        case .openings: destination(for: .openingList)
        case .endgames: destination(for: .endgameList)
        case .visualization: destination(for: .visualization)
        case .guessTheMove: destination(for: .guessTheMove(nil))
        case .analysis: destination(for: .analysisEntry)
        case .laboratory: destination(for: .labSetup(startFEN: nil))
        case .variants: destination(for: .variantsHub)
        case .progression: destination(for: .progression)
        case .settings: destination(for: .settings)
        case .help: destination(for: .help)
        case .home, nil: iPadDashboard
        }
    }

    /// Tableau de bord d'accueil (colonne de détail, aucune sélection) :
    /// modes, progression, parties récentes — borné en largeur pour rester
    /// lisible sur un très grand écran.
    ///
    /// La grille des modes DOUBLE la barre latérale, et c'est voulu : sans
    /// elle, une installation neuve (Mac surtout) montrait un logo et une
    /// carte de progression vide flottant dans une fenêtre noire — la barre
    /// latérale liste, elle n'accueille pas. Le patron est celui des apps
    /// système (App Store, Musique) : barre latérale pour naviguer, panneau
    /// pour lancer. Trois colonnes au plus dans les 680 pt (tuiles
    /// ``ModeGridMetrics/minTileRegular``, libellés longs).
    private var iPadDashboard: some View {
        ScrollViewReader { discoveryProxy in
            iPadDashboardScroll
                .discoveryAutoScroll(using: discoveryProxy)
        }
    }

    /// Une fenêtre LARGE et BASSE — l'écran intérieur de l'iPhone Duo en paysage (≈ 951 × 669 pt), un iPad
    /// mini en paysage sans barre latérale : les quatre grandes tuiles prenaient toute la hauteur, « Plus »
    /// passait sous le pli et la droite restait vide (retour du 16/11/2026). On y élargit la colonne et l'on
    /// range chaque étage sur UNE rangée de tuiles basses : tout tient sans défiler.
    private var isWideLowDashboard: Bool {
        dashboardSize.width >= 860 && dashboardSize.height > 0 && dashboardSize.height < 760
    }

    private var iPadDashboardScroll: some View {
        let wideLow = isWideLowDashboard
        return ScrollView {
            VStack(alignment: .leading, spacing: wideLow ? 16 : 22) {
                homeHeader(compact: wideLow)
                if persistenceHealth.showsBanner { persistenceBanner }
                if seedingState.isSeeding { seedingBanner }
                syncHomeCard
                // La reprise vit désormais en HAUT de la barre latérale
                // (persistante) — voir `sidebar` — pour ne pas doublonner ici.
                todayCard(resume: nil)
                modesSection(minTile: ModeGridMetrics.minTileRegular, shortSubtitles: true, metrics: HomeTileMetrics.make(width: dashboardSize.width, height: dashboardSize.height))
                homeProgressCard
                if !recentGames.isEmpty { recentGamesSection }
            }
            .padding(wideLow ? 24 : 28)
            .frame(maxWidth: wideLow ? 900 : 680, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            proxy.size
        } action: { newSize in
            dashboardSize = newSize
        }
        .appBackground()
        // Le damier fantôme ne vit QUE sur ce tableau de bord : c'est le seul
        // écran dont le contenu, borné à 680 pt de large, laisse une grande
        // surface nue sur un iPad ou une fenêtre Mac. Ailleurs — un écran de
        // jeu, une liste — il n'y a pas de vide à meubler, et il ne serait
        // que du bruit.
        .background(BoardGhost())
        .scrollContentBackground(.hidden)
    }

    /// Mapping route → écran, PARTAGÉ par la pile iPhone et la colonne de
    /// détail iPad/Mac (``NavigationSplitView``) : une seule source de vérité
    /// pour la navigation, quelle que soit l'ossature.
    @ViewBuilder
    private func destination(for route: Route) -> some View {
                switch route {
                case .newGame:
                    NewGameSetupView(onResume: { autosave in
                        // La partie en cours, depuis l'écran de réglages : on repart d'une pile
                        // vide (iPhone : l'accueil ; iPad : la racine de détail).
                        path = NavigationPath()
                        path.append(Route.resumedGame(autosave))
                    }) { settings in
                        // Remplace l'écran de réglages par la partie. En pile
                        // (iPhone) il est empilé ; en racine de détail (iPad) la
                        // pile est vide — d'où la garde, sinon `removeLast`
                        // plante sur une pile vide.
                        startNewGame(settings, replacingCurrent: true)
                    }

                case let .continueVsStockfish(fen):
                    // Même écran que « Nouvelle partie », pré-rempli avec la
                    // position atteinte : le joueur règle l'Elo puis lance.
                    NewGameSetupView(initialFEN: fen, onResume: { autosave in
                        path = NavigationPath()
                        path.append(Route.resumedGame(autosave))
                    }) { settings in
                        startNewGame(settings)
                    }

                case let .activeGame(settings):
                    ActiveGameHost(settings: settings, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                        refreshResumableGame()
                    } onAnalyze: { pgn in
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    } onAnalyzePosition: { fen in
                        // EMPILÉ au-dessus de la partie, qui reste vivante en
                        // dessous : le retour la retrouve telle quelle.
                        path.append(Route.activeAnalysis(.fen(fen)))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onOpenTwoPlayer: { fen in
                        path.append(Route.continueTwoPlayer(fen))
                    }

                case let .resumedGame(autosave):
                    ResumedGameHost(autosave: autosave, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                        refreshResumableGame()
                    } onAnalyze: { pgn in
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    } onAnalyzePosition: { fen in
                        path.append(Route.activeAnalysis(.fen(fen)))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onOpenTwoPlayer: { fen in
                        path.append(Route.continueTwoPlayer(fen))
                    }
                    // Une AUTRE sauvegarde à la même place de la pile (« Rattraper » une partie reprise) doit
                    // donner un AUTRE écran : sans cette identité, SwiftUI gardait l'hôte et son modèle de
                    // vue, et l'échiquier restait sur l'ancienne position (essai sur deux iPhone, 16/11/2026).
                    .id(sessionKey(for: route))

                case .twoPlayerSetup:
                    TwoPlayerSetupView(onResume: { autosave in
                        path = NavigationPath()
                        path.append(Route.resumedTwoPlayerGame(autosave))
                    }) { settings in
                        startNewTwoPlayerGame(settings, replacingCurrent: true)
                    }

                case let .continueTwoPlayer(fen):
                    // Même écran, pré-rempli avec la position atteinte — miroir
                    // de `.continueVsStockfish`.
                    TwoPlayerSetupView(initialFEN: fen, onResume: { autosave in
                        path = NavigationPath()
                        path.append(Route.resumedTwoPlayerGame(autosave))
                    }) { settings in
                        startNewTwoPlayerGame(settings)
                    }

                case let .activeTwoPlayerGame(settings):
                    TwoPlayerActiveGameHost(settings: settings, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                        refreshResumableGame()
                    } onAnalyze: { pgn in
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    } onRematch: { newSettings in
                        twoPlayerRematch(with: newSettings)
                    } onAnalyzePosition: { fen in
                        path.append(Route.activeAnalysis(.fen(fen)))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onPlayVsEngine: { fen in
                        path.append(Route.continueVsStockfish(fen))
                    }

                case let .resumedTwoPlayerGame(autosave):
                    TwoPlayerResumedGameHost(autosave: autosave, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                        refreshResumableGame()
                    } onAnalyze: { pgn in
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    } onRematch: { newSettings in
                        twoPlayerRematch(with: newSettings)
                    } onAnalyzePosition: { fen in
                        path.append(Route.activeAnalysis(.fen(fen)))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onPlayVsEngine: { fen in
                        path.append(Route.continueVsStockfish(fen))
                    }
                    // Voir `.resumedGame` : une autre sauvegarde, un autre écran.
                    .id(sessionKey(for: route))

                case .analysisEntry:
                    AnalysisEntryView { source in
                        path.append(Route.activeAnalysis(source))
                    } onOpenLibrary: {
                        path.append(Route.analysisLibrary)
                    } onOpenPositionEditor: {
                        path.append(Route.positionEditor(nil))
                    } onOpenScanner: {
                        path.append(Route.scanner)
                    } onOpenOnlineImport: {
                        path.append(Route.onlineImport)
                    }

                case .onlineImport:
                    OnlineImportView { scope in
                        path.append(Route.libraryFolder(scope))
                    } onAnalyze: { pgn in
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    }

                case .analysisLibrary:
                    LibraryHomeView { scope in
                        path.append(scope == .all ? Route.libraryFolder(.all) : Route.libraryFolder(scope))
                    } onOpenOnlineImport: {
                        path.append(Route.onlineImport)
                    }

                case let .libraryFolder(scope):
                    LibraryFolderView(scope: scope) { source in
                        path.append(Route.activeAnalysis(source))
                    } onGuess: { pgn in
                        path.append(Route.guessTheMove(pgn))
                    } onOpenFolder: { next in
                        path.append(Route.libraryFolder(next))
                    }

                case let .activeAnalysis(source):
                    AnalysisHost(source: source, sessionKey: sessionKey(for: route)) { fen in
                        startNewGame(playFromPosition(fen))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    }

                case let .missedMates(pgn):
                    AnalysisHost(source: .pgn(pgn), sessionKey: sessionKey(for: route), findsMissedMates: true) { fen in
                        startNewGame(playFromPosition(fen))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    }

                case let .positionEditor(initialFEN):
                    // Le FEN sortant est déjà passé par `FENValidator` côté
                    // éditeur (actions désactivées tant qu'il est invalide) :
                    // aucune position illégale ne peut atteindre le moteur.
                    PositionEditorView(
                        initialFEN: initialFEN,
                        exit: .standalone(
                            onPlay: { fen in startNewGame(playFromPosition(fen)) },
                            onAnalyze: { fen in path.append(Route.activeAnalysis(.fen(fen))) },
                            onUseAsLabStart: { fen in path.append(Route.labSetup(startFEN: fen)) }
                        )
                    )

                case .scanner:
                    // Tout FEN sortant a été validé par l'écran de
                    // confirmation (actions désactivées tant qu'il est
                    // invalide) : aucune position illégale n'atteint le moteur.
                    ScannerView(
                        exit: .standalone(
                            onPlay: { fen in startNewGame(playFromPosition(fen)) },
                            onAnalyze: { fen in path.append(Route.activeAnalysis(.fen(fen))) },
                            onUseAsLabStart: { fen in path.append(Route.labSetup(startFEN: fen)) }
                        )
                    )

                case .variantsHub:
                    VariantsHubView {
                        path.append(Route.chess960Setup)
                    } onOpenFairyVariant: { variant in
                        path.append(Route.fairyVariantSetup(variant.id))
                    } onOpenEngineLegalityVariant: { variant in
                        path.append(Route.engineLegalitySetup(variant.id))
                    } onOpenStolenMove: {
                        path.append(Route.stolenMoveSetup)
                    } onOpenDuckChess: {
                        path.append(Route.duckChessSetup)
                    }

                case .chess960Setup:
                    Chess960SetupView { settings in
                        startNewChess960Game(settings)
                    }

                case let .fairyVariantSetup(variantID):
                    if let variant = FairyVariant.all.first(where: { $0.id == variantID }) {
                        FairyVariantSetupView(variant: variant) { settings in
                            path.append(Route.activeFairyVariantGame(variantID: variantID, settings: settings))
                        }
                    }

                case let .activeFairyVariantGame(variantID, settings):
                    if let variant = FairyVariant.all.first(where: { $0.id == variantID }) {
                        FairyVariantActiveGameHost(variant: variant, settings: settings, sessionKey: sessionKey(for: route)) {
                            path = NavigationPath()
                        } onAnalyze: { seed in
                            path.append(Route.activeVariantAnalysis(seed))
                        }
                    }

                case let .engineLegalitySetup(variantID):
                    if let variant = EngineLegalityVariant.all.first(where: { $0.id == variantID }) {
                        FairyVariantSetupView(variant: variant) { settings in
                            path.append(Route.activeEngineLegalityGame(variantID: variantID, settings: settings))
                        }
                    }

                case let .activeEngineLegalityGame(variantID, settings):
                    if let variant = EngineLegalityVariant.all.first(where: { $0.id == variantID }) {
                        EngineLegalityActiveGameHost(variant: variant, settings: settings, sessionKey: sessionKey(for: route)) {
                            path = NavigationPath()
                        } onAnalyze: { seed in
                            path.append(Route.activeVariantAnalysis(seed))
                        }
                    }

                case let .activeVariantAnalysis(seed):
                    VariantAnalysisActiveGameHost(seed: seed, sessionKey: sessionKey(for: route))

                case .duckChessSetup:
                    // L'écran de réglages COMMUN, comme les autres variantes :
                    // couleur, force du moteur, cadence, indice, alerte gaffe.
                    FairyVariantSetupView(variant: DuckChessVariant.shared) { settings in
                        path.append(Route.activeDuckChessGame(settings))
                    }

                case let .activeDuckChessGame(settings):
                    DuckChessActiveGameHost(settings: settings, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                    } onAnalyze: { seed in
                        path.append(Route.activeDuckChessAnalysis(seed))
                    }

                case let .activeDuckChessAnalysis(seed):
                    DuckChessAnalysisActiveGameHost(seed: seed, sessionKey: sessionKey(for: route))

                case .stolenMoveSetup:
                    FairyVariantSetupView(variant: StolenMoveVariant.shared) { settings in
                        path.append(Route.activeStolenMoveGame(settings))
                    }

                case let .activeStolenMoveGame(settings):
                    StolenMoveActiveGameHost(settings: settings, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                    } onAnalyze: { seed in
                        path.append(Route.activeVariantAnalysis(seed))
                    }

                case let .activeChess960Game(settings):
                    Chess960ActiveGameHost(settings: settings, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                    } onOpenTwoPlayer: { fen in
                        startNewChess960TwoPlayerGame(fromFEN: fen)
                    } onAnalyze: { pgn in
                        path.append(Route.activeChess960Analysis(pgn))
                    }

                case let .activeChess960TwoPlayerGame(settings):
                    Chess960TwoPlayerActiveGameHost(settings: settings, sessionKey: sessionKey(for: route)) {
                        path = NavigationPath()
                    } onAnalyze: { pgn in
                        path.append(Route.activeChess960Analysis(pgn))
                    }

                case let .activeChess960Analysis(pgn):
                    Chess960AnalysisActiveGameHost(pgn: pgn, sessionKey: sessionKey(for: route))

                case .puzzleQueue:
                    PuzzleQueueView { filter in
                        path.append(Route.activePuzzleSession(filter))
                    } onOpenLab: {
                        path.append(Route.labSetup(startFEN: nil))
                    } onPlayVsEngine: {
                        path.append(Route.newGame)
                    } onOpenTwoPlayer: {
                        path.append(Route.twoPlayerSetup)
                    } onOpenWoodpecker: { id in
                        path.append(Route.woodpecker(id))
                    } onStartRush: {
                        // Une NOUVELLE série à chaque entrée : la précédente (bilan compris) est oubliée.
                        sessionStore.remove(sessionKey(for: .puzzleRush))
                        path.append(Route.puzzleRush)
                    } onOpenMistakes: {
                        path.append(Route.myMistakes)
                    }

                case .myMistakes:
                    MyMistakesView { filter in
                        path.append(Route.activePuzzleSession(filter))
                    } onOpenList: {
                        path.append(Route.ownPuzzles)
                    }

                case .ownPuzzles:
                    OwnPuzzlesView { filter in
                        // Une NOUVELLE tentative à chaque toucher : sans cet oubli, le coffre rendrait le puzzle
                        // déjà résolu de la fois précédente (même filtre, donc même clé).
                        let next = Route.activePuzzleSession(filter)
                        sessionStore.remove(sessionKey(for: next))
                        path.append(next)
                    }

                case .visualization:
                    VisualizationHost(sessionKey: sessionKey(for: route))

                case let .guessTheMove(initialPGN):
                    GuessTheMoveExplorerView(initialPGN: initialPGN, onStart: { pgn, settings in
                        // Une NOUVELLE partie à chaque départ : la précédente (bilan compris) est oubliée.
                        // Et une partie interrompue de la même partie est abandonnée (« Commencer », pas « Reprendre »).
                        GuessProgressStore.shared.remove(key: GuessScores.key(pgn: pgn))
                        let next = Route.guessPlay(pgn: pgn, settings: settings)
                        sessionStore.remove(sessionKey(for: next))
                        path.append(next)
                    }, onResume: { progress in
                        // La partie interrompue, relue depuis sa sauvegarde (voir `GuessTheMoveHost.makeModel`).
                        let next = Route.guessPlay(pgn: progress.pgn, settings: progress.settings)
                        sessionStore.remove(sessionKey(for: next))
                        path.append(next)
                    }, onOpenStats: { path.append(Route.guessStats) })
                    // Ouvert une fois : la tuile perd sa pastille « Nouveau ».
                    .onAppear { HomeLiveInfo.markGuessSeen() }

                case .guessStats:
                    GuessStatsView()

                case let .guessPlay(pgn, settings):
                    // Le menu « Modes » EMPILE sa destination : le retour retrouve la partie en cours (SessionStore).
                    GuessTheMoveHost(pgn: pgn, settings: settings, sessionKey: sessionKey(for: route), onSwitch: GuessSwitch(
                        playVsEngine: { path.append(Route.continueVsStockfish($0)) },
                        twoPlayer: { path.append(Route.continueTwoPlayer($0)) },
                        analyzePosition: { path.append(Route.activeAnalysis(.fen($0))) },
                        lab: { path.append(Route.labSetup(startFEN: $0)) }
                    )) { pgn in
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    }

                case .puzzleRush:
                    PuzzleRushHost(sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    } onAnalyze: { fen in
                        path.append(Route.activeAnalysis(.fen(fen)))
                    }

                case let .woodpecker(id):
                    WoodpeckerHost(programID: id, sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onPlayVsEngine: { fen in
                        path.append(Route.continueVsStockfish(fen))
                    } onOpenTwoPlayer: { fen in
                        path.append(Route.continueTwoPlayer(fen))
                    } onAnalyzePosition: { fen in
                        path.append(Route.activeAnalysis(.fen(fen)))
                    }

                case let .activePuzzleSession(filter):
                    PuzzleSessionHost(filter: filter, sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    } onViewSourceGame: { pgn in
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onPlayVsEngine: { fen in
                        path.append(Route.continueVsStockfish(fen))
                    } onOpenTwoPlayer: { fen in
                        path.append(Route.continueTwoPlayer(fen))
                    } onAnalyzePosition: { fen in
                        // EMPILÉ au-dessus du puzzle : le retour le retrouve tel quel (voir ``SessionStore``).
                        path.append(Route.activeAnalysis(.fen(fen)))
                    }

                case .endgameList:
                    EndgameListView { courseID in
                        path.append(Route.endgameReader(courseID))
                    } onReview: {
                        path.append(Route.openingTrainDaily)
                    } onOpenLab: {
                        path.append(Route.labSetup(startFEN: nil))
                    } onPlayVsEngine: {
                        path.append(Route.newGame)
                    } onOpenTwoPlayer: {
                        path.append(Route.twoPlayerSetup)
                    }

                case let .endgameFreeTrain(courseID):
                    EndgameFreeTrainHost(courseID: courseID, sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    }

                case .openingList:
                    OpeningListView { courseID in
                        path.append(Route.openingLabsReader(courseID))
                    } onEdit: { courseID in
                        path.append(Route.openingEditor(courseID))
                    } onOpenLab: {
                        path.append(Route.labSetup(startFEN: nil))
                    } onPlayVsEngine: {
                        path.append(Route.newGame)
                    } onOpenTwoPlayer: {
                        path.append(Route.twoPlayerSetup)
                    }

                case let .openingLabsReader(courseID):
                    OpeningReaderHost(courseID: courseID, sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    } onTrain: { linePath in
                        path.append(Route.openingTrainLine(courseID, path: linePath))
                    } onContinueVsStockfish: { fen in
                        path.append(Route.continueVsStockfish(fen))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onOpenTwoPlayer: { fen in
                        path.append(Route.continueTwoPlayer(fen))
                    }

                case let .openingEditor(courseID):
                    OpeningEditorHost(courseID: courseID) {
                        path.removeLast()
                    }

                case let .endgameReader(courseID):
                    EndgameReaderHost(courseID: courseID, sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    } onTrain: { linePath in
                        path.append(Route.openingTrainLine(courseID, path: linePath))
                    } onContinueVsStockfish: { fen in
                        path.append(Route.continueVsStockfish(fen))
                    } onOpenLab: { fen in
                        path.append(Route.labSetup(startFEN: fen))
                    } onOpenTwoPlayer: { fen in
                        path.append(Route.continueTwoPlayer(fen))
                    } onFreeTrain: {
                        path.append(Route.endgameFreeTrain(courseID))
                    }

                case .openingTrainSession:
                    OpeningTrainHost(
                        mode: .daily, sessionKey: sessionKey(for: route),
                        reviewLimit: max(1, DailySessionBuilder.openingsCap - TrainingDays.openingsReviewedToday())
                    ) { path.removeLast() }

                case .openingTrainDaily:
                    OpeningTrainHost(mode: .daily, sessionKey: sessionKey(for: route)) { path.removeLast() }

                case let .openingTrainLine(courseID, linePath):
                    OpeningTrainHost(
                        mode: .fullLine(courseID: courseID, path: linePath), sessionKey: sessionKey(for: route)
                    ) { path.removeLast() }

                case let .labSetup(startFEN):
                    LabSetupView(startFEN: startFEN) { settings in
                        path.append(Route.activeLab(settings))
                    } onResume: { state in
                        path.append(Route.resumedLab(state))
                    }

                case let .activeLab(settings):
                    LabHost(settings: settings, resumeState: nil, sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    } onAnalyze: { pgn in
                        path.append(Self.analysisRoute(forLabPGN: pgn))
                    }

                case let .resumedLab(state):
                    LabHost(settings: nil, resumeState: state, sessionKey: sessionKey(for: route)) {
                        path.removeLast()
                    } onAnalyze: { pgn in
                        path.append(Self.analysisRoute(forLabPGN: pgn))
                    }

                case .settings:
                    // Routage dans HomeView, comme partout ailleurs : l'écran
                    // ne fait que remonter l'intention.
                    SettingsView(
                        onOpenHelp: { path.append(Route.help) },
                        onOpenLicenses: { path.append(Route.licenses) },
                        onOpenSources: { path.append(Route.openingsSources) }
                    )

                case .dailySession:
                    DailySessionView(
                        // Chaque entrée dans « Ouvertures à revoir » repart d'une séance NEUVE : le coffre garde sinon le
                        // modèle de la visite précédente (le coffre ne se vide que quand la pile est vide, et ici l'écran
                        // « Séance du jour » la maintient), donc un écran « terminé » périmé, sans position due servie.
                        onOpenOpenings: {
                            sessionStore.remove(sessionKey(for: .openingTrainSession))
                            path.append(Route.openingTrainSession)
                        },
                        onOpenPuzzles: { filter in path.append(Route.activePuzzleSession(filter)) },
                        onOpenEndgame: { id in path.append(Route.endgameFreeTrain(id)) },
                        onOpenWoodpecker: { id in path.append(Route.woodpecker(id)) },
                        onOpenMedals: { path.append(Route.medals) }
                    )

                case .progression:
                    ProgressionView(onTrainTheme: { theme in
                        // « Travailler ce thème » : ouvre une série de
                        // puzzles filtrée sur le thème faible désigné.
                        path.append(Route.activePuzzleSession(PuzzleSessionFilter(theme: theme)))
                    }, onOpenGuessStats: { path.append(Route.guessStats) }, onOpenMedals: { path.append(Route.medals) })

                case .medals:
                    MedalsView()

                case .help:
                    HelpView { destination in
                        switch destination {
                        case .analysis: path.append(Route.analysisEntry)
                        case .positionEditor: path.append(Route.positionEditor(nil))
                        case .puzzles: path.append(Route.puzzleQueue)
                        case .settings: path.append(Route.settings)
                        }
                    }

                case .licenses:
                    LicensesView()

                case .openingsSources:
                    SourcesView()
                }
    }

    /// Où ouvre « Analyser la dernière partie » du Laboratoire : une partie de
    /// Chess960 va à SON analyse (le roque et la position de départ n'existent
    /// pas pour celle des échecs classiques), les autres à l'analyse ordinaire.
    private static func analysisRoute(forLabPGN pgn: String) -> Route {
        pgn.contains("[Variant \"Chess960\"]") ? .activeChess960Analysis(pgn) : .activeAnalysis(.pgn(pgn))
    }

    /// Clé de session d'une route — voir ``SessionStore``.
    ///
    /// La route EST l'identité de l'écran : même route, même partie. Deux
    /// analyses de PGN différents ont des routes différentes, donc des
    /// sessions distinctes. Une seule fonction pour les douze hôtes, plutôt
    /// qu'une dérivation par type de charge utile.
    private func sessionKey(for route: Route) -> String {
        String(describing: route)
    }

    /// Démarrer une NOUVELLE partie contre l'ordinateur.
    ///
    /// C'est ICI, à l'intention explicite de l'utilisateur, que
    /// l'autosauvegarde précédente est effacée — et non dans
    /// `PlayViewModel.init`, où toute reconstruction de vue la détruisait
    /// (voir ``SessionStore``). Tous les points de départ passent par cette
    /// porte : nouvelle partie, position d'éditeur, scan, analyse, revanche.
    private func startNewGame(_ settings: PlayGameSettings, replacingCurrent: Bool = false) {
        AutosaveStore.clearPlay()
        sessionStore.remove(sessionKey(for: .activeGame(settings)))
        if replacingCurrent, !path.isEmpty { path.removeLast() }
        path.append(Route.activeGame(settings))
    }

    /// Idem pour le Chess960 — pas d'autosauvegarde à purger ici (lot 2/3),
    /// seulement la session éventuellement stagnante.
    private func startNewChess960Game(_ settings: Chess960Settings) {
        sessionStore.remove(sessionKey(for: .activeChess960Game(settings)))
        path.append(Route.activeChess960Game(settings))
    }

    /// Débranchement « Deux joueurs » depuis une partie Chess960 en cours :
    /// pas d'écran de réglages, la position affichée EST le départ — les
    /// deux noms restent les défauts (« Blancs »/« Noirs »), modifiables
    /// nulle part pour l'instant (aucun écran de réglages Chess960 à deux
    /// n'existe encore, ce mode n'étant atteignable que par débranchement).
    private func startNewChess960TwoPlayerGame(fromFEN fen: String) {
        let settings = Chess960TwoPlayerSettings(startFEN: fen)
        sessionStore.remove(sessionKey(for: .activeChess960TwoPlayerGame(settings)))
        path.append(Route.activeChess960TwoPlayerGame(settings))
    }

    /// Idem pour le mode deux joueurs.
    private func startNewTwoPlayerGame(
        _ settings: TwoPlayerGameSettings, replacingCurrent: Bool = false
    ) {
        AutosaveStore.clearTwoPlayer()
        sessionStore.remove(sessionKey(for: .activeTwoPlayerGame(settings)))
        if replacingCurrent, !path.isEmpty { path.removeLast() }
        path.append(Route.activeTwoPlayerGame(settings))
    }


    private func twoPlayerRematch(with settings: TwoPlayerGameSettings) {
        startNewTwoPlayerGame(settings, replacingCurrent: true)
    }

    private func playFromPosition(_ fen: String) -> PlayGameSettings {
        var settings = PlaySettingsStore.load() ?? .default
        settings.startFEN = fen
        if let position = Position(fen: fen) {
            settings.colorChoice = (position.sideToMove == .white ? PlayerColorChoice.white : .black).rawValue
        }
        return settings
    }

    private func refreshResumableGame() {
        let vsEngine = AutosaveStore.loadPlay().map(ResumableGame.vsEngine)
        let twoPlayer = AutosaveStore.loadTwoPlayer().map(ResumableGame.twoPlayer)

        switch (vsEngine, twoPlayer) {
        case (nil, nil):
            resumableGame = nil
        case let (.some(game), nil):
            resumableGame = game
        case let (nil, .some(game)):
            resumableGame = game
        case let (.some(a), .some(b)):
            resumableGame = a.savedAt > b.savedAt ? a : b
        }
        let origin: String? = switch resumableGame {
        case .vsEngine: SyncedAutosave.play.origin()
        case .twoPlayer: SyncedAutosave.twoPlayer.origin()
        case nil: nil
        }
        resumableOrigin = origin.map { DeviceModelName.display($0) }
    }

    private func refreshSyncInvitation() {
        syncInvitation = CloudDeviceRegistry.live.invitation(dismissed: CloudDevices.dismissed)
    }

    /// La synchro, à l'accueil : la proposer quand un autre appareil l'a déjà, ou rappeler la dernière
    /// étape quand elle attend un relancement. Jamais pendant la visite guidée.
    @ViewBuilder private var syncHomeCard: some View {
        if !discoveryTour.isActive {
            if let syncInvitation {
                CloudSyncInvitationCard(device: syncInvitation) {
                    cloudSyncEnabled = true
                    KeyValueSyncSwitch.apply()
                    self.syncInvitation = nil
                    // La base suit sans relancer l'app (écran de passage, puis les Réglages). Si quelque
                    // chose la retient, le rappel ci-dessous et ses gestes prennent le relais.
                    Task { await StoreHost.shared.followSyncSwitch() }
                } onDismiss: {
                    CloudDevices.dismissInvitation(from: syncInvitation)
                    self.syncInvitation = nil
                }
            } else if cloudSyncEnabled, !CloudSyncSettingsStore.activeAtLaunch, !SessionDegradation.isInMemory {
                CloudRestartReminderCard { showsSyncRestartSheet = true }
            }
        }
    }

    // MARK: Dispositions iPhone / iPad

    /// iPhone : tout défile dans une seule colonne (inchangé).
    /// Espacements resserrés sur les petits iPhone.
    ///
    /// Sur un SE (375 × 667 pt), l'en-tête et ses marges mangeaient plus de la
    /// moitié de la hauteur avant la première tuile : deux rangées et demie
    /// visibles, Laboratoire et Variantes sous le pli. Les classes de taille
    /// ne distinguent pas un SE d'un Pro Max — tous deux `regular` en hauteur,
    /// `compact` en largeur — d'où cette mesure de la hauteur réelle.
    ///
    /// Le seuil de 700 pt attrape le SE (667) et l'iPhone 8, pas le 13 mini
    /// (812) : au-delà, la respiration d'origine est conservée.
    private static let shortPhoneHeight: CGFloat = 700

    /// Hauteur du conteneur, MESURÉE plutôt que lue dans un `GeometryReader`
    /// enveloppant.
    ///
    /// Envelopper la `ScrollView` dans un `GeometryReader` cassait
    /// l'instanciation paresseuse de la grille : les tuiles sous le pli
    /// n'entraient plus du tout dans l'arbre d'accessibilité, et
    /// `FairyVariantUITests` ne trouvait plus `mode_variants` sur un SE.
    /// `onGeometryChange` mesure sans rien changer à la hiérarchie de vues.
    @State private var homeContainerSize: CGSize = .zero
    private var homeContainerHeight: CGFloat { homeContainerSize.height }

    private var isShortPhone: Bool {
        homeContainerHeight > 0 && homeContainerHeight < Self.shortPhoneHeight
    }

    private var iPhoneHome: some View {
        ScrollViewReader { discoveryProxy in
            iPhoneHomeScroll
                .discoveryAutoScroll(using: discoveryProxy)
        }
    }

    private var iPhoneHomeScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: isShortPhone ? 10 : 14) {
                homeHeader(compact: isShortPhone, tools: true)
                if persistenceHealth.showsBanner { persistenceBanner }
                if seedingState.isSeeding { seedingBanner }
                todayCard(resume: resumableGame)
                syncHomeCard
                modesSection(minTile: ModeGridMetrics.minTileIPhone, metrics: HomeTileMetrics.make(width: homeContainerSize.width, height: homeContainerSize.height))
                if !recentGames.isEmpty { recentGamesSection }
            }
            .padding(.horizontal, 20)
            .padding(.top, isShortPhone ? 6 : 10)
            .padding(.bottom, isShortPhone ? 14 : 20)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            homeContainerSize = size
        }
    }

    // MARK: Grille des modes

    /// `minTile` : largeur mini d'une tuile, qui décide du nombre de colonnes
    /// — voir ``ModeGridMetrics/minTileIPhone`` pour le choix de la valeur et
    /// ce qu'elle garantit sur un écran de 320 pt.
    /// L'accueil en DEUX ÉTAGES (2.3) : quatre grandes tuiles pour ce qu'on vient faire le plus souvent —
    /// jouer, les puzzles, les ouvertures, l'analyse — puis une rangée « Plus » de tuiles basses pour le reste.
    /// Huit tuiles égales mettaient le Laboratoire (un outil d'expert) au rang des Puzzles.
    ///
    /// Deux colonnes PARTOUT : sur iPhone la grille adaptative en donnait déjà deux ; sur iPad, Mac et l'écran
    /// intérieur du Duo (classe régulière, colonne bornée à 680 pt), trois colonnes auraient rangé quatre tuiles
    /// en 3 + 1. Les deux étages gardent ainsi les mêmes colonnes, sur tous les appareils.
    ///
    /// `lowRow` : fenêtre large et basse (voir ``isWideLowDashboard``) — quatre colonnes, tuiles BASSES.
    ///
    /// Les TEINTES (01/12/2026) : deux tuiles qui se touchent — côte à côte ou l'une au-dessus de l'autre, d'un étage
    /// à l'autre compris — n'ont jamais des teintes voisines. Ordinateur vert, Puzzles violet / Ouvertures bleu,
    /// Analyser jaune / Coup de maître or (celui de tout son module, d'où les autres), Finales rose (celui de l'étape
    /// « Une finale » de la séance), Visualisation sarcelle / 2 joueurs bleu, Variantes vert, Laboratoire violet.
    /// Chaque teinte revient au plus deux fois, loin de son double. La barre latérale iPad suit les mêmes teintes.
    private func modesSection(minTile: CGFloat, shortSubtitles: Bool = false, metrics: HomeTileMetrics) -> some View {
        let columns = horizontalSizeClass == .regular
            ? Array(repeating: GridItem(.flexible(), spacing: ModeGridMetrics.spacing), count: 2)
            : [GridItem(.adaptive(minimum: minTile), spacing: ModeGridMetrics.spacing)]
        return VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Modes")
            LazyVGrid(columns: columns, spacing: ModeGridMetrics.spacing) {
                ModeCard(title: "Contre l'ordinateur", shortTitle: "Ordinateur", subtitle: "Neuf personnages, ou Stockfish", shortSubtitle: "Personnages", systemImage: "cpu", tint: Theme.accent, isEnabled: true, accessibilityID: "mode_play", prefersShortSubtitle: shortSubtitles, liveSubtitle: playLiveSubtitle, film: .play, tileHeight: metrics.tileHeight, filmWidth: metrics.filmWidth) {
                    path.append(Route.newGame)
                }
                .discoveryAnchor(.playTile, priority: 1)
                ModeCard(title: "Puzzles", subtitle: "Tactique et problèmes", shortSubtitle: "Tactique et problèmes", systemImage: "puzzlepiece.fill", tint: Theme.violet, isEnabled: true, prefersShortSubtitle: shortSubtitles, liveSubtitle: puzzlesLiveSubtitle, film: .puzzles, tileHeight: metrics.tileHeight, filmWidth: metrics.filmWidth) {
                    // Les puzzles nouveaux de la dernière partie s'annoncent sur la tuile ; l'ouvrir les acquitte (01/12/2026).
                    AnalysisFollowUpService.shared.acknowledgeNewPuzzles()
                    path.append(Route.puzzleQueue)
                }
                .discoveryAnchor(.puzzlesTile, priority: 1)
                ModeCard(title: "Ouvertures", subtitle: "Apprenez et révisez vos ouvertures", shortSubtitle: "Apprenez et révisez", systemImage: "books.vertical.fill", tint: Theme.info, isEnabled: true, accessibilityID: "mode_openings", prefersShortSubtitle: shortSubtitles, liveSubtitle: openingsLiveSubtitle, film: .openings, tileHeight: metrics.tileHeight, filmWidth: metrics.filmWidth) {
                    path.append(Route.openingList)
                }
                // Coup de maître à la place d'Analyser (01/12/2026) : la nouveauté de la 2.5 et ce qui distingue l'app ; l'analyse
                // s'ouvre déjà depuis la fin de partie et « Parties récentes », et passe en tête de « Plus ».
                ModeCard(title: "Coup de maître", subtitle: "Devinez le coup", shortSubtitle: "Devinez le coup", systemImage: AppSymbol.masterstroke, tint: Theme.gold, isEnabled: true, accessibilityID: "mode_guessTheMove", prefersShortSubtitle: shortSubtitles, liveSubtitle: guessLiveSubtitle, film: .masterstroke, tileHeight: metrics.tileHeight, filmWidth: metrics.filmWidth) {
                    path.append(Route.guessTheMove(nil))
                }
                .discoveryAnchor(.guessTile, priority: 1)
            }
            sectionHeader("Plus")
                .padding(.top, 4)
            // Six tuiles, icône au-dessus du nom : trois colonnes, ou les six sur UNE rangée quand la zone d'accueil a
            // 560 pt ou plus (``HomeTileMetrics``). L'ORDRE (01/12/2026) : une rangée par usage — analyser et s'entraîner
            // (Analyser en tête : on le cherche ici ; Finales ; Visualisation), puis jouer autrement (2 joueurs ;
            // Variantes ; Laboratoire, l'outil d'expert, en dernier).
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: ModeGridMetrics.spacing),
                                     count: metrics.plusColumns),
                      spacing: ModeGridMetrics.spacing) {
                CompactModeCard(title: "Analyser", systemImage: "chart.xyaxis.line", tint: Theme.warning, accessibilityID: "mode_analysis", stacked: true, height: metrics.miniHeight, alternate: (title: "Importer", systemImage: "arrow.down.circle.fill")) {
                    path.append(Route.analysisEntry)
                }
                CompactModeCard(title: "Finales", systemImage: "crown.fill", tint: Theme.rose, accessibilityID: "mode_endgames", stacked: true, height: metrics.miniHeight) {
                    path.append(Route.endgameList)
                }
                CompactModeCard(title: "Visualisation", systemImage: "eye", tint: Theme.teal, accessibilityID: "mode_visualization", stacked: true, height: metrics.miniHeight) {
                    path.append(Route.visualization)
                }
                CompactModeCard(title: "Deux joueurs", shortTitle: "2 joueurs", systemImage: "person.2.fill", tint: Theme.info, accessibilityID: "mode_twoPlayer", stacked: true, height: metrics.miniHeight) {
                    path.append(Route.twoPlayerSetup)
                }
                CompactModeCard(title: "Variantes", systemImage: "die.face.5.fill", tint: Theme.accent, accessibilityID: "mode_variants", stacked: true, height: metrics.miniHeight) {
                    path.append(Route.variantsHub)
                }
                .discoveryAnchor(.variantsTile, priority: 1)
                CompactModeCard(title: "Laboratoire", systemImage: "flask", tint: Theme.violet, stacked: true, height: metrics.miniHeight) {
                    path.append(Route.labSetup(startFEN: nil))
                }
            }
        }
    }

    // MARK: Carte Progression (panneau iPad)

    /// Aperçu compact du tableau de bord, tout le panneau étant un bouton vers
    /// l'écran complet. Réutilise ``ProgressionSummary`` (pur) et le même
    /// chargement filtré que ``ProgressionView`` — jamais toute la table Puzzle.
    private var homeProgressCard: some View {
        Button { path.append(Route.progression) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    IconBadge(systemImage: "chart.bar.xaxis", tint: Theme.accent, size: 30)
                    Text("Progression")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                }

                if let summary = progressSummary, summary.hasAnyData {
                    HStack(spacing: 10) {
                        if summary.engineGames > 0 {
                            progressStat("\(summary.engineWins)–\(summary.engineDraws)–\(summary.engineLosses)", "V–N–D")
                        }
                        if let rate = summary.puzzleSuccessRate {
                            progressStat("\(Int((rate * 100).rounded())) %", "Puzzles")
                        }
                    }
                    if let best = summary.bestWinElo {
                        Label("Meilleure victoire ~\(best) Elo", systemImage: "trophy.fill")
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    Text("Jouez une partie ou résolvez des puzzles pour voir votre progression.")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("homeProgressCard")
    }

    private func progressStat(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.accent)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Theme.surfaceElevated.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    /// Recharge le bilan compact — même discipline que ``ProgressionView`` :
    /// petite table de parties chargée entière, puzzles filtrés sur ceux
    /// réellement tentés (jamais les dizaines de milliers de la bibliothèque).
    private func loadProgressSummary() {
        let games = (try? modelContext.fetch(FetchDescriptor<GameRecord>())) ?? []
        // Hors collections importées : voir ``PuzzleQueueView/refresh()``.
        let importedRaw = PuzzleSource.imported.rawValue
        var attempted = FetchDescriptor<Puzzle>(predicate: #Predicate { puzzle in
            ((puzzle.successCount ?? 0) > 0 || (puzzle.failureCount ?? 0) > 0)
                && (puzzle.sourceRaw ?? "") != importedRaw
        })
        attempted.propertiesToFetch = [\.successCount, \.failureCount, \.themeRaw, \.rating]
        let puzzles = (try? modelContext.fetch(attempted)) ?? []
        progressSummary = ProgressionSummary.compute(games: games, puzzles: puzzles)
        liveInfo = HomeLiveInfo.load(in: modelContext)
        loadRecentGames()
    }

    /// Les quatre dernières parties — voir ``recentGames``.
    private func loadRecentGames() {
        recentGames = (try? modelContext.fetch(Self.recentGamesDescriptor)) ?? []
    }

    // MARK: Ce que disent les tuiles

    /// « Victoire contre Mira » — la dernière partie contre l'ordinateur.
    private var playLiveSubtitle: String? {
        guard let last = liveInfo.lastEngineGame else { return nil }
        return switch last.result {
        case .win: LocalizationController.string("Victoire contre %@", last.opponent)
        case .draw: LocalizationController.string("Nulle contre %@", last.opponent)
        case .loss: LocalizationController.string("Défaite contre %@", last.opponent)
        }
    }

    /// « 2 nouveaux · 6 à retenter ».
    private var puzzlesLiveSubtitle: String? {
        HomeLiveInfo.puzzlesSubtitle(newPuzzles: AnalysisFollowUpService.shared.newPuzzleCount, missed: liveInfo.missedPuzzles)
    }

    /// « 12 position(s) à réviser » — toutes les dues, pas le plafond de la séance.
    private var openingsLiveSubtitle: String? {
        liveInfo.openingsDue > 0
            ? LocalizationController.string("%lld position(s) à réviser", liveInfo.openingsDue) : nil
    }

    /// « 2 parties en cours », ou « Nouveau · Devinez le coup » tant que le mode n'a jamais été ouvert.
    private var guessLiveSubtitle: String? {
        HomeLiveInfo.guessSubtitle(isNew: liveInfo.guessIsNew, inProgress: liveInfo.guessInProgress)
    }

    // MARK: En-tête & résumé

    /// « Vos données ne s'enregistrent plus » — discrète mais franche.
    /// Deux causes distinctes, deux textes : la base qui ne s'ouvre plus
    /// (session en mémoire) et les enregistrements qui échouent en série
    /// (disque plein, conflit) — voir ``PersistenceHealth``.
    private var persistenceBanner: some View {
        HStack(spacing: 14) {
            IconBadge(systemImage: "exclamationmark.triangle.fill", tint: Theme.warning, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(persistenceHealth.isDegradedSession
                     ? "Session sans enregistrement"
                     : "Vos données ne s'enregistrent plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(persistenceHealth.isDegradedSession
                     ? "La base n'a pas pu s'ouvrir — vos données existantes sont intactes. Redémarrez l'app pour réessayer."
                     : "Vérifiez l'espace disque. Vos dernières actions risquent d'être perdues.")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .cardStyle()
        .overlay(Theme.cardShape.strokeBorder(Theme.warning.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("persistenceBanner")
    }

    private var seedingBanner: some View {
        HStack(spacing: 14) {
            // Avant que le total soit connu : l'attente sans chiffre ; ensuite, la barre.
            if seedingState.fraction == nil { ProgressView().tint(Theme.violet) }
            VStack(alignment: .leading, spacing: 6) {
                Text("Préparation de la bibliothèque de puzzles…")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                if let fraction = seedingState.fraction {
                    HStack(spacing: 10) {
                        ProgressView(value: fraction)
                            .tint(Theme.violet)
                            .accessibilityIdentifier("seedingProgress")
                        Text(fraction, format: .percent.precision(.fractionLength(0)))
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Text("Une seule fois, en tâche de fond.")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .cardStyle()
        .overlay(Theme.cardShape.strokeBorder(Theme.violet.opacity(0.30), lineWidth: 1))
    }

    /// Tête d'accueil : pastille-logo (cavalier sur dégradé émeraude) et
    /// wordmark bicolore « Chess » / « Lab », à la place du grand titre
    /// système. `Text(verbatim:)` : le nom de l'app est une MARQUE, il ne
    /// se traduit pas — pas de clé de localisation à générer.
    ///
    /// - important: Le wordmark doit rester lisible par accessibilité comme
    ///   « ChessLab » : le test UI de fumée s'accroche à
    ///   `staticTexts["ChessLab"]` pour prouver que l'accueil est monté.
    /// `compact` : version resserrée pour les petits iPhone — icône et nom
    /// plus sobres, pour rendre à la grille la hauteur que l'en-tête lui
    /// prenait. Voir ``iPhoneHome``.
    private func homeHeader(compact: Bool = false, tools: Bool = false) -> some View {
        // ALLÉGÉ le 01/12/2026 : logo 46 pt (56 avant), nom 28 pt (32) — l'en-tête prenait un tiers de l'écran d'un
        // iPhone 11 avant « Aujourd'hui ». Le slogan cède la place à la série dès qu'il y a de quoi.
        HStack(spacing: compact ? 10 : 12) {
            // L'illustration porte DÉJÀ son cadre émeraude et son fond : elle remplace la tuile entière (dégradé +
            // liseré + glyphe de cavalier) au lieu d'être posée dessus.
            Image("AppLogo")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: compact ? 34 : 38, height: compact ? 34 : 38)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                )
                .glow(Theme.accent, radius: 7)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                (Text(verbatim: "Chess").foregroundStyle(Theme.textPrimary)
                    + Text(verbatim: "Lab").foregroundStyle(Theme.accentGradient))
                    // Plafonné à 1,4× : à AX5, le sous-titre rattrapait le titre.
                    .scaledSystemFont(
                        size: compact ? 21 : 23, relativeTo: .largeTitle,
                        weight: .bold, design: .rounded, maximumScale: 1.4
                    )
                    .kerning(0.2)
                    // Les trois boutons de 44 points ont pris 32 points à ce bloc (30/12/2026) : aux plus grandes
                    // tailles de texte, sur un écran de 375 points, le nom se réduit plutôt que de passer à la ligne.
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityLabel(Text(verbatim: "ChessLab"))

                headerSubline
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            // Le bloc de texte se voit proposer toute la place libre AVANT l'espace vide : le slogan choisit sa
            // forme (une ligne, réduite, ou deux lignes) d'après cette largeur.
            .layoutPriority(1)
            Spacer(minLength: 0)
            if tools { toolsCapsule }
        }
    }

    /// Aide, Progression, Réglages : trois boutons ronds neutres dans une capsule, à droite de l'en-tête (01/12/2026).
    ///
    /// Chaque bouton occupe 44 × 44 points, la zone de toucher qu'Apple recommande : un rond de 38 dans une case de
    /// 44, les cases jointives, et la capsule épouse exactement ces cases (30/12/2026, retour de NauKlau : à 30
    /// points espacés de 2, on visait à côté). Le pas de 44 fixe la largeur ; ne pas le resserrer.
    private var toolsCapsule: some View {
        HStack(spacing: 0) {
            // Aide à côté de Progression : elle explique des choses qu'on ne devine pas (import et partage de
            // répertoires, portée de la synchro iCloud). Identifiant DISTINCT de celui des Réglages (`openHelp`).
            toolbarCircleButton("questionmark.circle.fill", label: "Aide", identifier: "openHelpFromHome", size: 38, hitSize: 44) { path.append(Route.help) }
            toolbarCircleButton("chart.bar.xaxis", label: "Progression", identifier: "openProgression", size: 38, hitSize: 44) { path.append(Route.progression) }
            toolbarCircleButton("gearshape.fill", label: "Réglages", identifier: "openSettings", size: 38, hitSize: 44) { path.append(Route.settings) }
        }
        .background(Color.white.opacity(0.07), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
    }

    /// Sous le nom : « 🔥 12 jours de suite » ; rien encore (premier lancement) : le slogan. La cote n'est plus ici
    /// (02/12/2026) : elle reste sur l'écran Puzzles.
    @ViewBuilder private var headerSubline: some View {
        let streak = liveInfo.streak
        if streak > 0 {
            HStack(spacing: 5) {
                // La médaille gagnée remplace la flamme, dans sa couleur (comme l'écran de la séance).
                let medal = StreakMedal.earned(forStreak: streak)
                if let medal {
                    MedalBadge(medal: medal, size: 15).accessibilityHidden(true)
                } else {
                    Image(systemName: "flame.fill").foregroundStyle(Theme.warning).accessibilityHidden(true)
                }
                Text(verbatim: DailySessionView.streakText(streak))
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("homeHeaderStats")
        } else {
            // Depuis que les trois boutons de l'en-tête font 44 points (30/12/2026), le slogan n'a plus toujours sa
            // ligne : « Spielen, analysieren, besser werden. » déborde même réduit à 0,8. Dans l'ordre : une ligne
            // en taille pleine, une ligne réduite à 0,9 puis à 0,8, puis seulement deux lignes — `lineLimit(2)` seul repliait
            // le français avant de le réduire. Variantes de texte SEUL : pas de `ForEach` sous `ViewThatFits`.
            ViewThatFits(in: .horizontal) {
                Text("Jouez, analysez, progressez.").lineLimit(1)
                Text("Jouez, analysez, progressez.").font(.system(size: 11.25)).lineLimit(1)
                Text("Jouez, analysez, progressez.").font(.system(size: 10)).lineLimit(1)
                Text("Jouez, analysez, progressez.").lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func sectionHeader(_ title: LocalizedStringKey) -> some View {
        HStack(spacing: 8) {
            Capsule()
                .fill(Theme.accentGradient)
                .frame(width: 18, height: 3)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .textCase(.uppercase)
                .tracking(0.5)
        }
    }

    /// Bouton rond de barre d'outils (Aide, Progression, Réglages) — style
    /// commun pour que les icônes de l'accueil restent visuellement sœurs.
    ///
    /// `tint` non nul = teinte sur le glyphe, le fond et le liseré.
    ///
    /// Les trois boutons de l'accueil sont NEUTRES depuis le 01/12/2026 (colorés du 24/08 au 01/12 : vert, bleu,
    /// doré) : leurs trois couleurs faisaient concurrence aux tuiles, qui portent seules la couleur des modes.
    /// Glyphe clair sur fond sombre, même liseré pour les trois. `tint` reste possible ailleurs.
    private func toolbarCircleButton(
        _ systemImage: String, label: LocalizedStringKey,
        identifier: String, tint: Color? = nil, size: CGFloat = 34,
        /// Côté de la case TOUCHABLE autour du rond ; `nil` : le rond seul.
        hitSize: CGFloat? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size >= 38 ? 17 : (size > 32 ? 15 : 14), weight: .semibold))
                .foregroundStyle(tint ?? Theme.textPrimary.opacity(0.82))
                .frame(width: size, height: size)
                .background(
                    tint.map { AnyShapeStyle($0.opacity(0.16)) }
                        ?? AnyShapeStyle(Theme.surfaceElevated.opacity(0.92)),
                    in: Circle()
                )
                .overlay(Circle().strokeBorder(tint?.opacity(0.5) ?? Theme.stroke, lineWidth: 1))
                // La case entière répond au doigt, pas seulement le rond.
                .frame(width: hitSize ?? size, height: hitSize ?? size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    /// Accès direct à l'analyse des dernières parties jouées, depuis l'accueil
    /// (au lieu d'Analyser → Bibliothèque → partie). Un tap ouvre l'analyse de
    /// la partie ; « Voir tout » mène à la bibliothèque complète.
    private var recentGamesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionHeader("Parties récentes")
                Spacer()
                // 18 points de haut : la zone de toucher en fait 44 (31/12/2026).
                Button { path.append(Route.analysisLibrary) } label: {
                    Text("Voir tout")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.accent)
                        .tapTargetInset(horizontal: 10, vertical: 13)
                }
                .tapTargetOutset(horizontal: 10, vertical: 13)
            }
            .discoveryAnchor(.recentGames)

            VStack(spacing: 10) {
                // Une partie supprimée ailleurs (bibliothèque, autre appareil) entre deux relectures : on ne la lit plus.
                ForEach(recentGames.filter { !$0.isDeleted }) { game in
                    Button {
                        guard let pgn = GameLibraryService.analysablePGN(of: game) else { return }
                        path.append(Route.activeAnalysis(.pgn(pgn)))
                    } label: {
                        recentGameRow(game)
                    }
                    .buttonStyle(.pressable)
                    .disabled((game.pgn ?? "").isEmpty)
                }
            }
        }
    }

    private func recentGameRow(_ game: GameRecord) -> some View {
        HStack(spacing: 14) {
            IconBadge(systemImage: "chart.xyaxis.line", tint: Theme.teal, size: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(recentGameTitle(game))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 8) {
                    // La MÊME pastille que la bibliothèque (ivoire/ardoise) :
                    // l'accueil affichait « 1/2-1/2 » sur fond émeraude, un
                    // second langage pour la même information.
                    GameResultPill(raw: game.resultRaw)
                    if let date = game.playedAt {
                        Text(date, style: .date)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            Spacer(minLength: 0)
            Text("Analyser")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Image(systemName: "chevron.forward")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
        }
        .cardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Analyser la partie"))
    }

    /// Intitulé lisible : « Contre l'ordinateur » pour une partie moteur,
    /// sinon les deux noms — traduits à l'affichage par ``PlayerName``, qui
    /// sait aussi rendre à l'utilisateur le nom qu'il s'est choisi.
    private func recentGameTitle(_ game: GameRecord) -> String {
        if game.mode == .vsEngine {
            return LocalizationController.string("Contre l'ordinateur")
        }
        let white = PlayerName.display(game.whiteName, fallback: PlayerName.white)
        let black = PlayerName.display(game.blackName, fallback: PlayerName.black)
        return "\(white) – \(black)"
    }

    /// « Aujourd'hui » (01/12/2026) : la partie à reprendre et la séance du jour dans UNE carte, sans étiquette de
    /// section — la carte se nomme elle-même. La reprise en bandeau d'accent d'une ligne tout en haut quand il y en a
    /// une ; la séance toujours. Les puzzles nouveaux ont migré sur la tuile Puzzles (voir ``puzzlesLiveSubtitle``).
    private func todayCard(resume: ResumableGame?) -> some View {
        VStack(spacing: 0) {
            if let resume { resumeBanner(resume) }
            dailySessionCard
        }
        .background(Theme.cardGradient, in: Theme.cardShape)
        .clipShape(Theme.cardShape)
        .overlay(Theme.cardShape.strokeBorder(Theme.stroke, lineWidth: 1))
        .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 5)
    }

    /// C7 / A5 (2.0) : la « Séance du jour » en tête de l'accueil.
    private var dailySessionCard: some View {
        // « 1 position de votre répertoire à revoir » n'est plus une carte de plus : une ligne DANS la séance (21/11/2026,
        // l'accueil empilait quatre cartes). La position est déjà dans les révisions de la séance ; l'ouvrir
        // acquitte l'invitation, comme le faisait un tap sur l'ancienne pastille.
        DailySessionCard(repertoireExits: AnalysisFollowUpService.shared.repertoireExitCount) {
            AnalysisFollowUpService.shared.acknowledgeRepertoireExits()
            path.append(Route.dailySession)
        }
        .discoveryAnchor(.dailySession)
    }

    private func resumeBanner(_ resumable: ResumableGame) -> some View {
        Button {
            switch resumable {
            case let .vsEngine(autosave):
                path.append(Route.resumedGame(autosave))
            case let .twoPlayer(autosave):
                path.append(Route.resumedTwoPlayerGame(autosave))
            }
        } label: {
            // CTA principal de l'écran quand il existe : plein dégradé d'accent, texte sombre — d'UNE ligne depuis le
            // 01/12/2026 (le haut de l'accueil prenait trop de place) ; deux seulement avec l'appareil d'origine.
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(Theme.background.opacity(0.20))
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.background)
                }
                .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 1) {
                    (Text("Reprendre la partie").font(.system(size: 14.5, weight: .bold))
                        + Text("  ")
                        + Text("\(resumable.moveCount) coup(s) joué(s)").font(.system(size: 12.5)).foregroundColor(Theme.background.opacity(0.72)))
                        .foregroundStyle(Theme.background)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if let resumableOrigin {
                        Label("Dernier coup joué sur votre \(resumableOrigin)", systemImage: "icloud")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Theme.background.opacity(0.72))
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.background.opacity(0.85))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity)
            .background(Theme.accentGradient)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("resumeGame")
    }
}

/// Héberge un `PlayViewModel` créé une seule fois (à l'apparition de cette
/// vue) pour une nouvelle partie, quel que soit le nombre de fois où
/// `body` est réévalué ensuite.
///
/// - important: Ne PAS construire `PlayViewModel` via
/// `State(initialValue:)` dans `init` : cette expression est réévaluée à
/// chaque (re)construction de la vue par SwiftUI (pas seulement la
/// première), même si le framework n'en garde qu'une — `PlayViewModel.init`
/// a des effets de bord (démarre un process Stockfish), donc ça en
/// lance un second, orphelin mais actif, qui vient saturer le CPU du
/// simulateur et ralentit voire bloque le premier. On construit donc
/// paresseusement via `.onAppear`, comme `ResumedGameHost` ci-dessous.
private struct ActiveGameHost: View {
    let settings: PlayGameSettings
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    let onExit: () -> Void
    let onAnalyze: (String) -> Void
    /// Passerelles « Continuer ailleurs » du menu d'export — voir ``PlayView``.
    var onAnalyzePosition: (String) -> Void = { _ in }
    var onOpenLab: (String) -> Void = { _ in }
    var onOpenTwoPlayer: (String) -> Void = { _ in }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: PlayViewModel?

    var body: some View {
        Group {
            if let viewModel {
                PlayView(
                    viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze,
                    onAnalyzePosition: onAnalyzePosition, onOpenLab: onOpenLab,
                    onOpenTwoPlayer: onOpenTwoPlayer
                )
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    PlayViewModel(settings: settings, modelContext: modelContext)
                }
            }
        }
    }
}

/// Héberge un `PlayViewModel` restauré depuis l'autosauvegarde, créé une
/// seule fois à l'apparition de cette vue.
private struct ResumedGameHost: View {
    let autosave: PlayGameAutosave
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    let onExit: () -> Void
    let onAnalyze: (String) -> Void
    /// Passerelles « Continuer ailleurs » du menu d'export — voir ``PlayView``.
    var onAnalyzePosition: (String) -> Void = { _ in }
    var onOpenLab: (String) -> Void = { _ in }
    var onOpenTwoPlayer: (String) -> Void = { _ in }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: PlayViewModel?

    var body: some View {
        Group {
            if let viewModel {
                PlayView(
                    viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze,
                    onAnalyzePosition: onAnalyzePosition, onOpenLab: onOpenLab,
                    onOpenTwoPlayer: onOpenTwoPlayer
                )
            } else {
                EmptyStateView(
                    "Reprise impossible",
                    systemImage: "exclamationmark.triangle",
                    description: Text("La partie sauvegardée n'a pas pu être restaurée.")
                )
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    PlayViewModel(resuming: autosave, modelContext: modelContext)
                }
            }
        }
    }
}

/// Héberge un `TwoPlayerViewModel` créé une seule fois (à l'apparition de
/// cette vue) pour une nouvelle partie — même discipline de construction
/// paresseuse que ``ActiveGameHost``, par cohérence (pas d'effet de bord
/// process moteur ici, donc moins critique).
/// Voir ``ActiveGameHost`` : même remède, même raison — sans lui, chaque
/// re-rendu de `HomeView` (donc chaque coup joué, puisqu'il mute l'état
/// observé par la hiérarchie) reconstruisait un ``Chess960PlayViewModel``
/// neuf et effaçait la partie en cours. C'est le défaut signalé le 25/08 :
/// « je n'arrive pas à déplacer les pièces » — chaque coup se voyait
/// aussitôt annulé par une réinitialisation silencieuse.
private struct Chess960ActiveGameHost: View {
    let settings: Chess960Settings
    let sessionKey: String
    let onExit: () -> Void
    var onOpenTwoPlayer: (String) -> Void = { _ in }
    var onAnalyze: (String) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: Chess960PlayViewModel?

    var body: some View {
        Group {
            if let viewModel {
                Chess960PlayView(viewModel: viewModel, onExit: onExit, onOpenTwoPlayer: onOpenTwoPlayer, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    Chess960PlayViewModel(settings: settings)
                }
            }
        }
    }
}

private struct FairyVariantActiveGameHost: View {
    let variant: FairyVariant
    let settings: FairyVariantSettings
    let sessionKey: String
    let onExit: () -> Void
    var onAnalyze: (VariantAnalysisSeed) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: FairyVariantPlayViewModel?

    var body: some View {
        Group {
            if let viewModel {
                FairyVariantPlayView(viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    FairyVariantPlayViewModel(variant: variant, settings: settings)
                }
            }
        }
    }
}

private struct EngineLegalityActiveGameHost: View {
    let variant: EngineLegalityVariant
    let settings: FairyVariantSettings
    let sessionKey: String
    let onExit: () -> Void
    var onAnalyze: (VariantAnalysisSeed) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: EngineLegalityPlayViewModel?

    var body: some View {
        Group {
            if let viewModel {
                EngineLegalityPlayView(viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    EngineLegalityPlayViewModel(variant: variant, settings: settings)
                }
            }
        }
    }
}

private struct StolenMoveActiveGameHost: View {
    let settings: FairyVariantSettings
    let sessionKey: String
    let onExit: () -> Void
    var onAnalyze: (VariantAnalysisSeed) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: StolenMovePlayViewModel?

    var body: some View {
        Group {
            if let viewModel {
                StolenMovePlayView(viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    StolenMovePlayViewModel(settings: settings)
                }
            }
        }
    }
}

/// Le Duck Chess passe par un hôte comme les autres variantes : sans lui, la
/// vue-modèle vivait dans un `@State` de la vue, et revenir de l'analyse (ou
/// de n'importe quel écran empilé) recommençait la partie à zéro.
private struct DuckChessActiveGameHost: View {
    let settings: FairyVariantSettings
    let sessionKey: String
    let onExit: () -> Void
    var onAnalyze: (DuckChessAnalysisSeed) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: DuckChessViewModel?

    var body: some View {
        Group {
            if let viewModel {
                DuckChessPlayView(viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    DuckChessViewModel(settings: settings, versusEngine: !settings.twoPlayers)
                }
            }
        }
    }
}

private struct DuckChessAnalysisActiveGameHost: View {
    let seed: DuckChessAnalysisSeed
    let sessionKey: String
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: DuckChessAnalysisViewModel?

    var body: some View {
        Group {
            if let viewModel {
                DuckChessAnalysisView(viewModel: viewModel)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    DuckChessAnalysisViewModel(seed: seed)
                }
            }
        }
    }
}

private struct VariantAnalysisActiveGameHost: View {
    let seed: VariantAnalysisSeed
    let sessionKey: String
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: VariantAnalysisViewModel?

    var body: some View {
        Group {
            if let viewModel {
                VariantAnalysisView(viewModel: viewModel)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    VariantAnalysisViewModel(seed: seed)
                }
            }
        }
    }
}

private struct Chess960TwoPlayerActiveGameHost: View {
    let settings: Chess960TwoPlayerSettings
    let sessionKey: String
    let onExit: () -> Void
    var onAnalyze: (String) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: Chess960TwoPlayerViewModel?

    var body: some View {
        Group {
            if let viewModel {
                Chess960TwoPlayerView(viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    Chess960TwoPlayerViewModel(settings: settings)
                }
            }
        }
    }
}

/// Héberge un `Chess960AnalysisViewModel` — même discipline paresseuse que
/// ``AnalysisHost``. Construction ÉCHOUABLE (`init?(pgn:)`) : un PGN qui ne
/// vient pas de ``Chess960PlayViewModel/exportedPGN`` ou de son homologue
/// Deux joueurs ne devrait jamais échouer, mais l'écran reste vide plutôt que
/// de planter si un jour une autre source lui passe un PGN invalide.
private struct Chess960AnalysisActiveGameHost: View {
    let pgn: String
    let sessionKey: String
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: Chess960AnalysisViewModel?

    var body: some View {
        Group {
            if let viewModel {
                Chess960AnalysisView(viewModel: viewModel)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    Chess960AnalysisViewModel(pgn: pgn)
                }
            }
        }
    }
}

private struct TwoPlayerActiveGameHost: View {
    let settings: TwoPlayerGameSettings
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    let onExit: () -> Void
    let onAnalyze: (String) -> Void
    var onRematch: (TwoPlayerGameSettings) -> Void = { _ in }
    /// Passerelles « Continuer ailleurs » du menu d'export — voir ``TwoPlayerGameView``.
    var onAnalyzePosition: (String) -> Void = { _ in }
    var onOpenLab: (String) -> Void = { _ in }
    var onPlayVsEngine: (String) -> Void = { _ in }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: TwoPlayerViewModel?

    var body: some View {
        Group {
            if let viewModel {
                TwoPlayerGameView(
                    viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze,
                    onAnalyzePosition: onAnalyzePosition, onOpenLab: onOpenLab,
                    onPlayVsEngine: onPlayVsEngine
                )
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    TwoPlayerViewModel(settings: settings, modelContext: modelContext)
                }
            }
        }
    }
}

/// Héberge un `TwoPlayerViewModel` restauré depuis l'autosauvegarde.
private struct TwoPlayerResumedGameHost: View {
    let autosave: TwoPlayerGameAutosave
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    let onExit: () -> Void
    let onAnalyze: (String) -> Void
    var onRematch: (TwoPlayerGameSettings) -> Void = { _ in }
    /// Passerelles « Continuer ailleurs » du menu d'export — voir ``TwoPlayerGameView``.
    var onAnalyzePosition: (String) -> Void = { _ in }
    var onOpenLab: (String) -> Void = { _ in }
    var onPlayVsEngine: (String) -> Void = { _ in }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: TwoPlayerViewModel?

    var body: some View {
        Group {
            if let viewModel {
                TwoPlayerGameView(
                    viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze,
                    onAnalyzePosition: onAnalyzePosition, onOpenLab: onOpenLab,
                    onPlayVsEngine: onPlayVsEngine
                )
            } else {
                EmptyStateView(
                    "Reprise impossible",
                    systemImage: "exclamationmark.triangle",
                    description: Text("La partie sauvegardée n'a pas pu être restaurée.")
                )
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    TwoPlayerViewModel(resuming: autosave, modelContext: modelContext)
                }
            }
        }
    }
}

/// Héberge un `AnalysisViewModel` créé une seule fois (à l'apparition de
/// cette vue) — même discipline de construction paresseuse que
/// ``ActiveGameHost`` (l'engine d'analyse a le même effet de bord process
/// que celui du mode Jouer).
private struct AnalysisHost: View {
    let source: AnalysisSource
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    var findsMissedMates = false
    let onPlayFromHere: (String) -> Void
    var onOpenLab: (String) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: AnalysisViewModel?

    var body: some View {
        Group {
            if let viewModel {
                AnalysisView(
                    viewModel: viewModel, onPlayFromHere: onPlayFromHere, onOpenLab: onOpenLab,
                    findsMissedMatesOnAppear: findsMissedMates
                )
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) { AnalysisViewModel(source: source) }
            }
        }
    }
}

/// Héberge un programme Woodpecker : le même écran de résolution que les
/// séries, nourri par le lot figé du programme.
private struct WoodpeckerHost: View {
    let programID: UUID
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    let onExit: () -> Void
    var onOpenLab: (String) -> Void = { _ in }
    var onPlayVsEngine: (String) -> Void = { _ in }
    var onOpenTwoPlayer: (String) -> Void = { _ in }
    var onAnalyzePosition: (String) -> Void = { _ in }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: PuzzleSolveViewModel?
    @State private var hasAttemptedLoad = false

    var body: some View {
        Group {
            if let viewModel {
                PuzzleSolveView(
                    viewModel: viewModel, onExit: onExit, onViewSourceGame: { _ in },
                    onOpenLab: onOpenLab, onPlayVsEngine: onPlayVsEngine, onOpenTwoPlayer: onOpenTwoPlayer,
                    onAnalyzePosition: onAnalyzePosition
                )
            } else if hasAttemptedLoad {
                EmptyStateView(
                    "Programme introuvable",
                    systemImage: "arrow.triangle.2.circlepath",
                    description: Text("Ce programme Woodpecker n'existe plus sur cet appareil.")
                )
            } else {
                Color.clear
            }
        }
        .onAppear {
            guard viewModel == nil, !hasAttemptedLoad else { return }
            let id = programID
            var descriptor = FetchDescriptor<WoodpeckerProgram>(predicate: #Predicate { $0.id == id })
            descriptor.fetchLimit = 1
            if let program = ((try? modelContext.fetch(descriptor)) ?? []).first {
                viewModel = sessionStore.value(for: sessionKey) {
                    PuzzleSolveViewModel(woodpecker: program, modelContext: modelContext)
                }
            }
            hasAttemptedLoad = true
        }
    }
}

/// Héberge un `PuzzleSolveViewModel` créé une seule fois pour toute une
/// série ouverte (bouton "Commencer" de ``PuzzleQueueView``, une fois
/// niveau/phase/type choisis) — le modèle tire lui-même les puzzles un à
/// un selon le filtre, au fil des "Nouveau puzzle".
/// Héberge Visualisation : son modèle (réglages, série en cours, bilan) survit aux reconstructions de la vue.
private struct VisualizationHost: View {
    let sessionKey: String
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: VisualizationViewModel?

    var body: some View {
        Group {
            if let viewModel {
                VisualizationView(viewModel: viewModel, onExit: {})
            } else {
                Color.clear
            }
        }
        .onAppear {
            guard viewModel == nil else { return }
            viewModel = sessionStore.value(for: sessionKey) { VisualizationViewModel(modelContext: modelContext) }
        }
    }
}

/// Héberge la série « Contre la montre » : son modèle survit aux reconstructions de la vue (voir
/// ``SessionStore``), un raté ouvert dans l'Analyse puis refermé retrouve le bilan.
private struct PuzzleRushHost: View {
    let sessionKey: String
    let onExit: () -> Void
    var onAnalyze: (String) -> Void = { _ in }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: PuzzleRushViewModel?

    var body: some View {
        Group {
            if let viewModel {
                PuzzleRushView(viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            guard viewModel == nil else { return }
            viewModel = sessionStore.value(for: sessionKey) { PuzzleRushViewModel(modelContext: modelContext) }
        }
    }
}

private struct PuzzleSessionHost: View {
    let filter: PuzzleSessionFilter
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    let onExit: () -> Void
    let onViewSourceGame: (String) -> Void
    var onOpenLab: (String) -> Void = { _ in }
    var onPlayVsEngine: (String) -> Void = { _ in }
    var onOpenTwoPlayer: (String) -> Void = { _ in }
    var onAnalyzePosition: (String) -> Void = { _ in }
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: PuzzleSolveViewModel?
    @State private var hasAttemptedLoad = false
    /// Distingue « vous n'en avez aucun » de « aucun n'est dû » quand la
    /// série « Mes parties » ne trouve rien — lu seulement dans ce cas.
    @State private var hasOwnPuzzles = false

    var body: some View {
        Group {
            if let viewModel {
                PuzzleSolveView(
                    viewModel: viewModel, onExit: onExit, onViewSourceGame: onViewSourceGame,
                    onOpenLab: onOpenLab, onPlayVsEngine: onPlayVsEngine, onOpenTwoPlayer: onOpenTwoPlayer,
                    onAnalyzePosition: onAnalyzePosition
                )
            } else if hasAttemptedLoad {
                // L'écran de choix n'affiche aucun compte (voir
                // ``PuzzleQueueView``) : une combinaison vide arrive ICI, et
                // le message dit laquelle des raisons s'applique.
                Group {
                    if filter.reviewOnly {
                        EmptyStateView(
                            "Aucun puzzle à revoir",
                            systemImage: "checkmark.seal",
                            description: Text("Vous avez trouvé proprement chaque puzzle qui correspond à ces filtres lors de votre dernière tentative.")
                        )
                    } else if filter.missedOnly {
                        EmptyStateView(
                            "Aucun puzzle raté",
                            systemImage: "checkmark.seal",
                            description: Text("Vous avez réussi chaque puzzle qui correspond à ces filtres lors de votre dernière tentative.")
                        )
                    } else if filter.source == .ownGames, !hasOwnPuzzles {
                        EmptyStateView(
                            "Aucun puzzle de vos parties",
                            systemImage: "person.crop.circle.badge.questionmark",
                            description: Text("Analysez une partie avec des erreurs pour créer des puzzles (menu \"...\" du mode Analyser).")
                        )
                    } else {
                        EmptyStateView(
                            "Aucun puzzle dû",
                            systemImage: "puzzlepiece",
                            description: Text("Plus aucun puzzle dû ne correspond à ces filtres.")
                        )
                    }
                }
                .accessibilityIdentifier("puzzleSessionEmpty")
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil, !hasAttemptedLoad {
                viewModel = sessionStore.value(for: sessionKey) {
                    PuzzleSolveViewModel(filter: filter, modelContext: modelContext)
                }
                if viewModel == nil, filter.source == .ownGames {
                    hasOwnPuzzles = PuzzleSessionDrawer.hasAnyPuzzle(from: .ownGames, in: modelContext)
                }
                hasAttemptedLoad = true
            }
        }
    }
}


/// Héberge un `LabViewModel` créé une seule fois (nouvelle série ou reprise),
/// même discipline de construction paresseuse que les autres hôtes — le
/// moteur du Laboratoire a le même effet de bord process que les autres modes.
private struct LabHost: View {
    let settings: LabGameSettings?
    let resumeState: LabSeriesState?
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    let onExit: () -> Void
    var onAnalyze: (String) -> Void = { _ in }
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: LabViewModel?

    var body: some View {
        Group {
            if let viewModel {
                LabRunView(viewModel: viewModel, onExit: onExit, onAnalyze: onAnalyze)
            } else {
                Color.clear
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    if let resumeState { return LabViewModel(resuming: resumeState) }
                    if let settings { return LabViewModel(settings: settings) }
                    return nil
                }
            }
        }
    }
}

/// Géométrie de la grille des modes : une largeur mini de tuile décide du
/// nombre de colonnes, donc de toute la physionomie de l'accueil.
///
/// Elle vit ici, hors de la vue, parce qu'un test doit pouvoir la vérifier aux
/// largeurs que les simulateurs ne savent pas produire — même parti pris que
/// ``BoardGeometry`` et ``PlayControlBar``.
enum ModeGridMetrics {
    /// Marge du contenu de l'accueil.
    static let contentPadding: CGFloat = 20
    /// Gouttière entre deux tuiles.
    static let spacing: CGFloat = 14
    /// L'écran le plus étroit à supporter : **iPhone 11 Pro en Zoom
    /// d'affichage**, soit 320 × 693 pt pour un panneau de 1125 × 2436
    /// (relevé sur l'appareil : `xcrun devicectl device info displays`).
    static let narrowestScreen: CGFloat = 320

    /// Largeur mini d'une tuile iPhone.
    ///
    /// **160 auparavant** : deux colonnes tenaient à 375 pt — 2 × 160 + 14 =
    /// 334 pour 335 utiles, un point de marge — mais pas à 320, où l'accueil
    /// tombait à UNE colonne et empilait les sept modes. À 132, deux colonnes
    /// tiennent dès 316 pt d'écran.
    ///
    /// Rien ne change au-dessus : la grille adaptative n'ouvrirait une
    /// troisième colonne qu'à partir de 3 × 132 + 2 × 14 = 424 pt utiles,
    /// hors d'atteinte d'un iPhone en portrait (l'iPhone est verrouillé en
    /// portrait depuis le Lot 2).
    static let minTileIPhone: CGFloat = 132

    /// Largeur mini d'une tuile en classe *regular* (iPad, Mac).
    ///
    /// La grille de l'accueil est compacte-seulement, mais celle du hub des
    /// variantes sert aussi en regular — et ``ModeCard`` y affiche les
    /// libellés LONGS (`title`/`subtitle` au lieu de `shortTitle`/
    /// `shortSubtitle`). Avec 132, une fenêtre Mac de 1000 pt ouvrait cinq
    /// colonnes trop étroites pour ce texte : sept tuiles sur huit
    /// tronquaient leur sous-titre, « Course des rois » jusqu'à son titre.
    /// 178 laisse la place aux libellés longs sans jamais descendre sous
    /// deux colonnes.
    static let minTileRegular: CGFloat = 178

    /// Place utile pour les tuiles sur un écran de largeur `screen`.
    static func usableWidth(screen: CGFloat) -> CGFloat {
        screen - 2 * contentPadding
    }

    /// Vrai si `count` colonnes de `tile` points tiennent sur cet écran.
    static func fits(columns count: Int, tile: CGFloat, screen: CGFloat) -> Bool {
        CGFloat(count) * tile + CGFloat(count - 1) * spacing <= usableWidth(screen: screen)
    }
}

/// Tuile BASSE de l'étage « Plus » de l'accueil : icône et titre sur une ligne, sans sous-titre. Même teinte,
/// même identifiant d'accessibilité que la grande tuile qu'elle remplace.
struct CompactModeCard: View {
    let title: LocalizedStringKey
    var shortTitle: LocalizedStringKey? = nil
    let systemImage: String
    var tint: Color = Theme.accent
    var accessibilityID: String? = nil
    /// Icône AU-DESSUS du nom, pour les trois colonnes de « Plus » sur iPhone (18/11/2026 : cinq tuiles depuis
    /// Visualisation ; en deux colonnes, la cinquième restait seule sur sa ligne).
    var stacked = false
    /// Hauteur d'une tuile empilée, donnée par la place (``HomeTileMetrics/miniHeight``) ; `nil` : 82 pt.
    var height: CGFloat? = nil
    /// Un second visage, qui alterne avec le premier toutes les ~2,8 s (02/12/2026) : « Analyser » puis « Importer », l'icône
    /// qui change avec le nom. Sans mouvement réduit seulement ; l'étiquette d'accessibilité reste celle du premier visage.
    var alternate: (title: LocalizedStringKey, systemImage: String)? = nil
    let action: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsAlternate = false
    /// La carte se RETOURNE à chaque cycle (angle autour de l'axe vertical), un reflet la traverse, le symbole rebondit, et la
    /// face flotte doucement entre deux retournements : une tuile qui bouge régulièrement (02/12/2026).
    @State private var angle: Double = 0
    @State private var shine: CGFloat = -1
    @State private var tick = 0
    @State private var bob = false
    private var isRegular: Bool { horizontalSizeClass == .regular }
    private var currentIcon: String { showsAlternate ? (alternate?.systemImage ?? systemImage) : systemImage }
    private var currentTitle: LocalizedStringKey { showsAlternate ? (alternate?.title ?? title) : (shortTitle ?? title) }
    private var currentFullTitle: LocalizedStringKey { showsAlternate ? (alternate?.title ?? title) : title }
    private var floats: Bool { alternate != nil && !reduceMotion }

    var body: some View {
        Button(action: action) {
            Group {
                if stacked {
                    // L'icône grandit un peu (03/12/2026) et porte un léger halo de sa teinte : la tuile garde son rythme, mais
                    // l'icône se lit mieux d'un coup d'œil. 38 pt ; zone courte (écran extérieur du Duo) : 32 pt, halo plus serré.
                    VStack(spacing: (height ?? 82) <= 72 ? 3 : 8) {
                        IconBadge(systemImage: currentIcon, tint: tint, size: (height ?? 82) <= 72 ? 32 : 38)
                            .shadow(color: tint.opacity(0.35), radius: (height ?? 82) <= 72 ? 6 : 8, y: 2)
                        Text(currentTitle)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .symbolEffect(.bounce, value: tick)
                    .offset(y: floats ? (bob ? -2 : 2) : 0)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, minHeight: height ?? 82, maxHeight: height)
                } else {
                    HStack(spacing: 10) {
                        IconBadge(systemImage: currentIcon, tint: tint, size: isRegular ? 38 : 32)
                        Text(isRegular ? currentFullTitle : currentTitle)
                            .font(isRegular ? .headline : .subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer(minLength: 0)
                    }
                    .symbolEffect(.bounce, value: tick)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                    .padding(.horizontal, isRegular ? 16 : 12)
                    .frame(maxWidth: .infinity, minHeight: isRegular ? 64 : 56, alignment: .leading)
                }
            }
            .background {
                ZStack {
                    Theme.cardGradient
                    LinearGradient(colors: [tint.opacity(0.24), tint.opacity(0.04)],
                                   startPoint: stacked ? .top : .leading, endPoint: stacked ? .bottom : .trailing)
                    if floats {
                        // Le reflet : une bande claire qui traverse la tuile après chaque retournement.
                        LinearGradient(colors: [.clear, .white.opacity(0.20), .clear],
                                       startPoint: UnitPoint(x: shine - 0.3, y: 0), endPoint: UnitPoint(x: shine + 0.3, y: 1))
                    }
                }
                .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier(accessibilityID ?? "")
        // Le nom reste celui du premier visage, quel que soit celui qu'on voit : VoiceOver et les tests le retrouvent.
        .accessibilityLabel(Text(shortTitle ?? title))
        .task(id: alternate != nil && !reduceMotion) {
            guard alternate != nil, !reduceMotion else { showsAlternate = false; angle = 0; return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { bob = true }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_600_000_000)
                if Task.isCancelled { break }
                // Le retournement : un quart de tour, on change de visage à plat, puis un ressort le remet de face.
                withAnimation(.easeIn(duration: 0.2)) { angle = 90 }
                try? await Task.sleep(nanoseconds: 200_000_000)
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) { showsAlternate.toggle(); angle = -90 }
                withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { angle = 0 }
                tick += 1
                shine = -0.6
                withAnimation(.easeInOut(duration: 1.0)) { shine = 1.6 }
            }
        }
    }
}

/// Interne et non privée : les tests de mise en page en rendent une à la
/// largeur d'un écran zoomé (320 pt), largeur qu'aucun simulateur iOS 26 ne
/// sait produire — voir ``ModeGridMetrics`` et `HomeGridLayoutTests`.
struct ModeCard: View {
    let title: LocalizedStringKey
    /// Variante COURTE du titre, pour les tuiles iPhone (2 colonnes,
    /// ~160 pt) — `nil` quand le titre tient déjà (un seul mot). Sur iPad,
    /// où la grille laisse largement la place, le titre complet reste
    /// affiché : voir ``isRegular``.
    var shortTitle: LocalizedStringKey?
    let subtitle: LocalizedStringKey?
    /// Variante COURTE du sous-titre — même raison que ``shortTitle``, mais
    /// pour la légende : plusieurs débordaient encore en points de
    /// suspension malgré `minimumScaleFactor`.
    var shortSubtitle: LocalizedStringKey?
    let systemImage: String
    /// Dessin maison à la place du symbole SF — voir ``ModeGlyph``.
    var customGlyph: ModeGlyph? = nil
    var tint: Color = Theme.accent
    let isEnabled: Bool
    var accessibilityID: String? = nil
    /// Le tableau de bord iPad/Mac borne sa colonne à 680 pt : trois tuiles
    /// y sont PLUS ÉTROITES que sur l'accueil iPhone à deux colonnes, et les
    /// sous-titres longs de la classe régulière y finissaient en points de
    /// suspension. Il demande donc les accroches courtes, sans toucher aux
    /// titres — qui, eux, tiennent.
    var prefersShortSubtitle = false
    /// Tuile BASSE, quatre par rangée, pour une fenêtre large et basse (Duo déplié en paysage) : libellés
    /// courts, une ligne chacun.
    var isLow = false
    /// Ce que la tuile dit de VOUS (« Cote 1 480 · 6 à retenter ») — à la place de l'accroche fixe quand il y a
    /// quelque chose à dire. Voir ``HomeLiveInfo``.
    var liveSubtitle: String? = nil
    /// Le petit film du mode, à la place du filigrane (01/12/2026) — voir ``ModeFilm``. `nil` : l'ancienne tuile, qui
    /// sert encore au hub des Variantes.
    var film: ModeFilmKind? = nil
    /// Une illustration vivante à la place du film, au même endroit (hub des Variantes, 04/12/2026 : le mini-plateau de
    /// la variante). Même mise en page que le film : l'icône à gauche, le titre dessous.
    var trailingArt: AnyView? = nil
    /// Hauteur et film donnés par la place (``HomeTileMetrics``) ; sans film, ignorés.
    var tileHeight: CGFloat? = nil
    var filmWidth: CGFloat = 92
    let action: () -> Void

    /// Sur iPad (classe régulière), la tuile grandit avec la grille à 3
    /// colonnes fixes (voir ``HomeView/modeGridColumns``) — sinon la carte
    /// garde sa hauteur iPhone (132 pt) dans une colonne bien plus large,
    /// et l'écart entre icône et texte se creuse au lieu de rester équilibré.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var isRegular: Bool { horizontalSizeClass == .regular }
    private var hasFilm: Bool { film != nil || trailingArt != nil }
    private var filmHeight: CGFloat { tileHeight ?? 148 }
    private var cardHeight: CGFloat { hasFilm ? filmHeight : (isLow ? 118 : (isRegular ? 168 : 132)) }
    private var iconSize: CGFloat { hasFilm ? (filmHeight <= 124 ? 36 : (filmHeight >= 172 ? 44 : 40)) : (isLow ? 40 : (isRegular ? 58 : 48)) }
    private var ghostIconSize: CGFloat { isLow ? 84 : (isRegular ? 118 : 96) }
    private var displayedTitle: LocalizedStringKey { isRegular && !isLow && !hasFilm ? title : (shortTitle ?? title) }
    private var displayedSubtitle: LocalizedStringKey {
        isRegular && !prefersShortSubtitle && !isLow && !hasFilm
            ? (subtitle ?? "Bientôt")
            : (shortSubtitle ?? subtitle ?? "Bientôt")
    }

    /// L'icône « fantôme » du fond : la même forme, en très pâle, débordant
    /// dans le coin. Le dessin maison n'a pas de couleur unique — on n'en
    /// garde donc que la SILHOUETTE, teintée comme le reste, en s'en servant
    /// de masque.
    @ViewBuilder
    private var ghostIcon: some View {
        if let customGlyph {
            tint.opacity(isEnabled ? 0.09 : 0.04)
                .frame(width: ghostIconSize, height: ghostIconSize)
                .mask { customGlyph.view(outlined: false) }
        } else {
            // 0,08 (0,14 jusqu'au 01/12/2026) : le filigrane accompagne, il ne dispute plus la place au texte.
            Image(systemName: systemImage)
                .font(.system(size: ghostIconSize, weight: .semibold))
                .foregroundStyle(tint.opacity(isEnabled ? 0.08 : 0.03))
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                IconBadge(
                    systemImage: systemImage, customGlyph: customGlyph,
                    tint: tint, size: iconSize, isEnabled: isEnabled
                )

                Spacer(minLength: hasFilm ? 4 : (isLow ? 8 : 16))

                // `lineLimit` + `minimumScaleFactor` : la carte a une
                // hauteur FIGÉE — aux tailles d'accessibilité XXL, un titre
                // sans borne déborderait de la tuile.
                Text(displayedTitle)
                    .font(hasFilm ? .system(size: filmHeight >= 172 ? 19 : 17, weight: .bold) : (isRegular && !isLow ? .title3.weight(.semibold) : .headline))
                    .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.textTertiary)
                    .lineLimit(isLow || hasFilm ? 1 : 2)
                    .minimumScaleFactor(0.8)

                Group {
                    if let liveSubtitle { Text(verbatim: liveSubtitle) } else { Text(displayedSubtitle) }
                }
                    .font(hasFilm ? .system(size: filmHeight >= 172 ? 13.5 : 12.5) : (isLow ? .subheadline : .callout))
                    // Pas dans la teinte du mode : « Défaite contre Maia » en vert se lisait comme une réussite. Un
                    // texte plus clair que l'accroche suffit à dire « ceci vous concerne ».
                    .foregroundStyle(liveSubtitle == nil ? Theme.textSecondary : Theme.textPrimary.opacity(0.88))
                    .accessibilityIdentifier(liveSubtitle == nil ? "" : "liveSubtitle")
                    .padding(.top, 2)
                    .lineLimit(isLow ? 1 : 2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(hasFilm ? (filmHeight <= 124 ? 11 : (filmHeight >= 172 ? 16 : 13)) : (isLow ? 14 : (isRegular ? 20 : 16)))
            .frame(height: cardHeight)
            .background {
                ZStack {
                    Theme.cardGradient
                    // Voile de la TEINTE du mode sur toute la carte (C1, 24/10) :
                    // la couleur n'était qu'une petite icône sur un gris
                    // quasi identique d'un mode à l'autre. Plus dense en haut à
                    // gauche, il s'efface vers le coin opposé — le texte, blanc,
                    // reste lisible (contraste vérifié sur les huit teintes).
                    LinearGradient(
                        colors: [tint.opacity(isEnabled ? 0.30 : 0.05), tint.opacity(isEnabled ? 0.05 : 0.01)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                    // Grande icône décorative "fantôme" débordant dans le
                    // coin, dans la teinte du mode — donne un caractère
                    // illustré à chaque tuile sans image bitmap.
                    if let film {
                        // Le film du mode, en haut à droite : l'icône est à gauche, le titre dessous.
                        ModeFilm(kind: film, tint: tint, width: filmWidth)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .padding(.top, filmHeight <= 124 ? 4 : 8)
                            .padding(.trailing, 4)
                    } else if let trailingArt {
                        trailingArt
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .padding(.top, 10)
                            .padding(.trailing, 10)
                    } else {
                    ghostIcon
                        .offset(x: isLow ? 50 : (isRegular ? 56 : 46), y: isLow ? 30 : (isRegular ? 42 : 34))
                        // Purement décorative — et invisible au-delà de la
                        // carte, que `clipShape` écrête. L'accessibilité, elle,
                        // ne sait pas qu'elle est écrêtée : sans ce masquage,
                        // la `frame` annoncée de la tuile allait jusqu'à
                        // 17,5 pt HORS de l'écran sur iPhone SE, VoiceOver
                        // voyait un glyphe qui ne dit rien, et le détecteur de
                        // débordement du Lot 0 signalait l'accueil à tort.
                        .accessibilityHidden(true)
                    }
                }
                // Le FOND ENTIER est décoratif, et surtout : il est écrêté
                // ici même. `clipShape` plus bas masque le débordement à
                // l'œil, mais la géométrie annoncée à l'accessibilité, elle,
                // continuait d'inclure l'icône fantôme — la tuile se
                // déclarait 198 pt de large pour 160,5 réels, soit 17,5 pt
                // hors écran sur iPhone SE.
                .clipped()
                .accessibilityHidden(true)
            }
            .clipShape(Theme.cardShape)
            // Bordure en dégradé de la teinte : accroche la lumière en haut
            // à gauche et se fond dans le trait neutre en bas — plus de
            // relief qu'un liseré uniforme.
            .overlay(
                Theme.cardShape.strokeBorder(
                    LinearGradient(
                        colors: [tint.opacity(isEnabled ? 0.48 : 0.10), Theme.stroke],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
            )
            // La petite flèche ↗ du coin est partie le 01/12/2026 : elle évoquait un lien qui SORT de l'app.
            .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.6)
        .accessibilityLabel(Text(title))
        // Le libellé ne porte que le titre : la nouvelle de la tuile passe en VALEUR, lue après lui.
        .accessibilityValue(Text(verbatim: liveSubtitle ?? ""))
        .accessibilityIdentifier(accessibilityID ?? "")
    }
}

#Preview {
    HomeView()
}
