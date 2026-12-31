import SwiftData
import SwiftUI

/// Importer SES parties de Lichess ou de Chess.com (02/12/2026, retour de Mohammed) : on choisit le site, on tape son
/// pseudo, on voit ses parties récentes, on coche celles qu'on veut. Le seul écran de l'app qui parle au réseau — et
/// seulement quand on touche « Chercher » : seul le pseudo part. Pendant Android : `OnlineImportScreen.kt`.
@MainActor
@Observable
final class OnlineImportViewModel {
    enum Phase: Equatable { case form, loading, list, done }

    private static let defaultsPrefix = "onlineImport.username."

    var provider: OnlineProvider = .lichess {
        didSet { if provider != oldValue { username = Self.remembered(provider, defaults: defaults); error = nil } }
    }
    var username = ""
    private(set) var phase: Phase = .form
    private(set) var error: String?
    private(set) var games: [OnlineGame] = []
    /// Les parties déjà rangées dans la bibliothèque : on ne les coche pas.
    private(set) var known: Set<String> = []
    var selected: Set<String> = []
    private(set) var filter = OnlineGameFilter()
    private(set) var added = 0
    private(set) var duplicates = 0
    private(set) var newestPGN: String?
    /// Un import part : un second toucher n'en lance pas un deuxième (02/12/2026).
    private(set) var isImporting = false
    /// L'avancement de l'import en cours, de 0 à 1 : la barre du bouton.
    private(set) var importProgress: Double = 0
    /// Les critères de la recherche (02/12/2026) : période, cadences, camp, adversaire, taille d'une page. Retenus d'une fois à l'autre.
    var query = OnlineQuery() { didSet { saveQuery() } }
    /// Où reprendre pour charger plus ancien ; `nil` : on a tout vu.
    private(set) var next: OnlineCursor?
    private(set) var isLoadingMore = false
    /// Chess.com se lit mois par mois : (faits, à faire, parties trouvées) pour le chargement.
    private(set) var monthProgress: (done: Int, total: Int, found: Int)?
    /// Cache les parties déjà en bibliothèque : sur un compte de milliers de parties, on ne veut voir que le nouveau.
    var hideKnown = false { didSet { if hideKnown != oldValue { resetSelection() } } }
    private var existing: Set<String> = []
    private var loadTask: Task<Void, Never>?

    private let service: OnlineGamesService
    private let defaults: UserDefaults

    init(service: OnlineGamesService = OnlineGamesService(), defaults: UserDefaults = .standard) {
        self.service = service
        self.defaults = defaults
        username = Self.remembered(.lichess, defaults: defaults)
        query = Self.loadQuery(defaults)
        #if DEBUG
        // Captures et vérification visuelle : une liste d'exemple, sans réseau (Debug seulement).
        if CommandLine.arguments.contains("-onlineImportSample") {
            username = "Mohammed77"
            receive(OnlineGameParser.games(fromPGN: Self.debugSample, username: "Mohammed77"), existing: [])
            phase = .list
        }
        if CommandLine.arguments.contains("-onlineImportLoading") { username = "Mohammed77"; phase = .loading }
        if CommandLine.arguments.contains("-onlineImportDone") { username = "Mohammed77"; added = 12; duplicates = 3; newestPGN = "1. e4 e5"; phase = .done }
        #endif
    }

    #if DEBUG
    private static let debugSample = (0..<6).map { index -> String in
        let white = index % 2 == 0
        let result = ["1-0", "0-1", "1/2-1/2", "1-0", "0-1", "1-0"][index]
        let controls = ["300+3", "60+0", "600+0", "180+0", "1800+0", "900+10"][index]
        let opponents = ["Rival42", "ChessFan", "Nadia_K", "BlitzKing", "Marc-B", "LenaPlays"]
        return """
        [Event "Rated game"]
        [Site "https://lichess.org/sample\(index)"]
        [UTCDate "2026.11.\(30 - index)"]
        [UTCTime "18:20:00"]
        [White "\(white ? "Mohammed77" : opponents[index])"]
        [Black "\(white ? opponents[index] : "Mohammed77")"]
        [Result "\(result)"]
        [TimeControl "\(controls)"]
        [Variant "Standard"]
        [Opening "\(["Sicilian Defense", "Italian Game", "French Defense", "Queen's Gambit", "London System", "Ruy Lopez"][index])"]

        1. e4 e5 2. Nf3 Nc6 \(result)
        """
    }.joined(separator: "\n\n")
    #endif

    static func remembered(_ provider: OnlineProvider, defaults: UserDefaults = .standard) -> String {
        defaults.string(forKey: defaultsPrefix + provider.rawValue) ?? ""
    }

    // MARK: Critères retenus

    private static let queryKey = "onlineImport.query"

    private func saveQuery() {
        let speeds = query.speeds.map(\.rawValue).sorted().joined(separator: ",")
        defaults.set("\(query.period.rawValue)|\(speeds)|\(query.color?.rawValue ?? "")|\(query.pageSize)|\(Int(query.from.timeIntervalSince1970))|\(Int(query.to.timeIntervalSince1970))", forKey: Self.queryKey)
    }

    static func loadQuery(_ defaults: UserDefaults) -> OnlineQuery {
        var query = OnlineQuery()
        let parts = (defaults.string(forKey: queryKey) ?? "").split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 4 || parts.count == 6 else { return query }
        if parts.count == 6 {
            if let from = Double(parts[4]) { query.from = Date(timeIntervalSince1970: from) }
            if let to = Double(parts[5]) { query.to = Date(timeIntervalSince1970: to) }
        }
        query.period = OnlinePeriod(rawValue: parts[0]) ?? query.period
        query.speeds = Set(parts[1].split(separator: ",").compactMap { OnlineSpeed(rawValue: String($0)) })
        query.color = OnlineColor(rawValue: parts[2])
        query.pageSize = OnlineQuery.pageSizes.contains(Int(parts[3]) ?? 0) ? Int(parts[3])! : query.pageSize
        return query
    }

    func toggleSpeed(_ speed: OnlineSpeed) {
        if query.speeds.contains(speed) { query.speeds.remove(speed) } else { query.speeds.insert(speed) }
    }

    var visible: [OnlineGame] { filter.apply(to: hideKnown ? games.filter { !known.contains($0.id) } : games) }
    /// Gagnées, nulles, perdues parmi TOUTES les parties trouvées : la jauge de l'en-tête de la liste.
    var tally: (wins: Int, draws: Int, losses: Int) {
        (games.filter { $0.outcome == .win }.count, games.filter { $0.outcome == .draw }.count, games.filter { $0.outcome == .loss }.count)
    }
    var canSearch: Bool { provider.isValid(username: username.trimmingCharacters(in: .whitespaces)) && phase != .loading }
    var selectedCount: Int { visible.filter { selected.contains($0.id) }.count }
    var canImport: Bool { selectedCount > 0 && !isImporting }
    var selectableCount: Int { visible.filter { !known.contains($0.id) }.count }

