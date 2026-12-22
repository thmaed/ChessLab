import SwiftData
import SwiftUI

/// « Tous mes puzzles » (18/12/2026, demande de Mohammed) : les puzzles tirés de vos parties, un par un. On les trie,
/// on marque d'une étoile ceux qu'on veut travailler (« Répéter les marqués », Woodpecker « Marqués seulement »), on
/// supprime ceux dont on ne veut plus — même geste que la bibliothèque de parties (« Sélectionner », puis
/// « Supprimer »). Toucher une ligne REJOUE ce puzzle, seul et sans toucher à la répétition espacée (22/12/2026). L'étoile et la suppression suivent par iCloud (``OwnPuzzleSync``). Pendant Android :
/// `OwnPuzzlesScreen.kt`.
struct OwnPuzzlesView: View {
    /// Rejouer UN puzzle : l'appelant ouvre l'écran de résolution sur ce filtre.
    var onOpenPuzzle: (PuzzleSessionFilter) -> Void = { _ in }

    @Environment(\.modelContext) private var modelContext

    @State private var puzzles: [UUID: Puzzle] = [:]
    @State private var entries: [OwnPuzzleEntry] = []
    @State private var players: [UUID: String] = [:]
    @State private var loaded = false
    @AppStorage("ownPuzzles.sort") private var sortRaw = OwnPuzzleSort.recent.rawValue
    @State private var starredOnly = false
    @State private var isSelecting = false
    @State private var selection: Set<UUID> = []
    @State private var confirmsDeletion = false
    @State private var pendingDeletion: UUID?

    private var sort: OwnPuzzleSort { OwnPuzzleSort(rawValue: sortRaw) ?? .recent }
    private var shown: [OwnPuzzleEntry] { OwnPuzzleOrdering.ordered(entries, by: sort, starredOnly: starredOnly) }
    private var starredCount: Int { entries.filter(\.starred).count }

