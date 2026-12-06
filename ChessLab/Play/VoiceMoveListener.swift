@preconcurrency import AVFoundation
import Foundation
import Speech

/// Les reconnaissances de la parole, toutes SUR L'APPAREIL — celles retenues par la mesure du 19/11/2026 (51 essais) :
/// le transcripteur d'iOS 26 (le meilleur, « D »), sinon la reconnaissance classique avec les coups légaux en indices
/// (« B »). Le vocabulaire appris (« C », « E ») n'apportait rien : écarté.
enum VoiceRecognizers {
    /// La variante pour la reconnaissance CLASSIQUE (iOS 18 à 25) : celle du téléphone si iOS la connaît (fr-CH en
    /// Suisse), sinon celle par défaut, et — si le modèle de dictée de celle-là n'est PAS installé sur l'appareil —
    /// n'importe quelle variante de la même langue dont il l'est. Sur l'iPhone XS réglé en français de Suisse
    /// (19/11/2026), la dictée active, « fr-FR » répondait quand même « Siri and Dictation are disabled »
    /// (kLSRErrorDomain 201) : la classique ne reconnaît que dans la variante de la dictée. Et le 21/11/2026, un
    /// iPhone XS en français avec le clavier « Anglais (Royaume-Uni) » : l'app demandait « en-US », dont le modèle
    /// n'était pas là, et disait « indisponible » alors que l'anglais se dictait. Le transcripteur d'iOS 26, lui,
    /// prend les équivalentes (`supportedLocale(equivalentTo:)`) et garde `locale(for:)`. Pendant de
    /// `VoiceRecognizers.locale` (Android).
    nonisolated static func classicLocale(
        for language: String, device: Locale = .current,
        supported: Set<String> = Set(SFSpeechRecognizer.supportedLocales().map { $0.identifier(.bcp47) }),
        installed: (String) -> Bool = { SFSpeechRecognizer(locale: Locale(identifier: $0))?.supportsOnDeviceRecognition == true }
    ) -> Locale {
        let fallback = locale(for: language)
        let code = fallback.language.languageCode?.identifier ?? ""
        var candidates: [String] = []
        if let deviceCode = device.language.languageCode?.identifier, deviceCode == code,
           let region = device.region?.identifier, supported.contains("\(code)-\(region)") {
            candidates.append("\(code)-\(region)")
        }
        candidates.append(fallback.identifier(.bcp47))
        // Les autres variantes de la langue, dans un ordre stable.
        candidates += supported.filter { $0.hasPrefix("\(code)-") && !candidates.contains($0) }.sorted()
        let tag = candidates.first(where: installed) ?? candidates[0]
        return Locale(identifier: tag)
    }

    /// La langue de reconnaissance d'une langue de l'app.
    nonisolated static func locale(for language: String) -> Locale {
        switch language.prefix(2) {
        case "en": Locale(identifier: "en-US")
        case "es": Locale(identifier: "es-ES")
        case "de": Locale(identifier: "de-DE")
        case "it": Locale(identifier: "it-IT")
        case "pt": Locale(identifier: language == "pt-PT" ? "pt-PT" : "pt-BR")
        default: Locale(identifier: "fr-FR")
        }
    }

    enum Availability: Equatable, Sendable {
        /// `precise` : le transcripteur d'iOS 26 ; sinon la reconnaissance classique.
        case available(precise: Bool)
        /// Aucune reconnaissance SUR L'APPAREIL dans cette langue : la fonction ne s'offre pas (jamais de réseau).
        case unavailable
        /// La reconnaissance classique existe, mais « Siri et Dictée » est COUPÉ dans les Réglages : elle échoue alors
        /// à chaque phrase (kLSRErrorDomain 201) tout en se disant disponible. Constaté sur l'iPhone XS (iOS 18.7)
        /// le 19/11/2026 : le micro entendait, rien ne se jouait, rien ne se disait.
        case dictationOff
    }