    /// La liste, rangée par mois (du plus récent au plus ancien).
    var visibleGroups: [OnlineMonthGroup] { OnlineGrouping.byMonth(visible) }

    func setDates(from: Date?, to: Date?) { filter.from = from; filter.to = to; resetSelection() }

    /// Les parties nouvelles d'un mois : celles qu'on peut cocher.
    func selectable(in group: OnlineMonthGroup) -> [OnlineGame] { group.games.filter { !known.contains($0.id) } }
    func selectedCount(in group: OnlineMonthGroup) -> Int { selectable(in: group).filter { selected.contains($0.id) }.count }

    /// Un toucher sur l'en-tête d'un mois : tout cocher, ou tout décocher si tout l'est déjà.
    func toggle(_ group: OnlineMonthGroup) {
        let games = selectable(in: group)
        guard !games.isEmpty else { return }
        if games.allSatisfy({ selected.contains($0.id) }) { games.forEach { selected.remove($0.id) } } else { games.forEach { selected.insert($0.id) } }
    }

    func setFilter(speed: OnlineSpeed?) { filter.speed = speed; resetSelection() }
    func setFilter(outcome: OnlineOutcome?) { filter.outcome = outcome; resetSelection() }

    /// Tout ce qui est visible et nouveau est coché d'emblée : le geste courant est « tout prendre ».
    private func resetSelection() { selected = Set(visible.filter { !known.contains($0.id) }.map(\.id)) }

    func toggle(_ game: OnlineGame) {
        guard !known.contains(game.id) else { return }
        if selected.contains(game.id) { selected.remove(game.id) } else { selected.insert(game.id) }
    }

    func selectAll(_ on: Bool) { if on { resetSelection() } else { selected = [] } }

    func search(in context: ModelContext) async {
        let name = username.trimmingCharacters(in: .whitespacesAndNewlines)
        error = nil
        phase = .loading
        monthProgress = nil
        existing = Set(((try? context.fetch(FetchDescriptor<GameRecord>())) ?? []).compactMap { $0.pgn.flatMap(GameLibraryService.signature(ofPGN:)) })
        do {
            let page = try await service.page(provider: provider, username: name, query: query, cursor: nil) { done, total, found in
                Task { @MainActor in self.monthProgress = (done, total, found) }
            }
            receive(page.games, existing: existing)
            next = page.next
            phase = .list
        } catch is CancellationError {
            phase = .form
        } catch let failure as OnlineGamesError {
            error = Self.message(for: failure, provider: provider)
            phase = .form
        } catch {
            self.error = Self.message(for: .unreachable, provider: provider)
            phase = .form
        }
        monthProgress = nil
    }

    /// Charge la page plus ancienne et l'ajoute au bas de la liste : les parties déjà vues ne reviennent pas.
    func loadMore() async {
        guard let cursor = next, !isLoadingMore else { return }
        isLoadingMore = true
        monthProgress = nil
        defer { isLoadingMore = false; monthProgress = nil }
        do {
            let page = try await service.page(provider: provider, username: username.trimmingCharacters(in: .whitespacesAndNewlines), query: query, cursor: cursor) { done, total, found in
                Task { @MainActor in self.monthProgress = (done, total, found) }
            }
            append(page.games)
            next = page.next
        } catch let failure as OnlineGamesError {
            error = Self.message(for: failure, provider: provider)
        } catch {}
    }

    /// Ajoute des parties plus anciennes ; les nouvelles sont cochées, le reste de la sélection ne bouge pas.
    func append(_ more: [OnlineGame]) {
        let seen = Set(games.map(\.id))
        let fresh = more.filter { !seen.contains($0.id) }
        games += fresh
        let newKnown = fresh.filter { game in GameLibraryService.signature(ofPGN: PGNSanitizer.sanitize(game.pgn)).map(existing.contains) ?? false }.map(\.id)
        known.formUnion(newKnown)
        selected.formUnion(fresh.filter { !known.contains($0.id) && filter.apply(to: [$0]).count == 1 }.map(\.id))
    }

    /// Les parties trouvées : celles dont la signature est déjà en bibliothèque ne se cochent pas.
    func receive(_ found: [OnlineGame], existing: Set<String>) {
        self.existing = existing
        next = nil
        games = found
        known = Set(found.filter { game in GameLibraryService.signature(ofPGN: PGNSanitizer.sanitize(game.pgn)).map(existing.contains) ?? false }.map(\.id))
        filter = OnlineGameFilter()
        // Les parties DÉJÀ dans la bibliothèque ne se cochent pas : mêlées aux autres, elles faisaient des lignes sombres
        // inertes (03/12/2026). Masquées d'emblée dès qu'il y en a ; la puce « Nouvelles seulement » les rend.
        hideKnown = !known.isEmpty && known.count < found.count
        defaults.set(username.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.defaultsPrefix + provider.rawValue)
        resetSelection()
    }

    static func message(for error: OnlineGamesError, provider: OnlineProvider) -> String {
        switch error {
        case .invalidUsername: return LocalizationController.string("Ce pseudo n'est pas valide.")
        case .notFound: return LocalizationController.string("Aucun joueur de ce nom sur %@.", provider.displayName)
        case .rateLimited: return LocalizationController.string("Trop de requêtes : réessayez dans une minute.")
        case .unreachable: return LocalizationController.string("Impossible de joindre %@. Vérifiez votre connexion.", provider.displayName)
        case .noGames: return LocalizationController.string("Aucune partie pour ces critères : élargissez la période ou les cadences.")
        }
    }

    func backToForm() { phase = .form; error = nil }

    /// Le dossier où les parties viennent d'arriver : le compte du site (ou le site entier si le compte reste inconnu).
    var libraryScope: LibraryScope {
        let source: GameSource = provider == .lichess ? .lichess : .chessCom
        guard let first = games.first else { return .source(source) }
        return .account(source, first.userIsWhite ? first.white : first.black)
    }

    func importSelection(container: ModelContainer) async {
        let chosen = visible.filter { selected.contains($0.id) }
        guard !chosen.isEmpty, !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        // Le pseudo est retenu : le camp de chaque partie importée se reconnaît ensuite sans question.
        PlayerIdentity.addName(username.trimmingCharacters(in: .whitespacesAndNewlines))
        importProgress = 0
        let outcome = await GameLibraryService.importPGNCollection(
            text: chosen.map(\.pgn).joined(separator: "\n\n"), container: container,
            account: username.trimmingCharacters(in: .whitespacesAndNewlines),
            onProgress: { done, total in
                Task { @MainActor in self.importProgress = total > 0 ? Double(done) / Double(total) : 0 }
            }
        )
        importProgress = 1
        added = outcome.imported
        duplicates = outcome.duplicates
        newestPGN = chosen.first.map { PGNSanitizer.sanitize($0.pgn) }
        phase = .done
    }
}

