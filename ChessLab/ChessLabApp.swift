import SwiftData
import SwiftUI
import UIKit

@main
struct ChessLabApp: App {
    /// La base, REMPLAÇABLE en cours de session (voir ``StoreHost``). Ouverte ICI, avant le corps de `init` :
    /// les remises à zéro des tests UI (``prepareStoreLaunch()``) doivent précéder son ouverture.
    private let storeHost: StoreHost = {
        ChessLabApp.prepareStoreLaunch()
        // Le moniteur écoute AVANT l'ouverture de la base : la mise en route de CloudKit et l'envoi de ce
        // qui attendait se jouent dès le lancement — branché après le premier écran, il les manquait, et
        // l'état « dernier échange » restait celui de la veille (essai sur iPhone, 17/11/2026).
        CloudSyncMonitor.shared.start()
        let host = StoreHost.shared
        host.install(ChessLabApp.openModelContainer(), open: { ChessLabApp.openModelContainer() })
        host.willRelease = {
            UserOpeningStore.shared.detach()
            CloudImportResponder.stop()
        }
        host.didOpen = { container in
            UserOpeningStore.shared.attach(context: container.mainContext)
            CloudImportResponder.start(context: container.mainContext)
        }
        return host
    }()
    @State private var settings = AppSettings.shared
    #if targetEnvironment(macCatalyst)
    /// Uniquement pour élaguer la barre de menus — voir ``MacMenuDelegate``.
    @UIApplicationDelegateAdaptor(MacMenuDelegate.self) private var menuDelegate
    #else
    /// Les orientations selon la taille de l'écran — voir ``OrientationPolicy``.
    @UIApplicationDelegateAdaptor(OrientationDelegate.self) private var orientationDelegate
    #endif

    init() {
        // Ignorer SIGPIPE, par précaution. Le moteur vendorisé
        // (``CStockfishKit``) ne communique plus par un tuyau POSIX — il pousse
        // les commandes dans une file en mémoire et redirige les `streambuf`
        // C++, donc il ne peut plus lever SIGPIPE (contrairement à
        // ChessKitEngine, dont le `write()` brut sur pipe tuait l'app par
        // « signal 13 » à l'arrêt d'un moteur). On garde la garde : elle est
        // sans coût et protège tout futur code faisant de l'I/O sur pipe.
        signal(SIGPIPE, SIG_IGN)

        // Utilisé par les tests UI pour repartir de réglages vierges,
        // indépendamment des parties précédentes sur le simulateur.
        //
        // AVANT de toucher `AppSettings.shared` : son `init` lit ces clés une
        // fois pour toutes et les garde en mémoire. Effacées après, elles
        // restaient vivantes pour toute la session — le réglage était bien
        // remis à zéro sur le disque, et l'app continuait d'afficher l'ancien
        // (constaté le 28/09/2026 sur le nom du joueur ; la langue avait le
        // même défaut, en silence).
        if CommandLine.arguments.contains("-resetPlaySettings") {
            PlaySettingsStore.clear()
            // La dernière cadence retenue par chaque écran (Limite de temps).
            for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix("timeLimit.") {
                UserDefaults.standard.removeObject(forKey: key)
            }
            AutosaveStore.clearPlay()
            AutosaveStore.clearTwoPlayer()
            GuessProgressStore.clearFile()
            // …et leur copie dans le magasin clé-valeur (synchro déjà remise à zéro, donc `clear` n'y touche
            // pas) : un test qui allume la synchro ne doit pas hériter de la partie d'un test précédent.
            NSUbiquitousKeyValueStore.default.removeObject(forKey: SyncedAutosave.play.key)
            NSUbiquitousKeyValueStore.default.removeObject(forKey: SyncedAutosave.twoPlayer.key)
            // Repartir sur la langue du SYSTÈME : sans ça, un choix de langue
            // laissé par un test précédent (le simulateur ne se réinitialise
            // pas entre les runs) rendrait les libellés imprévisibles.
            UserDefaults.standard.removeObject(forKey: "settings.appLanguage")
            // Même raison pour le nom du joueur.
            UserDefaults.standard.removeObject(forKey: "settings.playerName")
        }

        // Toucher le singleton AVANT tout rendu : son init applique la langue
        // choisie (``LocalizationController``), pour que le tout premier écran
        // s'affiche déjà dans la bonne langue.
        _ = AppSettings.shared
        // Outils de capture (visuels et vidéos App Store) : la visite guidée
        // démarre une seconde après l'accueil sur une installation vierge et
        // son voile prendrait la place des écrans à capturer. Déclarée vue.
        if CommandLine.arguments.contains("-discoveryTourSeen") {
            DiscoveryTourMemory.markSeen()
            DiscoveryTourMemory.markWhatsNewSeen()
        }
        // Tests d'interface de Coup de maître : la partie immortelle, jouée par un test, reste dans la liste du suivant.
        if CommandLine.arguments.contains("-guessShowPlayed") {
            UserDefaults.standard.set(false, forKey: GuessTheMoveExplorerView.hidePlayedKey)
        }

        #if DEBUG
        // Banc de voix synthétiques (voir `VoiceSynthBench`) : seulement avec l'argument, jamais dans une version publiée.
        if VoiceSynthBench.isRequested { Task { await VoiceSynthBench.run() } }
        #endif

        // Pré-chauffe le moteur audio (session + synthèse des buffers) et
        // les générateurs haptiques hors du premier coup : sans ça, jouer le
        // tout premier coup subit un à-coup (init de SoundPlayer sur le
        // MainActor) et une latence haptique.
        Task { @MainActor in
            _ = SoundPlayer.shared
            Haptics.prepare()
        }
    }