    static func availability(language: String) async -> Availability {
        // Pas de coups à la voix en arabe : aucun vocabulaire de coups n'est écrit (écart assumé, voir android/PARITE.md).
        if AppLanguage.baseCode(language) == "ar" { return .unavailable }
        let locale = locale(for: language)
        if #available(iOS 26, *), await transcriberIsUsable(locale: locale) {
            return .available(precise: true)
        }
        let classic = classicLocale(for: language)
        #if DEBUG
        if classic != locale {
            let blocked = await classicIsBlockedByDictationSetting(locale: locale)
            print("[voix] essai en \(locale.identifier) : \(blocked ? "dictée refusée" : "accepté")")
        }
        #endif
        if SFSpeechRecognizer(locale: classic)?.supportsOnDeviceRecognition == true {
            let blocked = await classicIsBlockedByDictationSetting(locale: classic)
            #if DEBUG
            print("[voix] essai en \(classic.identifier) : \(blocked ? "dictée refusée" : "accepté")")
            #endif
            return blocked ? .dictationOff : .available(precise: false)
        }
        return .unavailable
    }

    /// L'erreur que rend la reconnaissance quand la dictée est coupée dans les Réglages.
    nonisolated static func isDictationOff(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == "kLSRErrorDomain" && error.code == 201
    }

    /// Le réglage de la dictée ne se lit nulle part : on fait reconnaître un QUART DE SECONDE DE SILENCE (sur
    /// l'appareil, sans réseau) et on regarde l'erreur. Sans l'autorisation de la reconnaissance, on ne peut pas savoir :
    /// on répond non, et la vérification se refait en allumant la fonction, une fois l'autorisation donnée.
    nonisolated static func classicIsBlockedByDictationSetting(locale: Locale) async -> Bool {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else { return false }
        let url = FileManager.default.temporaryDirectory.appending(path: "voice-probe-\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: url) }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1),
              let silence = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_000) else { return false }
        silence.frameLength = 4_000
        do {
            let file = try AVAudioFile(forWriting: url, settings: format.settings)
            try file.write(from: silence)
        } catch {
            return false
        }
        return await classicOutcome(url: url, locale: locale, hints: nil, model: nil).dictationOff
    }

    /// Le transcripteur d'iOS 26 est-il UTILISABLE ici ? Il faut la langue ET le matériel : `isAvailable` est faux sur
    /// les iPhone qui ne savent pas l'exécuter. iPhone 11 sous iOS 26.6 (21/11/2026) : la langue était « prise en charge »
    /// mais le statut du module `unsupported` — l'app se croyait précise, refusait chaque phrase (« Audio format is not
    /// supported », message trompeur) et ne se rabattait sur rien d'utile : aucun coup reconnu. Tester la langue seule
    /// ne suffit JAMAIS.
    nonisolated static func transcriberIsUsable(locale: Locale) async -> Bool {
        guard #available(iOS 26, *), SpeechTranscriber.isAvailable,
              await SpeechTranscriber.supportedLocale(equivalentTo: locale) != nil else { return false }
        return true
    }

    /// Le transcripteur d'iOS 26 a besoin de son modèle de langue, que le SYSTÈME télécharge une fois (comme une voix).
    static func prepare(language: String) async {
        guard #available(iOS 26, *), await transcriberIsUsable(locale: locale(for: language)) else { return }
        let wanted = locale(for: language)
        let transcriber = SpeechTranscriber(locale: wanted, preset: .transcriptionWithAlternatives)
        do {
            // La langue est RÉSERVÉE pour l'app avant le téléchargement, comme le fait l'exemple d'Apple. NON vérifié
            // sur un appareil qui supporte le transcripteur : l'iPhone 11 (iOS 26.6, 21/11/2026) ne le supporte pas
            // (`isAvailable` faux), et son « ChessLab is not subscribed to transcription.fr » venait de là, pas d'une
            // réservation oubliée (elle ne l'a pas réglé).
            _ = try await AssetInventory.reserve(locale: await SpeechTranscriber.supportedLocale(equivalentTo: wanted) ?? wanted)
            let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber])
            #if DEBUG
            print("[voix] modèle du transcripteur : \(request == nil ? "rien à installer" : "à télécharger")")
            #endif
            try await request?.downloadAndInstall()
        } catch {
            #if DEBUG
            print("[voix] modèle du transcripteur : ÉCHEC du téléchargement : \(error)")
            #endif
        }
    }

    /// Les transcriptions d'un enregistrement (la meilleure d'abord), par la meilleure reconnaissance disponible ;
    /// `dictationOff` : la reconnaissance classique a refusé parce que la dictée est coupée dans les Réglages.
    static func transcripts(of url: URL, language: String,
                            hints: [String]) async -> (transcripts: [String], dictationOff: Bool) {
        let locale = locale(for: language)
        if #available(iOS 26, *), await transcriberIsUsable(locale: locale) {
            let heard = await transcriber(url: url, locale: locale, hints: hints)
            if !heard.isEmpty { return (heard, false) }
            #if DEBUG
            print("[voix] transcripteur iOS 26 (\(locale.identifier)) : rien rendu, on passe à la classique")
            #endif
        }
        return await classicOutcome(url: url, locale: classicLocale(for: language), hints: hints, model: nil)
    }

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func claim() -> Bool { lock.withLock { defer { done = true }; return !done } }
    }

    /// Reconnaissance classique, HORS LIGNE obligatoire (`requiresOnDeviceRecognition`).
    nonisolated static func classic(url: URL, locale: Locale, hints: [String]?,
                                    model: SFSpeechLanguageModel.Configuration?) async -> [String] {
        await classicOutcome(url: url, locale: locale, hints: hints, model: model).transcripts
    }

    nonisolated static func classicOutcome(url: URL, locale: Locale, hints: [String]?,
                                           model: SFSpeechLanguageModel.Configuration?)
        async -> (transcripts: [String], dictationOff: Bool) {
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.supportsOnDeviceRecognition else {
            return ([], false)
        }
        let request = SFSpeechURLRecognitionRequest(url: url)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        request.addsPunctuation = false
        if let hints { request.contextualStrings = hints }
        if let model { request.customizedLanguageModel = model }
        let once = Once()
        return await withCheckedContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let result, result.isFinal {
                    if once.claim() {
                        continuation.resume(returning: (result.transcriptions.map(\.formattedString), false))
                    }
                } else if let error {
                    #if DEBUG
                    print("[voix] reconnaissance classique \(locale.identifier) : erreur \(error)")
                    #endif
                    if once.claim() { continuation.resume(returning: ([], isDictationOff(error))) }
                }
            }
        }
    }

    @available(iOS 26, *)
    nonisolated static func transcriber(url: URL, locale: Locale, hints: [String]) async -> [String] {
        let transcriber = SpeechTranscriber(locale: locale, preset: .transcriptionWithAlternatives)
        let context = AnalysisContext()
        context.contextualStrings[.general] = hints
        return await run(module: transcriber, results: transcriber.results, url: url, context: context) { result in
            [String(result.text.characters)] + result.alternatives.map { String($0.characters) }
        }
    }

    /// Fait passer un fichier dans un module d'iOS 26. Une phrase courte donne d'ordinaire UN résultat final ; s'il y
    /// en a plusieurs, on garde leur texte mis bout à bout.
    @available(iOS 26, *)
    nonisolated static func run<Results: AsyncSequence & Sendable>(
        module: any SpeechModule, results: Results, url: URL, context: AnalysisContext,
        texts: @escaping @Sendable (Results.Element) -> [String]
    ) async -> [String] where Results.Element: SpeechModuleResult {
        do {
            let analyzer = SpeechAnalyzer(modules: [module])
            try await analyzer.setContext(context)
            let collector = Task { () -> [[String]] in
                var segments: [[String]] = []
                for try await result in results where result.isFinal { segments.append(texts(result)) }
                return segments
            }
            let file = try AVAudioFile(forReading: url)
            if let end = try await analyzer.analyzeSequence(from: file) {
                try await analyzer.finalizeAndFinish(through: end)
            } else {
                await analyzer.cancelAndFinishNow()
            }
            let segments = try await collector.value
            if segments.count == 1 { return segments[0] }
            return [segments.compactMap(\.first).joined(separator: " ")]
        } catch {
            #if DEBUG
            print("[voix] transcripteur iOS 26 : erreur \(error)")
            #endif
            return []
        }
    }
}