struct OnlineImportView: View {
    let onOpenLibrary: (LibraryScope) -> Void
    let onAnalyze: (String) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model = OnlineImportViewModel()
    @FocusState private var usernameFocused: Bool
    @State private var showsMoreCriteria = false
    @State private var searchTask: Task<Void, Never>?
    @State private var showsDatesSheet = false
    @Environment(\.dismiss) private var dismiss

    private var tint: Color { model.provider == .lichess ? Theme.info : Theme.accent }

    var body: some View {
        ZStack {
            switch model.phase {
            case .form: form.transition(.opacity.combined(with: .scale(scale: 0.98)))
            case .loading: loading.transition(.opacity)
            case .list: list.transition(.move(edge: .trailing).combined(with: .opacity))
            case .done: done.transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        // Une lueur de la couleur du site en haut de l'écran : elle change en fondu quand on change de site.
        .background(alignment: .top) {
            RadialGradient(colors: [tint.opacity(0.34), tint.opacity(0.08), .clear], center: .top, startRadius: 0, endRadius: 460)
                .frame(height: 520)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.6), value: model.provider)
        }
        .appBackground()
        .navigationTitle("Importer en ligne")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .animation(.spring(response: 0.5, dampingFraction: 0.86), value: model.phase)
        // La flèche REVIENT D'UNE ÉTAPE (liste → critères, 02/12/2026) : elle ne ramenait qu'au menu d'origine, en perdant le site
        // et les critères choisis. Seul le formulaire quitte l'écran.
        .navigationBarBackButtonHidden(model.phase != .form)
        .toolbar {
            if model.phase != .form {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: stepBack) {
                        Image(systemName: "chevron.backward").font(.body.weight(.semibold))
                    }
                    .accessibilityLabel(Text("Retour"))
                    .accessibilityIdentifier("onlineBack")
                }
            }
        }
        .sheet(isPresented: $showsDatesSheet) {
            OnlineDatesSheet(tint: tint, from: model.filter.from, to: model.filter.to) { from, to in
                withAnimation(.snappy) { model.setDates(from: from, to: to) }
            }
        }
    }

    private func stepBack() {
        switch model.phase {
        case .form: dismiss()
        case .loading: searchTask?.cancel()
        case .list, .done: withAnimation { model.backToForm() }
        }
    }

    // MARK: Formulaire

    private var usernamePlaceholder: LocalizedStringKey {
        model.provider == .lichess ? "Votre pseudo Lichess" : "Votre pseudo Chess.com"
    }

    private var trimmedName: String { model.username.trimmingCharacters(in: .whitespaces) }
    private var isValid: Bool { model.provider.isValid(username: trimmedName) }

    private var form: some View {
        ScrollView {
            VStack(spacing: 22) {
                HStack(spacing: 12) {
                    ForEach(OnlineProvider.allCases) { provider in providerCard(provider) }
                }
                .padding(.top, 8)

                // Le pseudo, avec son avatar : l'initiale apparaît dès qu'on tape, et se pare d'une coche quand le pseudo est valide.
                HStack(spacing: 14) {
                    OnlineAvatar(name: trimmedName, tint: tint, size: 54, isValid: isValid)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Pseudo")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textTertiary)
                        TextField(usernamePlaceholder, text: $model.username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.search)
                            .focused($usernameFocused)
                            .onSubmit { search() }
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .accessibilityIdentifier("onlineUsername")
                    }
                }
                .padding(14)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(usernameFocused ? tint : Theme.stroke, lineWidth: usernameFocused ? 2 : 1)
                )
                .glow(tint, radius: 12, isActive: usernameFocused)
                .animation(.easeOut(duration: 0.2), value: usernameFocused)

                if let error = model.error {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Theme.warning)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .accessibilityIdentifier("onlineError")
                }

                criteriaCard

                // La promesse, dite avant le geste, en pastille discrète.
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock.shield.fill").foregroundStyle(tint)
                    Text("Contacte \(model.provider.host) : seul le pseudo est envoyé. Rien d'autre ne quitte l'appareil, et une fois les parties importées, tout fonctionne sans réseau.")
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .animation(.easeInOut(duration: 0.3), value: model.provider)
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: model.error)
        // Le geste principal reste sous le pouce, qu'on ait ouvert les dates ou non (UX 03/12/2026) : il était sous le pli.
        .safeAreaInset(edge: .bottom, spacing: 0) { searchBar }
    }

    private var searchBar: some View {
        Button(action: search) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.headline.weight(.bold))
                Text("Chercher mes parties").font(.headline)
            }
            .foregroundStyle(Theme.background)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Capsule().fill(Theme.tintGradient(tint)))
            .glow(tint, radius: 14, isActive: model.canSearch)
            .opacity(model.canSearch ? 1 : 0.4)
            .scaleEffect(model.canSearch ? 1 : 0.98)
        }
        .buttonStyle(.pressable)
        .disabled(!model.canSearch)
        .accessibilityIdentifier("onlineSearch")
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: model.canSearch)
        .padding(.horizontal, 20)
        .padding(.top, 10).padding(.bottom, 8)
        .frame(maxWidth: Theme.readableWidth)
        .frame(maxWidth: .infinity)
        .background { bottomFade }
    }

    /// Un fondu vers le fond de l'écran : ce qui défile passe derrière le bouton sans bande ni coupure franche.
    private var bottomFade: some View {
        LinearGradient(colors: [Theme.background.opacity(0), Theme.background.opacity(0.94), Theme.background], startPoint: .top, endPoint: .bottom)
            .padding(.top, -36)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
    }


    // MARK: Critères

    /// Ce qu'on demande avant de chercher : sur un compte de milliers de parties, on cible (période, cadence, camp) puis on
    /// charge page par page.
    private var criteriaCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "slider.horizontal.3").foregroundStyle(tint)
                Text("Critères").font(.headline).foregroundStyle(Theme.textPrimary)
                Spacer()
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Période").font(.caption.weight(.semibold)).foregroundStyle(Theme.textTertiary)
                // Sur deux lignes plutôt qu'en défilement : la puce « Dates » ouverte ne sort jamais de l'écran.
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(OnlinePeriod.presets) { period in
                        if period == .all {
                            OnlineIconChip(icon: "infinity", label: period.label, tint: tint, isSelected: model.query.period == period) { withAnimation(.snappy) { model.query.period = period } }
                        } else {
                            FilterChip(label: period.label, tint: tint, isSelected: model.query.period == period) { withAnimation(.snappy) { model.query.period = period } }
                        }
                    }
                    OnlineIconChip(icon: "calendar", label: "Dates précises", tint: tint, isSelected: model.query.period == .custom) { withAnimation(.snappy) { model.query.period = .custom } }
                        .accessibilityIdentifier("onlinePeriodCustom")
                }
            }
            if model.query.period == .custom {
                OnlineDateRangeCard(from: $model.query.from, to: $model.query.to, tint: tint)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
            criteriaRow(cadenceTitle) {
                ForEach(OnlineSpeed.allCases) { speed in
                    OnlineIconChip(icon: speed.icon, label: speed.label, tint: tint, isSelected: model.query.speeds.contains(speed)) { withAnimation(.snappy) { model.toggleSpeed(speed) } }
                }
            }
            criteriaRow(Text("Couleur")) {
                OnlineIconChip(icon: "circle.lefthalf.filled", label: "Toutes", tint: tint, isSelected: model.query.color == nil) { withAnimation(.snappy) { model.query.color = nil } }
                OnlineIconChip(disc: .white, label: "Blancs", tint: tint, isSelected: model.query.color == .white) { withAnimation(.snappy) { model.query.color = .white } }
                OnlineIconChip(disc: .black, label: "Noirs", tint: tint, isSelected: model.query.color == .black) { withAnimation(.snappy) { model.query.color = .black } }
            }
            Button {
                withAnimation(.snappy) { showsMoreCriteria.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.forward").font(.caption.weight(.bold)).rotationEffect(.degrees(showsMoreCriteria ? 90 : 0))
                    Text(showsMoreCriteria ? "Moins de critères" : "Plus de critères").font(.footnote.weight(.semibold))
                }
                .foregroundStyle(tint)
                .tapTargetInset(horizontal: 8, vertical: 14)
            }
            .buttonStyle(.plain)
            .tapTargetOutset(horizontal: 8, vertical: 14)
            if showsMoreCriteria {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("Adversaire (facultatif)", text: $model.query.opponent)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.subheadline)
                        .foregroundStyle(Theme.textPrimary)
                        .padding(12)
                        .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityIdentifier("onlineOpponent")
                    criteriaRow(Text("Parties par page")) {
                        ForEach(OnlineQuery.pageSizes, id: \.self) { size in
                            FilterChip(label: LocalizedStringKey("\(size)"), tint: tint, isSelected: model.query.pageSize == size) { withAnimation(.snappy) { model.query.pageSize = size } }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
    }

    /// « Cadence », puis le nom de ce qui est choisi : les puces réduites à leur icône se lisent sans les toucher.
    private var cadenceTitle: Text {
        let chosen = OnlineSpeed.allCases.filter { model.query.speeds.contains($0) }
        guard !chosen.isEmpty else { return Text("Cadence") }
        return Text("Cadence") + Text(verbatim: " · ") + chosen.dropFirst().reduce(Text(chosen[0].label)) { $0 + Text(verbatim: ", ") + Text($1.label) }
    }

    private func criteriaRow<Content: View>(_ title: Text, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            title.font(.caption.weight(.semibold)).foregroundStyle(Theme.textTertiary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) { content() }.padding(.vertical, 4).padding(.horizontal, 2)
            }
            .scrollClipDisabled()
        }
    }

    private func providerCard(_ provider: OnlineProvider) -> some View {
        let isSelected = model.provider == provider
        let color = provider == .lichess ? Theme.info : Theme.accent
        return Button {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { model.provider = provider }
        } label: {
            VStack(spacing: 12) {
                Text(provider == .lichess ? "♞" : "♟\u{FE0E}")
                    .font(.system(size: 34))
                    .foregroundStyle(isSelected ? Theme.background : color)
                    .frame(width: 64, height: 64)
                    .background {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(isSelected ? AnyShapeStyle(Theme.tintGradient(color)) : AnyShapeStyle(color.opacity(0.14)))
                    }
                    .rotationEffect(.degrees(isSelected ? 0 : -6))
                Text(verbatim: provider.displayName)
                    .font(.headline)
                    .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .background(isSelected ? color.opacity(0.14) : Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(isSelected ? color : Theme.stroke, lineWidth: isSelected ? 2 : 1))
            .glow(color, radius: 14, isActive: isSelected)
            .scaleEffect(isSelected ? 1.03 : 0.97)
        }
        .buttonStyle(.pressable)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityIdentifier(provider == .lichess ? "onlineProviderLichess" : "onlineProviderChessCom")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func search() {
        guard model.canSearch else { return }
        usernameFocused = false
        searchTask = Task { await model.search(in: modelContext) }
    }

    // MARK: Chargement : des lignes fantômes qui brillent, plutôt qu'une roue

    private var loading: some View {
        VStack(spacing: 26) {
            Spacer(minLength: 0)
            OnlineAvatar(name: trimmedName, tint: tint, size: 88, isValid: false, pulses: !reduceMotion)
            VStack(spacing: 6) {
                Text("Recherche chez \(model.provider.displayName)…")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                // Chess.com se lit mois par mois : on dit où l'on en est, et combien de parties sont déjà trouvées.
                if let months = model.monthProgress, months.total > 0 {
                    Text("Mois \(months.done) / \(months.total)")
                        .font(.footnote.weight(.medium).monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                        .contentTransition(.numericText())
                }
            }
            SearchProgressBar(tint: tint, fraction: model.monthProgress.flatMap { $0.total > 0 ? Double($0.done) / Double($0.total) : nil }, animates: !reduceMotion)
                .frame(maxWidth: 260)
            if let found = model.monthProgress?.found, found > 0 {
                Text("\(found) parties trouvées")
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(tint)
                    .contentTransition(.numericText())
            }
            Button("Annuler") { stepBack() }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
                .accessibilityIdentifier("onlineCancel")
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .animation(.snappy, value: model.monthProgress?.found)
        .frame(maxWidth: .infinity)
    }

    // MARK: Liste

    private var list: some View {
        ScrollView {
                LazyVStack(spacing: 10, pinnedViews: [.sectionHeaders]) {
                    summaryCard
                    filters
                    counterRow
                    // Rangées par mois : un toucher sur l'en-tête coche ou décoche tout le mois.
                    ForEach(Array(model.visibleGroups.enumerated()), id: \.element.id) { groupIndex, group in
                        Section {
                            ForEach(Array(group.games.enumerated()), id: \.element.id) { index, game in
                                row(game).staggeredAppear(index: groupIndex == 0 ? index : .max)
                            }
                        } header: {
                            monthHeader(group)
                        }
                    }
                    loadMoreFooter
                    if model.visible.isEmpty {
                        Text("Aucune partie avec ces filtres.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.top, 30)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: Theme.readableWidth)
                .frame(maxWidth: .infinity)
                .animation(model.visible.count <= 60 ? .spring(response: 0.45, dampingFraction: 0.85) : nil, value: model.visible.map(\.id))
        }
        // Les lignes défilent DERRIÈRE le bouton, sous un fondu : plus de coupure franche au-dessus de lui.
        .safeAreaInset(edge: .bottom, spacing: 0) { importBar }
    }

    /// L'en-tête d'un mois : son nom, ses parties, combien sont cochées ; un toucher coche ou décoche le mois.
    private func monthHeader(_ group: OnlineMonthGroup) -> some View {
        let selectable = model.selectable(in: group).count
        let picked = model.selectedCount(in: group)
        let title = group.start.map { $0.appFormatted(.dateTime.month(.wide).year()).capitalized } ?? LocalizationController.string("Date inconnue")
        return Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { model.toggle(group) }
        } label: {
            HStack(spacing: 10) {
                Text(verbatim: title).font(.subheadline.weight(.bold)).foregroundStyle(Theme.textPrimary)
                // Un seul mois : « 6 » et « 6 / 6 » disaient la même chose, la pastille s'efface.
                if model.visibleGroups.count > 1 {
                    Text(verbatim: "\(group.games.count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Theme.surfaceElevated, in: Capsule())
                }
                Spacer(minLength: 0)
                if selectable > 0 {
                    Text(verbatim: "\(picked) / \(selectable)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(picked > 0 ? tint : Theme.textTertiary)
                        .contentTransition(.numericText())
                    Image(systemName: picked == 0 ? "circle" : (picked == selectable ? "checkmark.circle.fill" : "minus.circle.fill"))
                        .font(.title3)
                        .foregroundStyle(picked > 0 ? tint : Theme.textTertiary)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            // Opaque (les lignes passent dessous quand l'en-tête reste collé en haut), mais teintée du site : pas de barre noire.
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface)
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint.opacity(0.16))
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(tint.opacity(0.4), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .accessibilityIdentifier("onlineMonthHeader")
    }

    /// L'en-tête de la liste : l'avatar, le pseudo, le site, le nombre de parties et la jauge gagnées / nulles / perdues.
    private var summaryCard: some View {
        let tally = model.tally
        return HStack(spacing: 14) {
            OnlineAvatar(name: model.username, tint: tint, size: 56, isValid: true)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: model.username).font(.headline).foregroundStyle(Theme.textPrimary).lineLimit(1)
                    Text(verbatim: model.provider.displayName).font(.caption.weight(.semibold)).foregroundStyle(tint)
                    Spacer(minLength: 0)
                }
                ResultGauge(wins: tally.wins, draws: tally.draws, losses: tally.losses, count: model.games.count)
            }
        }
        .padding(14)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(tint.opacity(0.35), lineWidth: 1))
    }

    /// « Dates » ; une fois posées : « 12 mars – 4 déc. ».
    private var datesLabel: String {
        guard model.filter.hasDates else { return LocalizationController.string("Dates") }
        let style = Date.FormatStyle.dateTime.day().month(.abbreviated)
        let from = model.filter.from.map { $0.appFormatted(style) } ?? "…"
        let to = model.filter.to.map { $0.appFormatted(style) } ?? "…"
        return "\(from) – \(to)"
    }

    /// UNE rangée au lieu de deux (UX 03/12/2026 : les filtres tenaient la moitié de l'écran avant la première partie) :
    /// les cadences, un filet, les résultats. Retoucher la puce choisie la relâche — plus de puces « Toutes ». « Nouvelles
    /// seulement » et « Dates » passent sur la ligne du compteur (``counterRow``).
    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(OnlineSpeed.allCases) { speed in
                    OnlineIconChip(icon: speed.icon, label: speed.label, tint: tint, isSelected: model.filter.speed == speed) {
                        withAnimation(.snappy) { model.setFilter(speed: model.filter.speed == speed ? nil : speed) }
                    }
                }
                Capsule().fill(Theme.stroke).frame(width: 1, height: 22).padding(.horizontal, 2)
                ForEach(OnlineOutcome.allCases) { outcome in
                    OnlineIconChip(icon: outcome.icon, label: outcome.label, tint: outcome.tint, isSelected: model.filter.outcome == outcome) {
                        withAnimation(.snappy) { model.setFilter(outcome: model.filter.outcome == outcome ? nil : outcome) }
                    }
                }
            }
            .padding(.vertical, 6).padding(.horizontal, 2)
        }
        .scrollClipDisabled()
        .accessibilityIdentifier("onlineFilters")
    }

    /// Le compteur, « Nouvelles seulement » et « Dates » (les mêmes dates que dans les critères, appliquées à ce qui est déjà
    /// chargé : la puce se déploie en « 12 mars – 4 déc. »), puis « Aucune » / « Tout sélectionner ».
    private var counterRow: some View {
        HStack(spacing: 10) {
            Text(verbatim: "\(model.visible.count) / \(model.games.count)")
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.textSecondary)
                .contentTransition(.numericText())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    // Sur un compte de milliers de parties : ne montrer que ce qui n'est pas encore en bibliothèque.
                    OnlineIconChip(icon: "sparkles", label: "Nouvelles seulement", tint: Theme.gold, isSelected: model.hideKnown) {
                        withAnimation(.snappy) { model.hideKnown.toggle() }
                    }
                    .accessibilityIdentifier("onlineHideKnown")
                    OnlineIconChip(icon: "calendar", labelText: datesLabel, tint: tint, isSelected: model.filter.hasDates) { showsDatesSheet = true }
                        .accessibilityIdentifier("onlineDatesFilter")
                }
                .padding(.vertical, 6).padding(.horizontal, 2)
            }
            .scrollClipDisabled()
            Button(model.selectedCount == model.selectableCount ? "Aucune" : "Tout sélectionner") {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { model.selectAll(model.selectedCount != model.selectableCount) }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(tint)
            .lineLimit(1).fixedSize()
            .accessibilityIdentifier("onlineSelectAll")
        }
    }

    /// Le bas de la liste : charger plus ancien (jamais sans le geste), ou dire que tout est là.
    @ViewBuilder
    private var loadMoreFooter: some View {
        if model.next != nil {
            Button {
                Task { await model.loadMore() }
            } label: {
                HStack(spacing: 8) {
                    if model.isLoadingMore {
                        ProgressView().tint(tint)
                        if let months = model.monthProgress, months.total > 0 { Text("Mois \(months.done) / \(months.total)") } else { Text("Recherche chez \(model.provider.displayName)…") }
                    } else {
                        Image(systemName: "clock.arrow.circlepath")
                        Text("Charger plus anciennes")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(tint.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.pressable)
            .disabled(model.isLoadingMore)
            .accessibilityIdentifier("onlineLoadMore")
            .padding(.top, 6)
        } else if !model.games.isEmpty {
            Text("Tout est chargé pour ces critères.")
                .font(.footnote).foregroundStyle(Theme.textTertiary)
                .padding(.top, 10)
        }
    }

    private func row(_ game: OnlineGame) -> some View {
        let isKnown = model.known.contains(game.id)
        let isOn = model.selected.contains(game.id)
        let outcomeTint = game.outcome?.tint ?? Theme.textTertiary
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { model.toggle(game) }
        } label: {
            HStack(spacing: 12) {
                // La cadence en pastille ronde, tintée par le résultat : on lit « blitz gagné » d'un coup d'œil.
                Image(systemName: game.speed?.icon ?? "questionmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(outcomeTint)
                    .frame(width: 38, height: 38)
                    .background(outcomeTint.opacity(0.16), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        Circle()
                            .fill(game.userIsWhite ? Color.white : Color.black)
                            .frame(width: 11, height: 11)
                            .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                        Text(verbatim: game.opponent)
                            .font(.headline)
                            .foregroundStyle(isKnown ? Theme.textTertiary : Theme.textPrimary)
                            .lineLimit(1)
                    }
                    Text(verbatim: game.subtitle)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                if let outcome = game.outcome {
                    Text(verbatim: outcome.symbol)
                        .font(.subheadline.weight(.bold).monospaced())
                        .foregroundStyle(outcome.tint)
                }
                if isKnown {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.textTertiary)
                        .accessibilityLabel(Text("Déjà dans la bibliothèque"))
                } else {
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isOn ? tint : Theme.textTertiary)
                        .symbolEffect(.bounce, value: isOn)
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isOn ? tint.opacity(0.12) : Theme.surface)
            }
            .overlay(alignment: .leading) {
                // Un liseré de la couleur du résultat sur le bord gauche.
                Capsule().fill(outcomeTint).frame(width: 4).padding(.vertical, 14).padding(.leading, 3).opacity(isKnown ? 0.3 : 0.9)
            }
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(isOn ? tint.opacity(0.6) : Theme.stroke, lineWidth: 1))
            .opacity(isKnown ? 0.55 : 1)
            .scaleEffect(isOn ? 1 : 0.985)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityIdentifier("onlineGameRow")
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }

    private var importBar: some View {
        VStack(spacing: 8) {
            Button {
                Task { await model.importSelection(container: modelContext.container) }
            } label: {
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.tintGradient(tint).opacity(model.isImporting ? 0.45 : 1))
                    if model.isImporting {
                        GeometryReader { proxy in
                            Capsule().fill(Theme.tintGradient(tint))
                                .frame(width: max(proxy.size.height, proxy.size.width * model.importProgress))
                                .animation(.easeOut(duration: 0.25), value: model.importProgress)
                        }
                    }
                    HStack(spacing: 8) {
                        if model.isImporting {
                            ProgressView().tint(Theme.background)
                            Text("Importation…")
                        } else {
                            Image(systemName: "square.and.arrow.down.fill")
                            Text("Importer la sélection (\(model.selectedCount))")
                                .contentTransition(.numericText())
                        }
                    }
                    .font(.headline)
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity)
                }
                .frame(height: 54)
                .clipShape(Capsule())
                .glow(tint, radius: 14, isActive: model.canImport)
                .opacity(model.canImport || model.isImporting ? 1 : 0.4)
            }
            .buttonStyle(.pressable)
            .disabled(!model.canImport)
            .accessibilityIdentifier("onlineImport")
            .animation(.snappy, value: model.selectedCount)
            Button("Changer de pseudo") { model.backToForm() }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10).padding(.bottom, 8)
        .frame(maxWidth: Theme.readableWidth)
        .frame(maxWidth: .infinity)
        .background { bottomFade }
    }

    // MARK: Bilan

    private var done: some View {
        OnlineDoneView(
            added: model.added, duplicates: model.duplicates, tint: tint, canAnalyze: model.newestPGN != nil && model.added > 0,
            onAnalyze: { if let pgn = model.newestPGN { onAnalyze(pgn) } },
            onLibrary: { onOpenLibrary(model.libraryScope) }, onMore: { model.backToForm() }
        )
    }
}

