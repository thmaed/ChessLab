import SwiftData
import SwiftUI

/// L'entrée de « Coup de maître » : de quoi jouer TOUT DE SUITE, et une bibliothèque rangée en onglets.
///
/// Refonte du 29/11/2026 (« moderne, épuré, efficace ») : la carte « À jouer » (la partie à la une, ou une autre tirée
/// d'un geste), la recherche, puis UN onglet à la fois — Célèbres, Maîtres, Toutes (avec les filtres), Les vôtres —
/// au lieu de carrousels empilés. Les parties déjà jouées sont MASQUÉES par défaut : la pastille « Masquer les jouées »
/// au-dessus de chaque liste, d'un toucher (le menu de la barre du premier jet était « un peu complexe »), retenue ;
/// mémoire = vos essais, synchronisés par iCloud. UNE couleur d'accent, l'or du module ; contenu centré et
/// borné en largeur. Pendant Android : `GuessTheMoveExplorerScreen.kt`.
struct GuessTheMoveExplorerView: View {
    /// Une partie à ouvrir d'emblée dans les réglages (action « Deviner les coups » de la bibliothèque).
    var initialPGN: String?
    let onStart: (String, GuessTheMove.Settings) -> Void
    /// Reprendre une partie interrompue (01/12/2026), avec ses propres réglages.
    var onResume: (GuessProgress) -> Void = { _ in }
    /// Les statistiques détaillées (01/12/2026), en touchant les chiffres de l'en-tête.
    var onOpenStats: () -> Void = {}

