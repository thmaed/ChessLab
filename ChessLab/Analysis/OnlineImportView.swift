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
        didSet { if provider != oldValue { username = Self.remembered(provider); error = nil } }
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

    private let service: OnlineGamesService
    private let defaults: UserDefaults

    init(service: OnlineGamesService = OnlineGamesService(), defaults: UserDefaults = .standard) {
        self.service = service
        self.defaults = defaults
        username = Self.remembered(.lichess, defaults: defaults)
        #if DEBUG
        // Captures et vérification visuelle : une liste d'exemple, sans réseau (Debug seulement).
        if CommandLine.arguments.contains("-onlineImportSample") {
            username = "Mohammed77"
            receive(OnlineGameParser.games(fromPGN: Self.debugSample, username: "Mohammed77"), existing: [])
            phase = .list
        }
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

    var visible: [OnlineGame] { filter.apply(to: games) }
    var canSearch: Bool { provider.isValid(username: username.trimmingCharacters(in: .whitespaces)) && phase != .loading }
    var selectedCount: Int { visible.filter { selected.contains($0.id) }.count }
    var canImport: Bool { selectedCount > 0 && !isImporting }
    var selectableCount: Int { visible.filter { !known.contains($0.id) }.count }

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
        do {
            let found = try await service.games(provider: provider, username: name)
            let existing = Set(((try? context.fetch(FetchDescriptor<GameRecord>())) ?? []).compactMap { $0.pgn.flatMap(GameLibraryService.signature(ofPGN:)) })
            receive(found, existing: existing)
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
    }

    /// Les parties trouvées : celles dont la signature est déjà en bibliothèque ne se cochent pas.
    func receive(_ found: [OnlineGame], existing: Set<String>) {
        games = found
        known = Set(found.filter { game in GameLibraryService.signature(ofPGN: PGNSanitizer.sanitize(game.pgn)).map(existing.contains) ?? false }.map(\.id))
        filter = OnlineGameFilter()
        defaults.set(username.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Self.defaultsPrefix + provider.rawValue)
        resetSelection()
    }

    static func message(for error: OnlineGamesError, provider: OnlineProvider) -> String {
        switch error {
        case .invalidUsername: return LocalizationController.string("Ce pseudo n'est pas valide.")
        case .notFound: return LocalizationController.string("Aucun joueur de ce nom sur %@.", provider.displayName)
        case .rateLimited: return LocalizationController.string("Trop de requêtes : réessayez dans une minute.")
        case .unreachable: return LocalizationController.string("Impossible de joindre %@. Vérifiez votre connexion.", provider.displayName)
        case .noGames: return LocalizationController.string("Aucune partie récente trouvée pour ce pseudo.")
        }
    }

    func backToForm() { phase = .form; error = nil }

    func importSelection(container: ModelContainer) async {
        let chosen = visible.filter { selected.contains($0.id) }
        guard !chosen.isEmpty, !isImporting else { return }
        isImporting = true
        defer { isImporting = false }
        // Le pseudo est retenu : le camp de chaque partie importée se reconnaît ensuite sans question.
        PlayerIdentity.addName(username.trimmingCharacters(in: .whitespacesAndNewlines))
        let outcome = await GameLibraryService.importPGNCollection(text: chosen.map(\.pgn).joined(separator: "\n\n"), container: container)
        added = outcome.imported
        duplicates = outcome.duplicates
        newestPGN = chosen.first.map { PGNSanitizer.sanitize($0.pgn) }
        phase = .done
    }
}

struct OnlineImportView: View {
    let onOpenLibrary: () -> Void
    let onAnalyze: (String) -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var model = OnlineImportViewModel()
    @FocusState private var usernameFocused: Bool

    var body: some View {
        Group {
            switch model.phase {
            case .form, .loading: form
            case .list: list
            case .done: done
            }
        }
        .appBackground()
        .navigationTitle("Importer en ligne")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .animation(Theme.gentle, value: model.phase)
    }

    // MARK: Formulaire