// MARK: - Éléments animés

/// Le disque du joueur : son initiale sur un dégradé de la couleur du site, une coche quand le pseudo est valide.
struct OnlineAvatar: View {
    let name: String
    let tint: Color
    var size: CGFloat = 54
    var isValid = false
    var pulses = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle().fill(Theme.tintGradient(tint))
            Text(verbatim: name.first.map { String($0).uppercased() } ?? "?")
                .font(.system(size: size * 0.46, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.background)
                .contentTransition(.interpolate)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if isValid {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: size * 0.34))
                    .foregroundStyle(Theme.accent, Theme.background)
                    .background(Circle().fill(Theme.background).padding(2))
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            }
        }
        .scaleEffect(pulses && pulse ? 1.1 : 1)
        .glow(tint, radius: pulses ? 18 : 8, isActive: true)
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: isValid)
        .animation(.easeInOut(duration: 0.25), value: name.first)
        .onAppear {
            guard pulses else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

/// La progression d'une recherche : une barre qui se remplit (Chess.com : mois lus sur mois à lire) ou, sans mesure possible
/// (Lichess répond d'un bloc), un reflet qui va et vient.
private struct SearchProgressBar: View {
    let tint: Color
    let fraction: Double?
    let animates: Bool
    @State private var sweep = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceElevated)
                if let fraction {
                    Capsule().fill(Theme.tintGradient(tint))
                        .frame(width: max(10, proxy.size.width * fraction))
                        .animation(.easeOut(duration: 0.3), value: fraction)
                } else {
                    Capsule().fill(Theme.tintGradient(tint))
                        .frame(width: proxy.size.width * 0.35)
                        .offset(x: sweep ? proxy.size.width * 0.65 : 0)
                }
            }
        }
        .frame(height: 8)
        .clipShape(Capsule())
        .onAppear {
            guard animates, fraction == nil else { return }
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) { sweep = true }
        }
    }
}

