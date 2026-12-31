import ChessKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Écran de choix de la source pour le mode Analyser : dernière partie,
/// PGN collé/saisi, fichier importé, position FEN, ou bibliothèque.
struct AnalysisEntryView: View {
    let onSelect: (AnalysisSource) -> Void
    let onOpenLibrary: () -> Void
    let onOpenPositionEditor: () -> Void
    let onOpenScanner: () -> Void
    let onOpenOnlineImport: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \GameRecord.playedAt, order: .reverse) private var records: [GameRecord]

    /// Une seule zone de saisie pour le PGN ET la FEN : le format est
    /// reconnu tout seul (voir ``validate(text:)``). Deux entrées séparées
    /// obligeaient l'utilisateur à savoir NOMMER ce qu'il avait dans le
    /// presse-papiers avant de pouvoir le coller.
    @State private var importText = ""
    @State private var showTextSheet = false
    /// « Ajouter aussi à la bibliothèque » : l'analyse reste le geste par
    /// défaut — c'est l'écran Analyser — et le rangement devient une option
    /// qu'on coche, jamais une conséquence surprise.
    @State private var alsoImportToLibrary = false

    /// UN seul `.fileImporter` (SwiftUI n'en présente qu'un par vue) et, depuis la 2.3, une seule entrée :
    /// c'est le CONTENU du fichier qui dit quoi en faire — voir `handleFileImport`.
    @State private var showFileImporter = false
    @State private var importError: String?
    /// Dépliées par défaut (28/10/2026) : repliées, elles cachaient l'Éditeur de
    /// position et le collage PGN/FEN à ceux qui les cherchaient — un utilisateur
    /// a conclu qu'il fallait passer par Lichess. On peut toujours les replier.
    @State private var showOtherSources = true
    @State private var libraryImportSummary: String?

    private var lastGamePGN: String? {
        guard let pgn = records.first?.pgn, !pgn.isEmpty else { return nil }
        return pgn
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Les trois chemins courts d'abord : scanner une position sous
                // les yeux, rouvrir une partie rangée, reprendre la dernière.
                // Les trois autres demandent de FOURNIR un texte ou de
                // composer une position ; ils suivent, dépliés par défaut.
                // C6 : la dernière partie d'abord, avec ses deux gestes — ce
                // qu'on vient faire ici, le plus souvent.
                if let last = records.first, let lastGamePGN {
                    lastGameCard(last, pgn: lastGamePGN)
                }
                HStack(alignment: .top, spacing: 14) {
                    tileCard(
                        title: "Scanner une position", subtitle: "Capture d'écran, photo ou plateau réel",
                        systemImage: "camera.viewfinder", tint: Theme.accent
                    ) {
                        onOpenScanner()
                    }
                    tileCard(
                        title: "Bibliothèque", subtitle: "\(records.count) partie(s) enregistrée(s)",
                        // Toujours ouverte, même vide, comme sur Android : c'est de là
                        // qu'on IMPORTE un fichier PGN, et une bibliothèque vide est
                        // justement le moment où l'on veut le faire.
                        systemImage: "books.vertical", tint: Theme.warning
                    ) {
                        onOpenLibrary()
                    }
                    .discoveryAnchor(.analysisLibrary)
                }

                // Importer SES parties de Lichess ou de Chess.com : un pseudo, une liste, des cases à cocher (02/12/2026).
                entryCard(
                    title: "Importer depuis Lichess ou Chess.com", subtitle: "Votre pseudo, vos parties récentes, celles que vous cochez",
                    systemImage: "arrow.down.circle", tint: Theme.violet
                ) {
                    onOpenOnlineImport()
                }
                .accessibilityIdentifier("analysisOnlineImport")

                disclosureCard

                if showOtherSources {
                    entryCard(title: "Analyser PGN / FEN", subtitle: "Collez une partie ou une position — le format est reconnu tout seul", systemImage: "doc.on.clipboard", tint: Theme.info) {
                        importError = nil
                        importText = ""
                        showTextSheet = true
                    }
                    // UNE entrée (2.3) au lieu de deux : « Importer un fichier » et « Importer des parties » se
                    // ressemblaient trop, et obligeaient à savoir d'avance ce que contenait le fichier. Le contenu
                    // décide : une partie ou une position s'ouvre en analyse, plusieurs parties (ou plusieurs
                    // fichiers) vont dans la bibliothèque — voir `handleFileImport`.
                    entryCard(title: "Importer un fichier", subtitle: "Une partie, une position ou une base de parties — reconnu tout seul", systemImage: "doc.badge.plus", tint: Theme.teal) {
                        importError = nil
                        showFileImporter = true
                    }
                    entryCard(
                        title: "Éditeur de position", subtitle: "Composer une position sur le plateau",
                        systemImage: "square.and.pencil", tint: Theme.rose
                    ) {
                        onOpenPositionEditor()
                    }
                }
            }
            .padding(20)
            .animation(Theme.gentle, value: showOtherSources)
        }
        .appBackground()
        // L'échantillon de bibliothèque se sème ICI aussi (`-seedLibrarySample`,
        // Debug seulement) : posé uniquement dans la bibliothèque, il ne
        // servait à rien — la carte qui y mène est DÉSACTIVÉE tant qu'aucune
        // partie n'est rangée, donc on ne pouvait pas atteindre l'écran qui
        // sème. Idempotent, donc sans effet au second passage.
        .onAppear { LibrarySampleSeeder.seedIfRequested(in: modelContext) }
        .navigationTitle("Analyser")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(isPresented: $showTextSheet) {
            TextImportSheet(
                title: "Analyser PGN / FEN", text: $importText, errorMessage: importError,
                placeholder: "1. e4 e5 2. Cf3 …\n\nou\n\nrnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
                confirmLabel: "Lancer l'analyse"
            ) {
                validate(text: importText)
            } accessory: {
                Toggle(isOn: $alsoImportToLibrary) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ajouter aussi à la bibliothèque")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Sans effet sur une position FEN — la bibliothèque range des parties.")
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                .tint(Theme.accent)
                .accessibilityIdentifier("alsoImportToLibrary")
            }
            .preferredColorScheme(.dark)
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [
                UTType(filenameExtension: "pgn") ?? .plainText,
                UTType(filenameExtension: "fen") ?? .plainText,
                .plainText,
            ],
            allowsMultipleSelection: true
        ) { result in
            handleFileImport(result)
        }
        .alert("Import terminé", isPresented: Binding(
            get: { libraryImportSummary != nil },
            set: { if !$0 { libraryImportSummary = nil } }
        )) {
            Button("OK", role: .cancel) { libraryImportSummary = nil }
        } message: {
            Text(libraryImportSummary ?? "")
        }
    }

    /// En-tête repliable des sources « à fournir ». Un bouton plutôt qu'un
    /// `DisclosureGroup` : celui-ci impose son propre chevron et ses marges,
    /// et jurerait avec les cartes qui l'entourent.
    /// En-tête de SECTION dépliante, et non carte de destination.
    ///
    /// Les cartes de cet écran mènent quelque part : elles portent une
    /// pastille d'icône et un fond, elles annoncent un départ. « Autres
    /// sources » ne mène nulle part — elle DÉPLIE le reste de la liste. Lui
    /// donner l'allure d'une destination promettait un écran qui n'existe pas.
    ///
    /// D'où la reprise du vocabulaire des en-têtes de section de l'app
    /// (`HomeView.sectionHeader`) : capsule d'accent, titre en petites
    /// capitales, filet de séparation. Le chevron pivote pour dire l'état, et
    /// le compte des options annonce ce qu'on va trouver.
    private var disclosureCard: some View {
        Button {
            showOtherSources.toggle()
        } label: {
            HStack(spacing: 8) {
                Capsule()
                    .fill(Theme.accentGradient)
                    .frame(width: 18, height: 3)
                Text("Autres sources")
                    // Plus grand et plus clair que les en-têtes de section
                    // ordinaires : celui-ci est CLIQUABLE, il doit se
                    // distinguer d'un simple titre décoratif.
                    .font(.callout.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                    .textCase(.uppercase)
                    .tracking(0.5)
                    // Le filet est élastique, pas le titre : sans cela il se
                    // coupait en deux lignes pour laisser de la place au trait.
                    .fixedSize(horizontal: true, vertical: false)
                Text("3")
                    .fixedSize()
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .background(Theme.surface, in: Capsule())
                // Le filet occupe l'espace libre : il relie le titre au
                // chevron et marque la coupure avec ce qui précède.
                Rectangle()
                    .fill(Theme.stroke)
                    .frame(height: 1)
                    .frame(maxWidth: .infinity)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
                    .rotationEffect(.degrees(showOtherSources ? 0 : -90))
            }
            .padding(.top, 6)
            .tapTargetInset(vertical: 10)
        }
        .buttonStyle(.plain)
        .tapTargetOutset(vertical: 10)
        .accessibilityIdentifier("analysisOtherSources")
        .accessibilityLabel(Text("Autres sources"))
        .accessibilityHint(Text(showOtherSources ? "Replier" : "Déplier trois options"))
        .accessibilityAddTraits(.isButton)
    }

    /// C6 : la dernière partie, ses chiffres, et les deux gestes qu'on vient
    /// y faire — l'analyser, ou chercher les mats qu'on a laissés passer.
    private func lastGameCard(_ record: GameRecord, pgn: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconBadge(systemImage: "clock.arrow.circlepath", tint: Theme.info, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Dernière partie")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(record.whiteName ?? "?") – \(record.blackName ?? "?")")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if let result = record.resultRaw {
                    Text(result)
                        .font(.caption.weight(.bold).monospaced())
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.surfaceElevated, in: Capsule())
                }
            }
            let chips = lastGameChips(record)
            if !chips.isEmpty {
                FlowLayout(spacing: 8, lineSpacing: 6) {
                    ForEach(chips, id: \.self) { chip in
                        Text(chip)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Theme.surfaceElevated.opacity(0.7), in: Capsule())
                    }
                }
            }
            HStack(spacing: 10) {
                Button { onSelect(.pgn(pgn)) } label: {
                    Label("Analyser", systemImage: "chart.xyaxis.line")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(Theme.background)
                        .background(Theme.accentGradient, in: Theme.controlShape)
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("lastGameAnalyze")
            }
        }
        .cardStyle()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("lastGameCard")
    }

    /// Les chiffres d'une partie déjà analysée : l'ouverture et la précision
    /// du joueur (contre l'ordinateur) ; sinon la date seule.
    private func lastGameChips(_ record: GameRecord) -> [String] {
        var chips: [String] = []
        if let date = record.playedAt {
            chips.append(date.appFormatted(date: .abbreviated))
        }
        if let name = record.openingName {
            chips.append(EcoOpeningLoader.displayName(forStored: name, AppSettings.shared.appLanguage.resolvedCode))
        }
        if let metrics = record.analysisMetrics, let engineColor = record.engineColorRaw {
            let side = engineColor == Piece.Color.black.rawValue ? metrics.white : metrics.black
            if let accuracy = side.accuracy {
                chips.append(LocalizationController.string("Précision %lld %%", Int(accuracy.rounded())))
            }
        }
        return chips
    }

    /// C6 : une tuile haute, pour les deux entrées que l'on choisit à l'œil.
    private func tileCard(
        title: LocalizedStringKey, subtitle: LocalizedStringKey, systemImage: String, tint: Color,
        isEnabled: Bool = true, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                IconBadge(systemImage: systemImage, tint: tint, size: 52, isEnabled: isEnabled)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.textTertiary)
                    .multilineTextAlignment(.leading)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
            }
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .cardStyle()
            .overlay(tint.opacity(isEnabled ? 0.09 : 0.03).clipShape(Theme.cardShape).allowsHitTesting(false))
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }

    private func entryCard(
        title: LocalizedStringKey, subtitle: LocalizedStringKey, systemImage: String, tint: Color = Theme.accent,
        isEnabled: Bool = true, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                IconBadge(systemImage: systemImage, tint: tint, size: 44, isEnabled: isEnabled)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(isEnabled ? Theme.textPrimary : Theme.textTertiary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if isEnabled {
                    Image(systemName: "chevron.forward")
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .cardStyle()
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }

    /// Reconnaît le format puis lance l'analyse.
    ///
    /// L'ordre n'est pas arbitraire : on essaie la FEN EN PREMIER parce que
    /// son validateur est strict — six champs, un placement de pièces
    /// cohérent — alors qu'un lecteur de PGN est permissif et accepterait une
    /// FEN comme un texte de coups vide. Dans l'autre sens, aucune ambiguïté :
    /// un PGN n'est jamais une FEN valide, et un PGN qui CONTIENT une balise
    /// `[FEN "…"]` échoue au validateur (le texte entier n'est pas une FEN) et
    /// part donc du bon côté.
    private func validate(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            importError = LocalizationController.string("Collez une partie (PGN) ou une position (FEN).")
            return
        }
        if FENValidator.errors(in: trimmed).isEmpty {
            importError = nil
            showTextSheet = false
            onSelect(.fen(trimmed))
            return
        }
        let games = PGNSanitizer.splitIntoGames(trimmed)
        let candidate = PGNSanitizer.sanitize(games.first ?? trimmed)
        if PGNLoader.game(from: candidate) != nil {
            // L'analyse ouvre la PREMIÈRE partie ; le rangement, lui, prend
            // TOUT le texte. Un fichier de neuf parties collé ici s'analyse
            // par la première et se range en entier — c'est ce qu'on attend
            // des deux gestes, et ils ne se contredisent pas.
            if alsoImportToLibrary {
                // En FOND : l'analyse s'ouvre tout de suite, le rangement
                // suit — sur une base de milliers de parties, il gelait
                // l'écran plusieurs secondes (bug18aout §7).
                let container = modelContext.container
                Task {
                    let outcome = await GameLibraryService.importPGNCollection(
                        text: trimmed, container: container
                    )
                    libraryImportSummary = summary(of: outcome)
                }
            }
            importError = nil
            showTextSheet = false
            onSelect(.pgn(candidate))
            return
        }
        // Le message nomme les DEUX formats : l'utilisateur ne sait pas
        // forcément lequel il a collé, et c'est justement le but de cet écran.
        // Si le texte RESSEMBLE à une FEN, on rend l'erreur précise du
        // validateur plutôt qu'un refus générique.
        if looksLikeFEN(trimmed), let detail = FENValidator.errors(in: trimmed).first {
            importError = detail
        } else {
            importError = LocalizationController.string("Ce texte n'a pu être lu ni comme une partie (PGN) ni comme une position (FEN).")
        }
    }

    /// Un texte d'une seule ligne dont le premier champ contient des « / » :
    /// c'est une FEN mal formée, pas un PGN. Sert uniquement à choisir le
    /// message d'erreur.
    private func looksLikeFEN(_ text: String) -> Bool {
        guard !text.contains("\n"), let first = text.split(separator: " ").first else { return false }
        return first.contains("/")
    }

    /// Le fichier choisi décide de sa destination : UN fichier d'une seule partie (ou d'une position FEN)
    /// s'ouvre en analyse ; plusieurs fichiers, ou un fichier de plusieurs parties, sont une BASE — elle part
    /// dans la bibliothèque, et un compte rendu dit ce qui a été rangé.
    private func handleFileImport(_ result: Result<[URL], Error>) {
        // L'échec était avalé en silence : l'écran ne bougeait pas et rien
        // n'expliquait pourquoi.
        if case let .failure(error) = result {
            importError = LocalizationController.string("Import impossible : %@", error.localizedDescription)
            return
        }
        guard case let .success(urls) = result, let url = urls.first else { return }
        if urls.count == 1 {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else {
                importError = "Impossible de lire ce fichier."
                return
            }
            if Self.gameCount(inPGN: text) <= 1 {
                // Même détection que la saisie : un fichier contenant une FEN
                // s'analyse aussi bien qu'un .pgn.
                validate(text: text)
                return
            }
        }
        handleLibraryImport(result)
    }

    /// Combien de parties dans ce texte PGN : une par balise `[Event …]` en début de ligne (à défaut, par
    /// balise `[White …]`). Un PGN sans en-tête — une simple suite de coups — et une FEN comptent pour une.
    static func gameCount(inPGN text: String) -> Int {
        func count(_ tag: String) -> Int {
            text.split(whereSeparator: \.isNewline)
                .filter { $0.drop(while: { $0 == " " || $0 == "\t" }).hasPrefix("[\(tag) ") }.count
        }
        return max(1, count("Event") > 0 ? count("Event") : count("White"))
    }

    /// Importe UNE OU PLUSIEURS bases .pgn d'un coup dans la bibliothèque
    /// (toutes les parties de chaque fichier), puis annonce le total. À la
    /// différence de « Importer un fichier » (qui ouvre la première partie
    /// pour l'analyser), ceci range tout sans rien ouvrir.
    /// Compte rendu commun aux deux chemins d'import.
    private func summary(of outcome: GameLibraryService.ImportOutcome) -> String {
        var lines = ["\(outcome.imported) partie(s) ajoutée(s) à la bibliothèque."]
        if outcome.duplicates > 0 {
            lines.append("\(outcome.duplicates) déjà présente(s), non réimportée(s).")
        }
        if outcome.skipped > 0 { lines.append("\(outcome.skipped) bloc(s) PGN illisible(s).") }
        return lines.joined(separator: "\n")
    }

    private func handleLibraryImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, !urls.isEmpty else { return }
        var texts: [String] = []
        var unreadable = 0
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else {
                unreadable += 1
                continue
            }
            texts.append(text)
        }

        // PARSING en fond (bug18aout §7) : lecture des fichiers faite
        // ci-dessus, sous portée sécurité ; le reste ne gèle plus l'écran.
        let container = modelContext.container
        let failedFiles = unreadable
        Task {
            var imported = 0, skipped = 0, duplicates = 0
            for text in texts {
                let outcome = await GameLibraryService.importPGNCollection(
                    text: text, container: container
                )
                imported += outcome.imported
                skipped += outcome.skipped
                duplicates += outcome.duplicates
            }
            var lines = ["\(imported) partie(s) importée(s) dans la bibliothèque."]
            if duplicates > 0 {
                lines.append("\(duplicates) partie(s) déjà présente(s), non réimportée(s).")
            }
            if skipped > 0 { lines.append("\(skipped) bloc(s) PGN illisible(s) ignoré(s).") }
            if failedFiles > 0 { lines.append("\(failedFiles) fichier(s) illisible(s).") }
            libraryImportSummary = lines.joined(separator: "\n")
        }
    }
}
