import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Liste des parties enregistrées (mode Jouer et Deux joueurs), avec
/// recherche (noms des joueurs) et filtres par mode et par résultat. Les
/// parties sont peu nombreuses (centaines au plus) : on charge tout via
/// `@Query` et on filtre en mémoire, ce qui garde recherche et filtres
/// instantanés sans requête dynamique.
struct AnalysisLibraryView: View {
    let onSelect: (AnalysisSource) -> Void
    /// « Deviner les coups » (28/11/2026) : la partie ouverte dans « Devinez le coup ». `nil` = pas d'action.
    var onGuess: ((String) -> Void)? = nil

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \GameRecord.playedAt, order: .reverse) private var records: [GameRecord]

    @State private var searchText = ""
    @State private var modeFilter: GameRecordMode?
    @State private var resultFilter: ResultFilter = .all
    @State private var tagFilter: String?
    /// Lichess ou Chess.com : filtre par la source d'import (02/12/2026), posée en étiquette à l'import.
    @State private var sourceFilter: GameSource?
    @State private var editingRecord: GameRecord?
    /// Partie dont la suppression attend confirmation. Une bibliothèque est
    /// un travail accumulé : on ne l'ampute jamais sur un geste isolé.
    @State private var pendingDeletion: GameRecord?

    /// Mode SÉLECTION : taper une ligne ne l'ouvre plus, elle la coche. Deux
    /// modes plutôt qu'une case permanente sur chaque ligne — la bibliothèque
    /// sert à ouvrir une partie dix fois pour une fois qu'on en supprime.
    @State private var isSelecting = false
    @State private var selection: Set<PersistentIdentifier> = []
    @State private var confirmBatchDeletion = false

    /// Import de parties DEPUIS la bibliothèque : c'est là qu'on pense à
    /// ajouter des parties, pas dans l'écran d'entrée de l'Analyse.
    @State private var showImporter = false
    @State private var importSummary: String?
    /// Import de fond en cours : (fait, total) pour l'indicateur. `nil` au
    /// repos. Les fichiers sont LUS avant le détachement (portée sécurité).
    @State private var importProgress: (done: Int, total: Int)?

    /// Résultat du point de vue de l'utilisateur. N'a de sens que face à
    /// l'ordinateur (le côté « Vous » est identifiable) ; en deux joueurs,
    /// seules les nulles sont classables, les parties décisives restent
    /// neutres (elles n'apparaissent que sous « Toutes »).
    private enum ResultFilter: Hashable {
        case all, wins, draws, losses
    }

    /// Toutes les étiquettes utilisées dans la bibliothèque, dédoublonnées
    /// (insensible à la casse) et triées — pour la barre de filtre par tag.
    private var allTags: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for record in records {
            // Les étiquettes de SOURCE (Lichess, Chess.com) ont leur propre rangée et leur badge : pas de doublon ici.
            for tag in GameSource.split(record.tags).others where seen.insert(tag.lowercased()).inserted {
                result.append(tag)
            }
        }
        return result.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private func hasGames(from source: GameSource) -> Bool {
        records.contains { $0.tags.contains { $0.lowercased() == source.tag.lowercased() } }
    }

    private var filteredRecords: [GameRecord] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        return records.filter { record in
            if let modeFilter, record.mode != modeFilter { return false }
            if resultFilter != .all, userResult(record) != resultFilter { return false }
            if let tagFilter, !record.tags.contains(where: { $0.lowercased() == tagFilter.lowercased() }) {
                return false
            }
            if let sourceFilter, !record.tags.contains(where: { $0.lowercased() == sourceFilter.tag.lowercased() }) {
                return false
            }
            if query.isEmpty { return true }
            // Les noms AFFICHÉS entrent aussi dans la botte de foin : on
            // cherche ce qu'on lit à l'écran (« You », ou le nom qu'on s'est
            // donné), pas la sentinelle française stockée en base.
            let haystack = ([
                record.whiteName, record.blackName, record.resultRaw,
                PlayerName.display(record.whiteName), PlayerName.display(record.blackName),
            ].compactMap { $0 }
                + record.tags)
                .map { $0.lowercased() }
                .joined(separator: " ")
            return haystack.contains(query)
        }
    }

    var body: some View {
        Group {
            if records.isEmpty {
                ContentUnavailableView {
                    Label("Aucune partie enregistrée", systemImage: "books.vertical")
                } description: {
                    Text("Les parties terminées (mode Jouer et Deux joueurs) apparaîtront ici.")
                } actions: {
                    // Une bibliothèque vide est justement le moment où l'on
                    // veut importer : ne pas obliger à trouver l'icône.
                    Button("Importer un fichier PGN") { showImporter = true }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        filterBar

                        if filteredRecords.isEmpty {
                            ContentUnavailableView(
                                "Aucun résultat",
                                systemImage: "line.3.horizontal.decrease.circle",
                                description: Text("Aucune partie ne correspond à la recherche ou aux filtres.")
                            )
                            .padding(.top, 40)
                        } else {
                            ForEach(filteredRecords) { record in
                                Button {
                                    if isSelecting {
                                        toggle(record)
                                    } else {
                                        // Les parties d'avant le 28/09 n'ont
                                        // pas de balises : on les complète
                                        // avec ce que l'enregistrement sait.
                                        guard let pgn = GameLibraryService.analysablePGN(of: record)
                                        else { return }
                                        onSelect(.pgn(pgn))
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        if isSelecting {
                                            Image(systemName: selection.contains(record.persistentModelID)
                                                  ? "checkmark.circle.fill" : "circle")
                                                .font(.title3)
                                                .foregroundStyle(selection.contains(record.persistentModelID)
                                                                 ? Theme.accent : Theme.textTertiary)
                                                .accessibilityHidden(true)
                                        }
                                        recordRow(record)
                                    }
                                }
                                .buttonStyle(.pressable)
                                .accessibilityAddTraits(
                                    isSelecting && selection.contains(record.persistentModelID)
                                        ? .isSelected : []
                                )
                                .contextMenu {
                                    if let onGuess, let pgn = GameLibraryService.analysablePGN(of: record) {
                                        Button {
                                            onGuess(pgn)
                                        } label: {
                                            Label("Deviner les coups", image: AppSymbol.masterstroke)
                                        }
                                    }
                                    Button {
                                        editingRecord = record
                                    } label: {
                                        Label("Modifier les étiquettes", systemImage: "tag")
                                    }
                                    Button(role: .destructive) {
                                        pendingDeletion = record
                                    } label: {
                                        Label("Supprimer la partie", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                    .padding(20)
                }
                .searchable(text: $searchText, prompt: "Rechercher un joueur ou une étiquette")
            }
        }
        .appBackground()
        .overlay(alignment: .bottom) {
            if let progress = importProgress {
                HStack(spacing: 10) {
                    ProgressView().tint(Theme.accent)
                    Text(progress.total > 0
                         ? "Import : \(progress.done)/\(progress.total) parties…"
                         : "Import en cours…")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .monospacedDigit()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Theme.surfaceElevated, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityIdentifier("libraryImportProgress")
            }
        }
        .animation(Theme.gentle, value: importProgress != nil)
        .navigationTitle("Bibliothèque")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                // Icônes et non libellés : deux boutons texte en haut à droite
                // ne tiennent pas sur un iPhone étroit, et « Sélectionner »
                // tronqué ne dit plus rien.
                Button {
                    showImporter = true
                } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .tint(Theme.accent)
                .accessibilityLabel("Importer des parties")
                .accessibilityIdentifier("importGames")

                if !records.isEmpty {
                    Button {
                        isSelecting.toggle()
                        selection.removeAll()
                    } label: {
                        // L'icône CHANGE avec l'état : une coche pleine dit
                        // « terminer », la liste à cocher dit « choisir ».
                        Image(systemName: isSelecting
                              ? "checkmark.circle.fill" : "checklist")
                    }
                    .tint(Theme.accent)
                    .accessibilityLabel(isSelecting ? "Terminer la sélection" : "Sélectionner des parties")
                    .accessibilityIdentifier("toggleSelection")
                }
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [
                UTType(filenameExtension: "pgn") ?? .plainText, .plainText,
            ],
            allowsMultipleSelection: true
        ) { result in
            handleImport(result)
        }
        .alert(
            "Import terminé",
            isPresented: Binding(
                get: { importSummary != nil },
                set: { if !$0 { importSummary = nil } }
            )
        ) {
            Button("OK", role: .cancel) { importSummary = nil }
        } message: {
            Text(importSummary ?? "")
        }
        .safeAreaInset(edge: .bottom) {
            if isSelecting { selectionBar }
        }
        .confirmationDialog(
            selection.count == 1
                ? "Supprimer cette partie ?"
                : "Supprimer \(selection.count) parties ?",
            isPresented: $confirmBatchDeletion,
            titleVisibility: .visible
        ) {
            Button("Supprimer", role: .destructive) { deleteSelection() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Cette action est définitive.")
        }
        // Les parties enregistrées AVANT l'ajout de `moveCount` n'en ont pas :
        // on le reconstruit depuis leur PGN, une seule fois, pour que la
        // bibliothèque existante ne reste pas muette sur sa longueur.
        .task {
            GameRecord.backfillMoveCounts(in: modelContext)
            GameRecord.backfillAnalysisKeys(in: modelContext)
            GameSource.backfill(in: modelContext)
            LibrarySampleSeeder.seedIfRequested(in: modelContext)
        }
        .confirmationDialog(
            "Supprimer cette partie ?",
            isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Supprimer", role: .destructive) {
                if let pendingDeletion {
                    GameLibraryService.delete(pendingDeletion, in: modelContext)
                }
                pendingDeletion = nil
            }
            Button("Annuler", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("La partie sera retirée de la bibliothèque. Cette action est définitive.")
        }
        .sheet(item: $editingRecord) { record in
            GameTagsEditorSheet(initialTags: GameSource.split(record.tags).others, suggestions: allTags) { newTags in
                // La source n'est pas une étiquette qu'on édite : elle reste posée, l'éditeur ne la montre pas.
                record.tags = (GameSource.split(record.tags).source.map { [$0.tag] } ?? []) + newTags
                PersistenceLog.save(modelContext)
                // Un tag qui vient de disparaître ne doit pas laisser un
                // filtre actif fantôme.
                if let tagFilter, !allTags.contains(where: { $0.lowercased() == tagFilter.lowercased() }) {
                    self.tagFilter = nil
                }
            }
        }
    }

    // MARK: Filtres

    @ViewBuilder
    private var filterBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(label: "Tous les modes", tint: Theme.accent, isSelected: modeFilter == nil) {
                        modeFilter = nil
                    }
                    FilterChip(label: "Ordinateur", icon: "cpu", tint: Theme.accent, isSelected: modeFilter == .vsEngine) {
                        modeFilter = (modeFilter == .vsEngine) ? nil : .vsEngine
                    }
                    FilterChip(label: "Deux joueurs", icon: "person.2.fill", tint: Theme.accent, isSelected: modeFilter == .twoHuman) {
                        modeFilter = (modeFilter == .twoHuman) ? nil : .twoHuman
                    }
                    if records.contains(where: { $0.mode == .imported }) {
                        FilterChip(label: "Importées", icon: "square.and.arrow.down", tint: Theme.accent, isSelected: modeFilter == .imported) {
                            modeFilter = (modeFilter == .imported) ? nil : .imported
                        }
                    }
                }
            }
            // Une rangée à part pour la SOURCE d'import (02/12/2026) : une puce par site d'où l'on a importé.
            if GameSource.allCases.contains(where: hasGames(from:)) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(GameSource.allCases.filter(hasGames(from:))) { source in
                            FilterChip(label: LocalizedStringKey(source.tag), tint: Theme.warning, isSelected: sourceFilter == source) {
                                sourceFilter = (sourceFilter == source) ? nil : source
                            }
                            .accessibilityIdentifier("librarySource-\(source.rawValue)")
                        }
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(label: "Tous résultats", tint: Theme.info, isSelected: resultFilter == .all) {
                        resultFilter = .all
                    }
                    FilterChip(label: "Gagnées", icon: "trophy.fill", tint: Theme.info, isSelected: resultFilter == .wins) {
                        resultFilter = (resultFilter == .wins) ? .all : .wins
                    }
                    FilterChip(label: "Nulles", icon: "equal", tint: Theme.info, isSelected: resultFilter == .draws) {
                        resultFilter = (resultFilter == .draws) ? .all : .draws
                    }
                    FilterChip(label: "Perdues", icon: "flag.slash", tint: Theme.info, isSelected: resultFilter == .losses) {
                        resultFilter = (resultFilter == .losses) ? .all : .losses
                    }
                }
            }
            if !allTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(label: "Toutes étiquettes", icon: "tag", tint: Theme.violet, isSelected: tagFilter == nil) {
                            tagFilter = nil
                        }
                        ForEach(allTags, id: \.self) { tag in
                            FilterChip(label: LocalizedStringKey(tag), tint: Theme.violet, isSelected: tagFilter?.lowercased() == tag.lowercased()) {
                                tagFilter = (tagFilter?.lowercased() == tag.lowercased()) ? nil : tag
                            }
                        }
                    }
                }
            }
        }
        .padding(.bottom, 4)
    }

    /// Classe une partie du point de vue de l'utilisateur. « Vous » est stocké
    /// littéralement par ``GameLibraryService`` (indépendant de la langue),
    /// donc identifiable. Deux joueurs : nulle si nulle, sinon neutre.
    /// Barre d'action du mode sélection : ancrée en bas, toujours visible,
    /// pour ne pas obliger à remonter après avoir coché en fin de liste.
    private var selectionBar: some View {
        HStack(spacing: 12) {
            Button(allFilteredSelected ? "Tout décocher" : "Tout sélectionner") {
                if allFilteredSelected {
                    selection.subtract(filteredRecords.map(\.persistentModelID))
                } else {
                    selection.formUnion(filteredRecords.map(\.persistentModelID))
                }
            }
            .font(.subheadline)
            .tint(Theme.accent)

            Spacer()

            Button(role: .destructive) {
                confirmBatchDeletion = true
            } label: {
                Label(
                    selection.isEmpty ? "Supprimer" : "Supprimer (\(selection.count))",
                    systemImage: "trash"
                )
                .font(.subheadline.weight(.semibold))
            }
            .disabled(selection.isEmpty)
            .opacity(selection.isEmpty ? 0.4 : 1)
            .accessibilityIdentifier("deleteSelection")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    /// « Tout sélectionner » porte sur ce qui est AFFICHÉ, pas sur toute la
    /// bibliothèque : cocher en aveugle des parties masquées par un filtre
    /// serait le meilleur moyen d'en supprimer sans le vouloir.
    private var allFilteredSelected: Bool {
        !filteredRecords.isEmpty
            && filteredRecords.allSatisfy { selection.contains($0.persistentModelID) }
    }

    /// Importe une ou plusieurs bases `.pgn`. Le compte rendu distingue les
    /// trois issues — rangées, déjà présentes, illisibles — parce qu'un
    /// « 0 importée » sans explication laisse croire à une panne alors que le
    /// fichier était peut-être déjà entièrement en bibliothèque.
    private func handleImport(_ result: Result<[URL], Error>) {
        if case let .failure(error) = result {
            importSummary = "Import impossible : \(error.localizedDescription)"
            return
        }
        guard case let .success(urls) = result, !urls.isEmpty else { return }

        // LECTURE sur place (la portée sécurité des URLs ne survit pas au
        // détachement), PARSING en tâche de fond : c'est lui qui gelait
        // l'interface plusieurs secondes sur une base de milliers de parties
        // (bug18aout §7, arbitré le 18/08).
        var texts: [String] = []
        var unreadable = 0
        for url in urls {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url),
                  let text = String(data: data, encoding: .utf8)
            else {
                unreadable += 1
                continue
            }
            texts.append(text)
        }

        let container = modelContext.container
        let failedFiles = unreadable
        importProgress = (0, 0)
        Task {
            var imported = 0, duplicates = 0, skipped = 0
            for text in texts {
                let outcome = await GameLibraryService.importPGNCollection(
                    text: text, container: container,
                    onProgress: { done, total in
                        Task { @MainActor in importProgress = (done, total) }
                    }
                )
                imported += outcome.imported
                duplicates += outcome.duplicates
                skipped += outcome.skipped
            }
            importProgress = nil

            var lines = ["\(imported) partie(s) ajoutée(s)."]
            if duplicates > 0 { lines.append("\(duplicates) déjà présente(s), non réimportée(s).") }
            if skipped > 0 { lines.append("\(skipped) bloc(s) PGN illisible(s).") }
            if failedFiles > 0 { lines.append("\(failedFiles) fichier(s) illisible(s).") }
            importSummary = lines.joined(separator: "\n")
        }
    }

    private func toggle(_ record: GameRecord) {
        let id = record.persistentModelID
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    private func deleteSelection() {
        let targets = records.filter { selection.contains($0.persistentModelID) }
        GameLibraryService.delete(targets, in: modelContext)
        selection.removeAll()
        isSelecting = false
    }

    private func userResult(_ record: GameRecord) -> ResultFilter {
        guard let result = record.resultRaw else { return .all }
        if result == "1/2-1/2" { return .draws }
        guard record.mode == .vsEngine else { return .all }
        let userIsWhite = record.whiteName == "Vous"
        let whiteWon = result == "1-0"
        return (whiteWon == userIsWhite) ? .wins : .losses
    }

    // MARK: Ligne

    // La pastille de résultat vit désormais dans ``GameResultPill`` : le même
    // composant sert ici et sur l'accueil, qui montrait les mêmes parties
    // avec une pastille émeraude uniforme.

    private func recordRow(_ record: GameRecord) -> some View {
        let split = GameSource.split(record.tags)
        return HStack(spacing: 14) {
            // Une partie importée de Lichess ou Chess.com porte la marque de son site (celle de l'écran d'import) ;
            // les autres gardent le drapeau.
            if let source = split.source {
                let tint = source == .lichess ? Theme.info : Theme.accent
                Text(source == .lichess ? "♞" : "♟\u{FE0E}")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.background)
                    .frame(width: 42, height: 42)
                    .background(Theme.tintGradient(tint), in: RoundedRectangle(cornerRadius: 12.6, style: .continuous))
                    .accessibilityLabel(Text(verbatim: source.tag))
            } else {
                IconBadge(systemImage: "flag.checkered", tint: Theme.teal, size: 42)
            }

            VStack(alignment: .leading, spacing: 4) {
                // Traduits à l'AFFICHAGE : la base stocke « Vous » en clair
                // (c'est aussi la sentinelle qui dit de quel côté on jouait),
                // et cette ligne l'affichait tel quel en anglais.
                Text(verbatim: "\(PlayerName.display(record.whiteName, fallback: PlayerName.white)) – \(PlayerName.display(record.blackName, fallback: PlayerName.black))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                HStack(spacing: 8) {
                    GameResultPill(raw: record.resultRaw)
                    if let date = record.playedAt {
                        // Date ET heure : deux parties du même jour ne se
                        // distinguaient pas l'une de l'autre. `.formatted`
                        // localise l'ordre et le format (24 h / AM-PM).
                        Text(date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    if let moveCount = record.moveCount {
                        Text("\(moveCount) coups")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                if !split.others.isEmpty {
                    WrapLayout(spacing: 6, lineSpacing: 6) {
                        ForEach(split.others, id: \.self) { tag in
                            Text(tag)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(Theme.violet)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Theme.violet.opacity(0.14), in: Capsule())
                        }
                    }
                    .padding(.top, 2)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(Theme.textTertiary)
        }
        .cardStyle()
    }
}