/// Le filtre de dates de la liste : du … au … (jours inclus), appliqué aux parties déjà chargées.
private struct OnlineDatesSheet: View {
    let tint: Color
    let onApply: (Date?, Date?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var from: Date
    @State private var to: Date

    init(tint: Color, from: Date?, to: Date?, onApply: @escaping (Date?, Date?) -> Void) {
        self.tint = tint
        self.onApply = onApply
        _from = State(initialValue: from ?? Calendar.current.date(byAdding: .month, value: -1, to: .now) ?? .now)
        _to = State(initialValue: to ?? .now)
    }

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 8) {
                Image(systemName: "calendar").foregroundStyle(tint)
                Text("Dates").font(.headline).foregroundStyle(Theme.textPrimary)
            }
            .padding(.top, 8)
            OnlineDateRangeCard(from: $from, to: $to, tint: tint)
            HStack(spacing: 12) {
                Button {
                    onApply(nil, nil); dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 54, height: 54)
                        .background(Theme.surfaceElevated, in: Circle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(Text("Effacer"))
                .accessibilityIdentifier("onlineSheetClear")
                Button {
                    onApply(min(from, to), max(from, to)); dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark")
                        Text("Appliquer")
                    }
                    .font(.headline).foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity).frame(height: 54)
                    .background(Capsule().fill(Theme.tintGradient(tint)))
                    .glow(tint, radius: 12, isActive: true)
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("onlineSheetApply")
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .appBackground()
        .presentationDetents([.large])
    }
}