    @Query(filter: #Predicate<GameRecord> { $0.modeRaw == "imported" }, sort: \GameRecord.playedAt, order: .reverse)
    private var imported: [GameRecord]
    /// Vos essais : le meilleur score de chaque partie, et la MÉMOIRE des parties jouées.
    @Query private var attempts: [GuessAttemptRecord]

    enum Tab: String, CaseIterable, Identifiable {
        case famous, masters, all, yours
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .famous: "Célèbres"
            case .masters: "Maîtres"
            case .all: "Toutes"
            case .yours: "Les vôtres"
            }
        }
    }

    @AppStorage("guess.explorerTab") private var tabRaw = Tab.famous.rawValue
    /// Ne plus proposer les parties déjà jouées (29/11/2026, demande de l'utilisateur) : masquées des listes.
    @AppStorage(GuessTheMoveExplorerView.hidePlayedKey) private var hidePlayed = true
    static let hidePlayedKey = "guess.hidePlayed"

    @State private var filter = MasterGameLibrary.Filter()
    /// Les filtres de « Vos parties » (02/12/2026) : source, compte, résultat, cadence, ouverture ; la recherche d'en haut les complète.
    @State private var ownFilter = OwnGamesFilter()
    /// La partie en cours dont la croix est ARMÉE (02/12/2026) : un premier toucher la rend rouge plein, un second abandonne.
    /// Elle se désarme seule au bout de trois secondes. Toutes d'un coup : la confirmation ci-dessous.
    @State private var armedAbandon: String?
    @State private var confirmsAbandonAll = false
    @State private var ownInfos: [PersistentIdentifier: OwnGameInfo] = [:]
    @State private var setup: SetupRequest?
    @State private var didOpenInitial = false
    /// « Une autre » : une partie tirée au sort à la place de celle à la une.
    @State private var drawn: MasterGame?
    @State private var showsAllInProgress = false
    private static let inProgressShown = 3

    private let games = MasterGameLibrary.games
    private static let topID = "guess_top"
    /// Calculés UNE fois : le recueil est figé.
    private static let allPlayers = MasterGameLibrary.players(in: MasterGameLibrary.games)
    /// Les parties à surnom traduit d'abord (« La partie immortelle »), puis les autres, chacune par année.
    private static let allFamous = MasterGameLibrary.games.filter(\.isFamous)
        .sorted { ($0.nickname == nil ? 1 : 0, $0.year ?? 0) < ($1.nickname == nil ? 1 : 0, $1.year ?? 0) }
    private var tab: Tab { Tab(rawValue: tabRaw) ?? .famous }
    /// Les parties interrompues (01/12/2026), propres à l'appareil.
    private var progressStore: GuessProgressStore { .shared }
    /// Les parties du recueil par clé de score, pour retrouver celle d'une partie interrompue.
    private static let gamesByKey: [String: MasterGame] = Dictionary(
        MasterGameLibrary.games.map { (MasterGameLibrary.scoreKey($0), $0) }, uniquingKeysWith: { first, _ in first })
    private var bestScores: [String: GuessScores.Best] { GuessScores.best(of: attempts) }
    private var accent: Color { Theme.gold }

    var body: some View {
        let scores = bestScores
        ScrollViewReader { proxy in
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                Color.clear.frame(height: 0).id(Self.topID)
                if isInSubpage {
                    searchField
                    filters
                    gameList(filter.results(in: games), scores: scores, counted: true)
                } else {
                    header
                    if let game = drawn ?? MasterGameLibrary.featured(in: games, played: scores) {
                        playNowCard(game, isDrawn: drawn != nil, scores: scores)
                    }
                    if !progressStore.entries.isEmpty { inProgressSection }
                    searchField
                    tabBar
                    tabContent(scores: scores)
                }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        // Une autre liste s'ouvre EN HAUT (retour de l'utilisateur, 29/11/2026) ; une lettre de plus dans la
        // recherche ne fait pas sauter la page.
        .onChange(of: filter) { old, new in
            if !MasterGameLibrary.isTyping(from: old, to: new) { proxy.scrollTo(Self.topID, anchor: .top) }
        }
        }
        .task { MasterPortraits.prewarm(Self.allPlayers.map(\.name)) }
        .task(id: imported.count) { ownInfos = Dictionary(uniqueKeysWithValues: imported.map { ($0.persistentModelID, OwnGameInfo(white: $0.whiteName, black: $0.blackName, result: $0.resultRaw, tags: $0.tags, pgn: $0.pgn ?? "")) }) }
        .appBackground()
        .navigationTitle("Coup de maître")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        // Depuis les parties d'un maître ou une recherche, la flèche ramène à l'accueil du module, pas à celui de
        // l'app (retour de l'utilisateur, 28/11/2026). Un second retour quitte le module.
        .navigationBarBackButtonHidden(isInSubpage)
        .toolbar {
            if isInSubpage {
                ToolbarItem(placement: .topBarLeading) {
                    Button { backToExplorerHome() } label: {
                        Image(systemName: "chevron.backward").font(.body.weight(.semibold))
                    }
                    .accessibilityLabel(Text("Retour"))
                    .accessibilityIdentifier("guess_back")
                }
            }
        }
        .sheet(item: $setup) { request in
            GuessSetupSheet(request: request, progress: progressStore.progress(for: GuessScores.key(pgn: request.pgn)),
                            onResume: { progress in
                setup = nil
                onResume(progress)
            }) { settings in
                setup = nil
                drawn = nil
                onStart(request.pgn, settings)
            }
            .presentationDetents([.height(progressStore.progress(for: GuessScores.key(pgn: request.pgn)) == nil ? 420 : 495), .large])
        }
        .onAppear {
            guard !didOpenInitial, let initialPGN else { return }
            didOpenInitial = true
            setup = SetupRequest(pgn: initialPGN)
        }
        // Un maître appartient à UNE époque : le menu « Époque » disparaît avec lui (retour du 28/11/2026).
        .onChange(of: filter.player) { _, player in
            if player != nil { filter.era = nil }
        }
    }

    /// Une sous-page : une recherche tapée ou un maître touché. Les filtres de l'onglet « Toutes » n'en font pas une.
    private var isInSubpage: Bool { !filter.query.isEmpty || filter.player != nil }

    private func backToExplorerHome() {
        withAnimation(Theme.gentle) {
            filter.query = ""
            filter.player = nil
        }
    }

    private func isPlayed(_ game: MasterGame, in scores: [String: GuessScores.Best]) -> Bool {
        !scores.isEmpty && scores[MasterGameLibrary.scoreKey(game)] != nil
    }

    // MARK: En-tête et carte « À jouer »

    /// Vos chiffres dès la première partie (le détail est dans Progression) ; avant, une phrase pour dire le jeu.
    @ViewBuilder
    private var header: some View {
        if let stats = GuessStats.compute(attempts) {
            Button(action: onOpenStats) {
                // Une CARTE TEINTE, comme une tuile de l'accueil (01/12/2026) : voile et liseré de l'or, chiffres en or clair,
                // chevron dans un rond plein. Le seul indice était un petit chevron gris ; la couleur dit « touchez-moi »
                // sans une ligne de texte.
                HStack(spacing: 4) {
                    statFigure("\(stats.games)", stats.games == 1 ? "partie jouée" : "parties jouées")
                    statFigure("\(stats.moves)", "coups devinés")
                    statFigure("\(stats.percent) %", "des points")
                    if let record = stats.record { statFigure("\(record) %", "record") }
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundStyle(Theme.background)
                        .frame(width: 30, height: 30)
                        .background(accent, in: Circle())
                        .padding(.leading, 2)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 12)
                .padding(.leading, 6)
                .padding(.trailing, 10)
                .background {
                    ZStack {
                        Theme.cardGradient
                        LinearGradient(colors: [accent.opacity(0.30), accent.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(
                        LinearGradient(colors: [accent.opacity(0.48), Theme.stroke], startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Toutes les statistiques"))
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("guess_stats")
        } else {
            Text("Rejouez une partie de maître en cachant la suite, et devinez chaque coup. Stockfish dit si votre coup valait celui du maître.")
                .font(.subheadline).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
        }
    }

    private func statFigure(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value)
                .font(.title3.weight(.bold).monospacedDigit()).foregroundStyle(accent.lightened(by: 0.45))
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label)
                .font(.caption2).foregroundStyle(Theme.textTertiary)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    /// De quoi jouer tout de suite : la partie à la une (jamais une partie déjà jouée), ou une autre tirée au sort.
    private func playNowCard(_ game: MasterGame, isDrawn: Bool, scores: [String: GuessScores.Best]) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Button { setup = SetupRequest(game: game) } label: { GuessThumbnail(fen: game.thumbFEN, size: 124) }
                .buttonStyle(.pressable)
            VStack(alignment: .leading, spacing: 5) {
                Text(isDrawn ? LocalizedStringKey("Suggestion") : LocalizedStringKey("À la une"))
                    .font(.caption2.weight(.heavy)).tracking(1.2).textCase(.uppercase)
                    .foregroundStyle(accent)
                Text(GuessGameTitle.title(game))
                    .font(.headline).foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.leading).lineLimit(2)
                // Sous un surnom, les joueurs ; sinon le titre les donne déjà : le tournoi.
                Text(verbatim: game.nickname != nil ? GuessGameTitle.players(game) : (game.event ?? GuessGameTitle.players(game)))
                    .font(.subheadline).foregroundStyle(Theme.textSecondary).lineLimit(2)
                Text(verbatim: GuessGameTitle.place(game))
                    .font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
                Spacer(minLength: 6)
                HStack(spacing: 8) {
                    Button { setup = SetupRequest(game: game) } label: {
                        Label("Jouer", systemImage: "play.fill")
                            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                            .padding(.horizontal, 18).padding(.vertical, 9)
                            .background(Theme.tintGradient(accent), in: Capsule())
                            .tapTargetInset(vertical: 4)
                    }
                    .buttonStyle(.pressable)
                    .tapTargetOutset(vertical: 4)
                    .accessibilityIdentifier("guess_featured")
                    Button {
                        withAnimation(Theme.gentle) {
                            drawn = MasterGameLibrary.suggestion(in: games, played: scores, excluding: game)
                        }
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.subheadline.weight(.bold)).foregroundStyle(accent)
                            .frame(width: 38, height: 38)
                            .background(accent.opacity(0.14), in: Circle())
                            .tapTargetInset(horizontal: 3, vertical: 3)
                    }
                    .buttonStyle(.pressable)
                    .tapTargetOutset(horizontal: 3, vertical: 3)
                    .accessibilityLabel(Text("Une autre"))
                    .accessibilityIdentifier("guess_shuffle")
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(accent.opacity(0.30), lineWidth: 1))
        .padding(.horizontal, 16)
        .id(game.id)
        .transition(.opacity)
    }

    // MARK: Parties en cours (01/12/2026)

    /// Les parties interrompues, les plus récentes d'abord : un toucher les reprend là où elles en étaient ; un appui
    /// long les abandonne.
    private var inProgressSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("En cours")
                    .font(.caption.weight(.bold)).textCase(.uppercase).tracking(0.8)
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
                // Plusieurs parties qui s'accumulent : de quoi les abandonner d'un geste.
                if progressStore.entries.count > 1 {
                    Button("Tout abandonner") { confirmsAbandonAll = true }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.danger)
                        .accessibilityIdentifier("guess_abandonAll")
                }
            }
            .padding(.horizontal, 20)
            VStack(spacing: 8) {
                // Trois d'abord, pour ne pas repousser la bibliothèque sous le pli ; les autres d'un toucher.
                let entries = progressStore.entries
                ForEach(showsAllInProgress ? entries : Array(entries.prefix(Self.inProgressShown))) { progress in
                    HStack(spacing: 8) {
                        Button { onResume(progress) } label: { inProgressRow(progress) }
                            .buttonStyle(.pressable)
                            .contextMenu {
                                Button(role: .destructive) {
                                    withAnimation(Theme.gentle) { progressStore.remove(key: progress.key) }
                                } label: {
                                    Label("Abandonner cette partie", systemImage: "trash")
                                }
                            }
                            .accessibilityIdentifier("guess_inProgress")
                        // Une croix VISIBLE, à DEUX temps : le premier toucher l'arme (rouge plein, croix blanche, plus grande),
                        // le second abandonne — sans menu.
                        let armed = armedAbandon == progress.key
                        Button {
                            if armed {
                                armedAbandon = nil
                                withAnimation(Theme.gentle) { progressStore.remove(key: progress.key) }
                            } else {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { armedAbandon = progress.key }
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font((armed ? Font.subheadline : .caption).weight(.heavy))
                                .foregroundStyle(armed ? Color.white : Theme.danger)
                                .frame(width: armed ? 40 : 30, height: armed ? 40 : 30)
                                .background(armed ? Theme.danger : Theme.danger.opacity(0.14), in: Circle())
                                .overlay(Circle().strokeBorder(armed ? Color.white.opacity(0.85) : Theme.danger.opacity(0.35), lineWidth: armed ? 2 : 1))
                                .shadow(color: armed ? Theme.danger.opacity(0.55) : .clear, radius: 8)
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel(Text("Abandonner cette partie"))
                        .accessibilityIdentifier(armed ? "guess_abandon_confirm" : "guess_abandon")
                    }
                    .transition(.asymmetric(insertion: .opacity, removal: .move(edge: .trailing).combined(with: .opacity)))
                }
                if entries.count > Self.inProgressShown, !showsAllInProgress {
                    Button {
                        withAnimation(Theme.gentle) { showsAllInProgress = true }
                    } label: {
                        Text("Voir les \(entries.count) parties en cours")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(accent)
                            .frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("guess_inProgressAll")
                }
            }
            .padding(.horizontal, 16)
            .animation(Theme.gentle, value: progressStore.entries.count)
        }
        // Une croix armée se désarme seule : on ne reste pas « prêt à abandonner » indéfiniment.
        .task(id: armedAbandon) {
            guard armedAbandon != nil else { return }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { withAnimation(Theme.gentle) { armedAbandon = nil } }
        }
        .confirmationDialog(
            "Abandonner les \(progressStore.entries.count) parties en cours ?",
            isPresented: $confirmsAbandonAll,
            titleVisibility: .visible
        ) {
            Button("Tout abandonner", role: .destructive) { withAnimation(Theme.gentle) { progressStore.removeAll() } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Vos réponses déjà données seront perdues.")
        }
    }

    private func inProgressRow(_ progress: GuessProgress) -> some View {
        let game = Self.gamesByKey[progress.key]
        return HStack(spacing: 12) {
            if let game {
                GuessThumbnail(fen: game.thumbFEN, size: 52)
            } else {
                ImportedThumbnail(pgn: progress.pgn, size: 52)
            }
            VStack(alignment: .leading, spacing: 3) {
                Group {
                    if let game {
                        Text(GuessGameTitle.title(game))
                    } else {
                        let headers = MasterGameLibrary.headers(of: progress.pgn)
                        Text(verbatim: "\(MasterGameLibrary.surname(headers["White"] ?? "?")) – \(MasterGameLibrary.surname(headers["Black"] ?? "?"))")
                    }
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                Text(GuessProgressText.status(progress))
                    .font(.caption.monospacedDigit()).foregroundStyle(Theme.textTertiary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: "play.fill")
                .font(.footnote.weight(.bold)).foregroundStyle(Theme.background)
                .frame(width: 30, height: 30)
                .background(Theme.tintGradient(accent), in: Circle())
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(accent.opacity(0.30), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Recherche, onglets, filtres — un seul style, une seule teinte

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.textTertiary)
            TextField("Joueur, tournoi, ouverture, année", text: $filter.query)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("guess_search")
            if !filter.query.isEmpty {
                Button { filter.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.textTertiary)
                }
                .accessibilityLabel("Effacer")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(Theme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    /// Les onglets : une pastille d'or glisse sous l'onglet choisi.
    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases) { item in
                Button {
                    withAnimation(Theme.gentle) { tabRaw = item.rawValue }
                } label: {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tab == item ? Theme.background : Theme.textSecondary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background {
                            if tab == item { Capsule().fill(Theme.tintGradient(accent)) }
                        }
                        .tapTargetInset(vertical: 5)
                }
                .buttonStyle(.plain)
                .tapTargetOutset(vertical: 5)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
                .accessibilityIdentifier("guess_tab_\(item.rawValue)")
            }
        }
        .padding(4)
        .background(Theme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func tabContent(scores: [String: GuessScores.Best]) -> some View {
        switch tab {
        case .famous:
            gameList(Self.allFamous, scores: scores, counted: false)
        case .masters:
            mastersGrid
        case .all:
            filters
            gameList(filter.results(in: games), scores: scores, counted: true)
        case .yours:
            importedList(scores: scores)
        }
    }

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if let player = filter.player {
                    Button { filter.player = nil } label: {
                        HStack(spacing: 6) {
                            Text(MasterGameLibrary.displayName(player)).font(.subheadline.weight(.semibold))
                            Image(systemName: "xmark").font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(Theme.background)
                        .padding(.horizontal, 12).frame(minHeight: 36)
                        .background(Capsule().fill(Theme.tintGradient(accent)))
                    }
                    .accessibilityIdentifier("guess_playerChip")
                }
                if filter.player == nil {
                    FilterMenu(options: [
                        .init(value: Optional<MasterGameLibrary.Era>.none, label: "Toutes époques", systemImage: "clock", tint: accent, identifier: "guess_era_all"),
                        .init(value: .romantic, label: "Avant 1900", systemImage: "clock", tint: accent, identifier: "guess_era_romantic"),
                        .init(value: .classical, label: "1900–1945", systemImage: "clock", tint: accent, identifier: "guess_era_classical"),
                        .init(value: .modern, label: "1946–1999", systemImage: "clock", tint: accent, identifier: "guess_era_modern"),
                        .init(value: .contemporary, label: "Depuis 2000", systemImage: "clock", tint: accent, identifier: "guess_era_contemporary"),
                    ], selection: $filter.era, accessibilityLabel: "Époque", iconOnlyWhenIdle: true)
                }
                FilterMenu(options: [
                    .init(value: Optional<MasterGameLibrary.EcoFamily>.none, label: "Toutes ouvertures", systemImage: "book", tint: accent, identifier: "guess_eco_all"),
                    .init(value: .a, label: "A · Ouvertures de flanc", systemImage: "book", tint: accent, identifier: "guess_eco_a"),
                    .init(value: .b, label: "B · Semi-ouvertes", systemImage: "book", tint: accent, identifier: "guess_eco_b"),
                    .init(value: .c, label: "C · Ouvertes et Française", systemImage: "book", tint: accent, identifier: "guess_eco_c"),
                    .init(value: .d, label: "D · Fermées", systemImage: "book", tint: accent, identifier: "guess_eco_d"),
                    .init(value: .e, label: "E · Indiennes", systemImage: "book", tint: accent, identifier: "guess_eco_e"),
                ], selection: $filter.family, accessibilityLabel: "Ouverture", iconOnlyWhenIdle: true)
                FilterMenu(options: [
                    .init(value: Optional<String>.none, label: "Tous résultats", systemImage: "flag", tint: accent, identifier: "guess_result_all"),
                    .init(value: "1-0", label: "Les Blancs gagnent", disc: .white, tint: accent, identifier: "guess_result_white"),
                    .init(value: "0-1", label: "Les Noirs gagnent", disc: .black, tint: accent, identifier: "guess_result_black"),
                    .init(value: "1/2-1/2", label: "Nulle", systemImage: "equal", tint: accent, identifier: "guess_result_draw"),
                ], selection: $filter.result, accessibilityLabel: "Résultat", iconOnlyWhenIdle: true)
                FilterChip(label: "Parties courtes", icon: "bolt.fill", tint: accent, isSelected: filter.miniaturesOnly) {
                    filter.miniaturesOnly.toggle()
                }
                .accessibilityIdentifier("guess_miniatures")
                if filter.era != nil || filter.family != nil || filter.result != nil || filter.miniaturesOnly {
                    Button("Tout effacer") {
                        withAnimation(Theme.gentle) {
                            filter.era = nil; filter.family = nil; filter.result = nil; filter.miniaturesOnly = false
                        }
                    }
                    .font(.subheadline.weight(.semibold)).tint(accent)
                    .accessibilityIdentifier("guess_clearFilters")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: Les listes

    /// Une liste de parties à vignette ; les parties jouées masquées si le réglage le demande, avec de quoi les
    /// faire revenir.
    private func gameList(_ list: [MasterGame], scores: [String: GuessScores.Best], counted: Bool) -> some View {
        let shown = hidePlayed ? list.filter { !isPlayed($0, in: scores) } : list
        let hidden = list.count - shown.count
        return VStack(alignment: .leading, spacing: 10) {
            listHeader(count: shown.count)
            if shown.isEmpty {
                Text(hidden > 0 ? LocalizedStringKey("Toutes ces parties sont déjà jouées.") : LocalizedStringKey("Aucune partie ne correspond."))
                    .font(.subheadline).foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 20)
            }
            LazyVStack(spacing: 8) {
                ForEach(shown) { game in
                    Button { setup = SetupRequest(game: game) } label: {
                        GuessGameRow(thumb: game.thumbFEN, title: GuessGameTitle.title(game),
                                     subtitle: GuessGameTitle.rowSubtitle(game), result: game.result,
                                     score: scores.isEmpty ? nil : scores[MasterGameLibrary.scoreKey(game)],
                                     inProgress: progressStore.progress(for: MasterGameLibrary.scoreKey(game)) != nil)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier(game.nickname.map { "guess_famous_\($0)" } ?? "guess_game_\(game.id)")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// Au-dessus de chaque liste : combien de parties, et la pastille qui masque (ou montre) les parties jouées.
    private func listHeader(count: Int) -> some View {
        HStack {
            Text("\(count) parties")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                .accessibilityIdentifier("guess_resultCount")
            Spacer()
            FilterChip(label: "Masquer les jouées", icon: "eye.slash", tint: accent, isSelected: hidePlayed) {
                withAnimation(Theme.gentle) { hidePlayed.toggle() }
            }
            .accessibilityIdentifier("guess_hidePlayed")
        }
        .padding(.horizontal, 20)
    }

    /// Les maîtres en grille de médaillons, par époque.
    private var mastersGrid: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(MasterGameLibrary.Era.allCases) { era in
                let inEra = Self.allPlayers.filter { $0.era == era }
                if !inEra.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(Self.eraTitle(era))
                            .font(.caption.weight(.bold)).textCase(.uppercase).tracking(0.8)
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.horizontal, 20)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: 8)], spacing: 14) {
                            ForEach(inEra) { player in
                                Button { filter.player = player.name } label: { medallion(player) }
                                    .buttonStyle(.pressable)
                                    .accessibilityIdentifier("guess_player_\(MasterGameLibrary.surname(player.name))")
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
        }
    }

    private static func eraTitle(_ era: MasterGameLibrary.Era) -> LocalizedStringKey {
        switch era {
        case .romantic: "Avant 1900"
        case .classical: "1900–1945"
        case .modern: "1946–1999"
        case .contemporary: "Depuis 2000"
        }
    }

    private func medallion(_ player: MasterGameLibrary.Player) -> some View {
        VStack(spacing: 5) {
            ZStack {
                // Un portrait dessiné d'après une photo du domaine public quand il y en a un (tools/master-portraits),
                // ses initiales sinon.
                if let portrait = MasterPortraits.image(for: player.name) {
                    Image(uiImage: portrait).resizable().scaledToFill().clipShape(Circle())
                } else {
                    Circle().fill(LinearGradient(colors: [Theme.surfaceElevated, Theme.surface], startPoint: .top, endPoint: .bottom))
                    Text(verbatim: MasterGameLibrary.initials(player.name))
                        .font(.system(.title3, design: .serif).weight(.bold))
                        .foregroundStyle(accent)
                }
                Circle().strokeBorder(accent.opacity(0.55), lineWidth: 1.5)
            }
            .frame(width: 60, height: 60)
            Text(verbatim: MasterGameLibrary.surname(player.name))
                .font(.caption.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text("\(player.gameCount) parties")
                .font(.caption2).foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    /// Les filtres de « Vos parties » : une rangée de menus, qui ne propose que ce que la bibliothèque contient.
    private var ownFiltersBar: some View {
        let infos = Array(ownInfos.values)
        let sources = OwnSource.allCases.filter { source in infos.contains { $0.source == source } }
        let accounts = OwnGamesFilter.accounts(in: infos, source: ownFilter.source)
        let speeds = OnlineSpeed.allCases.filter { speed in infos.contains { $0.speed == speed } }
        let families = MasterGameLibrary.EcoFamily.allCases.filter { family in infos.contains { $0.family == family } }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                if sources.count > 1 {
                    FilterMenu(options: [.init(value: Optional<OwnSource>.none, label: "Toutes sources", systemImage: "arrow.down.circle", tint: accent, identifier: "guess_own_source_all")]
                        + sources.map { source in
                            FilterMenu<OwnSource?>.Option(value: .some(source), label: source.label, systemImage: source.symbol, tint: accent, identifier: "guess_own_source_\(source)")
                        }, selection: $ownFilter.source, accessibilityLabel: "Source", iconOnlyWhenIdle: true)
                }
                if !accounts.isEmpty {
                    FilterMenu(options: [.init(value: Optional<String>.none, label: "Tous les comptes", systemImage: "person.crop.circle", tint: accent, identifier: "guess_own_account_all")]
                        + accounts.map { name in
                            FilterMenu<String?>.Option(value: .some(name), label: LocalizedStringKey(name), systemImage: "person.crop.circle", tint: accent, identifier: "guess_own_account_\(name)")
                        }, selection: $ownFilter.account, accessibilityLabel: "Compte", iconOnlyWhenIdle: true)
                }
                FilterMenu(options: [
                    .init(value: Optional<OnlineOutcome>.none, label: "Tous résultats", systemImage: "flag", tint: accent, identifier: "guess_own_result_all"),
                    .init(value: .win, label: "Gagnées", systemImage: "trophy.fill", tint: accent, identifier: "guess_own_result_win"),
                    .init(value: .draw, label: "Nulles", systemImage: "equal", tint: accent, identifier: "guess_own_result_draw"),
                    .init(value: .loss, label: "Perdues", systemImage: "flag.slash", tint: accent, identifier: "guess_own_result_loss"),
                ], selection: $ownFilter.outcome, accessibilityLabel: "Résultat", iconOnlyWhenIdle: true)
                if !speeds.isEmpty {
                    FilterMenu(options: [.init(value: Optional<OnlineSpeed>.none, label: "Toutes cadences", systemImage: "timer", tint: accent, identifier: "guess_own_speed_all")]
                        + speeds.map { speed in
                            FilterMenu<OnlineSpeed?>.Option(value: .some(speed), label: speed.label, systemImage: speed.icon, tint: accent, identifier: "guess_own_speed_\(speed.rawValue)")
                        }, selection: $ownFilter.speed, accessibilityLabel: "Cadence", iconOnlyWhenIdle: true)
                }
                if !families.isEmpty {
                    FilterMenu(options: [.init(value: Optional<MasterGameLibrary.EcoFamily>.none, label: "Toutes ouvertures", systemImage: "book", tint: accent, identifier: "guess_own_eco_all")]
                        + families.map { family in
                            FilterMenu<MasterGameLibrary.EcoFamily?>.Option(value: .some(family), label: Self.familyLabel(family), systemImage: "book", tint: accent, identifier: "guess_own_eco_\(family.rawValue)")
                        }, selection: $ownFilter.family, accessibilityLabel: "Ouverture", iconOnlyWhenIdle: true)
                }
                if ownFilter.isActive {
                    Button("Tout effacer") { withAnimation(Theme.gentle) { ownFilter = OwnGamesFilter() } }
                        .font(.subheadline.weight(.semibold)).tint(accent)
                        .accessibilityIdentifier("guess_own_clear")
                }
            }
            .padding(.horizontal, 16)
        }
        .onChange(of: ownFilter.source) { _, _ in
            // Un compte d'un autre site n'a plus de sens : on le lâche.
            if let account = ownFilter.account, !OwnGamesFilter.accounts(in: Array(ownInfos.values), source: ownFilter.source).contains(account) { ownFilter.account = nil }
        }
    }

    private static func familyLabel(_ family: MasterGameLibrary.EcoFamily) -> LocalizedStringKey {
        switch family {
        case .a: "A · Ouvertures de flanc"
        case .b: "B · Semi-ouvertes"
        case .c: "C · Ouvertes et Française"
        case .d: "D · Fermées"
        case .e: "E · Indiennes"
        }
    }

    /// Vos parties importées, les plus récentes d'abord.
    @ViewBuilder
    private func importedList(scores: [String: GuessScores.Best]) -> some View {
        let all = imported.filter { !($0.pgn ?? "").isEmpty }
        let active = ownFilter.with(query: filter.query)
        let matching = all.filter { record in ownInfos[record.persistentModelID].map(active.matches) ?? true }
        let shown = hidePlayed ? matching.filter { scores[GuessScores.key(pgn: $0.pgn ?? "")] == nil || scores.isEmpty } : matching
        VStack(alignment: .leading, spacing: 10) {
            if !all.isEmpty { ownFiltersBar }
            if !all.isEmpty { listHeader(count: shown.count) }
            if !all.isEmpty, shown.isEmpty {
                Text("Aucune partie ne correspond.").font(.subheadline).foregroundStyle(Theme.textTertiary).padding(.horizontal, 20)
            }
            if all.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Aucune partie importée.").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                    Text("Importez vos parties (PGN) depuis Analyser › Bibliothèque.")
                        .font(.subheadline).foregroundStyle(Theme.textTertiary)
                }
                .padding(.horizontal, 20)
            }
            LazyVStack(spacing: 8) {
                ForEach(shown) { record in
                    Button { if let pgn = record.pgn { setup = SetupRequest(pgn: pgn) } } label: {
                        ImportedGameRow(record: record, score: scores.isEmpty ? nil : scores[GuessScores.key(pgn: record.pgn ?? "")],
                                        inProgress: progressStore.progress(for: GuessScores.key(pgn: record.pgn ?? "")) != nil)
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    /// `nonisolated` : un simple texte, appelé aussi par `SetupRequest.init(game:)`, qui n'est pas rattaché au fil
    /// principal (avertissement `#ActorIsolatedCall` du build 35, 30/11/2026).
    nonisolated static func subtitle(of game: MasterGame) -> String {
        [game.site ?? game.event, game.year.map(String.init), game.eco,
         LocalizationController.string("%lld coups", game.moveCount)]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// « Blitz · 2026 · 0-1 · Sicilian Defense » : la cadence, l'année, le résultat, puis l'ouverture (la plus longue, donc
    /// la seule que la ligne tronque). Pendant Android : `importedSubtitle`.
    static func importedSubtitle(_ record: GameRecord) -> String {
        let headers = OnlineGameParser.tags(in: record.pgn ?? "")
        let year = headers["Date"].map { String($0.prefix(4)) }.flatMap { $0.hasPrefix("?") ? nil : $0 }
        let speed = OnlineSpeed.of(timeControl: headers["TimeControl"])?.plainLabel
        let opening = headers["Opening"] ?? headers["ECOUrl"].flatMap(OnlineGameParser.openingName(fromECOURL:))
        return [speed, year, record.resultRaw?.replacingOccurrences(of: "1/2", with: "½"), opening]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/// Une ligne de partie : vignette, titre, une ligne de détails, votre score ou le résultat.
struct GuessGameRow: View {
    let thumb: String?
    let title: LocalizedStringKey
    let subtitle: String
    let result: String?
    var score: GuessScores.Best?
    var inProgress = false

    var body: some View {
        HStack(spacing: 12) {
            GuessThumbnail(fen: thumb, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                if !subtitle.isEmpty {
                    Text(verbatim: subtitle).font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if inProgress { GuessInProgressBadge() }
            if let score {
                GuessScoreBadge(best: score)
            } else if inProgress {
                EmptyView()
            } else if let result, !result.isEmpty {
                Text(verbatim: result.replacingOccurrences(of: "1/2", with: "½"))
                    .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Une ligne de partie importée : sa vignette se calcule à l'affichage.
struct ImportedGameRow: View {
    let record: GameRecord
    var score: GuessScores.Best?
    var inProgress = false

    var body: some View {
        HStack(spacing: 12) {
            ImportedThumbnail(pgn: record.pgn ?? "", size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: "\(MasterGameLibrary.surname(record.whiteName ?? "?")) – \(MasterGameLibrary.surname(record.blackName ?? "?"))")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                let subtitle = GuessTheMoveExplorerView.importedSubtitle(record)
                if !subtitle.isEmpty {
                    Text(verbatim: subtitle).font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if inProgress { GuessInProgressBadge() }
            if let score { GuessScoreBadge(best: score) }
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// Les portraits dessinés des maîtres (`master_portraits/<nom>.jpg`), d'après des photos du domaine public.
@MainActor
enum MasterPortraits {
    private static var cache: [String: UIImage] = [:]
    private static var missing: Set<String> = []

    static func key(_ name: String) -> String {
        MasterGameLibrary.surname(name).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .lowercased().replacingOccurrences(of: " ", with: "-")
    }

    private static var prewarming = false

    /// Décode les portraits en TÂCHE DE FOND, prêts pour l'affichage (29/11/2026 : décodés au moment de dessiner,
    /// sur le fil principal, ils arrivaient avec un temps de retard à la première ouverture). Les médaillons sont
    /// sous le pli : ils sont prêts quand on y arrive. Un portrait demandé avant reste lu tout de suite.
    static func prewarm(_ names: [String]) {
        guard !prewarming else { return }
        prewarming = true
        let keys = Set(names.map(key)).filter { cache[$0] == nil && !missing.contains($0) }
        Task.detached(priority: .userInitiated) {
            var decoded: [String: UIImage] = [:]
            var absent: [String] = []
            for key in keys {
                if let url = Bundle.main.url(forResource: key, withExtension: "jpg", subdirectory: "master_portraits")
                    ?? Bundle.main.url(forResource: key, withExtension: "jpg"),
                   let image = UIImage(contentsOfFile: url.path) {
                    decoded[key] = image.preparingForDisplay() ?? image
                } else {
                    absent.append(key)
                }
            }
            await MainActor.run {
                for (key, image) in decoded where cache[key] == nil { cache[key] = image }
                missing.formUnion(absent)
            }
        }
    }

    static func image(for name: String) -> UIImage? {
        let key = key(name)
        if let image = cache[key] { return image }
        if missing.contains(key) { return nil }
        guard let url = Bundle.main.url(forResource: key, withExtension: "jpg", subdirectory: "master_portraits")
                ?? Bundle.main.url(forResource: key, withExtension: "jpg"),
              let image = UIImage(contentsOfFile: url.path)
        else { missing.insert(key); return nil }
        cache[key] = image
        return image
    }
}

/// Une partie interrompue, à reprendre (01/12/2026).
struct GuessInProgressBadge: View {
    var body: some View {
        Text("En cours")
            .font(.caption2.weight(.heavy))
            .foregroundStyle(Theme.gold)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.6), lineWidth: 1))
            .accessibilityIdentifier("guess_inProgressBadge")
    }
}

/// Où en est une partie interrompue : « Coup 18 · 21/27 pts ».
enum GuessProgressText {
    static func status(_ progress: GuessProgress) -> LocalizedStringKey {
        if let move = progress.nextMoveNumber {
            return "Coup \(move) · \(progress.points)/\(progress.maxPoints) pts"
        }
        return "Bilan à voir · \(progress.points)/\(progress.maxPoints) pts"
    }
}

/// La vignette d'une partie IMPORTÉE : calculée à l'affichage (le recueil, lui, l'a dans son en-tête).
/// Votre meilleur score sur une partie : « ★ 83 % », l'or plein dès 90 % (28/11/2026).
struct GuessScoreBadge: View {
    let best: GuessScores.Best

    var body: some View {
        let top = best.percent >= 90
        HStack(spacing: 3) {
            Image(systemName: "star.fill").font(.system(size: 9, weight: .heavy))
            Text(verbatim: "\(best.percent) %").font(.caption2.weight(.heavy).monospacedDigit())
        }
        .foregroundStyle(top ? Theme.background : Theme.gold)
        .padding(.horizontal, 7).padding(.vertical, 3)
        .background(top ? AnyShapeStyle(Theme.tintGradient(Theme.gold)) : AnyShapeStyle(Theme.background.opacity(0.85)), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Votre meilleur : \(best.percent) % · \(best.attempts) essais"))
        .accessibilityIdentifier("guess_bestScore")
    }
}

struct ImportedThumbnail: View {
    let pgn: String
    let size: CGFloat
    @State private var fen: String?

    var body: some View {
        GuessThumbnail(fen: fen, size: size)
            .task(id: pgn) { fen = GuessTheMove.thumbnailFEN(pgn: pgn) }
    }
}

/// La vignette d'une partie : sa position au 12e coup, sur le mini-plateau de l'app.
struct GuessThumbnail: View {
    let fen: String?
    let size: CGFloat

    var body: some View {
        Group {
            if let fen {
                MiniBoardView(fen: fen)
            } else {
                Rectangle().fill(Theme.surfaceElevated)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: max(6, size * 0.06), style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
        .accessibilityHidden(true)
    }
}

/// Le titre et le sous-titre d'une partie dans l'explorateur.
enum GuessGameTitle {
    /// Un surnom traduit quand il y en a un (« La partie immortelle »), sinon les joueurs.
    static func title(_ game: MasterGame) -> LocalizedStringKey {
        if let nickname = game.nickname { return GuessTheMoveNames.nickname(nickname) }
        return LocalizedStringKey(stringLiteral: "\(MasterGameLibrary.surname(game.white)) – \(MasterGameLibrary.surname(game.black))")
    }

    /// Les joueurs sous un surnom, le tournoi sinon.
    static func subtitle(_ game: MasterGame) -> String {
        game.nickname != nil
            ? "\(MasterGameLibrary.surname(game.white)) – \(MasterGameLibrary.surname(game.black))"
            : (game.event ?? game.site ?? "")
    }

    /// Les deux joueurs, nom complet (« Akiba Rubinstein – … »).
    static func players(_ game: MasterGame) -> String {
        "\(MasterGameLibrary.displayName(game.white)) – \(MasterGameLibrary.displayName(game.black))"
    }

    /// La ligne de détails d'une ligne de liste : les joueurs sous un surnom, le lieu sinon ; puis l'année.
    static func rowSubtitle(_ game: MasterGame) -> String {
        [subtitle(game), game.year.map(String.init)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func place(_ game: MasterGame) -> String {
        [game.site ?? game.event, game.year.map(String.init)].compactMap { $0 }.joined(separator: " · ")
    }
}

/// Une partie dont on ouvre les réglages.
struct SetupRequest: Identifiable {
    let id = UUID()
    let pgn: String
    var title: String
    var subtitle: String
    var moveCount: Int
    var thumbFEN: String?
    var badge: LocalizedStringKey?
    /// Une partie du recueil : le précalcul existe, les moments clés aussi.
    var isFromRecueil = false
    var result: String?

    init(game: MasterGame) {
        pgn = game.pgn
        isFromRecueil = true
        result = game.result
        thumbFEN = game.thumbFEN
        badge = game.isFamous ? GuessGameTitle.title(game) : nil
        title = "\(MasterGameLibrary.surname(game.white)) – \(MasterGameLibrary.surname(game.black))"
        subtitle = GuessTheMoveExplorerView.subtitle(of: game)
        moveCount = game.moveCount
    }

    init(pgn: String) {
        self.pgn = pgn
        let headers = MasterGameLibrary.headers(of: pgn)
        title = "\(MasterGameLibrary.surname(headers["White"] ?? "?")) – \(MasterGameLibrary.surname(headers["Black"] ?? "?"))"
        subtitle = [headers["Event"], headers["Date"].map { String($0.prefix(4)) }, headers["Result"]]
            .compactMap { $0 }.filter { !$0.isEmpty && !$0.hasPrefix("?") }.joined(separator: " · ")
        moveCount = (PGNLoader.movetext(of: pgn).count + 1) / 2
        result = headers["Result"]
    }
}

/// Les réglages d'une partie : le camp à deviner et le coup de départ, retenus d'une partie à l'autre.
struct GuessSetupSheet: View {
    let request: SetupRequest
    /// Une partie interrompue de cette partie (01/12/2026) : « Reprendre » passe devant, « Commencer » devient
    /// « Recommencer » et l'abandonne.
    var progress: GuessProgress? = nil
    var onResume: (GuessProgress) -> Void = { _ in }
    let onStart: (GuessTheMove.Settings) -> Void

    @AppStorage("guess.side") private var sideRaw = GuessTheMove.Side.both.rawValue
    @AppStorage("guess.startMove") private var startMove = GuessTheMove.Settings.defaultStartMove
    @AppStorage("guess.keyMoments") private var keyMoments = false
    private var side: GuessTheMove.Side { GuessTheMove.Side(rawValue: sideRaw) ?? .both }

    private var maxStart: Int { max(1, request.moveCount) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                if let thumb = request.thumbFEN { GuessThumbnail(fen: thumb, size: 84) }
                VStack(alignment: .leading, spacing: 4) {
                    if let badge = request.badge {
                        Text(badge).font(.caption.weight(.heavy)).textCase(.uppercase).tracking(0.8)
                            .foregroundStyle(Theme.gold).lineLimit(1)
                    }
                    Text(verbatim: request.title).font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                    if !request.subtitle.isEmpty {
                        Text(verbatim: request.subtitle).font(.subheadline).foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Camp à deviner").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                Picker("Camp à deviner", selection: $sideRaw) {
                    Text("Blancs").tag(GuessTheMove.Side.white.rawValue)
                    Text("Noirs").tag(GuessTheMove.Side.black.rawValue)
                    Text("Les deux").tag(GuessTheMove.Side.both.rawValue)
                    Text("Vainqueur").tag(GuessTheMove.Side.winner.rawValue)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("guess_side")
                if side == .winner, side.resolved(result: request.result) == .both {
                    Text("Partie nulle : les deux camps.")
                        .font(.caption).foregroundStyle(Theme.textTertiary)
                }
            }
            Toggle(isOn: $keyMoments) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Moments clés seulement")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    Text(request.isFromRecueil
                         ? LocalizedStringKey("Les coups que Stockfish annote (!!, !, ?!, ?, ??) ; entre eux, la partie se joue d'office.")
                         : LocalizedStringKey("Réservé aux parties du recueil."))
                        .font(.caption).foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(Theme.gold)
            .disabled(!request.isFromRecueil)
            .accessibilityIdentifier("guess_keyMoments")
            // Un curseur, pas un stepper : monter au coup 22 demandait 21 appuis (UX 03/12/2026).
            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Deviner à partir du coup \(min(startMove, maxStart))")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                        .contentTransition(.numericText())
                    Text("Les coups d'avant sont joués d'office.")
                        .font(.caption).foregroundStyle(Theme.textTertiary)
                }
                if maxStart > 1 {
                    Slider(value: Binding(get: { Double(min(startMove, maxStart)) }, set: { startMove = Int($0.rounded()) }),
                           in: 1...Double(maxStart), step: 1)
                        .tint(Theme.gold)
                        .sensoryFeedback(.selection, trigger: startMove)
                        .accessibilityLabel(Text("Deviner à partir du coup \(min(startMove, maxStart))"))
                        .accessibilityIdentifier("guess_startMove")
                }
            }
            .animation(.snappy, value: startMove)
            Spacer(minLength: 0)
            if let progress {
                Button { onResume(progress) } label: {
                    VStack(spacing: 2) {
                        Label("Reprendre", systemImage: "play.fill").font(.headline)
                        Text(GuessProgressText.status(progress)).font(.caption.monospacedDigit())
                    }
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(Theme.tintGradient(Theme.gold), in: Capsule())
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("guess_resume")
            }
            Button {
                onStart(GuessTheMove.Settings(side: side, startMove: min(startMove, maxStart),
                                              keyMomentsOnly: keyMoments && request.isFromRecueil))
            } label: {
                if progress == nil {
                    Label("Commencer", systemImage: "play.fill")
                        .font(.headline).foregroundStyle(Theme.background)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Theme.tintGradient(Theme.gold), in: Capsule())
                } else {
                    Label("Recommencer", systemImage: "arrow.counterclockwise")
                        .font(.headline).foregroundStyle(Theme.gold)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.6), lineWidth: 1.5))
                }
            }
            .buttonStyle(.pressable)
            .accessibilityIdentifier("guess_start")
        }
        .padding(20)
        .background(Theme.background.ignoresSafeArea())
    }
}

/// Les noms des parties célèbres, traduits (clés stables du fichier, voir `build_collection.py`).
enum GuessTheMoveNames {
    static func nickname(_ id: String) -> LocalizedStringKey {
        switch id {
        case "immortal": "La partie immortelle"
        case "evergreen": "La partie toujours jeune"
        case "opera": "La partie de l'opéra"
        case "lasker-bauer": "Le double sacrifice des fous"
        case "steinitz-bardeleben": "Steinitz à Hastings"
        case "pillsbury-lasker": "Lasker bat Pillsbury"
        case "rubinstein-immortal": "L'immortelle de Rubinstein"
        case "gold-coins": "La pluie de pièces d'or"
        case "king-hunt": "La chasse au roi"
        case "st-petersburg-1914": "Saint-Pétersbourg 1914"
        case "marshall-attack": "La première attaque Marshall"
        case "adams-torre": "Les déviations d'Adams"
        case "alekhine-hastings-1922": "Alekhine à Hastings"
        case "immortal-zugzwang": "La partie du zugzwang immortel"
        case "reti-bogoljubov": "Réti à New York"
        case "avro-1938": "Botvinnik à l'AVRO"
        case "game-of-the-century": "La partie du siècle"
        case "nezhmetdinov": "Le sacrifice de Nezhmetdinov"
        case "spassky-bronstein-1960": "Bons baisers de Russie"
        case "byrne-fischer-1963": "Fischer contre R. Byrne"
        case "botvinnik-portisch": "Botvinnik contre Portisch"
        case "reykjavik-1972-game-6": "Reykjavik, 6e partie"
        case "kasparov-immortal": "L'immortelle de Kasparov"
        case "anand-immortal": "L'immortelle d'Anand"
        case "deep-blue-1997": "Deep Blue bat Kasparov"
        default: LocalizedStringKey(id)
        }
    }
}

extension OwnSource {
    var label: LocalizedStringKey {
        switch self {
        case .lichess: "Lichess"
        case .chessCom: "Chess.com"
        case .other: "Fichiers et collages"
        }
    }
    var symbol: String {
        switch self {
        case .lichess, .chessCom: "arrow.down.circle"
        case .other: "doc.text"
        }
    }
}
