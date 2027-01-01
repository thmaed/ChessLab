import ChessKit
import SwiftUI
import UniformTypeIdentifiers

/// Configuration d'une série Laboratoire (Stockfish contre Stockfish).
/// Propose de reprendre une série interrompue si une sauvegarde existe.
struct LabSetupView: View {
    let onStart: (LabGameSettings) -> Void
    let onResume: (LabSeriesState) -> Void

    @State private var settings: LabGameSettings
    @State private var resumable: LabSeriesState?
    @State private var useCustomFEN: Bool
    /// Une série de Chess960 : un choix ponctuel comme la position, donc jamais mémorisé.
    @State private var chess960On = false
    /// Une position différente à chaque paire de parties, ou un numéro fixe.
    @State private var chess960Random = true
    @State private var chess960Text = "518"
    @State private var fenText: String
    @State private var fenError = false
    @State private var showPositionEditor = false
    @State private var showScanner = false
    @State private var showTextImport = false
    @State private var importText = ""
    @State private var importError: String?
    @State private var showFileImporter = false
    /// Note affichée quand la position vient d'un PGN (« position finale… »).
    @State private var sourceNote: String?
    @State private var appSettings = AppSettings.shared
    /// Les réglages avancés (temps de réflexion, livre, veille) : repliés d'emblée — l'écran tient sur un geste de pouce.
    @State private var showsAdvanced = false

    private var boardTheme: BoardTheme { appSettings.boardTheme }