/// Une puce qui se RÉDUIT À SON ICÔNE tant qu'elle n'est pas choisie et se déploie avec son nom quand elle l'est : une rangée de
/// filtres tient sur l'écran et se lit d'un coup d'œil (03/12/2026). Le nom reste l'étiquette d'accessibilité.
struct OnlineIconChip: View {
    var icon: String?
    /// Une pastille pleine (blanche ou noire) à la place de l'icône : les puces de couleur.
    var disc: Color?
    /// Un libellé traduit (clé du catalogue) ou un texte déjà composé (« 12 mars – 4 déc. »).
    private let label: Text
    let tint: Color
    let isSelected: Bool
    let action: () -> Void

    init(icon: String? = nil, disc: Color? = nil, label: LocalizedStringKey, tint: Color, isSelected: Bool, action: @escaping () -> Void) {
        self.icon = icon; self.disc = disc; self.tint = tint; self.isSelected = isSelected; self.action = action
        self.label = Text(label)
    }

    init(icon: String? = nil, labelText: String, tint: Color, isSelected: Bool, action: @escaping () -> Void) {
        self.icon = icon; self.disc = nil; self.label = Text(verbatim: labelText); self.tint = tint; self.isSelected = isSelected; self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let disc {
                    Circle().fill(disc).frame(width: 16, height: 16)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.75), lineWidth: 1))
                } else if let icon {
                    Image(systemName: icon).font(.subheadline.weight(.bold))
                }
                if isSelected {
                    label
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        .transition(.opacity.combined(with: .scale(scale: 0.5, anchor: .leading)))
                }
            }
            .foregroundStyle(isSelected ? Theme.background : tint)
            .padding(.horizontal, isSelected ? 14 : 0)
            .frame(minWidth: 42, minHeight: 38)
            .background {
                Capsule().fill(isSelected ? AnyShapeStyle(Theme.tintGradient(tint)) : AnyShapeStyle(tint.opacity(0.12)))
            }
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : tint.opacity(0.3), lineWidth: 1))
            .glow(tint, radius: 8, isActive: isSelected)
            // 42 × 38 points au repos : la zone de toucher en fait 44 de côté (31/12/2026).
            .tapTargetInset(horizontal: 1, vertical: 3)
        }
        .buttonStyle(.pressable)
        .tapTargetOutset(horizontal: 1, vertical: 3)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .sensoryFeedback(.selection, trigger: isSelected)
        .animation(.spring(response: 0.38, dampingFraction: 0.74), value: isSelected)
    }
}

