import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// L'entrée de la bibliothèque (02/12/2026) : des DOSSIERS plutôt qu'une liste — un par site d'où l'on a importé (Chess.com,
/// Lichess), l'ordinateur, deux joueurs, les fichiers. Un site s'ouvre sur ses COMPTES (le pseudo avec lequel on a joué),
/// un compte sur ses parties rangées par mois ou par adversaire. Pendant Android : `LibraryHomeScreen.kt`.
struct LibraryHomeView: View {
    let onOpenFolder: (LibraryScope) -> Void
    let onOpenOnlineImport: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \GameRecord.playedAt, order: .reverse) private var records: [GameRecord]
    @State private var showImporter = false
    @State private var importSummary: String?
    @State private var importProgress: (done: Int, total: Int)?

    private var entries: [LibraryEntry] { records.map(LibraryEntry.init) }

    var body: some View {
        Group {
            if records.isEmpty {
                ContentUnavailableView {
                    Label("Aucune partie enregistrée", systemImage: "books.vertical")
                } description: {
                    Text("Les parties terminées (mode Jouer et Deux joueurs) apparaîtront ici.")
                } actions: {
                    Button("Lichess ou Chess.com", action: onOpenOnlineImport).buttonStyle(.borderedProminent).tint(Theme.accent)
                    Button("Fichier PGN") { showImporter = true }
                }
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        allGamesCard
                        // Autant de colonnes que la place le permet : deux sur un iPhone, trois ou quatre sur iPad ou écran déplié.
                        let columns = [GridItem(.adaptive(minimum: 150, maximum: 260), spacing: 12)]
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Array(LibraryFolders.roots(entries).enumerated()), id: \.element.id) { index, folder in
                                FolderCard(folder: folder) { onOpenFolder(folder.scope) }
                                    .staggeredIn(index: index)
                            }
                        }
                    }
                    .padding(20)
                    .frame(maxWidth: Theme.readableWidth)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .appBackground()
        .navigationTitle("Bibliothèque")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { onOpenOnlineImport() } label: { Label("Lichess ou Chess.com", systemImage: "arrow.down.circle") }
                    Button { showImporter = true } label: { Label("Fichier PGN", systemImage: "doc.badge.plus") }
                } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .tint(Theme.accent)
                .accessibilityLabel(Text("Importer"))
                .accessibilityIdentifier("importGames")
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [UTType(filenameExtension: "pgn") ?? .plainText, .plainText], allowsMultipleSelection: true) { result in
            guard case let .success(urls) = result, !urls.isEmpty else { return }
            let container = modelContext.container
            importProgress = (0, 0)
            Task {
                let outcome = await GameLibraryService.importFiles(urls, container: container) { done, total in
                    Task { @MainActor in importProgress = (done, total) }
                }
                importProgress = nil
                importSummary = outcome.summary
            }
        }
        .alert("Import terminé", isPresented: Binding(get: { importSummary != nil }, set: { if !$0 { importSummary = nil } })) {
            Button("OK", role: .cancel) { importSummary = nil }
        } message: { Text(importSummary ?? "") }
        .task {
            GameRecord.backfillMoveCounts(in: modelContext)
            GameRecord.backfillAnalysisKeys(in: modelContext)
            GameSource.backfill(in: modelContext)
            GameSource.backfillAccounts(in: modelContext)
            LibrarySampleSeeder.seedIfRequested(in: modelContext)
        }
    }

    /// Tout voir, comme avant : la liste complète avec ses filtres. Une barre montre d'un coup d'œil la répartition des parties
    /// entre les dossiers, aux couleurs de leurs cartes.
    private var allGamesCard: some View {
        let roots = LibraryFolders.roots(entries)
        return Button { onOpenFolder(.all) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    IconBadge(systemImage: "books.vertical.fill", tint: Theme.accent, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Toutes les parties").font(.headline).foregroundStyle(Theme.textPrimary)
                        Text("\(records.count) parties").font(.caption).foregroundStyle(Theme.textSecondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Theme.textTertiary)
                }
                DistributionBar(folders: roots)
            }
            .cardStyle()
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("libraryAll")
    }
}