    var body: some View {
        ScrollView {
            if entries.isEmpty, loaded {
                EmptyStateView(
                    "Aucun puzzle pour l'instant",
                    systemImage: "puzzlepiece",
                    description: Text("Analysez une partie : vos erreurs deviendront des puzzles, rangés ici.")
                )
                .padding(.top, 60)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    controls
                    if shown.isEmpty {
                        Text("Aucun puzzle marqué. Touchez l'étoile d'un puzzle pour le garder à travailler.")
                            .font(.callout)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.top, 20)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                    }
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { entry in
                            if let puzzle = puzzles[entry.id], !puzzle.isDeleted { row(puzzle, entry: entry) }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: Theme.readableWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .appBackground()
        .navigationTitle("Tous mes puzzles")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if !entries.isEmpty {
                    Button {
                        isSelecting.toggle()
                        selection.removeAll()
                    } label: {
                        Image(systemName: isSelecting ? "checkmark.circle.fill" : "checklist")
                    }
                    .tint(Theme.accent)
                    .accessibilityLabel(isSelecting ? "Terminer la sélection" : "Sélectionner des puzzles")
                    .accessibilityIdentifier("ownPuzzlesSelect")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if isSelecting { selectionBar }
        }
        .confirmationDialog(
            selection.count == 1 ? "Supprimer ce puzzle ?" : "Supprimer \(selection.count) puzzles ?",
            isPresented: $confirmsDeletion,
            titleVisibility: .visible
        ) {
            Button("Supprimer", role: .destructive) { delete(Array(selection)) }
                .accessibilityIdentifier("ownPuzzlesDeleteConfirm")
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le puzzle et sa progression disparaissent. Cette action est définitive.")
        }
        .confirmationDialog(
            "Supprimer ce puzzle ?",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible
        ) {
            Button("Supprimer", role: .destructive) {
                if let pendingDeletion { delete([pendingDeletion]) }
                pendingDeletion = nil
            }
            Button("Annuler", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("Le puzzle et sa progression disparaissent. Cette action est définitive.")
        }
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: CloudImportResponder.didApply)) { _ in load() }
    }

    // MARK: Tri et filtre

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Trier", selection: $sortRaw) {
                ForEach(OwnPuzzleSort.allCases) { Text(LocalizedStringKey($0.label)).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("ownPuzzlesSort")
            HStack {
                FilterChip(
                    label: "Marqués seulement", icon: "star.fill", tint: Theme.warning, isSelected: starredOnly
                ) { starredOnly.toggle() }
                .accessibilityIdentifier("ownPuzzlesStarredOnly")
                Spacer()
                Text("\(starredCount) ★ · \(entries.count)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.textTertiary)
                    .accessibilityHidden(true)
            }
        }
    }

    // MARK: Une ligne

    private func row(_ puzzle: Puzzle, entry: OwnPuzzleEntry) -> some View {
        let fen = puzzle.fen ?? ""
        let blackToMove = fen.split(separator: " ").dropFirst().first == "b"
        let state = OwnPuzzleState.of(repetitions: puzzle.repetitions ?? 0, dueDate: puzzle.dueDate)
        let selected = selection.contains(entry.id)
        return HStack(spacing: 12) {
            if isSelecting {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Theme.accent : Theme.textTertiary)
                    .accessibilityHidden(true)
            }
            MiniBoardView(fen: fen, flipped: blackToMove)
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: puzzle.theme.icon).font(.caption).foregroundStyle(Theme.violet)
                    Text(LocalizedStringKey(puzzle.theme.label))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("·").foregroundStyle(Theme.textTertiary)
                    Text(LocalizedStringKey(puzzle.phase.label))
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                .lineLimit(1)
                if let played = puzzle.playedMoveSAN, !played.isEmpty {
                    Text("Joué : \(SANFormatter.display(played))")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                if let names = players[entry.id] {
                    Text(names)
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
                HStack(spacing: 8) {
                    Text(LocalizedStringKey(state.label))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(stateTint(state))
                        .padding(.horizontal, 7).padding(.vertical, 2)
                        .background(stateTint(state).opacity(0.15), in: Capsule())
                    if entry.failures > 0 {
                        Label("\(entry.failures)", systemImage: "xmark")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.textTertiary)
                            .accessibilityLabel(Text("Ratés : \(entry.failures)"))
                    }
                    Text(entry.createdAt, format: .dateTime.day().month(.abbreviated).year())
                        .font(.caption2)
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            Spacer(minLength: 4)
            if !isSelecting {
                Button { toggleStar(entry.id) } label: {
                    Image(systemName: entry.starred ? "star.fill" : "star")
                        .font(.title3)
                        .foregroundStyle(entry.starred ? Theme.warning : Theme.textTertiary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(entry.starred ? "Retirer l'étoile" : "Marquer d'une étoile")
                .accessibilityIdentifier("ownPuzzleStar-\(fen)")
            }
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(selected ? Theme.accent : Theme.stroke, lineWidth: selected ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture {
            if isSelecting {
                if selected { selection.remove(entry.id) } else { selection.insert(entry.id) }
            } else {
                replay(fen)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isSelecting && selected ? .isSelected : [])
        .accessibilityAction(named: Text("Rejouer ce puzzle")) { replay(fen) }
        .contextMenu {
            Button { replay(fen) } label: {
                Label("Rejouer ce puzzle", systemImage: "play.fill")
            }
            Button { toggleStar(entry.id) } label: {
                Label(entry.starred ? "Retirer l'étoile" : "Marquer d'une étoile", systemImage: entry.starred ? "star.slash" : "star")
            }
            Button(role: .destructive) { pendingDeletion = entry.id } label: {
                Label("Supprimer le puzzle", systemImage: "trash")
            }
        }
        .accessibilityIdentifier("ownPuzzle-\(fen)")
    }

    private func stateTint(_ state: OwnPuzzleState) -> Color {
        switch state {
        case .acquired: Theme.accent
        case .due: Theme.warning
        case .waiting: Theme.violet
        }
    }

    // MARK: Sélection

    private var selectionBar: some View {
        let ids = shown.map(\.id)
        let allSelected = !ids.isEmpty && ids.allSatisfy(selection.contains)
        return HStack(spacing: 12) {
            Button(allSelected ? "Tout décocher" : "Tout sélectionner") {
                if allSelected { selection.subtract(ids) } else { selection.formUnion(ids) }
            }
            .font(.subheadline)
            .tint(Theme.accent)
            Spacer()
            Button(role: .destructive) {
                confirmsDeletion = true
            } label: {
                Label(selection.isEmpty ? "Supprimer" : "Supprimer (\(selection.count))", systemImage: "trash")
                    .font(.subheadline.weight(.semibold))
            }
            .disabled(selection.isEmpty)
            .opacity(selection.isEmpty ? 0.4 : 1)
            .accessibilityIdentifier("ownPuzzlesDelete")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: Données

    private func load() {
        Self.seedIfRequested(in: modelContext)
        OwnPuzzleSync.sync(in: modelContext)
        let own = PuzzleSource.ownGames.rawValue
        let all = (try? modelContext.fetch(FetchDescriptor<Puzzle>(predicate: #Predicate { ($0.sourceRaw ?? "") == own }))) ?? []
        puzzles = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        entries = all.map(Self.entry(of:))
        players = Dictionary(uniqueKeysWithValues: all.compactMap { puzzle in
            Self.players(of: puzzle.sourceGamePGN).map { (puzzle.id, $0) }
        })
        loaded = true
    }

    static func entry(of puzzle: Puzzle) -> OwnPuzzleEntry {
        OwnPuzzleEntry(
            id: puzzle.id, themeRaw: puzzle.themeRaw ?? PuzzleTheme.tactic.rawValue,
            createdAt: puzzle.createdAt ?? .distantPast, failures: puzzle.failureCount ?? 0,
            starred: puzzle.isStarred ?? false
        )
    }

    /// « Blancs – Noirs » de la partie d'origine, si son PGN les nomme.
    static func players(of pgn: String?) -> String? {
        guard let pgn else { return nil }
        let headers = MasterGameLibrary.headers(of: pgn)
        func name(_ key: String) -> String? {
            guard let value = headers[key]?.trimmingCharacters(in: .whitespaces), !value.isEmpty, value != "?" else { return nil }
            return value
        }
        guard let white = name("White"), let black = name("Black") else { return nil }
        return "\(white) – \(black)"
    }

    /// Les deux puzzles des tests d'interface (`-seedOwnPuzzles`), remis à neuf à chaque lancement : présents, sans
    /// étoile. Même convention que ``UserOpeningSeeder``. **Compilé sous `#if DEBUG` uniquement.**
    static let seededFENs = ["7k/6pp/8/8/8/8/8/RR4K1 w - - 0 91", "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 92"]

    static func seedIfRequested(in context: ModelContext) {
        #if DEBUG
        guard CommandLine.arguments.contains("-seedOwnPuzzles") else { return }
        let own = PuzzleSource.ownGames.rawValue
        for (index, fen) in seededFENs.enumerated() {
            let target: String? = fen
            let existing = (try? context.fetch(FetchDescriptor<Puzzle>(predicate: #Predicate { $0.fen == target && ($0.sourceRaw ?? "") == own }))) ?? []
            if let puzzle = existing.first {
                puzzle.isStarred = false
                OwnPuzzleSync.record(puzzle, in: context)
                continue
            }
            let puzzle = Puzzle()
            puzzle.fen = fen
            puzzle.playedMoveSAN = "Ra2"
            puzzle.solutionLANs = ["a1a8"]
            puzzle.themeRaw = PuzzleTheme.checkmate.rawValue
            puzzle.phaseRaw = GamePhase.endgame.rawValue
            puzzle.sourceRaw = own
            puzzle.sourceGamePGN = "[White \"Mohammed\"]\n[Black \"Maia\"]\n\n1. e4 *"
            puzzle.createdAt = Date().addingTimeInterval(Double(index))
            context.insert(puzzle)
            OwnPuzzleSync.record(puzzle, in: context)
        }
        PersistenceLog.save(context)
        #endif
    }

    /// Le puzzle seul, en répétition libre : ni échéance, ni maîtrise, ni compteurs ne bougent (comme « Répéter »).
    private func replay(_ fen: String) {
        guard !fen.isEmpty else { return }
        onOpenPuzzle(PuzzleSessionFilter(source: .ownGames, drill: true, onlyFEN: fen))
    }

    private func toggleStar(_ id: UUID) {
        guard let puzzle = puzzles[id] else { return }
        puzzle.isStarred = !(puzzle.isStarred ?? false)
        OwnPuzzleSync.record(puzzle, in: modelContext)
        PersistenceLog.save(modelContext)
        if let index = entries.firstIndex(where: { $0.id == id }) { entries[index].starred = puzzle.isStarred ?? false }
    }

    private func delete(_ ids: [UUID]) {
        for id in ids {
            guard let puzzle = puzzles[id] else { continue }
            if let fen = puzzle.fen { OwnPuzzleSync.remove(fen: fen, in: modelContext) }
            modelContext.delete(puzzle)
        }
        PersistenceLog.save(modelContext)
        let gone = Set(ids)
        entries.removeAll { gone.contains($0.id) }
        for id in ids { puzzles[id] = nil; players[id] = nil }
        selection.subtract(gone)
        if entries.isEmpty { isSelecting = false }
    }
}