    /// - parameter startFEN: position imposée à l'ouverture (venue de
    ///   l'éditeur ou du scanner) ; sinon on reprend celle des réglages
    ///   mémorisés.
    init(
        startFEN: String? = nil,
        onStart: @escaping (LabGameSettings) -> Void,
        onResume: @escaping (LabSeriesState) -> Void
    ) {
        self.onStart = onStart
        self.onResume = onResume
        let saved = LabSettingsStore.load() ?? .default
        // PAS de `saved.startFEN` : une position de départ est un choix
        // ponctuel, pas une préférence. La mémoriser faisait rouvrir le
        // Laboratoire sur la position d'une série précédente, sans que rien
        // ne l'annonce — alors que la force des moteurs ou le nombre de
        // parties, eux, méritent d'être retenus. Le Laboratoire repart donc
        // du début de partie, sauf position explicitement transmise par
        // l'éditeur ou le scanner.
        let initialFEN = startFEN
        _settings = State(initialValue: saved)
        _useCustomFEN = State(initialValue: initialFEN != nil)
        _fenText = State(initialValue: initialFEN ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if let resumable, !resumable.isComplete {
                    resumeBanner(resumable)
                }

                // Le FACE-À-FACE (03/12/2026) : deux moteurs côte à côte, leur force en grand, et une balance qui bouge avec les
                // curseurs — on compare A et B d'un coup d'œil, sans aller-retour entre deux sections.
                duelCard

                SettingsSection(title: "Série", systemImage: "chart.bar.fill", tint: Theme.rose) {
                    VStack(alignment: .leading, spacing: 14) {
                        gameCountEditor
                        // Quatre réglages en tuiles à deux colonnes : une icône, un mot ; le libellé complet reste celui de VoiceOver.
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            LabTile(icon: "arrow.left.arrow.right", label: "Alterner", spoken: "Alterner les couleurs à chaque partie",
                                    tint: Theme.accent, isOn: $settings.alternateColors)
                            LabTile(icon: "flag.fill", label: "Abandon", spoken: "Abandon autorisé (camp perdant)",
                                    tint: Theme.accent, isOn: $settings.resignationEnabled)
                            // « Nulle », un mot comme ses trois voisines : « Nul par accord » ne tenait qu'en rétrécissant (vu le 31/12/2026).
                            LabTile(icon: "equal.circle.fill", label: "Nulle", spoken: "Nul par accord autorisé",
                                    tint: Theme.accent, isOn: $settings.drawAgreementEnabled)
                            LabTile(icon: "play.circle.fill", label: "Animer", spoken: "Animer le plateau (sinon mode rapide)",
                                    tint: Theme.accent, isOn: $settings.liveVisualization)
                        }
                        Text("Les nulles selon les règles (pat, matériel insuffisant, 50 coups, répétition) sont toujours déclarées.")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }

                // `LabGameSettings.startFEN` existait dans le modèle et était
                // déjà consommé par `startingPosition`, mais AUCUNE UI ne le
                // réglait : la fonctionnalité était inatteignable.
                SettingsSection(title: "Départ", systemImage: "flag.fill", tint: Theme.rose) {
                    VStack(alignment: .leading, spacing: 12) {
                        // Trois façons de partir, UNE seule à la fois : deux interrupteurs qui s'excluaient devenaient trois tuiles.
                        HStack(spacing: 10) {
                            LabStartTile(icon: "checkerboard.rectangle", label: "Standard", tint: Theme.accent, isOn: startMode == .standard) {
                                setStartMode(.standard)
                            }
                            .accessibilityIdentifier("labStandardStart")
                            LabStartTile(icon: "square.and.pencil", label: "Position", tint: Theme.accent, isOn: startMode == .position) {
                                setStartMode(.position)
                            }
                            .accessibilityLabel(Text("Position personnalisée"))
                            .accessibilityIdentifier("labCustomPositionToggle")
                            LabStartTile(icon: "die.face.5.fill", label: "Chess960", tint: Theme.accent, isOn: startMode == .chess960) {
                                setStartMode(.chess960)
                            }
                            .accessibilityIdentifier("labChess960Toggle")
                        }

                        if useCustomFEN {
                            customPositionEditor
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        if chess960On {
                            chess960Editor
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }

                advancedCard
            }
            .padding(20)
            .padding(.bottom, 20)
        }
        .appBackground()
        .navigationTitle("Laboratoire")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .primaryActionBar("Lancer", systemImage: "flask.fill", tint: Theme.rose) { start() }
        .onAppear { resumable = LabAutosaveStore.load() }
        // Même raison que dans ``NewGameSetupView`` : la form sheet iPad par
        // défaut (~540×620) est trop petite pour le recadrage à quatre
        // poignées et pour l'éditeur de position. Sans effet sur iPhone.
        .sheet(isPresented: $showPositionEditor) {
            positionEditorSheet.presentationSizing(.page)
        }
        .sheet(isPresented: $showScanner) {
            scannerSheet.presentationSizing(.page)
        }
        .sheet(isPresented: $showTextImport) {
            textImportSheet
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [
                UTType(filenameExtension: "pgn") ?? .plainText,
                UTType(filenameExtension: "fen") ?? .plainText,
                .plainText
            ],
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
    }

    // MARK: Position de départ personnalisée (FEN ou PGN)

    /// Éditeur de position de départ : aperçu du plateau, champ FEN, et
    /// quatre sources — coller/saisir (FEN **ou** PGN), importer un fichier
    /// (.pgn/.fen), éditeur, scanner. Un PGN est ramené à sa position finale.
    @ViewBuilder
    private var customPositionEditor: some View {
        let trimmed = fenText.trimmingCharacters(in: .whitespacesAndNewlines)

        // Aperçu : confirme d'un coup d'œil la position qui servira de départ.
        if let position = Position(fen: trimmed) {
            ChessBoardView(
                board: Board(position: position),
                orientation: .white,
                theme: boardTheme,
                selectedSquare: nil,
                legalTargetSquares: [],
                lastMove: nil,
                hintMoves: [],
                interactionEnabled: false,
                showCoordinates: false,
                onTapSquare: { _ in },
                onDropPiece: { _, _ in }
            )
            .frame(maxWidth: 200)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 4)
        }

        TextField("Position de départ (FEN)", text: $fenText, prompt: Text("rnbqkbnr/pppppppp/…").foregroundStyle(Theme.textTertiary))
            .labelsHidden()
            .font(.system(.footnote, design: .monospaced))
            .foregroundStyle(Theme.textPrimary)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onChange(of: fenText) { fenError = false; sourceNote = nil }
            .padding(10)
            .background(Theme.surfaceElevated, in: Theme.controlShape)
            .overlay(Theme.controlShape.strokeBorder(fenError ? Theme.danger : Theme.stroke, lineWidth: 1))

        if fenError {
            Label("FEN ou PGN invalide", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.danger)
                .font(.caption)
        } else if let sourceNote {
            Label(sourceNote, systemImage: "text.badge.checkmark")
                .foregroundStyle(Theme.accent)
                .font(.caption)
        }

        WrapLayout(spacing: 8, lineSpacing: 8) {
            ChipButton(label: "Coller / saisir", systemImage: "doc.on.clipboard", isSelected: false) {
                importText = ""
                importError = nil
                showTextImport = true
            }
            ChipButton(label: "Importer un fichier", systemImage: "doc.badge.plus", isSelected: false) {
                showFileImporter = true
            }
            ChipButton(label: "Éditeur", systemImage: "square.and.pencil", isSelected: false) {
                showPositionEditor = true
            }
            ChipButton(label: "Scanner", systemImage: "camera.viewfinder", isSelected: false) {
                showScanner = true
            }
            .accessibilityIdentifier("scanLabStartPosition")
        }

        Text("Collez ou importez un **FEN** ou un **PGN** (la position finale du PGN est utilisée). Toutes les parties de la série partiront de cette position.")
            .font(.caption)
            .foregroundStyle(Theme.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Feuille « coller / saisir » : accepte un FEN **ou** un PGN (auto-détecté).
    private var textImportSheet: some View {
        TextImportSheet(
            title: "Coller un PGN ou un FEN",
            text: $importText,
            errorMessage: importError,
            placeholder: "1. e4 e5 2. Nf3 …\n\nou\n\nrnbqkbnr/pppppppp/…",
            confirmLabel: "Utiliser la position"
        ) {
            if applyResolved(importText) {
                showTextImport = false
            } else {
                importError = LocalizationController.string("Ni un FEN ni un PGN reconnaissable.")
            }
        }
        .preferredColorScheme(.dark)
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8),
              applyResolved(text) else {
            fenError = true
            return
        }
    }

    /// Reconnaît un **FEN** ou un **PGN** dans `text` et pose la position de
    /// départ (`fenText`). Un PGN est ramené à la FEN de sa position finale.
    /// Retourne `false` si rien d'exploitable.
    @discardableResult
    private func applyResolved(_ text: String) -> Bool {
        guard let resolved = LabStartPosition.resolve(text) else { return false }
        fenText = resolved.fen
        fenError = false
        if resolved.fromPGN {
            // Deux clés distinctes plutôt qu'un « s » collé au chiffre : le
            // pluriel ne se fabrique pas par concaténation dans une langue
            // qu'on ne connaît pas encore.
            sourceNote = if resolved.plies > 1 {
                LocalizationController.string("Position après %lld demi-coups d'un PGN", resolved.plies)
            } else if resolved.plies == 1 {
                LocalizationController.string("Position après %lld demi-coup d'un PGN", resolved.plies)
            } else {
                LocalizationController.string("Position de départ d'un PGN")
            }
        } else {
            sourceNote = nil
        }
        return true
    }

    /// Même garde que l'écran Jouer : un FEN illégal ne doit JAMAIS atteindre
    /// le moteur — a fortiori ici, où il servirait de départ à toute une série.
    private func start() {
        let trimmedFEN = fenText.trimmingCharacters(in: .whitespacesAndNewlines)
        if useCustomFEN {
            guard FENValidator.isLegal(trimmedFEN) else {
                fenError = true
                return
            }
        }

        var launched = settings
        launched.startFEN = useCustomFEN ? trimmedFEN : nil
        if chess960On {
            launched.chess960Enabled = true
            launched.chess960Number = chess960Random ? nil : Self.chess960Number(from: chess960Text)
            // La graine est fixée ICI et sauvegardée avec la série : une reprise rejoue les mêmes positions.
            launched.chess960Seed = UInt64.random(in: 0...UInt64.max)
        }

        // On mémorise tout SAUF la position et le choix Chess960 : voir l'init.
        var persisted = launched
        persisted.startFEN = nil
        persisted.chess960Enabled = nil
        persisted.chess960Number = nil
        persisted.chess960Seed = nil
        LabSettingsStore.save(persisted)
        LabAutosaveStore.clear()
        onStart(launched)
    }

    /// Le numéro saisi, ramené à 0…959 (518 quand le champ est vide ou illisible).
    static func chess960Number(from text: String) -> Int {
        min(max(Int(text.trimmingCharacters(in: .whitespaces)) ?? 518, 0), 959)
    }

    /// Chess960 : une position pour chaque paire de parties, ou toujours la même.
    @ViewBuilder
    private var chess960Editor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Stockfish seul : pas de livre d'ouvertures ni de Maia. Les deux parties d'une paire partent de la même position, couleurs inversées.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
            ToggleRow(label: "Une position différente par paire de parties", isOn: $chess960Random.animation())
                .accessibilityIdentifier("labChess960Random")
            if !chess960Random {
                HStack {
                    Text("Numéro (0 à 959)")
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    TextField("518", text: $chess960Text)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 80)
                        .accessibilityIdentifier("labChess960Number")
                }
                if let game = Chess960Game(number: Self.chess960Number(from: chess960Text)) {
                    ChessBoardView(
                        board: game.board,
                        orientation: .white,
                        theme: boardTheme,
                        selectedSquare: nil,
                        legalTargetSquares: [],
                        lastMove: nil,
                        hintMoves: [],
                        interactionEnabled: false,
                        showCoordinates: false,
                        onTapSquare: { _ in },
                        onDropPiece: { _, _ in }
                    )
                    .frame(width: 180, height: 180)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    /// Éditeur/scanner en FEUILLE, qui RAPPORTE sa position dans le champ :
    /// les réglages de série déjà choisis survivent au détour.
    private var positionEditorSheet: some View {
        let trimmed = fenText.trimmingCharacters(in: .whitespacesAndNewlines)

        return NavigationStack {
            PositionEditorView(
                initialFEN: FENValidator.isLegal(trimmed) ? trimmed : nil,
                exit: .picker(label: "Utiliser cette position") { fen in
                    setStartFEN(fen)
                    showPositionEditor = false
                }
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { showPositionEditor = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var scannerSheet: some View {
        NavigationStack {
            ScannerView(
                exit: .picker(label: "Utiliser cette position") { fen in
                    setStartFEN(fen)
                    showScanner = false
                }
            )
            .toolbar {
                // À DROITE : le scanner occupe déjà le bouton de gauche à
                // chaque étape (« Changer », « Recadrer »).
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Annuler") { showScanner = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func setStartFEN(_ fen: String) {
        fenText = fen
        fenError = false
        sourceNote = nil
    }

    // MARK: Sous-vues

    /// « 850 ms » sous 1 s, « 2,5 s » au-delà.
    private func movetimeLabel(_ ms: Int) -> String {
        ms < 1000 ? "\(ms) ms" : String(format: "%.1f s", Double(ms) / 1000)
    }

    /// LE cas où l'écart affiché ment : un camp à peu près illimité (dès
    /// ~2800, le bridage `UCI_Elo` pèse peu ; à 3190 il n'existe plus) tire
    /// TOUTE sa force du temps de réflexion — un temps court le bride, lui,
    /// et pas son adversaire bridé par l'Elo. Sous 0,5 s/coup, l'écart réel
    /// se compresse nettement par rapport à l'écart affiché.
    private var showsShortTimeStrengthWarning: Bool {
        settings.movetimeMs < 500
            && max(settings.sideAEloSlider, settings.sideBEloSlider) >= 2800
    }

    // MARK: Face-à-face

    private enum StartMode { case standard, position, chess960 }
    private var startMode: StartMode { useCustomFEN ? .position : (chess960On ? .chess960 : .standard) }
    private func setStartMode(_ mode: StartMode) {
        withAnimation(.snappy) {
            useCustomFEN = mode == .position
            chess960On = mode == .chess960
        }
    }

    /// La force d'un camp en grand : « 2200 », « ~850 » ou « Maximum ».
    private func bigStrength(_ elo: Double) -> String {
        switch EngineStrength(sliderValue: elo) {
        case let .limited(value): "\(value)"
        case let .belowMinimum(approximate, _, _): "~\(approximate)"
        case .maximum: LocalizationController.string("Maximum")
        }
    }

    private var duelCard: some View {
        HStack(alignment: .top, spacing: 12) {
            engineColumn(letter: "A", name: "Moteur A", elo: $settings.sideAEloSlider,
                         bookOn: $settings.sideABookEnabled, profileID: $settings.sideAOpponentProfileID, tint: Theme.accent)
            engineColumn(letter: "B", name: "Moteur B", elo: $settings.sideBEloSlider,
                         bookOn: $settings.sideBBookEnabled, profileID: $settings.sideBOpponentProfileID, tint: Theme.info)
        }
        // Le médaillon « VS » sur la jointure des deux panneaux : le face-à-face se lit d'un coup d'œil.
        .overlay(alignment: .top) {
            Text(verbatim: "VS")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(Theme.background)
                .frame(width: 34, height: 34)
                .background(Circle().fill(Theme.tintGradient(Theme.rose)))
                .overlay(Circle().strokeBorder(Theme.background, lineWidth: 3))
                .glow(Theme.rose, radius: 8)
                .offset(y: 78)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// Un moteur en colonne : sa pastille, sa force en grand, son curseur, puis deux puces-icônes (livre, Maia).
    private func engineColumn(
        letter: String, name: LocalizedStringKey, elo: Binding<Double>,
        bookOn: Binding<Bool>, profileID: Binding<String?>, tint: Color
    ) -> some View {
        let isMaia = profileID.wrappedValue != nil
        return VStack(spacing: 10) {
            HStack(spacing: 6) {
                Text(verbatim: letter)
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(Theme.background)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Theme.tintGradient(tint)))
                    .glow(tint, radius: 5)
                Text(name)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            // QUEL moteur joue ce camp : Stockfish ou Maia, dit en toutes lettres. En Chess960 : Stockfish seul, sans choix.
            LabEngineKindPicker(isMaia: Binding(get: { isMaia }, set: { profileID.wrappedValue = $0 ? OpponentProfile.maia.id : nil }),
                                locked: chess960On, tint: tint)
            VStack(spacing: 0) {
                Text(verbatim: bigStrength(elo.wrappedValue))
                    .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: elo.wrappedValue)
                // Un camp Maia affiche sa CONSIGNE, pas un Elo Stockfish.
                Group {
                    if isMaia { Text("Consigne") } else { Text(verbatim: "Elo") }
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
            }
            .padding(.top, 4)
            Slider(value: elo, in: EngineStrength.sliderRange, step: 10)
                .tint(tint)
            // En Chess960, pas de livre (aucune théorie).
            if !chess960On {
                LabChoiceChip(icon: "book.closed", label: "Livre", spoken: "Livre d'ouvertures", tint: tint, isOn: bookOn)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [tint.opacity(0.28), tint.opacity(0.07)], startPoint: .top, endPoint: .bottom))
        }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(tint.opacity(0.4), lineWidth: 1))
        .shadow(color: tint.opacity(0.18), radius: 14, y: 6)
    }

    // MARK: Réglages avancés (repliés)

    private var advancedCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy) { showsAdvanced.toggle() }
            } label: {
                HStack(spacing: 8) {
                    IconBadge(systemImage: "slider.horizontal.3", tint: Theme.rose, size: 26)
                    Text("Réglages avancés")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    // Ce qui est réglé reste lisible repliée.
                    Text(verbatim: movetimeLabel(settings.movetimeMs))
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.textTertiary)
                        .rotationEffect(.degrees(showsAdvanced ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("labAdvancedToggle")
            .accessibilityAddTraits(showsAdvanced ? [.isSelected] : [])

            if showsAdvanced {
                advancedSettings
                    .padding(.top, 14)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cardStyle()
    }

    private var advancedSettings: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Réflexion par coup")
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text(movetimeLabel(settings.movetimeMs))
                        .foregroundStyle(Theme.textSecondary)
                        .monospacedDigit()
                }
                Slider(
                    value: Binding(
                        get: { Double(settings.movetimeMs) },
                        set: { settings.movetimeMs = Int($0) }
                    ),
                    in: 50...5000, step: 50
                )
                .tint(Theme.accent)
                // Le fait de calibration qui rend les étiquettes
                // honnêtes : l'échelle UCI_Elo de Stockfish est
                // calée sur ~2-3 s par coup (cadence 120s+1s,
                // ancrage CCRL 40/4). Un camp BRIDÉ y est peu
                // sensible (le bridage domine) ; « Maximum », lui,
                // n'a QUE le temps comme force.
                Text("Les Elo de Stockfish sont calibrés à ~2-3 s par coup : en dessous, les niveaux réels sont plus bas, surtout près du maximum. L'écart entre A et B reste comparatif.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                if showsShortTimeStrengthWarning {
                    Label(
                        "Camp proche du maximum et moins de 0,5 s par coup : le temps court bride surtout le camp fort — l'écart réel sera plus petit que l'écart affiché.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.caption2)
                    .foregroundStyle(Theme.warning)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                CategoryHeader("Livre d'ouvertures")
                HStack(spacing: 8) {
                    ChipButton(label: "Lignes principales", systemImage: nil, isSelected: settings.bookWidth == .mainLinesOnly) {
                        settings.bookWidth = .mainLinesOnly
                    }
                    ChipButton(label: "Avec variantes", systemImage: nil, isSelected: settings.bookWidth == .includeSidelines) {
                        settings.bookWidth = .includeSidelines
                    }
                }
            }

            // Lot 2.D. Le défaut suit la longueur de la série
            // (`LabGameSettings.keepAwake`) : c'est le `?? ` du
            // binding, qui n'écrit le réglage que si l'utilisateur
            // y touche.
            VStack(alignment: .leading, spacing: 6) {
                ToggleRow(
                    label: "Empêcher la mise en veille",
                    isOn: Binding(
                        get: { settings.keepAwake },
                        set: { settings.keepAwakeSetting = $0 }
                    )
                )
                Text("Une série tourne plusieurs minutes sans qu'on touche l'écran : sans ça, l'appareil s'endort et la série s'arrête.")
                    .font(.caption2)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Le nombre de parties : le chiffre en grand entre « − » et « + », puis cinq préréglages. Plus de curseur (retour du 03/12/2026).
    private var gameCountEditor: some View {
        VStack(spacing: 14) {
            HStack {
                countStep("minus") { settings.gameCount = max(1, settings.gameCount - Self.countStep(below: settings.gameCount)) }
                    .disabled(settings.gameCount <= 1)
                Spacer()
                VStack(spacing: 2) {
                    Text(verbatim: "\(settings.gameCount)")
                        .font(.system(size: 52, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(Theme.accent)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: settings.gameCount)
                    Text("Nombre de parties")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer()
                countStep("plus") { settings.gameCount = min(500, settings.gameCount + Self.countStep(above: settings.gameCount)) }
                    .disabled(settings.gameCount >= 500)
            }
            HStack(spacing: 8) {
                ForEach([10, 20, 50, 100, 200], id: \.self) { n in
                    Button {
                        withAnimation(.snappy) { settings.gameCount = n }
                    } label: {
                        Text(verbatim: "\(n)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(settings.gameCount == n ? Theme.background : Theme.textSecondary)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background {
                                Capsule().fill(settings.gameCount == n ? AnyShapeStyle(Theme.tintGradient(Theme.accent)) : AnyShapeStyle(Theme.surfaceElevated))
                            }
                            .overlay(Capsule().strokeBorder(settings.gameCount == n ? Color.clear : Theme.stroke, lineWidth: 1))
                            .tapTargetInset(vertical: 4)
                    }
                    .buttonStyle(.pressable)
                    .tapTargetOutset(vertical: 4)
                    .sensoryFeedback(.selection, trigger: settings.gameCount == n)
                }
            }
        }
    }

    /// Le pas du « − » et du « + » : fin pour les petites séries, large pour les grandes.
    static func countStep(above n: Int) -> Int { n < 5 ? 1 : (n < 20 ? 5 : (n < 100 ? 10 : 25)) }
    static func countStep(below n: Int) -> Int { n <= 5 ? 1 : (n <= 20 ? 5 : (n <= 100 ? 10 : 25)) }

    private func countStep(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.snappy) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.accent)
                .frame(width: 52, height: 52)
                .background(Theme.accent.opacity(0.14), in: Circle())
                .overlay(Circle().strokeBorder(Theme.accent.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .sensoryFeedback(.selection, trigger: settings.gameCount)
        .accessibilityLabel(Text(verbatim: symbol == "plus" ? "+" : "−"))
    }

    private func resumeBanner(_ state: LabSeriesState) -> some View {
        Button {
            onResume(state)
        } label: {
            HStack(spacing: 14) {
                IconBadge(systemImage: "arrow.clockwise", tint: Theme.warning, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Reprendre la série")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(state.completed.count) / \(state.settings.gameCount) parties jouées")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.forward").foregroundStyle(Theme.textTertiary)
            }
            .cardStyle()
            .overlay(Theme.cardShape.strokeBorder(Theme.warning.opacity(0.30), lineWidth: 1))
        }
        .buttonStyle(.pressable)
    }
}

// MARK: - Éléments du face-à-face

/// Quel moteur joue : « Stockfish » ou « Maia » (le réseau), en deux segments dont l'un est plein. Verrouillé sur Stockfish en
/// Chess960 (Maia ne joue que les échecs classiques).
private struct LabEngineKindPicker: View {
    @Binding var isMaia: Bool
    let locked: Bool
    let tint: Color
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            segment("Stockfish", selected: !isMaia) { isMaia = false }
            if !locked {
                segment("Maia", selected: isMaia) { isMaia = true }
            }
        }
        .padding(3)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.3), lineWidth: 1))
        .animation(.snappy, value: isMaia)
        .accessibilityElement(children: .contain)
    }

    private func segment(_ name: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button { if !selected { action() } } label: {
            // Texte seul : avec une icône, « Stockfish » était tronqué dans une colonne de ~150 pt.
            Text(verbatim: name).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.75)
            .foregroundStyle(selected ? Theme.background : tint)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, minHeight: 28)
            .background {
                if selected {
                    Capsule().fill(Theme.tintGradient(tint)).matchedGeometryEffect(id: "pill", in: pill)
                }
            }
            .tapTargetInset(vertical: 8)
        }
        .buttonStyle(.plain)
        .tapTargetOutset(vertical: 8)
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// Une puce à interrupteur, icône ET nom (livre, Maia) : l'icône seule ne disait pas ce qu'elle réglait (retour du 03/12/2026).
private struct LabChoiceChip: View {
    let icon: String
    let label: Text
    let spoken: LocalizedStringKey
    let tint: Color
    @Binding var isOn: Bool

    init(icon: String, label: LocalizedStringKey, spoken: LocalizedStringKey, tint: Color, isOn: Binding<Bool>) {
        self.icon = icon; self.label = Text(label); self.spoken = spoken; self.tint = tint; self._isOn = isOn
    }
    init(icon: String, labelText: String, spoken: LocalizedStringKey, tint: Color, isOn: Binding<Bool>) {
        self.icon = icon; self.label = Text(verbatim: labelText); self.spoken = spoken; self.tint = tint; self._isOn = isOn
    }

    var body: some View {
        Button { withAnimation(.snappy) { isOn.toggle() } } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.footnote.weight(.bold))
                label.font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(isOn ? Theme.background : tint)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background {
                Capsule().fill(isOn ? AnyShapeStyle(Theme.tintGradient(tint)) : AnyShapeStyle(tint.opacity(0.12)))
            }
            .overlay(Capsule().strokeBorder(isOn ? Color.clear : tint.opacity(0.3), lineWidth: 1))
            .glow(tint, radius: 7, isActive: isOn)
            .tapTargetInset(vertical: 4)
        }
        .buttonStyle(.pressable)
        .tapTargetOutset(vertical: 4)
        .accessibilityLabel(Text(spoken))
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

/// Un réglage oui / non en tuile : l'icône et un mot ; allumée, elle prend la teinte et coche sa pastille (le remplissage plein
/// est réservé au choix exclusif du départ : quatre tuiles pleines faisaient une masse verte).
private struct LabTile: View {
    let icon: String
    let label: LocalizedStringKey
    /// Le libellé complet, lu par VoiceOver.
    let spoken: LocalizedStringKey
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        Button { withAnimation(.snappy) { isOn.toggle() } } label: {
            HStack(spacing: 8) {
                Image(systemName: icon).font(.subheadline.weight(.bold))
                    .foregroundStyle(isOn ? tint : Theme.textTertiary)
                Text(label).font(.footnote.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                    .foregroundStyle(isOn ? Theme.textPrimary : Theme.textSecondary)
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.subheadline)
                    .foregroundStyle(isOn ? tint : Theme.textTertiary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isOn ? tint.opacity(0.16) : Theme.surfaceElevated)
            }
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(isOn ? tint.opacity(0.32) : Theme.stroke, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(Text(spoken))
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }
}

/// Une façon de partir (standard, position, Chess960) : tuile verticale, une seule allumée à la fois.
private struct LabStartTile: View {
    let icon: String
    let label: LocalizedStringKey
    let tint: Color
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title3.weight(.bold))
                Text(label).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .foregroundStyle(isOn ? Theme.background : Theme.textSecondary)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isOn ? AnyShapeStyle(Theme.tintGradient(tint)) : AnyShapeStyle(Theme.surfaceElevated))
            }
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(isOn ? Color.clear : Theme.stroke, lineWidth: 1))
            .glow(tint, radius: 9, isActive: isOn)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
        .sensoryFeedback(.selection, trigger: isOn)
    }
}
