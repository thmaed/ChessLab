import ChessKit
import CStockfishKit
import Foundation
import Observation
import os
import SwiftData
import UIKit

/// Coup en attente de sélection de promotion.
struct PendingPromotion {
    let scratch: Board
    let move: Move
}

/// Avertissement de gaffe **rétroactif** : le coup est déjà joué (le
/// plateau réagit toujours immédiatement au geste de l'utilisateur), on
/// propose seulement de reprendre après coup si l'évaluation s'est
/// nettement dégradée.
struct PendingBlunderWarning {
    enum Severity: Equatable {
        /// Perte d'évaluation en centipions (cas courant).
        case centipawns(Int)
        /// Le coup a laissé passer un mat forcé qu'on avait.
        case missedMate
        /// Le coup concède un mat forcé à l'adversaire.
        case allowsMate
    }
    let severity: Severity

    /// Message prêt à afficher — le cas centipions est borné à ~10 pions
    /// (un mat encodé en ±10 000 cp donnerait sinon « 92 pion(s) »).
    var message: String {
        switch severity {
        case .missedMate:
            LocalizationController.string("Ce coup laisse passer un mat forcé.")
        case .allowsMate:
            LocalizationController.string("Ce coup permet un mat forcé à l'adversaire.")
        case let .centipawns(drop):
            LocalizationController.string(
                "Ce coup fait perdre environ %lld pion(s) d'évaluation.", min(drop, 1_000) / 100
            )
        }
    }
}

/// Orchestre une partie du mode Jouer : état de l'échiquier (``Board``),
/// historique (``Game``), moteur adverse, pendule et aides.
@Observable
@MainActor
final class PlayViewModel {

    // MARK: État d'échecs

    private(set) var board: Board
    private(set) var game: Game
    private(set) var currentIndex: MoveTree.Index
    /// Historique linéaire des coups joués (utilisé pour la liste de coups,
    /// le takeback et l'autosauvegarde).
    private(set) var moveLog: [Move] = []

    // MARK: Rôles

    let settings: PlayGameSettings
    /// L'identité de la partie (voir ``AutosaveRecord/gameID``) : distingue, entre deux appareils, la suite
    /// de cette partie d'une autre.
    let gameID: UUID
    let userColor: Piece.Color
    let engineColor: Piece.Color
    private let modelContext: ModelContext

    // MARK: Moteur

    private var engine: EngineController?
    private(set) var isEngineThinking = false
    private var recentEngineEvalsCp: [Int] = []

    // MARK: Adversaire Maia

    /// Le personnage de la partie (mode « Personnage »), sinon `nil`.
    var opponentProfile: OpponentProfile? { settings.opponentProfile }
    private var maiaOpponent: MaiaOpponent?
    /// Vrai quand le modèle n'a pas pu être chargé ou n'a pas répondu : le
    /// personnage se replie sur Stockfish bridé à son niveau pour le reste
    /// de la partie (quatrième cas du filet).
    private(set) var isMaiaUnavailable = false
    /// Chaque intervention du filet Stockfish derrière Maia, dans l'ordre.
    private(set) var safetyNetInterventions: [SafetyNetReason] = []

    /// Vrai quand c'est Maia qui joue les coups de l'adversaire.
    var isMaiaOpponentActive: Bool { opponentProfile != nil && !isMaiaUnavailable }

    /// Nom affiché de l'adversaire : le prénom du personnage, sinon
    /// « Ordinateur » localisé.
    var opponentDisplayName: String {
        opponentProfile?.displayFirstName ?? LocalizationController.string("Ordinateur")
    }

    /// Une ligne pour l'écran de fin : qui était l'adversaire, à quel niveau,
    /// et combien de fois Stockfish est intervenu derrière lui. `nil` en mode
    /// Niveau Elo.
    var opponentSummaryLine: String? {
        guard let profile = opponentProfile else { return nil }
        let level = Int(settings.eloSliderValue.rounded())
        var line = LocalizationController.string("Contre %@, niveau %lld", "\(profile.displayFirstName) « \(profile.displayNickname) »", level)
        let interventions = safetyNetInterventions.filter { $0 != .unavailable }.count
        if isMaiaUnavailable {
            line += " · " + LocalizationController.string("Maia indisponible, Stockfish a joué")
        } else if interventions > 0 {
            line += " · " + LocalizationController.string("Stockfish est intervenu %lld fois", interventions)
        }
        return line
    }

    /// Réglage de force envoyé à Stockfish pour la session : plein pot quand
    /// Maia joue (Stockfish n'est alors que filet et analyste), bridé au
    /// curseur sinon — y compris quand Maia s'est révélé indisponible.
    private var sessionStrength: EngineStrength {
        isMaiaOpponentActive ? .maximum : settings.strength
    }
    /// Vrai si Stockfish n'a pas démarré (réseau NNUE absent, mémoire…).
    /// Sans cet état, l'échec était totalement silencieux : les commandes
    /// partaient dans le vide, aucun `bestmove` n'arrivait jamais et la
    /// partie restait figée sans le moindre message — la vue affiche
    /// désormais une bannière « Moteur indisponible ».
    private(set) var isEngineUnavailable = false

    /// Vrai le temps d'une tentative de reprise : le bouton « Réessayer »
    /// affiche alors un indicateur, et un second appui ne relance pas un
    /// redémarrage par-dessus le premier.
    private(set) var isRetryingEngine = false

    /// File sérielle pour tout ce qui touche au moteur : garantit qu'une
    /// seule opération (coup du moteur, indice en continu, barre d'éval,
    /// vérification de gaffe) parle au moteur à la fois, sans quoi leurs
    /// flux de réponses UCI se mélangeraient.
    private var engineQueue: Task<Void, Never> = Task {}

    // MARK: Pendule

    private(set) var clock: GameClock?
    /// Vrai si la pendule a été suspendue par un passage en arrière-plan
    /// (et doit donc reprendre au retour au premier plan).
    private var clockPausedForBackground = false

    // MARK: Interaction plateau

    var selectedSquare: Square?
    var legalTargetSquares: [Square] = []
    private(set) var lastMove: Move?
    var hintMoves: [HintMove] = []
    private(set) var isHintAnalyzing = false
    /// Vrai tant que l'utilisateur n'a pas désactivé l'indice : contrairement
    /// à ``isHintAnalyzing`` (recherche moteur en cours), ce drapeau survit
    /// aux coups joués pour permettre de relancer automatiquement l'analyse
    /// une fois le trait revenu à l'utilisateur.
    private(set) var hintsWanted = false
    /// Profondeur de recherche atteinte par l'analyse d'indice en cours (nil
    /// tant qu'aucune info n'est encore arrivée ou que l'indice est arrêté).
    private(set) var hintDepth: Int?
    private var hintTask: Task<Void, Never>?

    // MARK: Barre d'évaluation (optionnelle)

    /// Évaluation courante en centipions du point de vue des BLANCS.
    private(set) var currentEvalCp: Int?
    /// Mat en N (positif = les blancs matent), du point de vue des BLANCS.
    private(set) var currentEvalMate: Int?

    // MARK: Sheets / alertes

    var pendingPromotion: PendingPromotion?
    var pendingBlunderWarning: PendingBlunderWarning?
    var pendingDrawOffer = false
    /// Le moteur ne propose nulle qu'une fois par partie ; sans ce verrou,
    /// une finale égale redéclencherait l'offre à chaque coup après refus.
    private var engineHasOfferedDraw = false
    // MARK: À l'aveugle (17/11/2026)

    /// Combien de fois l'échiquier a été révélé (« Coup d'œil », chaque appui compte). Gardé dans la
    /// sauvegarde : une partie reprise, ici ou sur un autre appareil, garde son compte.
    private(set) var peekCount = 0
    /// Le doigt est posé sur « Coup d'œil » : tout se voit.
    private(set) var isPeeking = false
    /// Un message bref à l'aveugle (« Coup impossible ») ; le numéro relance son affichage.
    struct BlindNotice: Equatable { let id: Int; let text: String }
    private(set) var blindNotice: BlindNotice?
    private var blindNoticeID = 0

    var isBlindfold: Bool { settings.isBlindfold }

    /// Ce que le plateau montre : le masque du niveau, sauf pendant un coup d'œil et une fois la partie
    /// finie (les pièces réapparaissent).
    var boardMask: PieceMask {
        guard isBlindfold, outcome == nil, !isPeeking else { return .none }
        return settings.blindfold.mask(user: userColor)
    }

    /// Un coup d'œil reste affiché AU MOINS ce temps, même après un appui bref : en dessous, l'échiquier
    /// clignotait sans qu'on ait le temps de rien voir (demande de l'utilisateur, 17/11/2026).
    static let minimumPeek: TimeInterval = 0.7
    private var peekStartedAt: Date?
    private var peekEndTask: Task<Void, Never>?

    /// Ce qu'il reste à montrer après un relâchement, pour atteindre ``minimumPeek``.
    static func peekHoldRemaining(pressedAt: Date, releasedAt: Date) -> TimeInterval {
        max(0, minimumPeek - releasedAt.timeIntervalSince(pressedAt))
    }

    func beginPeek() {
        guard isBlindfold, outcome == nil else { return }
        // Un nouvel appui pendant le délai de fin du précédent : on garde l'échiquier, et l'appui compte.
        peekEndTask?.cancel()
        peekEndTask = nil
        peekStartedAt = Date()
        peekCount += 1
        isPeeking = true
        persistAutosave()
    }