/// Découpe le flux du micro en PHRASES : un début quand le son monte nettement au-dessus du bruit de fond, une fin
/// après 0,7 s de silence. Tourne sur le fil audio (le rappel du micro) : tout est protégé par un verrou.
///
/// Le SILENCE se juge sur le niveau LISSÉ (la médiane du dernier dixième de seconde) et par rapport à la voix de la
/// phrase (20 dB sous elle, c'est qu'on ne parle plus) : iPhone3, 20/11/2026, chaque phrase durait les 6 s du
/// maximum — jugé tampon par tampon (21 ms), le moindre pic du bruit de fond relançait le compte du silence.
/// Une phrase entendue : des copies de tampons que plus personne ne modifie — on peut la confier à un autre fil.
struct Utterance: @unchecked Sendable {
    let buffers: [AVAudioPCMBuffer]
    /// Une phrase finie SANS reprise de la parole depuis sa pause : le jeton de cette pause. Sa reconnaissance
    /// anticipée vaut pour elle (le même son, plus du silence) — on la reprend au lieu d'en lancer une seconde.
    var pauseToken: Int?
}

final class UtteranceDetector: @unchecked Sendable {
    private let lock = NSLock()
    private var buffers: [AVAudioPCMBuffer] = []
    private var preRoll: [AVAudioPCMBuffer] = []
    private var noiseFloor: Float = -55
    private var loudRun = 0
    private var inSpeech = false
    private var speechSeconds: Double = 0
    private var silenceSeconds: Double = 0
    private var totalSeconds: Double = 0
    private var enabled = false
    /// L'essai ANTICIPÉ (20/11/2026) : la phrase a déjà été rendue après une courte pause ; le jeton change dès que
    /// la parole reprend ou que la phrase se termine, ce qui périme l'essai.
    private var pauseSent = false
    private var pauseToken = 0
    /// Les niveaux des derniers tampons (un dixième de seconde) et la voix la plus forte de la phrase.
    private var recent: [Float] = []
    private var peak: Float = -120