/// La répartition des parties entre les dossiers : une barre, un tronçon par dossier, de la couleur de sa carte.
struct DistributionBar: View {
    let folders: [LibraryFolder]
    @State private var grown = false

    var body: some View {
        let total = max(folders.map(\.count).reduce(0, +), 1)
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(folders) { folder in
                    Capsule().fill(folder.scope.tint)
                        .frame(width: grown ? max(6, proxy.size.width * CGFloat(folder.count) / CGFloat(total)) : 6)
                }
            }
        }
        .frame(height: 8)
        .clipShape(Capsule())
        .onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.2)) { grown = true } }
        .accessibilityHidden(true)
    }
}

/// Le style d'un dossier : sa couleur, sa marque.
extension LibraryScope {
    var tint: Color {
        switch self {
        case .source(let s), .sourceGames(let s), .account(let s, _): s == .lichess ? Theme.info : Theme.accent
        case .mode(let raw): raw == GameRecordMode.vsEngine.rawValue ? Theme.teal : Theme.rose
        case .files: Theme.violet
        case .all: Theme.accent
        }
    }

    /// Les sites portent la marque de l'écran d'import (♞ Lichess, ♟ Chess.com) ; les autres, une icône.
    @ViewBuilder
    func badge(size: CGFloat) -> some View {
        switch self {
        case .source(let s), .sourceGames(let s), .account(let s, _):
            Text(s == .lichess ? "♞" : "♟\u{FE0E}")
                .font(.system(size: size * 0.52))
                .foregroundStyle(Theme.background)
                .frame(width: size, height: size)
                .background(Theme.tintGradient(tint), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
        case .mode(let raw):
            IconBadge(systemImage: raw == GameRecordMode.vsEngine.rawValue ? "cpu" : "person.2.fill", tint: tint, size: size)
        case .files:
            IconBadge(systemImage: "doc.text.fill", tint: tint, size: size)
        case .all:
            IconBadge(systemImage: "books.vertical.fill", tint: tint, size: size)
        }
    }

    var titleKey: LocalizedStringKey? {
        switch self {
        case .all, .mode, .files: LocalizedStringKey(title)
        default: nil
        }
    }
}

/// Une carte de dossier, COMPACTE : sa marque et son nombre de parties en haut, son nom et sa dernière partie dessous.
struct FolderCard: View {
    let folder: LibraryFolder
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    folder.scope.badge(size: 40)
                    Spacer(minLength: 4)
                    Text("\(folder.count)")
                        .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(folder.scope.tint)
                        .contentTransition(.numericText())
                }
                VStack(alignment: .leading, spacing: 1) {
                    Group {
                        if let key = folder.scope.titleKey { Text(key) } else { Text(verbatim: folder.scope.title) }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    if let last = folder.lastPlayed {
                        Text(last.formatted(date: .abbreviated, time: .omitted)).font(.caption2).foregroundStyle(Theme.textTertiary)
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    Theme.cardGradient
                    LinearGradient(colors: [folder.scope.tint.opacity(0.22), folder.scope.tint.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(folder.scope.tint.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("libraryFolder-\(folder.scope.title)")
    }
}

/// Un site : ses comptes. S'il n'y en a qu'un (ou aucun de connu), on entre directement dans les parties.
struct LibraryFolderView: View {
    let scope: LibraryScope
    let onSelect: (AnalysisSource) -> Void
    var onGuess: ((String) -> Void)? = nil
    let onOpenFolder: (LibraryScope) -> Void

    @Query(sort: \GameRecord.playedAt, order: .reverse) private var records: [GameRecord]

    var body: some View {
        if case let .source(source) = scope {
            let accounts = LibraryFolders.accounts(records.map(LibraryEntry.init), source: source)
            if accounts.folders.count > 1 {
                LibraryAccountsView(source: source, folders: accounts.folders, total: records.filter { LibraryScope.sourceGames(source).contains(LibraryEntry($0)) }.count, onOpen: onOpenFolder)
            } else {
                AnalysisLibraryView(scope: accounts.folders.first?.scope ?? .sourceGames(source), onSelect: onSelect, onGuess: onGuess)
            }
        } else {
            AnalysisLibraryView(scope: scope, onSelect: onSelect, onGuess: onGuess)
        }
    }
}

/// Les comptes d'un site : une carte par pseudo, avec sa jauge gagnées / nulles / perdues.
struct LibraryAccountsView: View {
    let source: GameSource
    let folders: [LibraryFolder]
    let total: Int
    let onOpen: (LibraryScope) -> Void

    private var tint: Color { source == .lichess ? Theme.info : Theme.accent }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Button { onOpen(.sourceGames(source)) } label: {
                    HStack(spacing: 14) {
                        LibraryScope.source(source).badge(size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Toutes les parties").font(.headline).foregroundStyle(Theme.textPrimary)
                            Text("\(total) parties").font(.caption).foregroundStyle(Theme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Theme.textTertiary)
                    }
                    .cardStyle()
                }
                .buttonStyle(.pressable)
                Text("Comptes")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.textSecondary).textCase(.uppercase).tracking(0.4)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                ForEach(Array(folders.enumerated()), id: \.element.id) { index, folder in
                    accountCard(folder).staggeredIn(index: index)
                }
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle(Text(verbatim: source.tag))
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    private func accountCard(_ folder: LibraryFolder) -> some View {
        Button { onOpen(folder.scope) } label: {
            HStack(spacing: 14) {
                OnlineAvatar(name: folder.scope.title, tint: tint, size: 52)
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: folder.scope.title).font(.headline).foregroundStyle(Theme.textPrimary).lineLimit(1)
                        Spacer(minLength: 0)
                        Text("\(folder.count) parties").font(.caption).foregroundStyle(Theme.textTertiary)
                    }
                    GaugeBar(wins: folder.wins, draws: folder.draws, losses: folder.losses)
                    if let last = folder.lastPlayed {
                        Text("Dernière : \(last.formatted(date: .abbreviated, time: .omitted))").font(.caption2).foregroundStyle(Theme.textTertiary)
                    }
                }
                Image(systemName: "chevron.right").foregroundStyle(Theme.textTertiary)
            }
            .padding(14)
            .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(tint.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("libraryAccount-\(folder.scope.title)")
    }
}

/// Une barre gagnées / nulles / perdues, sans légende : le dossier la montre en un coup d'œil.
struct GaugeBar: View {
    let wins: Int
    let draws: Int
    let losses: Int
    @State private var grown = false

    var body: some View {
        let total = max(wins + draws + losses, 1)
        GeometryReader { proxy in
            HStack(spacing: 2) {
                piece(wins, total, proxy.size.width, Theme.accent)
                piece(draws, total, proxy.size.width, Theme.warning)
                piece(losses, total, proxy.size.width, Theme.danger)
            }
        }
        .frame(height: 7)
        .clipShape(Capsule())
        .onAppear { withAnimation(.spring(response: 0.8, dampingFraction: 0.8).delay(0.1)) { grown = true } }
    }

    @ViewBuilder
    private func piece(_ count: Int, _ total: Int, _ width: CGFloat, _ tint: Color) -> some View {
        if count > 0 { Capsule().fill(tint).frame(width: grown ? max(5, width * CGFloat(count) / CGFloat(total)) : 5) }
    }
}

extension View {
    /// Entrée en cascade : la carte glisse et se fond après un petit délai qui croît avec son rang.
    func staggeredIn(index: Int) -> some View { modifier(StaggeredIn(index: index)) }
}

private struct StaggeredIn: ViewModifier {
    let index: Int
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 16)
            .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.82).delay(Double(min(index, 8)) * 0.05)) { shown = true } }
    }
}