    func endPeek() {
        guard isPeeking, let started = peekStartedAt else { return }
        let remaining = Self.peekHoldRemaining(pressedAt: started, releasedAt: Date())
        guard remaining > 0 else {
            isPeeking = false
            return
        }
        peekEndTask?.cancel()
        peekEndTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(remaining))
            guard !Task.isCancelled else { return }
            self?.isPeeking = false
        }
    }

    /// Le dernier coup de l'adversaire, en SAN (notation affichée par l'appelant) — en gros au-dessus du
    /// plateau à l'aveugle. `nil` si le dernier coup est le nôtre.
    var lastOpponentMoveSAN: String? {
        guard let last = moveLog.last, last.piece.color == engineColor else { return nil }
        return last.san
    }

    /// Au bilan : « À l'aveugle · Tout caché · 2 coups d'œil ».
    var blindSummaryLine: String {
        let peeks = LocalizationController.counted(peekCount, one: "%lld coup d'œil", other: "%lld coups d'œil")
        return "\(LocalizationController.string("À l'aveugle")) · \(LocalizationController.string(settings.blindfold.title)) · \(peeks)"
    }

    // MARK: Coups à la voix (19/11/2026)

    /// Ce que la voix a donné, un instant en haut du plateau : le coup joué (le retour est À L'ÉCRAN seulement,
    /// décision du 19/11/2026), ou ce qui n'a pas marché.
    struct VoiceNotice: Equatable { let id: Int; let text: String; let isError: Bool }
    private(set) var voiceNotice: VoiceNotice?
    private var voiceNoticeID = 0

    enum VoiceReply: Equatable {
        case played(String), undone, cannotUndo, ambiguous, conflicting, illegal, notUnderstood, ignored
    }

    /// L'interrupteur « Micro » au-dessus du plateau (19/11/2026, à la place de la pause) : coupé, le micro est
    /// LIBÉRÉ (plus d'écoute, plus de témoin orange) ; l'état voyage avec la partie en cours (autosauvegarde),
    /// on le retrouve en revenant à la partie. Le plateau, lui, joue toujours.
    private(set) var voiceMicOn = true

    func setVoiceMic(_ on: Bool) {
        guard settings.voiceMoves, voiceMicOn != on else { return }
        voiceMicOn = on
        persistAutosave()
    }

    /// C'est au joueur, la partie se joue et le micro est allumé : il peut écouter.
    var isVoiceTurn: Bool { settings.voiceMoves && voiceMicOn && canUserAct && !isReviewing }

    private var voiceVocabulary: VoiceMoveParser.Vocabulary {
        VoiceMoveParser.vocabulary(for: LocalizationController.activeLanguageCode)
    }

    /// Les façons de dire les coups légaux, données en indices à la reconnaissance.
    var voiceHints: [String] {
        VoiceMoveParser.spokenForms(of: VoiceMoveParser.candidates(in: board), vocabulary: voiceVocabulary)
    }

    /// Ce que le micro a entendu (la meilleure transcription d'abord). Le coup compris est JOUÉ DIRECTEMENT ;
    /// « annule » reprend ; un coup impossible, une phrase incomprise ou ambiguë se DISENT (demande d'origine) ;
    /// une phrase sans rien d'échecs (une conversation) est ignorée.
    @discardableResult
    func handleVoice(_ transcripts: [String], language: String = LocalizationController.activeLanguageCode,
                     speaks: Bool = true) -> VoiceReply {
        // Micro coupé : une phrase partie juste avant ne joue rien (pas même « annule »).
        guard settings.voiceMoves, voiceMicOn, outcome == nil else { return .ignored }
        let vocabulary = VoiceMoveParser.vocabulary(for: language)
        if transcripts.contains(where: { VoiceMoveParser.isUndo($0, vocabulary: vocabulary) }) {
            guard canTakeback else {
                tellVoice("Impossible de reprendre ce coup", speaks: speaks)
                return .cannotUndo
            }
            takeback()
            showVoiceNotice(LocalizationController.string("Coup repris"), isError: false)
            return .undone
        }
        guard canUserAct, !isReviewing else { return .ignored }
        let candidates = VoiceMoveParser.candidates(in: board)
        // Après « a 3 ou e 3 ? » : « premier » ou « deuxième » tranche (les lettres, elles, s'embrouillent).
        if let chosen = pendingVoiceChoice(among: candidates, transcripts: transcripts, language: language) {
            pendingVoiceChoiceMoves = nil
            return playHeardVoiceMove(chosen, speaks: speaks)
        }
        guard VoiceMoveParser.soundsLikeChess(transcripts, vocabulary: vocabulary) else { return .ignored }
        switch VoiceMoveParser.resolve(transcripts: transcripts, among: candidates, vocabulary: vocabulary) {
        case let .move(candidate):
            pendingVoiceChoiceMoves = nil
            return playHeardVoiceMove(candidate, speaks: speaks)
        case let .conflicting(moves):
            // La reconnaissance hésite entre deux coups : on le DIT et on demande, sans rien jouer. Seules les cases
            // d'arrivée, que le joueur vient de dire lui-même, sont nommées (rien sur la position, même à l'aveugle).
            let pair = Array(moves.prefix(2))
            pendingVoiceChoiceMoves = (pair, Date.now.addingTimeInterval(20))
            let question = LocalizationController.string("%@ ou %@ ? Dites premier ou deuxième.",
                                                         MoveNarration.describe(san: pair[0].san),
                                                         MoveNarration.describe(san: pair[1].san))
            tellVoiceText(question, speaks: speaks)
            return .conflicting
        case .ambiguous:
            // Sans dire OÙ sont les pièces : à l'aveugle, ce serait révéler la position.
            tellVoice("Plusieurs pièces le peuvent : dites aussi la case de départ", speaks: speaks)
            return .ambiguous
        case .illegal:
            tellVoice("Coup impossible", speaks: speaks)
            return .illegal
        case .notUnderstood:
            tellVoice("Je n'ai pas compris", speaks: speaks)
            return .notUnderstood
        }
    }

    /// Les deux coups entre lesquels on a demandé de choisir, et jusqu'à quand la réponse « premier/deuxième » vaut.
    private var pendingVoiceChoiceMoves: (moves: [VoiceMoveParser.Candidate], expires: Date)?

    private func pendingVoiceChoice(among candidates: [VoiceMoveParser.Candidate], transcripts: [String],
                                    language: String) -> VoiceMoveParser.Candidate? {
        guard let pending = pendingVoiceChoiceMoves, Date.now < pending.expires,
              let index = VoiceMoveParser.choice(in: transcripts, language: language),
              pending.moves.indices.contains(index), candidates.contains(pending.moves[index]) else { return nil }
        return pending.moves[index]
    }

    /// Joue le coup compris et le dit (à l'aveugle avec la voix : le répète).
    private func playHeardVoiceMove(_ candidate: VoiceMoveParser.Candidate, speaks: Bool) -> VoiceReply {
        playVoiceMove(candidate)
        let spoken = MoveNarration.describe(san: candidate.san)
        showVoiceNotice(spoken, isError: false)
        // À l'aveugle, voix allumée : l'app RÉPÈTE le coup, comme l'adversaire le fait dans les Règles du jeu
        // FIDE (annexe D.2.1) — sans regarder l'écran, c'est le seul moyen d'entendre une méprise et de dire
        // « annule » (décision du 19/11/2026 ; ailleurs, le retour reste à l'écran).
        if settings.isBlindfold, settings.blindfoldVoice {
            lastSpokenVoiceText = spoken
            if speaks { BlindfoldVoice.shared.say(spoken) }
        }
        return .played(candidate.san)
    }

    /// Pour l'essai anticipé de l'écoute (20/11/2026) : ces transcriptions donnent-elles un coup sûr, à jouer sans
    /// attendre la fin de la phrase ? Rien n'est joué ni dit ici. Une promotion attend toujours : « e8… cavalier »,
    /// coupé après « e8 », deviendrait une dame.
    func voiceIsDecisive(_ transcripts: [String], language: String = LocalizationController.activeLanguageCode) -> Bool {
        guard settings.voiceMoves, voiceMicOn, outcome == nil, canUserAct, !isReviewing else { return false }
        let vocabulary = VoiceMoveParser.vocabulary(for: language)
        guard !transcripts.contains(where: { VoiceMoveParser.isUndo($0, vocabulary: vocabulary) }) else { return false }
        let candidates = VoiceMoveParser.candidates(in: board)
        if let chosen = pendingVoiceChoice(among: candidates, transcripts: transcripts, language: language) {
            return chosen.promotion == nil
        }
        guard VoiceMoveParser.soundsLikeChess(transcripts, vocabulary: vocabulary) else { return false }
        guard case let .move(candidate) = VoiceMoveParser.resolve(transcripts: transcripts, among: candidates,
                                                                   vocabulary: vocabulary) else { return false }
        return candidate.promotion == nil
    }

    private func playVoiceMove(_ candidate: VoiceMoveParser.Candidate) {
        attemptUserMove(from: Square(candidate.from), to: Square(candidate.to))
        guard pendingPromotion != nil else { return }
        let kind: Piece.Kind = switch candidate.promotion {
        case "r": .rook
        case "b": .bishop
        case "n": .knight
        default: .queen
        }
        completePromotion(to: kind)
    }

    private func tellVoice(_ key: String, speaks: Bool) {
        tellVoiceText(LocalizationController.string(key), speaks: speaks)
    }

    private func tellVoiceText(_ text: String, speaks: Bool) {
        showVoiceNotice(text, isError: true)
        lastSpokenVoiceText = text
        if speaks { BlindfoldVoice.shared.say(text) }
    }

    /// La dernière phrase que la voix a dite ou aurait dite (les tests la lisent sans faire parler l'appareil).
    private(set) var lastSpokenVoiceText: String?

    private func showVoiceNotice(_ text: String, isError: Bool) {
        voiceNoticeID += 1
        voiceNotice = VoiceNotice(id: voiceNoticeID, text: text, isError: isError)
    }

    private func showBlindNotice(_ key: String) {
        blindNoticeID += 1
        blindNotice = BlindNotice(id: blindNoticeID, text: LocalizationController.string(key))
    }

    private(set) var outcome: GameOutcome? {
        didSet {
            guard let outcome, oldValue == nil else { return }
            BlindfoldVoice.shared.stop()
            GameLibraryService.recordVsEngineGame(
                game: game, outcome: outcome,
                userColor: userColor, engineColor: engineColor,
                strength: settings.strength,
                engineName: opponentProfile?.firstName ?? "Ordinateur",
                opponentProfileID: settings.opponentProfileID,
                // Retrouvable dans la bibliothèque : l'étiquette existante, sans changement de schéma iCloud.
                tags: isBlindfold ? [LocalizationController.string("À l'aveugle")] : [],
                in: modelContext
            )
            // HORS file, et AVANT `releaseEngine()` : une analyse d'indice
            // tourne en `go infinite` et son maillon de file ne se termine
            // qu'au `stop`. Sans cette interruption préalable, Stockfish
            // continuerait de chercher à pleine puissance derrière l'écran de
            // fin de partie. Concerne les fins posées sans coup joué
            // (abandon, nulle acceptée, chute de drapeau), les seules où
            // l'indice peut encore tourner.
            interruptHintAnalysisIfNeeded()
            releaseEngine()
            announceOutcome(outcome)
        }
    }

    /// Annonce VoiceOver du RÉSULTAT (Lot 4.B). Les coups étaient annoncés,
    /// la fin de partie non : un utilisateur non voyant voyait le moteur
    /// cesser de répondre sans jamais savoir qu'il venait de gagner.
    private func announceOutcome(_ outcome: GameOutcome) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        UIAccessibility.post(
            notification: .announcement,
            argument: outcome.summary(userColor: userColor)
        )
    }

    /// Libère le process Stockfish dès la fin de partie, sans attendre la
    /// libération du view model : depuis l'écran de fin, "Analyser cette
    /// partie" EMPILE un nouvel écran par-dessus celui-ci — sans cet arrêt,
    /// deux moteurs coexisteraient (celui-ci, désormais inutile, plus celui
    /// de l'analyse). Passe par
    /// la file sérielle : exécuté après l'opération moteur éventuellement
    /// en cours, jamais pendant. Toute opération enfilée ensuite trouve
    /// `engine == nil` et devient un no-op — aucun besoin moteur ne
    /// subsiste une fois `outcome` posé.
    /// Filet de sécurité : un view model libéré SANS être passé par la fin
    /// de partie ni la sortie d'écran (abandon de navigation, test) ne doit
    /// pas laisser Stockfish tourner — le process est UNIQUE, et un moteur
    /// abandonné est resté pris ~280 s en suite de tests complète, affamant
    /// tous les tests Fairy de la fenêtre (voir `startsEngine` à l'init).
    /// `releaseEngine()` ayant déjà mis `engine` à nil dans les parcours
    /// normaux, ce chemin n'y ajoute rien.
    isolated deinit {
        guard let engine else { return }
        Task { await engine.stop() }
    }

    private func releaseEngine() {
        guard let engine else { return }
        // `engine` mis à nil TOUT DE SUITE : aucune opération enfilée ensuite
        // ne le retrouve, et un second appel est un no-op.
        self.engine = nil
        // Capture FORTE dans une tâche détachée, PAS `[weak self]` : à la
        // sortie d'écran le view model est libéré presque aussitôt, et une
        // capture faible trouvait `self` déjà nil — `stop()` n'était alors
        // JAMAIS appelé, le moteur (78 Mo de réseau NNUE) survivait jusqu'à la
        // libération paresseuse de ChessKitEngine, et ouvrir Analyser dans la
        // foulée faisait coexister deux réseaux, au risque de faire tuer l'app
        // pour dépassement mémoire (Lot 6.A).
        Task { await engine.stop() }
    }

    // MARK: Initialisation

    /// Démarre une nouvelle partie avec les réglages fournis.
    ///
    /// - parameter startsEngine: `false` réservé aux tests de logique pure
    ///   (export PGN, mise en page, reprise) : construire ce view model
    ///   démarre sinon le VRAI Stockfish — un processus unique pour toute la
    ///   suite de tests, que personne n'arrête avant la libération de l'écran.
    ///   Un moteur ainsi abandonné est resté pris ~280 s en suite complète et
    ///   affamait les tests Fairy, qui exigent les DEUX moteurs libres.
    init(settings: PlayGameSettings, modelContext: ModelContext, startsEngine: Bool = true) {
        self.settings = settings
        gameID = UUID()
        self.modelContext = modelContext
        let startPosition = settings.startingPosition
        let resolvedColor = settings.resolvedColorChoice.resolved()

        userColor = resolvedColor
        engineColor = resolvedColor.opposite
        board = Board(position: startPosition)
        let newGame = Game(startingWith: startPosition)
        game = newGame
        currentIndex = newGame.startingIndex
        clock = settings.timeControl.hasClock ? GameClock(control: settings.timeControl) : nil

        // Position de départ DÉJÀ terminée (mat/pat) : sans ce calcul, le
        // moteur recevait un `go` sur une position terminée, répondait
        // `bestmove (none)`, et l'écran restait mort — ni coup, ni fin de
        // partie, ni message (seul « Abandonner » répondait encore). Voir
        // ``GameOutcome/ofStartingPosition(_:)`` pour la limite de ChessKit
        // qui rend ce cas invisible via `board.state`.
        //
        // Assigné directement dans le corps de l'init, où les observateurs de
        // propriété ne se déclenchent pas : une partie sans le moindre coup
        // joué n'a rien à faire dans la bibliothèque.
        outcome = GameOutcome.ofStartingPosition(board.position)

        // PAS d'`AutosaveStore.clearPlay()` ici. Un initialiseur qui efface
        // une sauvegarde sur disque est un piège : toute reconstruction de la
        // vue détruit des données. Et la vue EST reconstruite — la bascule de
        // classe de taille (rotation d'un iPhone Plus/Pro Max, Split View sur
        // iPad) détruit le sous-arbre, `path` survit, la route est
        // ré-instanciée, un nouveau view model naît… et effaçait la partie
        // que « Reprendre » aurait permis de retrouver. L'effacement vit
        // maintenant là où il a du sens : l'intention explicite de démarrer
        // une nouvelle partie (voir ``HomeView/startNewGame(_:)``).
        wireClock()
        if startsEngine {
            enqueueEngineWork { await self.loadMaiaIfNeeded() }
            enqueueEngineWork { await self.setupEngine() }
        }
    }

    /// Reprend une partie sauvegardée.
    ///
    /// - parameter startsEngine: voir ``init(settings:modelContext:startsEngine:)``.
    init?(resuming autosave: PlayGameAutosave, modelContext: ModelContext, startsEngine: Bool = true) {
        guard let resolvedColor = Piece.Color(rawValue: autosave.resolvedUserColorRaw) else {
            return nil
        }

        settings = autosave.settings
        // Une sauvegarde d'avant l'identifiant en reçoit un ici, gardé ensuite.
        gameID = autosave.gameID ?? UUID()
        peekCount = autosave.blindfoldPeeks ?? 0
        voiceMicOn = !(autosave.voiceMicOff ?? false)
        self.modelContext = modelContext
        userColor = resolvedColor
        engineColor = resolvedColor.opposite

        let startPosition = autosave.settings.startingPosition
        board = Board(position: startPosition)
        let newGame = Game(startingWith: startPosition)
        game = newGame
        currentIndex = newGame.startingIndex

        clock = autosave.settings.timeControl.hasClock
            ? GameClock(control: autosave.settings.timeControl)
            : nil

        if let white = autosave.whiteRemaining, let black = autosave.blackRemaining {
            clock?.restore(white: white, black: black)
        }

        wireClock()

        // Un seul LAN inapplicable (sauvegarde tronquée/corrompue, LAN d'une
        // version future) rendrait TOUS les coups suivants faux : mieux vaut
        // déclarer la reprise impossible que restaurer silencieusement une
        // autre partie — que le prochain coup re-persisterait par-dessus.
        // `ResumedGameHost` affiche alors « Reprise impossible ».
        guard replay(lans: autosave.moveLANs) else {
            AutosaveStore.clearPlay()
            return nil
        }

        // La pendule restaurée est à l'ARRÊT : sans ce démarrage, le joueur
        // au trait disposerait d'un temps illimité et non décompté sur son
        // premier coup après reprise — répétable à volonté en relançant
        // l'app à chaque coup difficile. Sans `previousMover` : aucun
        // incrément n'est crédité (le coup n'est pas encore joué).
        if outcome == nil {
            clock?.startTurn(for: board.position.sideToMove)
        }

        if startsEngine {
            enqueueEngineWork { await self.loadMaiaIfNeeded() }
            enqueueEngineWork { await self.setupEngine() }
            if outcome == nil, board.position.sideToMove == engineColor {
                enqueueEngineWork { await self.requestEngineMove() }
            }
        }
    }

    private func wireClock() {
        clock?.onFlagFall = { [weak self] color in
            self?.handleFlagFall(color)
        }
    }

    /// Chaîne `work` à la suite de toute opération moteur déjà en cours,
    /// pour sérialiser tous les accès à l'unique instance `EngineController`.
    private func enqueueEngineWork(_ work: @escaping () async -> Void) {
        let previous = engineQueue
        engineQueue = Task {
            _ = await previous.value
            await work()
        }
    }

    private func setupEngine() async {
        // Partie déjà terminée (reprise d'une autosauvegarde arrivée en
        // position finale — cas limite) : aucun moteur à démarrer, sinon
        // il tournerait à vide jusqu'à la libération du view model.
        guard outcome == nil else { return }
        guard await startEngine() else { return }

        // `moveLog.isEmpty` : à la reprise d'une autosauvegarde, c'est l'init
        // qui met le coup du moteur en file, pas nous — sans ce garde, il
        // serait demandé deux fois.
        if board.position.sideToMove == engineColor, moveLog.isEmpty {
            await requestEngineMove()
        } else if settings.showEvalBar {
            await updateEvalBar()
        }
    }

    /// Crée une instance, la démarre et lui envoie les réglages de force.
    ///
    /// - returns: `false` en cas d'échec — la bannière est alors levée et
    ///   aucun contrôleur n'est conservé : `Engine.send` ignore silencieusement
    ///   toute commande tant que le moteur ne tourne pas, un contrôleur mort
    ///   donnerait donc un écran d'apparence normale où le moteur ne jouerait
    ///   jamais.
    private func startEngine() async -> Bool {
        let controller = EngineController()

        // MultiPV reste à 1 par défaut : les requêtes rapides (gaffe,
        // barre d'éval, coup du moteur) n'en ont pas besoin. Il est monté
        // à 3 ponctuellement pendant l'indice (voir `startHintAnalysis`).
        // `AppSettings` et non `settings` : ce dernier, ici, ce sont les
        // réglages de la PARTIE (force, cadence), pas ceux du moteur — qui
        // ne se règlent plus du tout, ils se déduisent de l'appareil.
        guard await controller.start(
            threads: ThermalMonitor.shared.threads(preferred: AppSettings.recommendedEngineThreads),
            hashMB: AppSettings.engineHashMB, multipv: 1
        ) else {
            isEngineUnavailable = true
            await controller.stop()
            return false
        }

        engine = controller
        isEngineUnavailable = false
        await controller.send(.ucinewgame)
        for command in sessionStrength.setupCommands {
            await controller.send(command)
        }
        return true
    }

    /// Reprise après panne moteur (bouton « Réessayer » de la bannière).
    ///
    /// Passe par la file moteur comme tout le reste : un redémarrage lancé en
    /// parallèle d'une recherche en cours parlerait à une instance en train
    /// d'être arrêtée.
    func retryEngine() {
        guard !isRetryingEngine else { return }
        isRetryingEngine = true
        enqueueEngineWork { await self.recoverEngine() }
    }

    /// Redémarre l'instance existante, ou en crée une si la panne datait du
    /// démarrage (aucun contrôleur n'est conservé dans ce cas), puis reprend
    /// depuis le FEN courant — c'est `requestEngineMove` qui envoie la
    /// position, il n'y a donc rien à repositionner ici.
    private func recoverEngine() async {
        defer { isRetryingEngine = false }
        guard outcome == nil else { return }

        if let engine {
            // Mêmes réglages qu'au premier démarrage : `restart` sans
            // `coreCount` repartirait sur UN seul thread, et sans `Hash`
            // sur les 16 Mo par défaut — moteur affaibli en silence.
            guard await engine.restart(
                coreCount: EngineController.coreCount(
                    forThreads: ThermalMonitor.shared.threads(preferred: AppSettings.recommendedEngineThreads)
                ),
                multipv: 1,
                setupCommands: [.setoption(id: "Hash", value: "\(AppSettings.engineHashMB)")]
                    + sessionStrength.setupCommands
            ) else {
                self.engine = nil
                isEngineUnavailable = true
                return
            }
            isEngineUnavailable = false
        } else {
            guard await startEngine() else { return }
        }

        if board.position.sideToMove == engineColor {
            await requestEngineMove()
        } else if settings.showEvalBar {
            await updateEvalBar()
        }
    }

    // MARK: Chien de garde moteur

    private static let watchdogLogger = Logger(subsystem: "ChessLab", category: "engine-watchdog")

    /// Redémarrage D'OFFICE après détection d'un moteur muet (aucune
    /// réponse à l'échéance du chien de garde) — l'équivalent automatique
    /// du bouton « Réessayer », sans attendre l'utilisateur.
    ///
    /// Réémet TOUS les réglages de session : threads (perdus sinon —
    /// `restart` repart sur `coreCount` nil, soit un seul thread), table de
    /// hachage, et force Elo. Un moteur redémarré à pleine puissance quand
    /// la partie est réglée à 1400 Elo jouerait soudain comme un maître.
    private func recoverFromSilentEngine() async -> Bool {
        guard let engine else { return false }
        Self.watchdogLogger.warning("Moteur muet à l'échéance : redémarrage automatique")
        let restarted = await engine.restart(
            coreCount: EngineController.coreCount(
                forThreads: ThermalMonitor.shared.threads(preferred: AppSettings.recommendedEngineThreads)
            ),
            multipv: 1,
            setupCommands: [.setoption(id: "Hash", value: "\(AppSettings.engineHashMB)")]
                + sessionStrength.setupCommands
        )
        isEngineUnavailable = !restarted
        return restarted
    }

    // MARK: Replay (restauration / takeback)

    /// Rejoue une suite de coups LAN sur l'état vivant.
    ///
    /// - Returns: `false` au PREMIER coup inapplicable — le rejeu s'arrête
    /// là et l'état est à jeter. Sauter le coup fautif et poursuivre (ancien
    /// comportement) appliquait tous les coups suivants à une position
    /// devenue fausse : partie restaurée silencieusement différente de celle
    /// qu'on avait laissée.
    @discardableResult
    private func replay(lans: [String]) -> Bool {
        var moves: [Move] = []

        for lan in lans {
            guard lan.count >= 4 else { return false }
            let start = Square(String(lan.prefix(2)))
            let end = Square(String(lan.dropFirst(2).prefix(2)))

            guard let applied = board.move(pieceAt: start, to: end) else { return false }
            var finalMove = applied

            if case .promotion = board.state {
                let kind: Piece.Kind = lan.count == 5
                    ? (Piece.Kind(rawValue: String(lan.suffix(1)).uppercased()) ?? .queen)
                    : .queen
                finalMove = board.completePromotion(of: applied, to: kind)
            }

            currentIndex = game.make(move: finalMove, from: currentIndex)
            moves.append(finalMove)
        }

        moveLog = moves
        lastMove = moves.last

        if let end = outcomeIfGameEnded() {
            outcome = end
        }
        return true
    }

    private func rebuild(moves: [Move]) {
        // Toute reconstruction (reprise de coup) sort de la consultation :
        // `reviewPly` pourrait sinon pointer au-delà du nouveau `moveLog`.
        reviewToLive()
        let startPosition = settings.startingPosition
        var newBoard = Board(position: startPosition)
        var newGame = Game(startingWith: startPosition)
        var index = newGame.startingIndex
        var applied: [Move] = []

        for move in moves {
            guard let made = newBoard.move(pieceAt: move.start, to: move.end) else { continue }
            var finalMove = made

            if case .promotion = newBoard.state, let promoted = move.promotedPiece {
                finalMove = newBoard.completePromotion(of: made, to: promoted.kind)
            }

            index = newGame.make(move: finalMove, from: index)
            applied.append(finalMove)
        }

        board = newBoard
        game = newGame
        currentIndex = index
        moveLog = applied
        lastMove = applied.last
        outcome = outcomeIfGameEnded()
    }

    // MARK: Interaction utilisateur — sélection (tap-tap)

    func selectSquare(_ square: Square) {
        guard canUserAct else { return }

        // À l'aveugle, toucher une case la sélectionne QUELLE QU'ELLE SOIT : refuser une case vide ou adverse
        // dirait ce qu'elle contient. Le second toucher tente le coup ; impossible → « Coup impossible ».
        if isBlindfold, boardMask != .none {
            if let selected = selectedSquare {
                if selected == square {
                    clearSelection()
                } else {
                    attemptUserMove(from: selected, to: square)
                }
            } else {
                selectedSquare = square
                legalTargetSquares = []
            }
            return
        }

        if let selected = selectedSquare {
            if legalTargetSquares.contains(square) {
                attemptUserMove(from: selected, to: square)
                return
            }
            selectedSquare = nil
            legalTargetSquares = []
        }

        if let piece = board.position.piece(at: square), piece.color == userColor {
            selectedSquare = square
            legalTargetSquares = board.legalMoves(forPieceAt: square)
        }
    }

    func clearSelection() {
        selectedSquare = nil
        legalTargetSquares = []
    }

    private var canUserAct: Bool {
        outcome == nil
            && !isEngineThinking
            && pendingPromotion == nil
            && board.position.sideToMove == userColor
    }

    // MARK: Interaction utilisateur — coup (drag & drop ou tap-tap)

    /// Joue immédiatement le coup si légal (aucune attente réseau/moteur
    /// avant que la pièce ne bouge à l'écran). L'alerte gaffe, si activée,
    /// est vérifiée *après coup* de façon non bloquante — voir
    /// ``checkForBlunderRetroactively``.
    ///
    /// - important: Le garde de COULEUR est indispensable ici et ne peut pas
    /// être délégué à ChessKit : `Board.legalMoves`/`canMove` ne consultent
    /// PAS le trait, et `Position.move` le bascule inconditionnellement.
    /// Sans lui, glisser (même par accident) une pièce du moteur jouerait un
    /// coup adverse, puis le moteur répondrait à son propre coup — deux coups
    /// noirs d'affilée, partie définitivement invalide. Le chemin tap-tap est
    /// protégé en amont par ``selectSquare(_:)``, pas le drag & drop.
    func attemptUserMove(from start: Square, to end: Square) {
        guard
            canUserAct, start != end,
            board.position.piece(at: start)?.color == userColor,
            board.canMove(pieceAt: start, to: end)
        else {
            Haptics.illegal()
            clearSelection()
            if isBlindfold, boardMask != .none, canUserAct { showBlindNotice("Coup impossible") }
            return
        }

        var scratch = board
        guard let move = scratch.move(pieceAt: start, to: end) else {
            clearSelection()
            return
        }

        clearSelection()
        hintMoves = []
        hintDepth = nil
        interruptHintAnalysisIfNeeded()

        if case .promotion = scratch.state {
            pendingPromotion = PendingPromotion(scratch: scratch, move: move)
            return
        }

        commit(scratch: scratch, move: move)
    }

    func completePromotion(to kind: Piece.Kind) {
        guard let pending = pendingPromotion else { return }
        pendingPromotion = nil
        // La partie a pu se terminer (pat des drapeaux, abandon...) pendant
        // que la fenêtre de promotion était ouverte : `commit` n'a pas son
        // propre garde-fou, il faut l'empêcher de rejouer sur une partie
        // déjà finie. Trouvé lors de la revue du 25/08/2026.
        guard outcome == nil else { return }

        var scratch = pending.scratch
        let move = scratch.completePromotion(of: pending.move, to: kind)
        commit(scratch: scratch, move: move)
    }

    func cancelPromotion() {
        pendingPromotion = nil
    }

    // MARK: Alerte gaffe (rétroactive)

    private func checkForBlunderRetroactively(before: Position, after: Position, atMoveCount: Int) {
        // À l'aveugle, l'alerte dirait ce que le plateau cache.
        guard settings.blunderAlertEnabled, !settings.isBlindfold else { return }

        enqueueEngineWork { [weak self] in
            guard let self, let engine = self.engine else { return }
            await self.stopHintIfNeeded()

            let severity = await self.blunderSeverity(before: before, after: after, engine: engine)

            guard
                let severity,
                atMoveCount == self.moveLog.count,  // aucun autre coup joué depuis
                self.outcome == nil,
                self.canTakeback  // inutile de proposer une reprise impossible
            else { return }

            self.pendingBlunderWarning = PendingBlunderWarning(severity: severity)
        }
    }

    func dismissBlunderWarning() {
        pendingBlunderWarning = nil
    }

    /// Passe par la file sérielle plutôt que d'appeler `takeback()`
    /// directement : au moment où l'utilisateur répond à l'alerte, la
    /// riposte du moteur est très probablement déjà en cours de calcul
    /// (sa requête est mise en file juste après la vérification de
    /// gaffe) — un takeback immédiat échouerait silencieusement sur le
    /// garde `!isEngineThinking` de `canTakeback`. Exécuté après la
    /// riposte, `takeback()` retire alors la paire de coups (riposte +
    /// gaffe), exactement comme le bouton "Reprendre" habituel.
    func takebackAfterBlunderWarning() {
        pendingBlunderWarning = nil
        enqueueEngineWork { [weak self] in self?.takeback() }
    }

    /// Classe la gravité d'un coup a posteriori. `before` est du point de
    /// vue de celui qui joue, `after` de celui de l'adversaire (nouveau
    /// trait) — d'où l'inversion de signe. Distingue les cas de mat pour un
    /// message clair (voir ``PendingBlunderWarning``), plutôt qu'un « perte
    /// de 92 pions » absurde issu du mat encodé en ±10 000 cp.
    private func blunderSeverity(
        before: Position, after: Position, engine: EngineController
    ) async -> PendingBlunderWarning.Severity? {
        guard
            let b = await quickScore(fen: before.fen, engine: engine),
            let a = await quickScore(fen: after.fen, engine: engine)
        else { return nil }
        return Self.blunderSeverity(before: b, after: a)
    }

    /// COUCHE A — seuil de PERTE de probabilité de gain (en points de %), pas
    /// de centipions bruts : perdre 2 pions à +8 ne change presque rien, à
    /// l'équilibre c'est décisif. Même échelle (sigmoïde Lichess) que le
    /// classement post-partie — ce qui prévient PENDANT = ce qui sera étiqueté
    /// « gaffe » APRÈS.
    static let riskyMoveWinLossThreshold = 15.0
    /// COUCHE B (évitabilité, plancher) — sous cette proba de gain AVANT le
    /// coup, la partie est déjà largement compromise : un coup de plus vers le
    /// fond n'est pas un « coup risqué » actionnable. Pendant, côté centipions,
    /// du garde anti-mat plus haut.
    static let contestedFloor = 25.0
    /// COUCHE B (évitabilité, plafond) — au-dessus de cette proba de gain APRÈS
    /// le coup, la partie reste clairement gagnée : inutile de proposer de
    /// reprendre un coup qui conserve l'avantage.
    static let contestedCeiling = 75.0

    /// Décision pure, isolée de la recherche moteur pour être testable telle
    /// quelle. `before` est du point de vue de celui qui joue, `after` de
    /// celui de l'adversaire (nouveau trait). `b` est déjà l'éval du MEILLEUR
    /// coup (le score d'une position = sa valeur sous le meilleur jeu), donc la
    /// perte se mesure d'emblée par rapport à l'optimum.
    static func blunderSeverity(
        before b: (cp: Int, mate: Int?), after a: (cp: Int, mate: Int?)
    ) -> PendingBlunderWarning.Severity? {
        if let mateA = a.mate, mateA > 0 {
            // Sauf si l'adversaire avait DÉJÀ un mat forcé avant le coup
            // (`b.mate < 0`, POV de celui qui joue) : aucun coup ne pouvait
            // l'éviter, et l'alerte se redéclenchait alors à CHAQUE coup dans
            // une position perdue avec mat annoncé. Garde symétrique de celui
            // qui existe déjà pour `missedMate` ci-dessous.
            if let mateB = b.mate, mateB < 0 { return nil }
            return .allowsMate // l'adversaire a désormais un mat forcé
        }
        if let mateB = b.mate, mateB > 0 {
            // On AVAIT un mat forcé : s'il tient encore (adversaire au trait
            // en train de se faire mater, mateA < 0), pas d'alerte ; sinon
            // on l'a laissé filer.
            if let mateA = a.mate, mateA < 0 { return nil }
            return .missedMate
        }
        // COUCHE A — décision sur la perte de PROBABILITÉ DE GAIN (POV du
        // joueur). `-a.cp` ramène l'éval de la position obtenue (POV adverse)
        // au point de vue du joueur.
        let winBefore = EvalConversion.winPercentage(cp: b.cp)
        let winAfter = EvalConversion.winPercentage(cp: -a.cp)
        let loss = winBefore - winAfter

        // COUCHE B — n'alerter que dans une position VIVE : ni déjà largement
        // perdue avant le coup, ni encore clairement gagnée après.
        guard winBefore > contestedFloor, winAfter < contestedCeiling else { return nil }

        guard loss >= riskyMoveWinLossThreshold else { return nil }

        // Le MESSAGE reste en pions (plus parlant qu'un « % de proba de
        // gain ») : perte réelle en centipions par rapport au meilleur coup.
        return .centipawns(b.cp - (-a.cp))
    }

    /// Évaluation rapide d'une position : score en centipions ET mat en N
    /// éventuel (du point de vue du camp au trait). Un mat est aussi encodé
    /// en ±10 000 cp pour rester comparable, mais `mate` permet un message
    /// dédié.
    private func quickScore(fen: String, engine: EngineController) async -> (cp: Int, mate: Int?)? {
        guard let search = await quickSearch(fen: fen, engine: engine) else { return nil }
        return (search.cp, search.mate)
    }

    /// Recherche COURTE (300 ms) : meilleur coup, score et mat éventuel du
    /// point de vue du camp au trait. Sert l'alerte gaffe (score seul) et le
    /// filet derrière Maia (coup ET score).
    private func quickSearch(fen: String, engine: EngineController) async -> (lan: String?, cp: Int, mate: Int?)? {
        await engine.synchronize()
        // S'abonner AVANT d'envoyer : un abonné ne reçoit que ce qui suit
        // son abonnement (voir ``EngineController/responseStream``) — lu
        // APRÈS le `go`, un `bestmove` rapide se perdait sous charge.
        let responses = await engine.responseStream
        await engine.send(.position(.fen(fen)))
        await engine.send(.go(movetime: 300))

        let outcome = await EngineWatchdog.run(deadlineMs: 300 + EngineWatchdog.graceMs) {
            () -> (lan: String?, cp: Int, mate: Int?)? in
            var cp: Int?
            var mate: Int?
            for await response in responses {
                switch response {
                case let .info(info):
                    guard (info.multipv ?? 1) == 1 else { break }
                    if let value = EngineScore.moverCentipawns(info) {
                        cp = value
                        mate = EngineScore.mateInMoves(info)
                    }
                case let .bestmove(move, _):
                    if let cp { return (move, cp, mate) }
                    return nil
                default:
                    break
                }
            }
            if let cp { return (nil, cp, mate) }
            return nil
        }

        switch outcome {
        case let .finished(score):
            return score
        case .timedOut:
            // Pas d'alerte gaffe cette fois-ci — mais un moteur remis sur
            // pied pour la suite de la partie.
            _ = await recoverFromSilentEngine()
            return nil
        }
    }

    // MARK: Barre d'évaluation

    private func updateEvalBar() async {
        guard settings.showEvalBar, let engine else { return }
        await stopHintIfNeeded()

        let fen = board.position.fen
        let mover = board.position.sideToMove

        await engine.synchronize()
        // S'abonner AVANT d'envoyer : un abonné ne reçoit que ce qui suit
        // son abonnement (voir ``EngineController/responseStream``) — lu
        // APRÈS le `go`, un `bestmove` rapide se perdait sous charge.
        let responses = await engine.responseStream
        await engine.send(.position(.fen(fen)))
        await engine.send(.go(movetime: 300))

        let outcome = await EngineWatchdog.run(deadlineMs: 300 + EngineWatchdog.graceMs) {
            var cp: Int?
            var mate: Int?

            for await response in responses {
                switch response {
                case let .info(info):
                    guard (info.multipv ?? 1) == 1 else { break }
                    if let m = info.score?.mate {
                        mate = m
                        cp = nil
                    } else if let c = info.score?.cp {
                        cp = Int(c)
                        mate = nil
                    }
                case .bestmove:
                    guard self.board.position.fen == fen else { return }  // position obsolète
                    if let mate {
                        self.currentEvalMate = mover == .white ? mate : -mate
                        self.currentEvalCp = nil
                    } else {
                        self.currentEvalCp = mover == .white ? cp : cp.map { -$0 }
                        self.currentEvalMate = nil
                    }
                    return
                default:
                    break
                }
            }
        }

        if case .timedOut = outcome {
            _ = await recoverFromSilentEngine()
        }
    }

    // MARK: Indice (analyse en continu)

    /// Démarre ou arrête l'analyse continue pour l'indice. Tant qu'elle
    /// tourne, les flèches (jusqu'à 3, classées) se mettent à jour au fur
    /// et à mesure que le moteur creuse plus profond.
    func toggleHint() {
        if hintsWanted {
            hintsWanted = false
            hintMoves = []
            hintDepth = nil
            interruptHintAnalysisIfNeeded()
        } else {
            hintsWanted = true
            startHintAnalysis()
        }
    }

    private func startHintAnalysis() {
        guard
            settings.hintsEnabled, !settings.isBlindfold, hintsWanted, !isEngineThinking,
            board.position.sideToMove == userColor, outcome == nil
        else {
            return
        }

        isHintAnalyzing = true
        hintMoves = []
        hintDepth = nil

        enqueueEngineWork { [weak self] in
            guard let self, let engine = self.engine else { return }
            // L'analyse a pu être annulée (coup joué, indice re-basculé…)
            // avant même que ce maillon de la file ne s'exécute : dans ce
            // cas, ne surtout pas lancer un `go infinite` que plus personne
            // n'arrêterait.
            guard self.isHintAnalyzing else { return }

            let task = Task {
                await engine.synchronize()
                await engine.send(.setoption(id: "MultiPV", value: "3"))
                await engine.send(.position(.fen(self.board.position.fen)))
                // Bornée en PROFONDEUR plutôt que `go infinite` (cohérence avec
                // l'analyse en continu) : les flèches d'indice n'évoluent plus à
                // l'œil au-delà, et le moteur passe en idle au lieu de tourner
                // les cœurs tant que l'indice reste affiché. La boucle traite
                // déjà `.bestmove` comme fin ; `await task.value` (plus bas)
                // retourne alors à la convergence, ce qui libère la file — la
                // prochaine opération n'a plus besoin de stopper un indice déjà
                // terminé (`stopHintIfNeeded` gère une `hintTask` finie).
                // S'abonner AVANT le `go` : un abonné ne reçoit que ce qui
                // suit son abonnement (voir ``EngineController/responseStream``).
                let responses = await engine.responseStream
                await engine.send(.go(
                    depth: ThermalMonitor.shared.liveDepth(preferred: AppSettings.liveAnalysisDepth),
                    movetime: 8000
                ))

                // Si l'arrêt a été demandé pendant la mise en place, le
                // `stop` de `stopHintIfNeeded` est peut-être parti AVANT le
                // `go` ci-dessus (tâche concurrente) et n'a alors rien
                // stoppé : on le renvoie d'ici, où l'ordre est garanti.
                if !self.isHintAnalyzing {
                    await engine.send(.stop)
                }

                var lanByRank: [Int: String] = [:]
                var scoreByRank: [Int: Double] = [:]

                for await response in responses {
                    switch response {
                    case let .info(info):
                        // L'arrêt (coup joué, indice re-basculé…) a pu être
                        // demandé pendant qu'on attendait la prochaine
                        // réponse : sans ce garde-fou, des `info` déjà
                        // bufferisés par le moteur continueraient de
                        // repeupler `hintMoves` juste après qu'on les a
                        // effacés (flèches qui "reviennent" furtivement
                        // avant de disparaître pour de bon). On continue
                        // néanmoins de VIDER le flux jusqu'au `bestmove` qui
                        // clôt la session — l'abandonner en cours de route
                        // le laisserait traîner pour être lu par erreur par
                        // la prochaine commande moteur (ex. le coup suivant
                        // du moteur, qui le prendrait à tort pour le sien).
                        guard self.isHintAnalyzing else { break }
                        if let depth = info.depth {
                            self.hintDepth = depth
                        }
                        if let rank = info.multipv, let firstMove = info.pv?.first {
                            lanByRank[rank] = firstMove
                            if let mate = info.score?.mate {
                                scoreByRank[rank] = mate > 0 ? 10_000 - Double(mate) : -10_000 - Double(mate)
                            } else if let cp = info.score?.cp {
                                scoreByRank[rank] = cp
                            }
                            self.hintMoves = HintMoveBuilder.build(lanByRank: lanByRank, scoreByRank: scoreByRank)
                        }
                    case .bestmove:
                        self.isHintAnalyzing = false
                        return
                    default:
                        break
                    }
                }
                self.isHintAnalyzing = false
            }

            self.hintTask = task
            // La file sérielle attend la fin de l'analyse (stoppée via
            // `stopHintIfNeeded`) avant de traiter l'opération suivante.
            await task.value
        }
    }

    /// Arrête l'analyse d'indice en cours, si besoin, et attend que le
    /// moteur ait bien renvoyé son `bestmove` de clôture avant de rendre
    /// la main — appelé en tête de toute autre opération moteur.
    ///
    /// - important: Cette fonction peut être appelée par PLUSIEURS chemins
    /// concurrents pour un même arrêt (la tâche détachée d'
    /// ``interruptHintAnalysisIfNeeded()`` et l'appel défensif en tête de
    /// ``requestEngineMove()``/``updateEvalBar()``/vérification de gaffe).
    /// `engine.responseStream` est un flux à **consommateur unique** : si
    /// l'un de ces appels renvoyait tôt dès que `isHintAnalyzing` était
    /// déjà à `false` (mis par l'appel concurrent) SANS attendre la fin de
    /// `hintTask`, il se remettait aussitôt à lire le flux pendant que la
    /// boucle d'indice l'écoutait encore pour son propre `bestmove` de
    /// clôture — les deux se disputaient alors les réponses, et le
    /// `bestmove` du VRAI coup suivant pouvait être volé par la boucle
    /// d'indice (coup du moteur silencieusement perdu). Chaque appelant
    /// doit donc attendre `hintTask` tant qu'il existe, que ce soit lui ou
    /// un autre appelant qui ait envoyé le `stop`.
    private func stopHintIfNeeded() async {
        if isHintAnalyzing {
            isHintAnalyzing = false
            await engine?.send(.stop)
        }
        guard let task = hintTask else { return }
        // Attente elle-même bornée : le `bestmove` de clôture vient du
        // moteur, et un moteur planté ne l'enverra jamais — cette attente
        // figeait alors la file entière, coup du moteur compris. À
        // l'échéance : on annule la boucle de lecture (l'itération d'un
        // AsyncStream se termine à l'annulation) et on redémarre l'instance.
        let outcome = await EngineWatchdog.run(deadlineMs: EngineWatchdog.graceMs) { await task.value }
        if case .timedOut = outcome {
            task.cancel()
            await task.value
            _ = await recoverFromSilentEngine()
        }
        hintTask = nil
        await engine?.send(.setoption(id: "MultiPV", value: "1"))
    }

    /// Interrompt une analyse d'indice en cours sans passer par la file
    /// sérielle (`enqueueEngineWork`).
    ///
    /// - important: Le maillon "indice" de la file reste occupé (il
    /// attend `task.value`) tant que le moteur n'a pas répondu à `stop` —
    /// si on demandait cet arrêt *via* la file, la commande resterait
    /// coincée derrière ce même maillon qu'elle doit débloquer
    /// (interblocage). `EngineController` étant un acteur, cet envoi
    /// direct est sûr même en dehors de la file. Tout appelant "en file"
    /// (coup du moteur, alerte gaffe, éval) rappelle de toute façon
    /// `stopHintIfNeeded()` en tête de son propre traitement, qui devient
    /// alors un no-op une fois l'arrêt déjà effectué ici.
    private func interruptHintAnalysisIfNeeded() {
        guard isHintAnalyzing else { return }
        Task { [weak self] in await self?.stopHintIfNeeded() }
    }

    /// À appeler quand l'écran de jeu disparaît (retour, fin de partie…) :
    /// sans cela, une analyse d'indice infinie survivrait à l'écran — la
    /// tâche retient le view model, qui n'est donc jamais libéré, et
    /// Stockfish continuerait de chercher indéfiniment en arrière-plan.
    /// La position gardée pour soi (le coup du joueur, sans la réponse de l'ordinateur) part vers iCloud :
    /// on quitte l'échiquier ou l'app, l'autre appareil doit la retrouver telle quelle.
    func flushPendingCloudSave() {
        guard outcome == nil else { return }
        SyncedAutosave.play.flushToCloud()
    }

    func handleViewDisappear() {
        flushPendingCloudSave()
        interruptHintAnalysisIfNeeded()
        // Mémorise qu'il y avait bien un moteur à libérer : c'est la SEULE
        // condition qui autorise ``handleViewAppear()`` à en redemander un.
        // Sans ce drapeau, un échec de démarrage (moteur jamais obtenu) était
        // suivi d'une reprise automatique au premier `onAppear`, qui masquait
        // la bannière « Moteur indisponible » et court-circuitait le bouton
        // « Réessayer » — `EngineRecoveryUITests` l'a attrapé.
        wasEngineReleasedOnDisappear = (engine != nil)
        // Libère Stockfish en quittant l'écran, y compris une partie NON
        // terminée (bouton retour) : sans ça le moteur survivait jusqu'à la
        // libération du view model, et enchaîner sur Analyser faisait coexister
        // deux réseaux NNUE de 78 Mo — l'app pouvait être tuée pour dépassement
        // mémoire (Lot 6.A). Le cas « partie terminée » était déjà couvert par
        // le `didSet` d'`outcome` ; celui-ci manquait. Idempotent.
        releaseEngine()
        // La PENDULE aussi : depuis que le menu d'export empile l'analyse ou
        // le Laboratoire PAR-DESSUS une partie en cours, un écran peut
        // recouvrir une partie à la pendule. Sans cette pause, le temps
        // continuait de s'écouler derrière — jusqu'à la chute du drapeau,
        // hors de l'écran. Même mécanique que le passage en arrière-plan ;
        // lors d'une simple bascule d'ossature (rotation), la pause dure le
        // temps de la reconstruction, personne ne la voit.
        if let clock, outcome == nil, clock.isRunning {
            clock.pause()
            clockPausedForDisappear = true
        }
    }

    /// À appeler quand l'écran de jeu (ré)apparaît alors que le view model,
    /// lui, a survécu.
    ///
    /// Deux situations produisent exactement ça :
    /// - la **bascule d'ossature** (rotation d'un iPhone Plus/Pro Max, Split
    ///   View sur iPad) : le sous-arbre est détruit et reconstruit, mais le
    ///   view model vit désormais dans le ``SessionStore`` ;
    /// - **empiler puis dépiler** un écran par-dessus la partie (« Analyser »
    ///   depuis la partie, puis retour) — `NavigationStack` envoie bien un
    ///   `onDisappear` à la vue recouverte.
    ///
    /// Dans les deux cas, ``handleViewDisappear()`` a libéré Stockfish. Sans
    /// cette reprise, la partie s'affichait intacte mais l'adversaire ne
    /// jouait plus jamais : un écran d'apparence normale, définitivement muet.
    /// Même remède que ``AnalysisViewModel/handleViewAppear()``.
    func handleViewAppear() {
        // Rend son temps à la partie recouverte : voir ``handleViewDisappear()``.
        // AVANT `startClockIfGameHasNotBegun`, qui verrait sinon une pendule à
        // l'arrêt sur journal vide et relancerait le tour une seconde fois.
        if clockPausedForDisappear {
            clockPausedForDisappear = false
            if outcome == nil {
                // Sans `previousMover` : aucun incrément n'est crédité.
                clock?.startTurn(for: board.position.sideToMove)
            }
        } else {
            startClockIfGameHasNotBegun()
        }
        // UNIQUEMENT après un aller-retour d'écran : jamais après un échec de
        // démarrage, où l'utilisateur doit voir la bannière et décider de
        // réessayer. Même discipline que ``AnalysisViewModel``.
        guard wasEngineReleasedOnDisappear else { return }
        wasEngineReleasedOnDisappear = false
        guard outcome == nil, engine == nil else { return }
        enqueueEngineWork { await self.resumeEngineAfterReappearing() }
    }

    /// Vrai entre un ``handleViewDisappear()`` qui a mis la pendule en pause
    /// et le ``handleViewAppear()`` qui la relance.
    private var clockPausedForDisappear = false

    /// Vrai entre un ``handleViewDisappear()`` qui a effectivement libéré
    /// Stockfish et le ``handleViewAppear()`` qui le rend.
    private var wasEngineReleasedOnDisappear = false

    /// Lance le décompte à l'ouverture d'une partie neuve.
    ///
    /// La pendule était créée à l'`init` mais **jamais démarrée** : `startTurn`
    /// n'était appelé qu'au premier `commit` et à la reprise d'une
    /// autosauvegarde. Le camp au trait jouait donc son premier coup **hors du
    /// temps**, l'affichage restait figé sur le temps initial, et si le moteur
    /// avait les Blancs sa réflexion n'était pas décomptée non plus. Le
    /// commentaire de la reprise qualifiait déjà ce comportement de bug
    /// « répétable à volonté » — la nouvelle partie avait exactement le même.
    ///
    /// Démarré à l'APPARITION de la vue, pas à l'`init` : entre la
    /// construction du view model et le premier pixel affiché il peut
    /// s'écouler quelques centaines de millisecondes, et les décompter serait
    /// voler du temps au joueur.
    ///
    /// `moveLog.isEmpty` borne l'effet à l'ouverture : un retour sur l'écran en
    /// cours de partie ne redémarre rien (la pendule tourne déjà, ou elle est
    /// suspendue pour une raison qui lui appartient).
    private func startClockIfGameHasNotBegun() {
        guard let clock, outcome == nil, moveLog.isEmpty, !clock.isRunning else { return }
        // Sans `previousMover` : aucun incrément n'est crédité, personne n'a
        // encore joué.
        clock.startTurn(for: board.position.sideToMove)
    }

    /// Redémarre le moteur au milieu d'une partie déjà commencée.
    ///
    /// Ne réutilise pas ``setupEngine()`` : celui-ci ne demande un coup que si
    /// `moveLog.isEmpty` (garde anti-doublon propre à la reprise d'une
    /// autosauvegarde). Ici le journal n'est jamais vide, et c'est peut-être
    /// justement au moteur de jouer — il faut donc le lui demander.
    private func resumeEngineAfterReappearing() async {
        guard outcome == nil, engine == nil else { return }
        guard await startEngine() else { return }
        if board.position.sideToMove == engineColor {
            await requestEngineMove()
        } else if settings.showEvalBar {
            await updateEvalBar()
        }
    }

    // MARK: Cycle de vie de l'app (pendule en arrière-plan)

    /// Suspend la pendule quand l'app quitte le premier plan : contre un
    /// moteur local, perdre au temps parce qu'on a répondu à un message
    /// serait absurde. L'état est mémorisé pour ne reprendre au retour
    /// que si la pendule tournait effectivement.
    func handleAppBackgrounded() {
        flushPendingCloudSave()
        guard let clock, outcome == nil, clock.isRunning else { return }
        clock.pause()
        clockPausedForBackground = true
    }

    func handleAppForegrounded() {
        guard clockPausedForBackground else { return }
        clockPausedForBackground = false
        guard outcome == nil else { return }
        // Reprise sans `previousMover` : aucun incrément n'est crédité.
        clock?.startTurn(for: board.position.sideToMove)
    }

    // MARK: Finalisation d'un coup

    /// Annonce VoiceOver du coup joué — un utilisateur non voyant ne voit
    /// pas la pièce bouger, il faut lui dire ce que l'adversaire a joué.
    private func announceMove(_ move: Move) {
        guard UIAccessibility.isVoiceOverRunning else { return }
        let who = move.piece.color == engineColor
            ? opponentDisplayName
            : PlayerName.you
        UIAccessibility.post(
            notification: .announcement,
            argument: "\(who) : \(MoveNarration.describe(san: move.san))"
        )
    }

    private func commit(scratch: Board, move: Move) {
        let previousMover = board.position.sideToMove
        let positionBeforeMove = board.position
        board = scratch
        currentIndex = game.make(move: move, from: currentIndex)
        moveLog.append(move)
        lastMove = move

        playFeedback(for: move, state: board.state)
        announceMove(move)
        if settings.isBlindfold, settings.blindfoldVoice, move.piece.color == engineColor {
            // Le coup seul : le nom de l'adversaire avant chaque coup était de trop (retour du 19/11/2026).
            BlindfoldVoice.shared.say(MoveNarration.describe(san: move.san), interrupting: false)
        }
        persistAutosave()

        if let end = outcomeIfGameEnded() {
            outcome = end
            clock?.pause()
            Haptics.gameEnded()
            AutosaveStore.clearPlay()
            return
        }

        clock?.startTurn(for: board.position.sideToMove, previousMover: previousMover)

        // N'IMPORTE QUEL coup joué sur la ligne reprise — y compris une
        // réponse immédiate du moteur — invalide l'offre d'annulation :
        // `cancelResumeFromReview()` réinjecte l'ancienne suite écartée SANS
        // tenir compte d'un coup entretemps commité, ce qui désynchronise
        // `uciLog`/`fenLog`/`moveLog`. Restreindre ce nettoyage au seul
        // coup utilisateur (comme avant) laissait l'offre active pendant
        // qu'un coup moteur se jouait dans la foulée. Trouvé lors de la
        // revue du 25/08/2026.
        clearResumeUndo()

        if move.piece.color == userColor {
            checkForBlunderRetroactively(
                before: positionBeforeMove,
                after: scratch.position,
                atMoveCount: moveLog.count
            )
        }

        if board.position.sideToMove == engineColor {
            enqueueEngineWork { [weak self] in await self?.requestEngineMove() }
        } else {
            if settings.showEvalBar {
                enqueueEngineWork { [weak self] in await self?.updateEvalBar() }
            }
            restartHintAnalysisIfWanted()
        }
    }

    /// Relance l'indice sur la file sérielle si l'utilisateur l'avait
    /// activé avant le coup qui vient d'être joué.
    ///
    /// - important: Doit passer par ``enqueueEngineWork`` et non appeler
    /// ``startHintAnalysis()`` directement : quand ce coup vient du moteur,
    /// on est encore dans la pile synchrone de `requestEngineMove()`, donc
    /// `isEngineThinking` n'est remis à `false` (son `defer`) qu'une fois
    /// cette fonction revenue. Appeler `startHintAnalysis()` ici même
    /// verrait donc `isEngineThinking` toujours vrai et échouerait à tort ;
    /// passer par la file garantit qu'on ne s'exécute qu'une fois ce
    /// nettoyage effectué.
    private func restartHintAnalysisIfWanted() {
        guard hintsWanted else { return }
        enqueueEngineWork { [weak self] in self?.startHintAnalysis() }
    }

    private func playFeedback(for move: Move, state: Board.State) {
        switch state {
        case .check, .checkmate:
            SoundPlayer.shared.play(.check)
            Haptics.check()
        default:
            switch move.result {
            case .castle:
                SoundPlayer.shared.play(.castle)
                Haptics.move()
            case .capture:
                SoundPlayer.shared.play(.capture)
                Haptics.capture()
            case .move:
                SoundPlayer.shared.play(.move)
                Haptics.move()
            }
        }
    }

    /// Sur une position de DÉPART (aucun coup joué : reprise d'une
    /// sauvegarde vide, reprise de tous les coups), `board.state` ne voit pas
    /// un mat/pat du camp au trait — d'où le passage par
    /// ``GameOutcome/ofStartingPosition(_:)``. Dès qu'un coup a été joué,
    /// `board.state` est complet et fait autorité.
    private func outcomeIfGameEnded() -> GameOutcome? {
        moveLog.isEmpty
            ? GameOutcome.ofStartingPosition(board.position)
            : GameOutcome.fromBoardState(board.state)
    }

    // MARK: Livre d'ouvertures

    /// Coup de livre pour la position courante, en LAN (même format que
    /// ``applyEngineMove(lan:)`` attend), ou `nil` s'il faut basculer sur
    /// le calcul normal (livre désactivé, position personnalisée, ou
    /// position sortie de l'arbre connu).
    private func bookMoveIfAvailable() -> String? {
        guard settings.startFEN == nil else { return nil }
        // Un personnage joue SON répertoire (c'est son caractère, pas un
        // réglage) ; sans répertoire propre, le livre général si l'utilisateur
        // l'a laissé actif.
        let book: OpeningBook
        let width: OpeningBookWidth
        if isMaiaOpponentActive, let profile = opponentProfile, let repertoire = OpponentBooks.book(for: profile) {
            book = repertoire
            width = .includeSidelines
        } else {
            guard settings.bookEnabled else { return nil }
            book = OpeningBookLoader.standard
            width = settings.bookWidth
        }
        guard let san = OpeningBookEngine.pickNextMove(
            book: book,
            sanPath: moveLog.map(\.san),
            width: width
        ) else { return nil }
        guard let move = SAN.move(san, in: board.position) else { return nil }
        return move.lan
    }

    // MARK: Adversaire Maia

    /// Charge le modèle Maia-3 si la partie se joue contre un personnage.
    /// Hors du MainActor : le chargement Core ML prend quelques dizaines de
    /// millisecondes, et l'écran vient d'apparaître.
    private func loadMaiaIfNeeded() async {
        guard opponentProfile != nil, maiaOpponent == nil, outcome == nil else { return }
        let loaded = await Task.detached(priority: .userInitiated) { MaiaOpponent() }.value
        maiaOpponent = loaded
        if loaded == nil {
            isMaiaUnavailable = true
            safetyNetInterventions.append(.unavailable)
        }
    }

    /// Les positions de la partie, de la position de départ à la courante —
    /// l'historique dont Maia a besoin (voir ``MaiaEncoder``). Rejoué depuis
    /// `moveLog` à chaque coup : quelques dizaines de microsecondes, et aucun
    /// état de plus à tenir synchronisé.
    func recentPositions() -> [Position] {
        var replay = Board(position: settings.startingPosition)
        var positions = [replay.position]
        for move in moveLog {
            guard let made = replay.move(pieceAt: move.start, to: move.end) else { break }
            if case .promotion = replay.state {
                replay.completePromotion(of: made, to: move.promotedPiece?.kind ?? .queen)
            }
            positions.append(replay.position)
        }
        return positions
    }

    /// Un coup du personnage : Maia propose, le filet Stockfish dispose
    /// (quatre cas, voir ``SafetyNet``), puis le coup est joué avec le rythme
    /// habituel.
    ///
    /// - returns: `false` si Maia n'a pas répondu — l'appelant enchaîne alors
    ///   sur le chemin classique, Stockfish ayant été bridé au niveau du
    ///   personnage ici même.
    private func requestMaiaMove(engine: EngineController, maia: MaiaOpponent) async -> Bool {
        guard let profile = opponentProfile else { return false }
        let level = Int(settings.eloSliderValue.rounded())
        let mover = board.position.sideToMove

        var choice: MaiaOpponent.Choice?
        do {
            let mood = profile.mood(lastMoverCp: recentEngineEvalsCp.last)
            choice = try await maia.chooseMove(
                history: recentPositions(), board: board,
                selfElo: Double(level), oppoElo: Double(level),
                temperature: mood.temperature, topP: profile.topP,
                style: mood.style
            )
        } catch {
            choice = nil
        }
        guard let choice else {
            isMaiaUnavailable = true
            safetyNetInterventions.append(.unavailable)
            for command in settings.strength.setupCommands {
                await engine.send(command)
            }
            return false
        }

        // Le filet : une recherche courte de Stockfish plein pot. Son score
        // alimente aussi la barre d'éval et la logique d'abandon, comme le
        // faisait la recherche du coup en mode classique.
        var lan = choice.uci
        var scoreCp: Int?
        var scoreMate: Int?
        let quick = await quickSearch(fen: board.position.fen, engine: engine)
        scoreCp = quick?.cp
        scoreMate = quick?.mate
        let decision = MaiaTurnResolver.resolve(
            maiaUCI: choice.uci,
            quick: quick.map { MaiaTurnResolver.QuickSearch(lan: $0.lan, cp: $0.cp, mate: $0.mate) },
            level: level, pieceCount: board.position.pieces.count,
            policy: profile.safetyNet, board: board
        )
        switch decision {
        case .play:
            break
        case let .override(best, reason):
            lan = best
            safetyNetInterventions.append(reason)
        case .searchBridled:
            if let bridled = await bridledSearch(engine: engine) {
                lan = bridled.lan
                scoreCp = bridled.cp ?? scoreCp
                scoreMate = bridled.cp == nil ? scoreMate : bridled.mate
                safetyNetInterventions.append(.endgame)
            }
        }

        try? await Task.sleep(nanoseconds: naturalMoveDelayNanos())
        guard outcome == nil, board.position.sideToMove == mover else { return true }

        if let scoreCp {
            recentEngineEvalsCp.append(scoreCp)
            if recentEngineEvalsCp.count > 6 { recentEngineEvalsCp.removeFirst() }
            let moverIsWhite = mover == .white
            if let scoreMate {
                currentEvalMate = moverIsWhite ? scoreMate : -scoreMate
                currentEvalCp = nil
            } else {
                currentEvalCp = moverIsWhite ? scoreCp : -scoreCp
                currentEvalMate = nil
            }
        }

        applyEngineMove(lan: lan)
        if outcome == nil { maybeEngineResignsOrOffersDraw() }
        return true
    }

    /// Recherche de Stockfish BRIDÉ au niveau du personnage (cas « finale
    /// technique » du filet), puis retour à pleine puissance pour le reste :
    /// l'indice et l'alerte gaffe ne doivent pas hériter du bridage.
    private func bridledSearch(engine: EngineController) async -> (lan: String, cp: Int?, mate: Int?)? {
        for command in settings.strength.setupCommands {
            await engine.send(command)
        }
        let search = await performMoveSearch(engine: engine)
        for command in EngineStrength.maximum.setupCommands {
            await engine.send(command)
        }
        guard case let .finished(result) = search, let lan = result.lan else { return nil }
        return (lan, result.cp, result.mate)
    }

    // MARK: Coup moteur

    private func requestEngineMove() async {
        // Le trait peut avoir changé entre la mise en file et l'exécution
        // (ex. reprise de coup pendant la vérification de gaffe) : sans ce
        // garde-fou, le moteur jouerait un coup pour le camp de l'utilisateur.
        guard let engine, outcome == nil, board.position.sideToMove == engineColor else { return }
        await stopHintIfNeeded()

        isEngineThinking = true
        defer { isEngineThinking = false }

        if let bookLAN = bookMoveIfAvailable() {
            // Même délai aléatoire de rythme naturel qu'un coup calculé.
            try? await Task.sleep(nanoseconds: naturalMoveDelayNanos())
            guard outcome == nil else { return }
            applyEngineMove(lan: bookLAN)
            return
        }

        if isMaiaOpponentActive, let maia = maiaOpponent {
            if await requestMaiaMove(engine: engine, maia: maia) { return }
            // Maia n'a pas répondu : `isMaiaUnavailable` est posé, Stockfish
            // vient d'être bridé au niveau du personnage, et la suite est le
            // chemin classique — pour ce coup et tous les suivants.
        }

        let mover = board.position.sideToMove

        // Recherche sous chien de garde : un moteur planté ne rend jamais
        // son `bestmove`, et cette attente figeait la partie pour toujours
        // (« Stockfish réfléchit » sans fin). À l'échéance : redémarrage
        // automatique de l'instance, puis UNE seconde chance — deux
        // mutismes d'affilée lèvent la bannière « Moteur indisponible ».
        var search = await performMoveSearch(engine: engine)
        if case .timedOut = search {
            guard await recoverFromSilentEngine() else { return }
            search = await performMoveSearch(engine: engine)
        }
        guard case let .finished(result) = search else {
            isEngineUnavailable = true
            return
        }
        let (searchedLAN, finalScoreCp, finalScoreMate) = result

        // Petit délai aléatoire pour un rythme plus naturel.
        try? await Task.sleep(nanoseconds: naturalMoveDelayNanos())

        guard let bestMoveLAN = searchedLAN, outcome == nil else { return }

        if let finalScoreCp {
            recentEngineEvalsCp.append(finalScoreCp)
            if recentEngineEvalsCp.count > 6 { recentEngineEvalsCp.removeFirst() }

            // Barre d'éval : un mat forcé s'affiche "M n", pas "+100.0".
            let moverIsWhite = mover == .white
            if let finalScoreMate {
                currentEvalMate = moverIsWhite ? finalScoreMate : -finalScoreMate
                currentEvalCp = nil
            } else {
                currentEvalCp = moverIsWhite ? finalScoreCp : -finalScoreCp
                currentEvalMate = nil
            }
        }

        applyEngineMove(lan: bestMoveLAN)
        if outcome == nil { maybeEngineResignsOrOffersDraw() }
    }

    /// Une recherche de coup complète — barrière, position, `go`, lecture
    /// jusqu'au `bestmove` — bornée par le chien de garde. Le budget suit
    /// le mode de recherche : `movetime` demandé + marge, ou une borne
    /// large pour les recherches à profondeur fixe (rapides par nature :
    /// si elles dépassent ça, le moteur ne répond plus).
    private func performMoveSearch(
        engine: EngineController
    ) async -> EngineWatchdogOutcome<(lan: String?, cp: Int?, mate: Int?)> {
        await engine.synchronize()
        // S'abonner AVANT d'envoyer : un abonné ne reçoit que ce qui suit
        // son abonnement (voir ``EngineController/responseStream``) — lu
        // APRÈS le `go`, un `bestmove` rapide se perdait sous charge.
        let responses = await engine.responseStream
        await engine.send(.position(.fen(board.position.fen)))

        let budgetMs: Int
        if let depth = sessionStrength.maxDepth {
            await engine.send(.go(depth: depth))
            budgetMs = 15_000
        } else {
            let movetime = computeMovetime(for: board.position.sideToMove)
            await engine.send(.go(movetime: movetime))
            budgetMs = movetime + EngineWatchdog.graceMs
        }

        return await EngineWatchdog.run(deadlineMs: budgetMs) {
            var bestMoveLAN: String?
            var finalScoreCp: Int?
            var finalScoreMate: Int?

            for await response in responses {
                switch response {
                case let .info(info):
                    if (info.multipv ?? 1) == 1, let value = EngineScore.moverCentipawns(info) {
                        finalScoreCp = value
                        finalScoreMate = EngineScore.mateInMoves(info)
                    }
                case let .bestmove(move, _):
                    bestMoveLAN = move
                default:
                    break
                }
                if bestMoveLAN != nil { break }
            }
            return (lan: bestMoveLAN, cp: finalScoreCp, mate: finalScoreMate)
        }
    }

    /// Applique le coup rendu par le moteur.
    ///
    /// - important: Tout coup inapplicable — au premier chef `bestmove
    /// (none)`, que Stockfish renvoie sur une position terminée et que
    /// `EngineResponseParser` transmet tel quel — était auparavant un no-op
    /// SILENCIEUX : ni coup, ni fin de partie, ni message, écran figé. On
    /// conclut désormais la partie sur l'état réel du plateau.
    private func applyEngineMove(lan: String) {
        guard lan.count >= 4, lan != "(none)" else {
            endGameIfPositionIsTerminal()
            return
        }
        let start = Square(String(lan.prefix(2)))
        let end = Square(String(lan.dropFirst(2).prefix(2)))

        var scratch = board
        guard let move = scratch.move(pieceAt: start, to: end) else {
            endGameIfPositionIsTerminal()
            return
        }
        var finalMove = move

        if case .promotion = scratch.state {
            let kind: Piece.Kind = lan.count == 5
                ? (Piece.Kind(rawValue: String(lan.suffix(1)).uppercased()) ?? .queen)
                : .queen
            finalMove = scratch.completePromotion(of: move, to: kind)
        }

        commit(scratch: scratch, move: finalMove)
    }

    /// Pose la fin de partie si la position courante est réellement terminée
    /// (filet de sécurité quand le moteur ne rend aucun coup jouable) ;
    /// no-op sinon — mieux vaut l'ancien statu quo qu'une fin inventée.
    private func endGameIfPositionIsTerminal() {
        guard outcome == nil, let end = outcomeIfGameEnded() else { return }
        outcome = end
        clock?.pause()
        Haptics.gameEnded()
        AutosaveStore.clearPlay()
    }

    /// Petit délai « rythme naturel » avant que le moteur ne joue —
    /// PLAFONNÉ par la pendule : en cadence rapide, un délai cosmétique fixe
    /// grignotait le temps du moteur (à 1+0, ~la moitié). Supprimé sous
    /// 30 s restantes (zeitnot), sinon borné à ~2 % du temps restant.
    private func naturalMoveDelayNanos() -> UInt64 {
        // Le rythme du personnage : Pablo joue vite, Nadia réfléchit.
        let pace = opponentProfile?.temperament.pace ?? 1
        let maxSeconds: Double
        if let clock, clock.control.hasClock {
            let remaining = clock.remaining(for: engineColor)
            if remaining < 30 { return 0 }
            maxSeconds = min(0.7 * pace, remaining * 0.02)
        } else {
            maxSeconds = 0.7 * pace
        }
        guard maxSeconds > 0.1 else { return 0 }
        let lower = min(0.25, maxSeconds)
        return UInt64(Double.random(in: lower...maxSeconds) * 1_000_000_000)
    }

    private func computeMovetime(for mover: Piece.Color) -> Int {
        Int(Double(baseMovetime(for: mover)) * ThermalMonitor.shared.movetimeFactor)
    }

    /// Budget de réflexion hors considération thermique.
    private func baseMovetime(for mover: Piece.Color) -> Int {
        guard let clock, clock.control.hasClock else { return 900 }
        let remaining = clock.remaining(for: mover)
        let increment = Double(clock.control.incrementSeconds)
        // Budget proportionnel au temps restant (≈1/30e) + une part de
        // l'incrément, borné entre 150 ms et 30 s (jamais plus du quart du
        // temps restant, pour ne jamais flagger sur un coup).
        let base = remaining / 30 + increment * 0.8
        let minimum = 0.15
        let maximum = min(30.0, remaining * 0.25)
        let allocated = min(max(base, minimum), maximum)
        return Int(allocated * 1000)
    }

    /// Heuristique simplifiée : le moteur abandonne s'il s'estime nettement
    /// perdant sur plusieurs coups d'affilée, ou propose nulle si l'éval
    /// reste proche de zéro en finale avec peu de matériel.
    private func maybeEngineResignsOrOffersDraw() {
        // Seuils du personnage (Léa s'accroche, Nadia abandonne tôt), ou les
        // seuils historiques en mode Niveau Elo.
        let temperament = opponentProfile?.temperament ?? Temperament()
        let recent = recentEngineEvalsCp.suffix(temperament.resignPatience)
        if settings.engineResignationEnabled, recent.count == temperament.resignPatience,
           recent.allSatisfy({ $0 < temperament.resignThresholdCp }) {
            outcome = GameOutcome(winner: userColor, reason: .resignation)
            clock?.pause()
            Haptics.gameEnded()
            AutosaveStore.clearPlay()
            return
        }

        let last6 = recentEngineEvalsCp.suffix(6)
        if temperament.offersDraws, !engineHasOfferedDraw, last6.count == 6,
           last6.allSatisfy({ abs($0) < temperament.drawOfferMaxCp }), board.position.pieces.count <= 12 {
            engineHasOfferedDraw = true
            pendingDrawOffer = true
        }
    }

    // MARK: Actions utilisateur

    var canTakeback: Bool {
        !settings.timeControl.hasClock && !moveLog.isEmpty && outcome == nil && !isEngineThinking
    }

    func takeback() {
        guard canTakeback, let last = moveLog.last else { return }
        let count = (last.piece.color == engineColor && moveLog.count >= 2) ? 2 : 1
        performTakeback(keeping: moveLog.count - count)
    }

    /// Reprend plusieurs coups d'un coup : ramène la partie à l'état
    /// juste après le coup d'index `moveIndex` (0-based) de
    /// ``sanMoveList``/`moveLog`. `moveIndex == -1` revient à la position
    /// de départ. Nécessite ``PlayGameSettings/multiMoveTakebackEnabled``
    /// — appelé depuis un tap sur un coup antérieur dans la liste.
    func takeback(toMoveIndex moveIndex: Int) {
        guard settings.multiMoveTakebackEnabled, canTakeback else { return }
        guard moveIndex >= -1, moveIndex < moveLog.count - 1 else { return }
        performTakeback(keeping: moveIndex + 1)
    }

    /// Reconstruit la partie en ne gardant que les `count` premiers coups
    /// de `moveLog`, puis relance ce qu'il faut côté moteur — logique
    /// commune à ``takeback()`` (un coup) et ``takeback(toMoveIndex:)``
    /// (plusieurs coups d'un coup).
    ///
    /// Une reprise de coup rend caduque l'annulation d'une reprise
    /// antérieure : les coups mis de côté ne correspondraient plus à la
    /// partie qu'on vient de raccourcir une seconde fois.
    private func performTakeback(keeping count: Int) {
        clearResumeUndo()
        restoreGame(moves: Array(moveLog.prefix(count)))
    }

    /// Repose la partie sur exactement `moves`, puis remet en marche ce qui
    /// dépend de la position (moteur, barre d'éval, indice, autosauvegarde).
    /// Sert aussi bien à raccourcir la partie (reprise de coup) qu'à la
    /// rallonger de nouveau (``cancelResumeFromReview()``).
    private func restoreGame(moves: [Move]) {
        rebuild(moves: moves)
        hintMoves = []
        hintDepth = nil
        interruptHintAnalysisIfNeeded()
        clearSelection()
        persistAutosave()

        if outcome == nil, board.position.sideToMove == engineColor {
            // Cas "reprendre le tout premier coup du moteur" (l'utilisateur
            // joue les noirs) : c'est de nouveau au moteur de jouer, il faut
            // le relancer sinon la partie reste figée.
            enqueueEngineWork { [weak self] in await self?.requestEngineMove() }
        } else {
            if settings.showEvalBar {
                enqueueEngineWork { [weak self] in await self?.updateEvalBar() }
            }
            restartHintAnalysisIfWanted()
        }
    }

    // MARK: Consultation (navigation dans la partie)

    /// Demi-coup actuellement consulté (0 = position de départ,
    /// `moveLog.count` = position vivante). `nil` = on suit le direct. La
    /// consultation est en LECTURE SEULE : le moteur, la pendule et
    /// l'autosauvegarde continuent de vivre sur l'état réel.
    private(set) var reviewPly: Int?
    /// Plateau figé de la position consultée, recalculé à chaque navigation
    /// (jamais dans `body`).
    private var reviewBoard: Board?

    var isReviewing: Bool { reviewPly != nil }
    /// Plateau à AFFICHER (position consultée si en consultation, sinon vivant).
    var displayedBoard: Board { reviewBoard ?? board }

    // MARK: Export

    /// FEN de la position AFFICHÉE — celle que le joueur a sous les yeux, y
    /// compris s'il est en train de revoir un coup antérieur. Exporter la
    /// position courante alors qu'il en regarde une autre serait un piège.
    var displayedFEN: String { displayedBoard.position.fen }

    /// PGN rechargeable de la partie en cours, en-têtes comprises : les sept
    /// balises du standard, donc les joueurs, la date et le résultat — un
    /// export qui n'en portait aucune n'était qu'une suite de coups, et
    /// plusieurs logiciels la refusent (retour d'un testeur, 27/09/2026).
    var exportedPGN: String {
        PGNExport.pgn(
            for: game,
            metadata: .vsEngine(
                userColor: userColor,
                engineName: opponentDisplayName,
                result: outcome?.pgnResult
            )
        )
    }

    /// Y a-t-il une PARTIE à exporter ? Avant le premier coup il n'y en a pas,
    /// et `PGNExport` rend une chaîne vide : proposer « copier la partie »
    /// remplirait alors le presse-papiers de rien, sans rien dire. La
    /// POSITION, elle, s'exporte dès le départ — elle existe toujours.
    var hasGameToExport: Bool { !moveLog.isEmpty }
    var displayedLastMove: Move? {
        guard let reviewPly else { return lastMove }
        return reviewPly > 0 ? moveLog[reviewPly - 1] : nil
    }
    var totalPlies: Int { moveLog.count }
    var displayedPly: Int { reviewPly ?? moveLog.count }

    /// Vrai si on peut reprendre la partie depuis la position consultée :
    /// mêmes garde-fous que la reprise de coup (sans pendule, moteur au
    /// repos, partie en cours) et pas déjà sur le dernier coup.
    var canResumeFromReview: Bool {
        guard let reviewPly else { return false }
        return !settings.timeControl.hasClock && outcome == nil && !isEngineThinking && reviewPly < moveLog.count
    }

    func review(toPly ply: Int) {
        let clamped = max(0, min(ply, moveLog.count))
        guard clamped != moveLog.count else {
            reviewToLive()
            return
        }
        reviewPly = clamped
        reviewBoard = boardAfter(plies: clamped)
        clearSelection()
        hintMoves = []
    }

    /// Par coup COMPLET, vers les positions où c'est au joueur de jouer :
    /// « Reprendre ici » y reprend SA partie (demande du 23/10/2026). La liste
    /// des coups, elle, mène toujours au demi-coup choisi.
    private var reviewStepper: ReviewStepper {
        ReviewStepper(
            totalPlies: moveLog.count,
            userMovesOnEvenPlies: settings.startingPosition.sideToMove == userColor
        )
    }

    var canReviewPrevious: Bool { reviewStepper.previous(from: displayedPly) != nil }
    var canReviewNext: Bool { reviewStepper.next(from: displayedPly) != nil }

    func reviewPrevious() {
        guard let ply = reviewStepper.previous(from: displayedPly) else { return }
        review(toPly: ply)
    }

    func reviewNext() {
        guard let ply = reviewStepper.next(from: displayedPly) else { return }
        review(toPly: ply)
    }
    func reviewToStart() { review(toPly: 0) }

    func reviewToLive() {
        reviewPly = nil
        reviewBoard = nil
        clearSelection()
    }

    // MARK: Reprise depuis la consultation

    /// Ce que la partie contenait juste AVANT une « Reprendre ici ».
    ///
    /// La reprise demandait autrefois une confirmation en feuille modale,
    /// soit un troisième geste après « choisir le coup » et « reprendre ici »
    /// — pour une action que l'on peut parfaitement défaire. On applique donc
    /// la recommandation d'Apple : agir tout de suite, et proposer d'annuler
    /// (HIG, *Confirming actions* : préférer l'annulation à la confirmation
    /// quand l'action est réversible).
    struct ResumeUndo {
        /// Les coups de la partie avant la troncature, dans l'ordre.
        let moves: [Move]
        /// Nombre de coups écartés — c'est ce qu'annonce l'étiquette.
        let discardedCount: Int
    }

    /// Offre d'annulation en cours, `nil` le reste du temps. Pilote
    /// l'affichage du bouton « Annuler » de la barre de contrôle.
    private(set) var resumeUndo: ResumeUndo?

    /// Minuterie qui retire l'offre au bout de ``resumeUndoDelay``.
    private var resumeUndoTask: Task<Void, Never>?

    /// Durée de l'offre. Assez longue pour lire l'étiquette et viser le
    /// bouton sans se presser, assez courte pour que la barre de contrôle ne
    /// reste pas encombrée.
    private static let resumeUndoDelay: Duration = .seconds(8)

    /// Reprend la partie depuis la position consultée : ne garde que les
    /// `reviewPly` premiers coups (réutilise `performTakeback`, qui gère
    /// relance moteur / barre d'éval / indice / autosave). Agit SANS
    /// confirmation ; les coups écartés restent récupérables par
    /// ``cancelResumeFromReview()``.
    func resumeFromReview() {
        guard let reviewPly, canResumeFromReview else { return }
        let keep = reviewPly
        let previous = moveLog
        let discarded = previous.count - keep
        reviewToLive()
        performTakeback(keeping: keep)
        guard discarded > 0 else { return }
        offerResumeUndo(ResumeUndo(moves: previous, discardedCount: discarded))
        // Sans feuille de confirmation, rien n'annonce plus la troncature à
        // qui ne voit pas la liste raccourcir.
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(
                notification: .announcement,
                argument: LocalizationController.string(
                    "Partie reprise, %lld coups écartés. Annulation possible.", discarded
                )
            )
        }
    }

    /// Rétablit la partie telle qu'elle était avant la dernière reprise.
    ///
    /// Passe par la même reconstruction que la reprise elle-même : un coup
    /// que le moteur aurait joué entre-temps est donc écrasé, et non ajouté
    /// à la suite des coups rétablis.
    /// Mêmes gardes que ``canTakeback`` : toute reconstruction les exige.
    ///
    /// `outcome == nil` — un abandon ou une nulle par accord ne se LISENT pas
    /// sur l'échiquier, et `rebuild` recalcule `outcome` depuis la position :
    /// annuler après la fin effacerait le résultat enregistré et ferait
    /// revivre une partie finie. `!isEngineThinking` — annuler pendant une
    /// recherche échangerait le plateau sous les pieds du moteur, dont le
    /// coup (calculé pour la position tronquée) se commettrait sur la partie
    /// restaurée s'il y est légal par coïncidence.
    func cancelResumeFromReview() {
        guard let undo = resumeUndo, outcome == nil, !isEngineThinking else { return }
        clearResumeUndo()
        restoreGame(moves: undo.moves)
    }

    private func offerResumeUndo(_ undo: ResumeUndo) {
        resumeUndo = undo
        resumeUndoTask = Task { [weak self] in
            try? await Task.sleep(for: PlayViewModel.resumeUndoDelay)
            guard !Task.isCancelled else { return }
            self?.resumeUndo = nil
        }
    }

    /// Retire l'offre d'annulation et sa minuterie. Appelé dès que la partie
    /// repart pour de bon (coup de l'utilisateur, nouvelle reprise de coup).
    private func clearResumeUndo() {
        resumeUndoTask?.cancel()
        resumeUndoTask = nil
        resumeUndo = nil
    }

    /// Rejoue les `plies` premiers coups de `moveLog` sur un plateau neuf
    /// (pur, ne mute pas l'état vivant) — même mécanique de rejeu que
    /// ``rebuild(moves:)``.
    private func boardAfter(plies: Int) -> Board {
        var replayBoard = Board(position: settings.startingPosition)
        for move in moveLog.prefix(plies) {
            guard let made = replayBoard.move(pieceAt: move.start, to: move.end) else { continue }
            if case .promotion = replayBoard.state, let promoted = move.promotedPiece {
                _ = replayBoard.completePromotion(of: made, to: promoted.kind)
            }
        }
        return replayBoard
    }

    func userResigns() {
        guard outcome == nil else { return }
        outcome = GameOutcome(winner: engineColor, reason: .resignation)
        clock?.pause()
        Haptics.gameEnded()
        AutosaveStore.clearPlay()
    }

    func acceptDrawOffer() {
        guard outcome == nil else { return }
        pendingDrawOffer = false
        outcome = GameOutcome(winner: nil, reason: .drawByAgreement)
        clock?.pause()
        Haptics.gameEnded()
        AutosaveStore.clearPlay()
    }

    /// Signalé brièvement quand le moteur refuse une nulle proposée par
    /// l'utilisateur (remis à zéro par la vue après affichage).
    var drawOfferDeclinedByEngine = false

    /// L'utilisateur propose nulle au moteur. Accepté si le moteur ne se
    /// voit pas mieux qu'une quasi-égalité sur son dernier coup
    /// (|éval| ≤ 50 cp, `recentEngineEvalsCp` étant du point de vue du
    /// moteur) ; refusé sinon, ou s'il n'a pas encore joué (pas d'éval).
    func offerDrawToEngine() {
        guard outcome == nil, !isEngineThinking else { return }
        guard let lastEval = recentEngineEvalsCp.last, abs(lastEval) <= 50 else {
            drawOfferDeclinedByEngine = true
            return
        }
        outcome = GameOutcome(winner: nil, reason: .drawByAgreement)
        clock?.pause()
        Haptics.gameEnded()
        AutosaveStore.clearPlay()
    }

    func declineDrawOffer() {
        pendingDrawOffer = false
    }

    private func handleFlagFall(_ color: Piece.Color) {
        guard outcome == nil else { return }
        outcome = GameOutcome(winner: color.opposite, reason: .timeout)
        Haptics.gameEnded()
        AutosaveStore.clearPlay()
    }

    // MARK: Autosauvegarde

    private func persistAutosave() {
        guard outcome == nil else {
            AutosaveStore.clearPlay()
            return
        }

        let record = PlayGameAutosave(
            settings: settings,
            resolvedUserColorRaw: userColor.rawValue,
            moveLANs: moveLog.map(\.lan),
            // `remaining(for:)` PRÉCIS et non `whiteRemaining` publié : la
            // valeur publiée n'avance qu'au pas d'affichage (jusqu'à 1 s de
            // retard) — c'est le contrat documenté de `GameClock`, qui
            // réserve les temps précis à la logique et à l'autosauvegarde.
            whiteRemaining: clock?.remaining(for: .white),
            blackRemaining: clock?.remaining(for: .black),
            savedAt: Date(),
            gameID: gameID,
            blindfoldPeeks: settings.isBlindfold ? peekCount : nil,
            voiceMicOff: settings.voiceMoves && !voiceMicOn ? true : nil
        )
        // Sur l'appareil à CHAQUE demi-coup (rien ne se perd si l'app est tuée) ; vers iCloud seulement quand
        // c'est au joueur — après la réponse de l'ordinateur : la position intermédiaire, remplacée une ou
        // deux secondes plus tard, ne voyage plus (deux envois par coup auparavant). Elle part quand même en
        // quittant l'échiquier ou en arrière-plan (``flushPendingCloudSave()``).
        AutosaveStore.savePlay(record, publish: board.position.sideToMove == userColor)
    }

    /// Coups joués, en SAN, pour la liste de coups.
    /// Pièces capturées de part et d'autre + différentiel de matériel,
    /// dérivés de l'état courant (donc automatiquement corrects après une
    /// reprise de coup).
    var capturedMaterial: CapturedMaterial {
        CapturedMaterial.from(moveLog: moveLog, board: board)
    }

    var sanMoveList: [String] {
        moveLog.map(\.san)
    }

    /// C8 : le matériel au fil de la partie (Blancs moins Noirs, en pions),
    /// un point par demi-coup. Bilan de fin de partie SANS moteur : celui-ci
    /// reste tenu par l'écran de jeu, la précision vient avec l'analyse.
    var materialCurvePoints: [EvalCurvePoint<Int>] {
        recentPositions().enumerated().map { ply, position in
            let diff = position.pieces.reduce(0) { sum, piece in
                piece.kind == .king ? sum : sum + (piece.color == .white ? 1 : -1) * pieceValue(piece.kind)
            }
            return EvalCurvePoint(id: ply, ply: ply, pawns: Double(diff))
        }
    }
}