    private var usernamePlaceholder: LocalizedStringKey {
        model.provider == .lichess ? "Votre pseudo Lichess" : "Votre pseudo Chess.com"
    }

    private var tint: Color { model.provider == .lichess ? Theme.info : Theme.accent }

    private var form: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack(spacing: 12) {
                    ForEach(OnlineProvider.allCases) { provider in providerCard(provider) }
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text("Pseudo")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                    TextField(usernamePlaceholder, text: $model.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .focused($usernameFocused)
                        .onSubmit { search() }
                        .font(.title3.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(14)
                        .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(usernameFocused ? tint : Theme.stroke, lineWidth: 1.5))
                        .accessibilityIdentifier("onlineUsername")
                    if let error = model.error {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(Theme.warning)
                            .accessibilityIdentifier("onlineError")
                    }
                }
                Button(action: search) {
                    HStack(spacing: 8) {
                        if model.phase == .loading {
                            ProgressView().tint(Theme.background)
                            Text("Recherche des parties…")
                        } else {
                            Image(systemName: "magnifyingglass")
                            Text("Chercher mes parties")
                        }
                    }
                    .font(.headline)
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(Theme.tintGradient(tint)))
                    .opacity(model.canSearch || model.phase == .loading ? 1 : 0.4)
                }
                .buttonStyle(.pressable)
                .disabled(!model.canSearch)
                .accessibilityIdentifier("onlineSearch")
                // La promesse, dite avant le geste : ce qui part, et vers qui.
                Label {
                    Text("Contacte \(model.provider.host) : seul le pseudo est envoyé. Rien d'autre ne quitte l'appareil, et une fois les parties importées, tout fonctionne sans réseau.")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lock.fill").font(.caption).foregroundStyle(Theme.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func providerCard(_ provider: OnlineProvider) -> some View {
        let isSelected = model.provider == provider
        let color = provider == .lichess ? Theme.info : Theme.accent
        return Button {
            model.provider = provider
        } label: {
            VStack(spacing: 10) {
                Text(provider == .lichess ? "♞" : "♟\u{FE0E}")
                    .font(.system(size: 30))
                    .foregroundStyle(isSelected ? Theme.background : color)
                    .frame(width: 56, height: 56)
                    .background {
                        RoundedRectangle(cornerRadius: 17, style: .continuous)
                            .fill(isSelected ? AnyShapeStyle(Theme.tintGradient(color)) : AnyShapeStyle(color.opacity(0.14)))
                    }
                Text(verbatim: provider.displayName)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(isSelected ? color.opacity(0.12) : Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(isSelected ? color : Theme.stroke, lineWidth: isSelected ? 2 : 1))
            .glow(color, radius: 10, isActive: isSelected)
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier(provider == .lichess ? "onlineProviderLichess" : "onlineProviderChessCom")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func search() {
        guard model.canSearch else { return }
        usernameFocused = false
        Task { await model.search(in: modelContext) }
    }

    // MARK: Liste

    private var list: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 10) {
                    filters
                    HStack {
                        Text(verbatim: "\(model.provider.displayName) · \(model.username)")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                        Spacer()
                        Button(model.selectedCount == model.selectableCount ? "Aucune" : "Tout sélectionner") {
                            model.selectAll(model.selectedCount != model.selectableCount)
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(tint)
                        .accessibilityIdentifier("onlineSelectAll")
                    }
                    .padding(.top, 4)
                    ForEach(model.visible) { game in row(game) }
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
            }
            importBar
        }
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(label: "Toutes", tint: tint, isSelected: model.filter.speed == nil) { model.setFilter(speed: nil) }
                    ForEach(OnlineSpeed.allCases) { speed in
                        FilterChip(label: speed.label, icon: speed.icon, tint: tint, isSelected: model.filter.speed == speed) {
                            model.setFilter(speed: model.filter.speed == speed ? nil : speed)
                        }
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(label: "Tous résultats", tint: tint, isSelected: model.filter.outcome == nil) { model.setFilter(outcome: nil) }
                    ForEach(OnlineOutcome.allCases) { outcome in
                        FilterChip(label: outcome.label, tint: outcome.tint, isSelected: model.filter.outcome == outcome) {
                            model.setFilter(outcome: model.filter.outcome == outcome ? nil : outcome)
                        }
                    }
                }
            }
        }
        .accessibilityIdentifier("onlineFilters")
    }

    private func row(_ game: OnlineGame) -> some View {
        let isKnown = model.known.contains(game.id)
        let isOn = model.selected.contains(game.id)
        return Button { model.toggle(game) } label: {
            HStack(spacing: 12) {
                // Le côté qu'on jouait : un disque de la couleur de ses pièces.
                Circle()
                    .fill(game.userIsWhite ? Color.white : Color.black)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: game.opponent)
                        .font(.headline)
                        .foregroundStyle(isKnown ? Theme.textTertiary : Theme.textPrimary)
                        .lineLimit(1)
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
                        .frame(width: 30, height: 26)
                        .background(outcome.tint.opacity(0.16), in: Capsule())
                }
                if isKnown {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.textTertiary)
                        .accessibilityLabel(Text("Déjà dans la bibliothèque"))
                } else {
                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isOn ? tint : Theme.textTertiary)
                }
            }
            .padding(12)
            .background(isOn ? tint.opacity(0.10) : Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(isOn ? tint.opacity(0.6) : Theme.stroke, lineWidth: 1))
            .opacity(isKnown ? 0.6 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("onlineGameRow")
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }

    private var importBar: some View {
        VStack(spacing: 8) {
            Button {
                Task { await model.importSelection(container: modelContext.container) }
            } label: {
                Text("Importer la sélection (\(model.selectedCount))")
                    .font(.headline)
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(Theme.tintGradient(tint)))
                    .opacity(model.canImport ? 1 : 0.4)
            }
            .buttonStyle(.pressable)
            .disabled(!model.canImport)
            .accessibilityIdentifier("onlineImport")
            Button("Changer de pseudo") { model.backToForm() }
                .font(.footnote.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 10).padding(.bottom, 8)
        .background(Theme.background.opacity(0.96).ignoresSafeArea(edges: .bottom))
    }

    // MARK: Bilan

    private var done: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(Theme.accent)
            VStack(spacing: 6) {
                Text("Ajoutées à la bibliothèque : \(model.added)")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityIdentifier("onlineAdded")
                if model.duplicates > 0 {
                    Text("Déjà présentes : \(model.duplicates)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
                Text("Analysez-les : vos erreurs deviendront des exercices « Mes parties ».")
                    .font(.footnote)
                    .foregroundStyle(Theme.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }
            VStack(spacing: 10) {
                if let pgn = model.newestPGN, model.added > 0 {
                    Button { onAnalyze(pgn) } label: {
                        Label("Analyser la plus récente", systemImage: "chart.xyaxis.line")
                            .font(.headline)
                            .foregroundStyle(Theme.background)
                            .frame(maxWidth: .infinity).padding(.vertical, 15)
                            .background(Capsule().fill(Theme.accentGradient))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("onlineAnalyzeNewest")
                }
                Button(action: onOpenLibrary) {
                    Label("Voir la bibliothèque", systemImage: "books.vertical")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(Capsule().fill(Theme.surfaceElevated))
                        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("onlineOpenLibrary")
                Button("Importer d'autres parties") { model.backToForm() }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: Theme.readableWidth)
        .frame(maxWidth: .infinity)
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

extension OnlineOutcome {
    var label: LocalizedStringKey {
        switch self {
        case .win: "Gagnées"
        case .draw: "Nulles"
        case .loss: "Perdues"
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
    var subtitle: String {
        var parts: [String] = []
        if let speed { parts.append(speed.plainLabel) }
        if let date { parts.append(date.formatted(.dateTime.day().month(.abbreviated))) }
        if let opening { parts.append(opening) }
        return parts.joined(separator: " · ")
    }
}