/// La période en deux tuiles — jour en grand, mois et année dessous — reliées par une flèche qui dit combien de jours elles couvrent.
/// Un toucher sur une tuile déplie le calendrier dessous ; choisir « Du » passe à « Au », choisir « Au » referme.
struct OnlineDateRangeCard: View {
    enum Edge { case from, to }

    @Binding var from: Date
    @Binding var to: Date
    let tint: Color
    @State private var editing: Edge?

    private var days: Int {
        let calendar = Calendar.current
        let low = calendar.startOfDay(for: min(from, to)), high = calendar.startOfDay(for: max(from, to))
        return (calendar.dateComponents([.day], from: low, to: high).day ?? 0) + 1
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                tile(.from, title: "Du", icon: "calendar", date: from, identifier: "onlineDateFrom")
                VStack(spacing: 4) {
                    Image(systemName: "arrow.forward")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Theme.background)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Theme.tintGradient(tint)))
                        .glow(tint, radius: 8, isActive: true)
                    Text("\(days) j")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(tint)
                        .contentTransition(.numericText())
                }
                .animation(.snappy, value: days)
                tile(.to, title: "Au", icon: "calendar.badge.checkmark", date: to, identifier: "onlineDateTo")
            }
            if let editing {
                DatePicker("", selection: editing == .from ? $from : $to, in: ...Date.now, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .tint(tint)
                    .padding(8)
                    .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
                    .id(editing)
                    .accessibilityIdentifier("onlineCalendar")
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: editing)
        // Un jour choisi : « Du » enchaîne sur « Au », « Au » referme.
        .onChange(of: from) { _, _ in if editing == .from { editing = .to } }
        .onChange(of: to) { _, _ in if editing == .to { editing = nil } }
    }

    private func tile(_ edge: Edge, title: LocalizedStringKey, icon: String, date: Date, identifier: String) -> some View {
        let isActive = editing == edge
        return Button {
            editing = isActive ? nil : edge
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: icon).font(.caption.weight(.semibold)).foregroundStyle(tint)
                    Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                }
                Text(date, format: .dateTime.day())
                    .font(.system(size: 36, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                    .contentTransition(.numericText())
                Text(date, format: .dateTime.month(.abbreviated).year())
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
                    .contentTransition(.numericText())
            }
            .animation(.snappy, value: date)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(tint.opacity(isActive ? 0.22 : 0.10), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(isActive ? tint : tint.opacity(0.35), lineWidth: isActive ? 2 : 1))
            .glow(tint, radius: 10, isActive: isActive)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(date, format: .dateTime.day().month().year()))
        .accessibilityIdentifier(identifier)
    }
}

/// La jauge gagnées / nulles / perdues : trois tronçons qui se déploient à l'apparition.
private struct ResultGauge: View {
    let wins: Int
    let draws: Int
    let losses: Int
    let count: Int
    @State private var grown = false

    var body: some View {
        let total = max(wins + draws + losses, 1)
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    segment(wins, total, proxy.size.width, Theme.accent)
                    segment(draws, total, proxy.size.width, Theme.warning)
                    segment(losses, total, proxy.size.width, Theme.danger)
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())
            HStack(spacing: 12) {
                legend(wins, "+", Theme.accent)
                legend(draws, "=", Theme.warning)
                legend(losses, "−", Theme.danger)
                Spacer(minLength: 0)
                Text("\(count) parties").font(.caption).foregroundStyle(Theme.textTertiary)
            }
        }
        .onAppear { withAnimation(.spring(response: 0.9, dampingFraction: 0.8).delay(0.15)) { grown = true } }
    }

    @ViewBuilder
    private func segment(_ count: Int, _ total: Int, _ width: CGFloat, _ tint: Color) -> some View {
        if count > 0 {
            Capsule().fill(tint).frame(width: grown ? max(6, width * CGFloat(count) / CGFloat(total)) : 6)
        }
    }

    private func legend(_ count: Int, _ symbol: String, _ tint: Color) -> some View {
        HStack(spacing: 4) {
            Text(verbatim: symbol).font(.caption.weight(.bold).monospaced()).foregroundStyle(tint)
            Text("\(count)").font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.textSecondary)
        }
    }
}