    var body: some Scene {
        WindowGroup {
          // La base peut changer en cours de session (synchro iCloud allumée ou éteinte) : le portail rend
          // l'interface sur la base du moment, ou l'écran de passage pendant l'échange (voir StoreHost).
          StoreGate {
            HomeView()
                .task {
                    // Répertoires personnels : la base remplace les fichiers, et
                    // reprend au passage ceux des versions précédentes. Rejoué
                    // après un changement de base (nouvelle interface, nouvelle tâche).
                    if let container = storeHost.container {
                        UserOpeningStore.shared.attach(context: container.mainContext)
                    }

                    // Réglages et parties en cours : le même interrupteur iCloud
                    // que les données (magasin clé-valeur, branché ET débranché à
                    // chaud — voir KeyValueSyncSwitch). La langue et les sons
                    // restent propres à l'appareil (voir SettingsCloudSync).
                    KeyValueSyncSwitch.apply()
                    // Le moniteur écoute les VRAIS échanges CloudKit pour les Réglages.
                    CloudSyncMonitor.shared.start()
                    // Ce qui arrive d'iCloud est fusionné À L'ARRIVÉE (voir CloudImportResponder).
                    if let container = storeHost.container {
                        CloudImportResponder.start(context: container.mainContext)
                    }
                    // Les notifications SILENCIEUSES de CloudKit : sans elles, un changement fait sur un
                    // autre appareil n'arrive qu'au prochain lancement à froid — et iOS garde l'app en
                    // mémoire des jours entiers (cause probable du retour du 16/11/2026). Aucune
                    // autorisation demandée : rien ne s'affiche, iOS réveille seulement l'app.
                    if CloudSyncSettingsStore.activeAtLaunch {
                        UIApplication.shared.registerForRemoteNotifications()
                    }
                    #if DEBUG && targetEnvironment(simulator)
                    DebugSyncDevice.startFakeRemoteActivity()
                    #endif

                }
                // Traits réels de la fenêtre (classes de taille, taille,
                // encoches) exposés aux tests de mise en page — et affichés
                // à l'écran avec `-showTraits`. Voir ``LayoutTraitsProbe``.
                //
                // Posée AVANT la bascule d'ossature, donc à l'intérieur : la
                // sonde rapporte ainsi la classe effectivement vue par
                // `HomeView`, surcharge de test comprise.
                .layoutTraitsProbe()
                // Bascule d'ossature à la demande (`-skeletonToggle`), pour
                // tester la survie de la partie — voir ``SkeletonOverride``.
                .skeletonOverride()
                // Une fenêtre plus étroite que le plus étroit des iPad prend
                // la disposition iPhone — voir ``NarrowWindowLayout``. Posée
                // AU-DESSUS de la bascule de test, qui reste maîtresse quand
                // elle force une classe.
                .narrowWindowSizeClass()
                .refreshesSupportedOrientations()
          }
          .preferredColorScheme(.dark)
          // `Text` dépend de la locale de l'environnement : la changer
          // force SwiftUI à re-rendre chaque `Text`, qui re-résout alors
          // sa clé via le bundle détourné (langue in-app). On NE force
          // PAS un `.id()` sur toute la racine : cela reconstruirait la
          // `NavigationStack` et renverrait l'utilisateur à l'accueil au
          // moindre changement de langue.
          .environment(\.locale, settings.locale)
          .environment(\.layoutDirection, settings.layoutDirection)
          .environment(\.calendar, Date.appCalendar(settings.locale))
        }
        // Barre de menus macOS. Sur iOS/iPadOS, `commands` alimente le menu
        // matériel du clavier (⌘ maintenu) — utile là aussi, donc pas de
        // garde de plateforme.
        .commands { ChessLabCommands() }
    }