    /// Une phrase complète, rendue sur le fil audio : à l'appelant de la confier au fil principal.
    var onUtterance: (@Sendable (Utterance) -> Void)?
    /// La phrase telle qu'elle est après `pauseSilence` de silence, avec son jeton : si elle donne déjà un coup,
    /// `claim(_:)` la prend et le coup se joue sans attendre la fin (`endSilence`).
    var onPause: (@Sendable (Utterance, Int) -> Void)?

    static let endSilence: Double = 0.7
    static let pauseSilence: Double = 0.3
    static let minimumSpeech: Double = 0.35
    static let maximumLength: Double = 6
    static let preRollSeconds: Double = 0.3
    static let smoothingSeconds: Double = 0.1
    /// Sous la voix de la phrase d'autant, c'est du silence, même si le bruit de fond a été mal estimé.
    static let belowVoice: Float = 20

    func setEnabled(_ on: Bool) {
        lock.withLock {
            enabled = on
            recent = []
            reset()
        }
    }

    private func reset() {
        buffers = []
        preRoll = []
        inSpeech = false
        loudRun = 0
        speechSeconds = 0
        silenceSeconds = 0
        totalSeconds = 0
        pauseSent = false
        pauseToken += 1
        peak = -120
    }

    /// Prend la phrase rendue à la pause `token` si rien n'a bougé depuis (pas de reprise de la parole, phrase pas
    /// encore finie) : elle est alors close, et ne reviendra pas par `onUtterance`.
    func claim(_ token: Int) -> Bool {
        lock.withLock {
            guard enabled, inSpeech, pauseSent, token == pauseToken else { return false }
            reset()
            return true
        }
    }