/// Le bilan : une coche qui se dessine, deux nombres qui montent, des boutons qui arrivent l'un après l'autre.
private struct OnlineDoneView: View {
    let added: Int
    let duplicates: Int
    let tint: Color
    let canAnalyze: Bool
    let onAnalyze: () -> Void
    let onLibrary: () -> Void
    let onMore: () -> Void

    @State private var drawn = false
    @State private var shownAdded = 0
    @State private var shownDuplicates = 0
    @State private var buttonsIn = false

    var body: some View {
        VStack(spacing: 26) {
            Spacer()
            ZStack {
                Circle().fill(Theme.accent.opacity(0.14)).frame(width: 132, height: 132)
                    .scaleEffect(drawn ? 1 : 0.4)
                Circle().trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 112, height: 112)
                Checkmark().trim(from: 0, to: drawn ? 1 : 0)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                    .frame(width: 50, height: 38)
            }
            .glow(Theme.accent, radius: 20, isActive: drawn)
            HStack(spacing: 14) {
                statCard(shownAdded, "ajoutées", Theme.accent)
                    .accessibilityIdentifier("onlineAdded")
                if duplicates > 0 { statCard(shownDuplicates, "déjà présentes", Theme.textSecondary) }
            }
            Text("Analysez-les : vos erreurs deviendront des exercices « Mes parties ».")
                .font(.footnote)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
                .opacity(buttonsIn ? 1 : 0)
            VStack(spacing: 10) {
                if canAnalyze {
                    Button(action: onAnalyze) {
                        Label("Analyser la plus récente", systemImage: "chart.xyaxis.line")
                            .font(.headline).foregroundStyle(Theme.background)
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .background(Capsule().fill(Theme.accentGradient))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("onlineAnalyzeNewest")
                    .offset(y: buttonsIn ? 0 : 24).opacity(buttonsIn ? 1 : 0)
                }
                Button(action: onLibrary) {
                    Label("Voir la bibliothèque", systemImage: "books.vertical")
                        .font(.headline).foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(Capsule().fill(Theme.surfaceElevated))
                        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("onlineOpenLibrary")
                .offset(y: buttonsIn ? 0 : 24).opacity(buttonsIn ? 1 : 0)
                .animation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.1), value: buttonsIn)
                Button("Importer d'autres parties", action: onMore)
                    .font(.footnote.weight(.medium)).foregroundStyle(Theme.textSecondary)
                    .opacity(buttonsIn ? 1 : 0)
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: Theme.readableWidth)
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.success, trigger: drawn)
        .task {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) { drawn = true }
            // Les nombres montent d'un trait, au rythme d'un compteur.
            let steps = max(min(added, 24), 1)
            for step in 1...steps {
                try? await Task.sleep(nanoseconds: 35_000_000)
                withAnimation(.snappy(duration: 0.12)) {
                    shownAdded = added * step / steps
                    shownDuplicates = duplicates * step / steps
                }
            }
            shownAdded = added
            shownDuplicates = duplicates
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { buttonsIn = true }
        }
    }

    private func statCard(_ value: Int, _ label: LocalizedStringKey, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(label).font(.footnote.weight(.medium)).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(tint.opacity(0.35), lineWidth: 1))
    }
}

private struct Checkmark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY + rect.height * 0.1))
        path.addLine(to: CGPoint(x: rect.width * 0.38, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}

private extension View {
    /// Entrée en cascade : la ligne glisse et se fond après un petit délai qui croît avec son rang (les premières seulement).
    func staggeredAppear(index: Int) -> some View { modifier(StaggeredAppear(index: index)) }
}

private struct StaggeredAppear: ViewModifier {
    let index: Int
    @State private var shown: Bool
    /// Seules les premières lignes de la liste s'animent à l'arrivée : une ligne créée plus tard, en défilant, apparaîtrait
    /// d'abord invisible (des trous dans la liste, 03/12/2026).
    static let animatedRows = 8

    init(index: Int) {
        self.index = index
        _shown = State(initialValue: index >= Self.animatedRows)
    }

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 18)
            .onAppear {
                guard !shown else { return }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.82).delay(Double(index) * 0.045)) { shown = true }
            }
    }
}

// MARK: - Libellés

extension OnlineSpeed {
    var label: LocalizedStringKey {
        switch self {
        case .bullet: "Bullet"
        case .blitz: "Blitz"
        case .rapid: "Rapide"
        case .classical: "Classique"
        }
    }
    var plainLabel: String {
        switch self {
        case .bullet: LocalizationController.string("Bullet")
        case .blitz: LocalizationController.string("Blitz")
        case .rapid: LocalizationController.string("Rapide")
        case .classical: LocalizationController.string("Classique")
        }
    }
    var icon: String {
        switch self {
        case .bullet: "bolt.fill"
        case .blitz: "flame.fill"
        case .rapid: "timer"
        case .classical: "hourglass"
        }
    }
}

extension OnlinePeriod {
    var label: LocalizedStringKey {
        switch self {
        case .month: "30 jours"
        case .quarter: "3 mois"
        case .half: "6 mois"
        case .year: "1 an"
        case .all: "Tout"
        case .custom: "Dates précises"
        }
    }
}

extension OnlineOutcome {
    var label: LocalizedStringKey {
        switch self {
        case .win: "Gagnées"
        case .draw: "Nulles"
        case .loss: "Perdues"
        }
    }
    var icon: String {
        switch self {
        case .win: "trophy.fill"
        case .draw: "equal.circle.fill"
        case .loss: "flag.fill"
        }
    }
    var symbol: String {
        switch self {
        case .win: "+"
        case .draw: "="
        case .loss: "−"
        }
    }
    var tint: Color {
        switch self {
        case .win: Theme.accent
        case .draw: Theme.warning
        case .loss: Theme.danger
        }
    }
}

extension OnlineGame {
    /// « Blitz · 30 nov. · Sicilian Defense ».
    @MainActor var subtitle: String {
        var parts: [String] = []
        if let speed { parts.append(speed.plainLabel) }
        if let date { parts.append(date.appFormatted(.dateTime.day().month(.abbreviated))) }
        if let opening { parts.append(opening) }
        return parts.joined(separator: " · ")
    }
}