    /// Conteneur SwiftData local par défaut. Les modèles (``GameRecord``,
    /// ``Puzzle``) sont écrits dès maintenant pour être compatibles
    /// CloudKit, mais la synchronisation réelle reste désactivée tant que
    /// ``CloudSyncSettingsStore/isEnabled`` n'est pas activé — ce qui
    /// nécessite au préalable un ajout MANUEL, une seule fois, de la
    /// capacité iCloud dans Xcode (Signing & Capabilities), une étape
    /// interactive/réseau qu'on ne peut pas fiabiliser via `xcodebuild` seul
    /// dans cet environnement. Voir PROGRESS.md.
    /// Une fois par lancement, AVANT d'ouvrir la base. Tests UI : repartir synchro ÉTEINTE et sans
    /// proposition déclinée. Ici, et non dans `init` : la base est ouverte AVANT le corps de `init`, et doit
    /// voir l'interrupteur déjà remis à zéro.
    private static func prepareStoreLaunch() {
        if CommandLine.arguments.contains("-resetPlaySettings") {
            CloudSyncSettingsStore.isEnabled = false
            UserDefaults.standard.removeObject(forKey: "sync.invitationDismissed")
            CloudDeviceName.custom = nil
        }
        #if DEBUG && targetEnvironment(simulator)
        DebugSyncDevice.apply()
        #endif
    }