    static func level(of buffer: AVAudioPCMBuffer) -> Float {
        guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return -120 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) { sum += channel[index] * channel[index] }
        let rms = sqrt(sum / Float(buffer.frameLength))
        return 20 * log10(max(rms, 1e-7))
    }

    func ingest(_ buffer: AVAudioPCMBuffer) {
        let seconds = Double(buffer.frameLength) / buffer.format.sampleRate
        let level = Self.level(of: buffer)
        var finished: [AVAudioPCMBuffer]?
        var finishedToken: Int?
        var paused: (buffers: [AVAudioPCMBuffer], token: Int)?
        lock.withLock {
            guard enabled, let copy = Self.copy(buffer) else { return }
            recent.append(level)
            let window = max(1, Int((Self.smoothingSeconds / seconds).rounded()))
            if recent.count > window { recent.removeFirst(recent.count - window) }
            let steady = recent.sorted()[recent.count / 2]
            if !inSpeech {
                // Le bruit de fond suit lentement ce qu'on entend hors parole.
                noiseFloor = noiseFloor * 0.95 + min(steady, noiseFloor + 6) * 0.05
                preRoll.append(copy)
                let maxPreRoll = Int((Self.preRollSeconds / seconds).rounded(.up))
                if preRoll.count > maxPreRoll { preRoll.removeFirst(preRoll.count - maxPreRoll) }
                loudRun = level > max(noiseFloor + 12, -50) ? loudRun + 1 : 0
                if loudRun >= 2 {
                    inSpeech = true
                    buffers = preRoll
                    preRoll = []
                    speechSeconds = 0
                    silenceSeconds = 0
                    totalSeconds = 0
                }
                return
            }
            buffers.append(copy)
            totalSeconds += seconds
            peak = max(peak, steady)
            if steady > max(noiseFloor + 6, peak - Self.belowVoice) {
                if pauseSent {
                    // La parole reprend (« cavalier… f3 ») : l'essai anticipé ne vaut plus.
                    pauseSent = false
                    pauseToken += 1
                }
                speechSeconds += seconds
                silenceSeconds = 0
            } else {
                silenceSeconds += seconds
            }
            if silenceSeconds >= Self.endSilence || totalSeconds >= Self.maximumLength {
                // Un bruit bref (le son d'un coup, une porte) n'est pas une phrase.
                if speechSeconds >= Self.minimumSpeech {
                    finished = buffers
                    if pauseSent { finishedToken = pauseToken }
                }
                #if DEBUG
                if speechSeconds >= Self.minimumSpeech {
                    print("[voix] fin de phrase par \(silenceSeconds >= Self.endSilence ? "silence" : "DURÉE MAXIMALE") : "
                          + "fond \(Int(noiseFloor)) dB, voix \(Int(peak)) dB, parole \(String(format: "%.1f", speechSeconds)) s")
                }
                #endif
                reset()
            } else if !pauseSent, silenceSeconds >= Self.pauseSilence, speechSeconds >= Self.minimumSpeech {
                pauseSent = true
                pauseToken += 1
                paused = (buffers, pauseToken)
            }
        }
        if let paused { onPause?(Utterance(buffers: paused.buffers), paused.token) }
        if let finished { onUtterance?(Utterance(buffers: finished, pauseToken: finishedToken)) }
    }

    private static func copy(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else { return nil }
        copy.frameLength = buffer.frameLength
        let channels = Int(buffer.format.channelCount)
        if let source = buffer.floatChannelData, let target = copy.floatChannelData {
            for channel in 0..<channels {
                target[channel].update(from: source[channel], count: Int(buffer.frameLength))
            }
        }
        return copy
    }
}

