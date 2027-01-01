import SwiftData
import SwiftUI

/// Le choix de l'ouverture, en entrée du module Labs.
///
/// Volontairement plus SEC que l'écran Ouvertures en production : ici on ne
/// gère ni révision, ni import, ni édition — on choisit ce qu'on va DISSÉQUER.
/// Une recherche en tête (cinquante-huit ouvertures, on tape trois lettres
/// plutôt que de faire défiler), deux filtres de camp, et c'est tout.
///
/// Taper une ouverture ouvre le lecteur avec l'index des lignes DÉJÀ DÉPLIÉ —
/// le prompt : « au moment du choix du type d'ouverture, je souhaite avoir un
/// écran (index ouvertures) ».
struct OpeningListView: View {
    let onSelect: (String) -> Void
    /// Ouvre l'ÉDITEUR d'arbre — répertoires personnels seulement.
    var onEdit: (String) -> Void = { _ in }
    var onOpenLab: () -> Void = {}
    var onPlayVsEngine: () -> Void = {}
    var onOpenTwoPlayer: () -> Void = {}

    @State private var search = ""
    @State private var sideFilter: OpeningSide?
    @State private var levelFilter: OpeningLevel?
    @State private var classicsOnly = false
    @State private var showImport = false
    @State private var appSettings = AppSettings.shared
    /// Observé : la liste se rafraîchit d'elle-même après un import.
    @State private var store = UserOpeningStore.shared
    @State private var pendingDeletion: OpeningCatalogEntry?
    @State private var cardInfos = CourseCardInfoStore()
    @Environment(\.modelContext) private var modelContext

    /// Les répertoires personnels tels que la BASE les voit.
    ///
    /// 🐛 Sans cette requête, l'écran ne voit jamais arriver les répertoires
    /// créés sur un autre appareil : `store.catalog` est un tableau mis en
    /// cache, recalculé par `reload()` seulement, et CloudKit ne prévient
    /// personne. `@Query` fait le lien — SwiftData réévalue la vue quand des
    /// enregistrements arrivent, et on relit le catalogue à ce moment-là.
    @Query private var userRecords: [UserOpeningRecord]

    /// Empreinte de ce que contient la base : identifiants et dates.
    private var recordsSignature: String {
        userRecords
            .map { "\($0.id)@\(Int($0.updatedAt.timeIntervalSince1970))" }
            .sorted()
            .joined(separator: "|")
    }

    private var languageCode: String { appSettings.appLanguage.resolvedCode }

    private var entries: [OpeningCatalogEntry] {
        OpeningCatalogFeature.catalog
            .filter { sideFilter == nil || $0.side == sideFilter }
            // Les répertoires IMPORTÉS échappent au filtre de niveau : ils
            // n'en portent pas de significatif (l'app leur met « club » par
            // défaut), et ce que l'utilisateur a apporté lui-même ne doit pas
            // disparaître derrière un filtre qu'il n'a pas renseigné.
            .filter { levelFilter == nil || $0.level == levelFilter || UserOpeningStore.isUserCourse(id: $0.id) }
            .filter { !classicsOnly || OpeningCatalogFeature.classicIDs.contains($0.id) || UserOpeningStore.isUserCourse(id: $0.id) }
            .filter { matches($0, query: search) }
    }

    private func sorted(_ items: [OpeningCatalogEntry]) -> [OpeningCatalogEntry] {
        items.sorted { displayName($0).localizedStandardCompare(displayName($1)) == .orderedAscending }
    }

    /// Les répertoires PERSONNELS ont leur SECTION, en tête : rangés
    /// alphabétiquement au milieu de cinquante-huit ouvertures livrées, ils
    /// étaient introuvables, et rien ne disait qu'un import avait marché.
    private var mine: [OpeningCatalogEntry] {
        sorted(entries.filter { UserOpeningStore.isUserCourse(id: $0.id) })
    }
    private var white: [OpeningCatalogEntry] {
        sorted(entries.filter { !UserOpeningStore.isUserCourse(id: $0.id) && $0.side == .white })
    }
    private var black: [OpeningCatalogEntry] {
        sorted(entries.filter { !UserOpeningStore.isUserCourse(id: $0.id) && $0.side == .black })
    }

    /// Nom affiché (traduit via le bundle redirigé, comme l'écran Ouvertures).
    private func displayName(_ entry: OpeningCatalogEntry) -> String {
        Bundle.main.localizedString(forKey: entry.name, value: entry.name, table: nil)
    }