    /// Ouvre la base selon l'interrupteur iCloud du moment — au lancement, et à chaque changement de base en
    /// cours de session (``StoreHost``).
    static func openModelContainer() -> ModelContainer {
        let schema = Schema([
            GameRecord.self, Puzzle.self, PuzzleProgress.self,
            OpeningPositionProgress.self, OpeningReviewLog.self, RepertoireMembership.self, UserOpeningRecord.self,
            WoodpeckerProgram.self, WoodpeckerAttemptRecord.self, SyncedPuzzleCollection.self,
            GuessAttemptRecord.self, SyncedOwnPuzzle.self,])

        // Deux stores SÉPARÉS, et non un seul :
        // - « Games » (parties de l'utilisateur + PROGRESSION puzzles) :
        //   synchronisable via iCloud. `PuzzleProgress` est petit (quelques
        //   centaines d'entrées personnelles) et voyage donc sans souci.
        // - « Puzzles » (bibliothèque Lichess EMBARQUÉE) : local-only, JAMAIS
        //   synchronisé. Dans un store commun, activer CloudKit poussait les
        //   ~100 000 puzzles embarqués — identiques sur chaque appareil — vers
        //   l'iCloud de l'utilisateur (CKError 429, throttling, quota gaspillé).
        //   Les modèles sont indépendants (aucune relation croisée), la
        //   séparation est valide. La bibliothèque se re-seed depuis le bundle
        //   si le store est neuf ; ``PuzzleProgressSync`` réinjecte la
        //   progression synchronisée dans les `Puzzle` locaux.
        // Progression des ouvertures (``OpeningPositionProgress`` /
        // ``OpeningReviewLog`` / ``RepertoireMembership``) : même store « Games »
        // synchronisé que les parties et la progression puzzle — on ÉTEND la
        // pile existante plutôt que d'en créer une seconde. Indexée par FEN
        // normalisée, granulaire (une entrée par position) pour éviter les
        // conflits d'écriture massifs. Ajout ADDITIF (nouveaux types, aucune
        // propriété requise) : migration SwiftData légère et sans risque.
        let gamesConfig = ModelConfiguration(
            "Games",
            schema: Schema([
                GameRecord.self, PuzzleProgress.self,
                OpeningPositionProgress.self, OpeningReviewLog.self, RepertoireMembership.self,
                // Répertoires personnels : ajout ADDITIF au store synchronisé.
                // Ils vivaient en fichiers locaux et ne suivaient donc aucun
                // appareil — ce que l'aide devait avouer à l'utilisateur.
                UserOpeningRecord.self,
                // Programmes Woodpecker (23/10/2026) : progression
                // personnelle, ajout ADDITIF comme les répertoires.
                WoodpeckerProgram.self,
                // Ses réponses, une par enregistrement (17/11/2026) : le plan ne repart plus
                // entier vers iCloud à chaque puzzle. Ajout ADDITIF.
                WoodpeckerAttemptRecord.self,
                // Collections de puzzles importées (05/11/2026) : leur copie
                // iCloud, un PGN compressé par collection. Ajout ADDITIF.
                SyncedPuzzleCollection.self,
                // « Devinez le coup » (28/11/2026) : un enregistrement par partie terminée, jamais modifié —
                // le meilleur score et les essais s'en déduisent. Ajout ADDITIF.
                GuessAttemptRecord.self,
                // Les puzzles de VOS parties (18/12/2026, demande de Mohammed) : leur copie iCloud, une par position,
                // avec l'étoile et la marque de suppression (``OwnPuzzleSync``). Ajout ADDITIF.
                SyncedOwnPuzzle.self,
            ]),
            isStoredInMemoryOnly: false,
            cloudKitDatabase: CloudSyncSettingsStore.isEnabled ? .automatic : .none
        )
        let puzzlesConfig = ModelConfiguration(
            "Puzzles",
            schema: Schema([Puzzle.self]),
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .none
        )
        let configurations = [gamesConfig, puzzlesConfig]

        // 1) Tentative normale.
        if let container = try? ModelContainer(for: schema, configurations: configurations) {
            UserDefaults.standard.removeObject(forKey: Self.openFailureKey)
            CloudSyncSettingsStore.activeAtLaunch = CloudSyncSettingsStore.isEnabled
            // Ménage, une fois les stores nommés ouverts avec succès — donc
            // seulement quand on est SÛR que la séparation Games/Puzzles est
            // bien celle en vigueur. Voir ``LocalStoreMaintenance`` : l'ancien
            // store combiné pesait 58 Mo de doublons jamais rouverts, et les
            // quarantaines jusqu'à 240 Mo invisibles pour l'utilisateur.
            if let appSupport = try? FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: false
            ) {
                LocalStoreMaintenance.purgeOrphanedDefaultStore(in: appSupport)
                LocalStoreMaintenance.pruneQuarantines(in: appSupport)
            }
            return container
        }
        // 2) Store local illisible. Politique arbitrée le 18/08 (bug18aout §3),
        //    en DEUX temps plutôt qu'une destruction immédiate :
        //    - PREMIER échec : on ne touche à RIEN — un disque plein ou un
        //      verrou transitoire ne justifie pas de perdre des données. La
        //      session tourne en mémoire (dégradée) et on retentera au
        //      prochain lancement.
        //    - DEUXIÈME échec consécutif : le store est tenu pour corrompu.
        //      Il est mis en QUARANTAINE (renommé, récupérable au support),
        //      jamais supprimé, puis recréé à neuf. Parties en cours dans les
        //      autosaves JSON ; bibliothèque de puzzles re-seedée.
        let failures = UserDefaults.standard.integer(forKey: Self.openFailureKey)
        UserDefaults.standard.set(failures + 1, forKey: Self.openFailureKey)
        if failures >= 1 {
            quarantineLocalStore()
            if let container = try? ModelContainer(for: schema, configurations: configurations) {
                UserDefaults.standard.removeObject(forKey: Self.openFailureKey)
                CloudSyncSettingsStore.activeAtLaunch = CloudSyncSettingsStore.isEnabled
                return container
            }
        }
        // 3) Dernier recours : conteneur en mémoire — session dégradée
        //    (rien n'est persisté) mais pas de crash.
        // `cloudKitDatabase: .none` : session dégradée PUREMENT locale — avec
        // l'entitlement iCloud, un défaut `.automatic` tenterait CloudKit sur
        // un store en mémoire et crasherait ce dernier recours.
        let memoryConfiguration = ModelConfiguration(
            schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
        )
        do {
            let container = try ModelContainer(for: schema, configurations: [memoryConfiguration])
            // La bannière de l'accueil doit avouer la session sans base.
            SessionDegradation.isInMemory = true
            return container
        } catch {
            fatalError("Impossible de créer même un conteneur en mémoire : \(error)")
        }
    }

    /// Supprime les fichiers des stores SwiftData locaux (les deux stores
    /// nommés « Games »/« Puzzles », plus leurs journaux WAL/SHM). L'ancien
    /// store combiné « default » est aussi purgé : orphelin depuis la
    /// séparation, il ne sert plus à rien.
    /// Compte les échecs d'ouverture CONSÉCUTIFS du conteneur — remis à zéro
    /// au premier succès. C'est lui qui sépare l'incident transitoire (disque
    /// plein) de la corruption réelle.
    static let openFailureKey = "container.openFailures"

    /// Met les stores locaux en QUARANTAINE au lieu de les supprimer.
    /// La mécanique — et ses limites de taille et d'âge — vit dans
    /// ``LocalStoreMaintenance``, pour être testable hors de l'app.
    private static func quarantineLocalStore() {
        guard let appSupport = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        ) else { return }
        LocalStoreMaintenance.quarantineStores(in: appSupport)
    }
}