/// L'ÉCOUTE À MON TOUR (décision du 19/11/2026) : le micro s'ouvre seul quand c'est au joueur de jouer et que l'app
/// ne parle pas ; chaque phrase entendue est reconnue SUR L'APPAREIL et rendue en transcriptions. Rien n'est gardé :
/// la phrase vit dans un fichier temporaire le temps de la reconnaître, puis il est effacé.
@MainActor
@Observable
final class VoiceMoveListener {
    enum Status: Equatable {
        case starting
        /// Le micro est prêt et attend une phrase.
        case listening
        /// Une phrase vient d'être entendue, la reconnaissance tourne.
        case recognizing
        /// Ce n'est pas au joueur (ou l'app parle) : le micro n'écoute pas.
        case waiting
        /// Mise en pause par le joueur (une conversation autour de la table).
        case paused
        case denied
        case unavailable
        /// « Siri et Dictée » coupé dans les Réglages : la reconnaissance classique refuse tout (voir `Availability`).
        case dictationOff
    }

    /// Vrai tant que le micro tourne : la voix de l'app et ses sons ne doivent pas rendre la session audio ambiante.
    static private(set) var isCapturing = false

    private(set) var status: Status = .starting
    var isPaused = false {
        didSet { refresh() }
    }

    private let language: String
    private let engine = AVAudioEngine()
    private let detector = UtteranceDetector()
    private var wantsToListen = false
    private var hints: [String] = []
    private var running = false
    private var recognizing = false
    private var watchVoice: Task<Void, Never>?
    /// Les transcriptions d'une phrase, à confronter à la position.
    var onTranscripts: (([String]) -> Void)?
    /// Ces transcriptions donnent-elles déjà un coup sûr ? Si oui, l'essai anticipé (après `pauseSilence`) le joue
    /// sans attendre la fin de la phrase ; sinon (rien, une moitié de phrase, une promotion sans pièce), on attend.
    var isDecisive: (([String]) -> Bool)?

    init(language: String = LocalizationController.activeLanguageCode) {
        self.language = language
    }

    /// Micro et reconnaissance vocale : demandés en allumant le réglage, revérifiés à l'ouverture de la partie.
    static func requestPermissions() async -> Bool {
        let speech = await requestSpeechAuthorization()
        let microphone = await AVAudioApplication.requestRecordPermission()
        return speech == .authorized && microphone
    }