    /// Recherche sur le nom ET le code ECO : on cherche « C50 » aussi souvent
    /// que « italienne ». Insensible à la casse et aux accents.
    private func matches(_ entry: OpeningCatalogEntry, query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return true }
        let haystack = ([displayName(entry), entry.name] + (entry.eco ?? [])).joined(separator: " ")
        return haystack.range(of: trimmed, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                filterBar
                if entries.isEmpty {
                    EmptyStateView(
                        "Aucune ouverture", systemImage: "magnifyingglass",
                        description: Text("Aucune ouverture ne correspond à cette recherche.")
                    )
                    .padding(.top, 40)
                } else {
                    if !mine.isEmpty { section("Mes répertoires", mine) }
                    if !white.isEmpty { section("Répertoire blanc", white) }
                    if !black.isEmpty { section("Répertoire noir", black) }
                }
            }
            .padding(16)
        }
        // Court : « Rechercher une ouverture ou un code ECO » se lisait « …ou un cod… » dans le champ flottant
        // d'un iPhone de 402 points (vu le 31/12/2026). La loupe dit déjà « rechercher ».
        .searchable(text: $search, prompt: Text("Ouverture ou code ECO"))
        .appBackground()
        .navigationTitle("Ouvertures")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showImport = true } label: {
                    Label("Ajouter un répertoire", systemImage: "plus")
                }
                .tint(Theme.accent)
                .accessibilityIdentifier("opening_add")
            }
            ToolbarItem(placement: .topBarTrailing) {
                QuickSwitchMenu(
                    onPlayVsEngine: onPlayVsEngine,
                    onOpenTwoPlayer: onOpenTwoPlayer,
                    onOpenLab: onOpenLab
                )
            }
        }
        .onAppear {
            // Le répertoire personnel de test (`-seedUserOpening`) : sans lui,
            // le menu d'actions et l'éditeur d'arbre ne se regardent qu'après
            // avoir importé un PGN à la main, autrement dit jamais. Ce point
            // d'appel vivait dans l'écran Ouvertures d'origine ; il suit ici.
            UserOpeningSeeder.seedIfRequested()
        }
        .task { await cardInfos.load(ids: OpeningCatalogFeature.catalog.map(\.id), in: modelContext) }
        .onChange(of: recordsSignature) { _, _ in store.reload() }
        .confirmationDialog(
            "Supprimer ce répertoire ?",
            isPresented: Binding(
                get: { pendingDeletion != nil },
                set: { if !$0 { pendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Supprimer", role: .destructive) {
                if let pendingDeletion { store.delete(id: pendingDeletion.id) }
                pendingDeletion = nil
            }
            Button("Annuler", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("Le fichier quitte cet appareil. Votre progression sur ces positions est conservée.")
        }
        .sheet(isPresented: $showImport) {
            // Même feuille d'import que l'écran Ouvertures — PGN collé,
            // fichier, ou étude Lichess publique. Le magasin est le MÊME
            // (``UserOpeningStore``) : un répertoire importé d'un côté est
            // visible de l'autre, il n'y a qu'une bibliothèque.
            OpeningImportSheet { _ in }
        }
    }

    /// Deux menus repliés sur UNE ligne : le CAMP (qui on joue) et le NIVEAU
    /// (quelles ouvertures montrer). Chacun affiche son choix courant, et se
    /// teinte dès qu'il filtre.
    private var filterBar: some View {
        HStack(spacing: 10) {
            FilterMenu(options: [
                .init(value: Optional<OpeningSide>.none, label: "Tous les camps", systemImage: "square.grid.2x2", tint: Theme.warning, identifier: "filter_side_all"),
                .init(value: .white, label: "Blancs", disc: .white, tint: Theme.warning, identifier: "filter_side_white"),
                .init(value: .black, label: "Noirs", disc: .black, tint: Theme.warning, identifier: "filter_side_black"),
            ], selection: $sideFilter, accessibilityLabel: "Camp")
            FilterMenu(options: [
                .init(value: LevelChoice.all, label: "Tous niveaux", systemImage: "line.3.horizontal.decrease", tint: Theme.accent, identifier: "filter_level_all"),
                .init(value: .classics, label: "Classiques", systemImage: "star.fill", tint: Theme.violet, identifier: "filter_classics"),
                .init(value: .club, label: "Club", systemImage: "person.2.fill", tint: Theme.accent, identifier: "filter_club"),
                .init(value: .advanced, label: "Avancé", systemImage: "flame.fill", tint: Theme.rose, identifier: "filter_advanced"),
            ], selection: levelChoice, accessibilityLabel: "Niveau")
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .discoveryAnchor(.openingFilters)
    }

    /// Le niveau affiché : un seul des quatre choix, rangé dans les deux états
    /// que la liste lit (« Classiques » d'un côté, club/avancé de l'autre).
    private enum LevelChoice: Hashable { case all, classics, club, advanced }

    private var levelChoice: Binding<LevelChoice> {
        Binding(
            get: {
                if classicsOnly { return .classics }
                switch levelFilter {
                case .club: return .club
                case .advanced: return .advanced
                default: return .all
                }
            },
            set: { choice in
                classicsOnly = choice == .classics
                levelFilter = choice == .club ? .club : (choice == .advanced ? .advanced : nil)
            }
        )
    }

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, _ items: [OpeningCatalogEntry]) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Theme.textSecondary)
            .textCase(.uppercase).tracking(0.4)
            .padding(.top, 6)
        ForEach(items) { entry in
            // Le bouton d'ouverture et le menu d'actions sont FRÈRES, pas
            // imbriqués : un `Menu` posé dans le label d'un `Button` ne reçoit
            // jamais ses propres taps, le bouton extérieur les avale.
            HStack(spacing: 4) {
                row(entry)
                if UserOpeningStore.isUserCourse(id: entry.id) { actionsMenu(entry) }
            }
        }
    }

    /// Actions d'un répertoire personnel, TOUJOURS VISIBLES.
    ///
    /// Une fonctionnalité qui demande de deviner qu'il faut balayer une ligne
    /// n'existe pas vraiment : c'est ce qui rendait l'éditeur d'arbre
    /// introuvable dans l'écran qu'on remplace.
    @ViewBuilder
    private func actionsMenu(_ entry: OpeningCatalogEntry) -> some View {
        Menu {
            Button { onEdit(entry.id) } label: {
                Label("Modifier le répertoire", systemImage: "pencil")
            }
            if let url = store.exportFileURL(for: entry.id) {
                ShareLink(item: url) { Label("Partager", systemImage: "square.and.arrow.up") }
            }
            Divider()
            Button(role: .destructive) { pendingDeletion = entry } label: {
                Label("Supprimer", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Actions du répertoire")
        .accessibilityIdentifier("openingActions_\(entry.id)")
    }

    private func row(_ entry: OpeningCatalogEntry) -> some View {
        let info = cardInfos.infos[entry.id]
        return Button { onSelect(entry.id) } label: {
            HStack(alignment: .top, spacing: 12) {
                if let info {
                    MiniBoardView(fen: info.fen, flipped: entry.side == .black)
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityIdentifier("thumb_\(entry.id)")
                }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Text(LocalizedStringKey(entry.name))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if !UserOpeningStore.isUserCourse(id: entry.id) { CourseLevelPill(level: entry.level) }
                    if let eco = ecoLabel(entry) {
                        Text(eco)
                            .font(.caption2.weight(.semibold).monospaced())
                            .foregroundStyle(Theme.teal)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.teal.opacity(0.14), in: Capsule())
                    }
                    Image(systemName: "chevron.forward")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
                if let summary = entry.summary?.resolved(languageCode) {
                    Text(summary)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // UNE ligne de repères au lieu de trois à quatre pastilles (03/12/2026) : le camp en pastille ronde, puis
                // « 139 positions · 11 coups ». Chaînes CALCULÉES : `Text(String)` ne localise pas, on passe par le catalogue.
                HStack(spacing: 6) {
                    Circle()
                        .fill(entry.side == .white ? Color.white : Color.black)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                    Text(verbatim: metaLine(entry))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                if let info, info.total > 0 {
                    HStack(spacing: 8) {
                        CourseMasteryBar(progress: info.progress, tint: Theme.accent)
                        Text(LocalizationController.string("%lld / %lld travaillées", info.studied, info.total))
                            .font(.caption2).foregroundStyle(Theme.textTertiary).fixedSize()
                    }
                }
            }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(padding: 14)
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("opening_\(entry.id)")
    }

    private func ecoLabel(_ entry: OpeningCatalogEntry) -> String? {
        guard let eco = entry.eco, let first = eco.first else { return nil }
        // Le catalogue porte un intervalle (« C60 »…« C99 ») ou un code seul.
        if eco.count > 1, let last = eco.last, last != first { return "\(first)–\(last)" }
        return first
    }

    /// « Blancs · 139 positions · 11 coups » (précédé de « Mon répertoire » pour un cours de l'utilisateur).
    private func metaLine(_ entry: OpeningCatalogEntry) -> String {
        var parts: [String] = []
        if UserOpeningStore.isUserCourse(id: entry.id) { parts.append(LocalizationController.string("Mon répertoire")) }
        parts.append(LocalizationController.string(entry.side == .white ? "Blancs" : "Noirs"))
        if let count = entry.positionCount { parts.append(LocalizationController.string("%lld positions", count)) }
        if let depth = entry.maxDepth { parts.append(LocalizationController.string("%lld coups", depth / 2)) }
        return parts.joined(separator: " · ")
    }
}