    /// Autorisations, modèle de langue, micro. Appelé une fois, à l'ouverture de la partie.
    func start() async {
        guard !running else { return }
        guard await Self.requestPermissions() else { status = .denied; return }
        switch await VoiceRecognizers.availability(language: language) {
        case .available: break
        case .dictationOff: status = .dictationOff; return
        case .unavailable: status = .unavailable; return
        }
        await VoiceRecognizers.prepare(language: language)

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default,
                                    options: [.defaultToSpeaker, .allowBluetoothHFP, .mixWithOthers])
            try session.setActive(true)
        } catch {
            status = .unavailable
            return
        }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0 else { status = .unavailable; return }
        let detector = detector
        detector.onUtterance = { [weak self] utterance in
            Task { @MainActor in await self?.recognize(utterance) }
        }
        detector.onPause = { [weak self] utterance, token in
            Task { @MainActor in await self?.recognizeEarly(utterance, token: token) }
        }
        Self.installTap(on: input, format: format, feeding: detector)
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            status = .unavailable
            return
        }
        running = true
        Self.isCapturing = true
        // La voix de l'app (coup adverse, « coup impossible ») ne doit pas s'entendre elle-même.
        watchVoice = Task { [weak self] in
            var wasSpeaking = false
            while !Task.isCancelled {
                let speaking = BlindfoldVoice.shared.isSpeaking
                if speaking != wasSpeaking {
                    wasSpeaking = speaking
                    self?.refresh()
                }
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
        refresh()
    }

    /// Le robinet du micro, écrit HORS du fil principal : AVAudioEngine l'appelle sur son fil audio, et une fermeture
    /// créée dans une méthode @MainActor hérite de cet isolement — Swift 6 le vérifie à l'exécution et arrête l'app
    /// (« dispatch_assert_queue_fail », quatre plantages sur iPhone3 le 19/11/2026 dès que le micro écoutait ;
    /// le simulateur, sans vrai micro, ne l'a pas montré). Même piège que `requestSpeechAuthorization`.
    nonisolated private static func installTap(on input: AVAudioInputNode, format: AVAudioFormat,
                                               feeding detector: UtteranceDetector) {
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in detector.ingest(buffer) }
    }

    func stop() {
        early = nil
        watchVoice?.cancel()
        detector.setEnabled(false)
        if running {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            running = false
        }
        Self.isCapturing = false
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    }

    /// C'est au joueur de jouer (ou plus) ; `hints` : les façons de dire les coups légaux, pour la reconnaissance.
    func setTurn(isMine: Bool, hints: [String]) {
        wantsToListen = isMine
        self.hints = hints
        refresh()
    }

    private func refresh() {
        guard running else { return }
        let listening = wantsToListen && !isPaused && !recognizing && !BlindfoldVoice.shared.isSpeaking
        detector.setEnabled(listening)
        status = isPaused ? .paused : recognizing ? .recognizing : listening ? .listening : .waiting
    }

    /// La phrase dans un fichier temporaire (à effacer par l'appelant), nil si elle est vide ou illisible.
    ///
    /// Le fichier est écrit en 16 kHz, mono, entier 16 bits — le format que le labo a mesuré, et celui que le
    /// transcripteur d'iOS 26 ACCEPTE : écrit dans le format natif du micro, il le refusait phrase après phrase
    /// (« Audio format is not supported », SFSpeechErrorDomain 3, iPhone 11 sous iOS 26.6, 21/11/2026) ; l'erreur
    /// était avalée, la classique ne rendait rien, et AUCUN coup n'était reconnu.
    private static func write(_ buffers: [AVAudioPCMBuffer]) -> URL? {
        guard let source = buffers.first?.format,
              let target = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1,
                                         interleaved: true),
              let converter = AVAudioConverter(from: source, to: target) else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "voice-move-\(UUID().uuidString).caf")
        do {
            let file = try AVAudioFile(forWriting: url, settings: target.settings,
                                       commonFormat: .pcmFormatInt16, interleaved: true)
            for buffer in buffers {
                let capacity = AVAudioFrameCount(Double(buffer.frameLength) * target.sampleRate / source.sampleRate) + 64
                guard let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { continue }
                var supplied = false
                var failure: NSError?
                let status = converter.convert(to: converted, error: &failure) { _, inputStatus in
                    if supplied { inputStatus.pointee = .noDataNow; return nil }
                    supplied = true
                    inputStatus.pointee = .haveData
                    return buffer
                }
                if status == .error { throw failure ?? CocoaError(.fileWriteUnknown) }
                if converted.frameLength > 0 { try file.write(from: converted) }
            }
            return url
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    #if DEBUG
    private static func trace(_ what: String, _ buffers: [AVAudioPCMBuffer], since clock: ContinuousClock.Instant,
                              _ transcripts: [String]) {
        let frames = buffers.reduce(0) { $0 + Int($1.frameLength) }
        let seconds = Double(frames) / (buffers.first?.format.sampleRate ?? 48_000)
        let millis = (ContinuousClock.now - clock) / .milliseconds(1)
        print("[voix] \(what) \(String(format: "%.2f", seconds)) s, reconnue en \(Int(millis)) ms → \(transcripts)")
    }
    #endif

    /// L'essai ANTICIPÉ (20/11/2026) : le labo reconnaît en ~0,1 s, mais en partie on attendait encore 0,7 s de
    /// silence pour être sûr que la phrase était finie — c'était l'essentiel de l'attente sur iPhone3. Après
    /// `pauseSilence`, la phrase est reconnue ; si elle donne déjà un coup sûr et que personne n'a repris la parole
    /// entre-temps, le coup se joue. Sinon rien ne change : la phrase complète arrivera par `recognize`.
    ///
    /// UNE SEULE reconnaissance à la fois (iPhone XS, iOS 18, 20/11/2026) : la classique y prend 0,3 à 1,2 s, l'essai
    /// anticipé n'avait pas fini quand la phrase se terminait, et les deux reconnaissances lancées ensemble
    /// s'empêchaient (« No speech detected »). Désormais la fin de phrase REPREND l'essai en cours.
    private func recognizeEarly(_ utterance: Utterance, token: Int) async {
        // Un essai plus ancien tourne encore (la parole avait repris) : pas de second en parallèle.
        guard running, wantsToListen, !isPaused, !recognizing, !earlyInFlight, let isDecisive,
              let task = startHearing(utterance.buffers) else { return }
        early = (token, task)
        earlyInFlight = true
        #if DEBUG
        let clock = ContinuousClock.now
        #endif
        let (transcripts, _) = await task.value
        earlyInFlight = false
        guard running, wantsToListen, !isPaused, !recognizing, !transcripts.isEmpty, isDecisive(transcripts),
              detector.claim(token) else {
            #if DEBUG
            Self.trace("essai anticipé écarté,", utterance.buffers, since: clock, transcripts)
            #endif
            return
        }
        #if DEBUG
        Self.trace("essai anticipé JOUÉ,", utterance.buffers, since: clock, transcripts)
        #endif
        onTranscripts?(transcripts)
    }

    private typealias Heard = (transcripts: [String], dictationOff: Bool)
    /// Le dernier essai anticipé (en cours ou fini : son résultat reste lisible), et le jeton de sa pause.
    private var early: (token: Int, task: Task<Heard, Never>)?
    private var earlyInFlight = false

    /// Reconnaît la phrase dans une tâche (son fichier temporaire vit et meurt avec elle).
    private func startHearing(_ buffers: [AVAudioPCMBuffer]) -> Task<Heard, Never>? {
        guard let url = Self.write(buffers) else { return nil }
        let language = language
        let hints = hints
        return Task {
            defer { try? FileManager.default.removeItem(at: url) }
            return await VoiceRecognizers.transcripts(of: url, language: language, hints: hints)
        }
    }

    private func recognize(_ utterance: Utterance) async {
        let buffers = utterance.buffers
        guard running, wantsToListen, !isPaused else { return }
        recognizing = true
        refresh()
        #if DEBUG
        let clock = ContinuousClock.now
        #endif
        let heard: Heard
        if let early, let token = utterance.pauseToken, early.token == token {
            // Rien dit depuis la pause : l'essai anticipé reconnaît déjà ce son-là.
            heard = await early.task.value
            #if DEBUG
            Self.trace("phrase (essai anticipé repris)", buffers, since: clock, heard.transcripts)
            #endif
        } else {
            if let early, earlyInFlight { _ = await early.task.value }
            guard let task = startHearing(buffers) else {
                recognizing = false
                refresh()
                return
            }
            heard = await task.value
            #if DEBUG
            Self.trace("phrase", buffers, since: clock, heard.transcripts)
            #endif
        }
        let (transcripts, dictationOff) = heard
        recognizing = false
        if dictationOff {
            // La dictée a été coupée en cours de partie : on le DIT au lieu d'écouter pour rien.
            stop()
            status = .dictationOff
            return
        }
        if !transcripts.isEmpty { onTranscripts?(transcripts) }
        refresh()
    }

    /// HORS de l'acteur principal : iOS rappelle sur une file d'arrière-plan (plantage du 19/11 sinon).
    nonisolated private static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
    }
}
