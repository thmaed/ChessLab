import SwiftData
import SwiftUI

/// L'entrée de « Devinez le coup » : une BIBLIOTHÈQUE à parcourir, pas une liste de tuiles.
///
/// Refonte du 28/11/2026 (« c'est juste une liste de tuiles à la suite ») : une partie à la une, un carrousel de
/// parties célèbres avec la vignette de leur position, les maîtres en médaillons rangés par époque, vos parties
/// importées. Dès qu'on cherche ou qu'on filtre, la page devient une liste de parties à vignette. UNE couleur
/// d'accent, l'or du module ; le contenu est centré et borné en largeur (iPhone Duo ouvert, iPad). Pendant
/// Android : `GuessTheMoveExplorerScreen.kt`.
struct GuessTheMoveExplorerView: View {
    /// Une partie à ouvrir d'emblée dans les réglages (action « Deviner les coups » de la bibliothèque).
    var initialPGN: String?
    let onStart: (String, GuessTheMove.Settings) -> Void

    @Query(filter: #Predicate<GameRecord> { $0.modeRaw == "imported" }, sort: \GameRecord.playedAt, order: .reverse)
    private var imported: [GameRecord]

    @State private var filter = MasterGameLibrary.Filter()
    @State private var setup: SetupRequest?
    @State private var didOpenInitial = false
    /// « Tout voir » de vos parties importées : la liste complète à la place de l'accueil de l'explorateur.
    @State private var showsAllImported = false

    private let games = MasterGameLibrary.games
    private var players: [MasterGameLibrary.Player] { MasterGameLibrary.players(in: games) }
    /// Les parties à surnom traduit d'abord (« La partie immortelle »), puis les autres, chacune par année.
    private var famous: [MasterGame] {
        games.filter(\.isFamous).sorted { ($0.nickname == nil ? 1 : 0, $0.year ?? 0) < ($1.nickname == nil ? 1 : 0, $1.year ?? 0) }
    }
    private var results: [MasterGame] { games.filter(filter.matches) }
    private var accent: Color { Theme.gold }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                header
                if filter.isEmpty, let featured = MasterGameLibrary.featured(in: games) {
                    featuredCard(featured)
                }
                VStack(alignment: .leading, spacing: 12) {
                    searchField
                    filters
                }
                if showsAllImported {
                    allImportedSection
                } else if filter.isEmpty {
                    famousSection
                    mastersSection
                    importedSection
                } else {
                    resultsSection
                }
            }
            .padding(.vertical, 12)
            .frame(maxWidth: 880)
            .frame(maxWidth: .infinity)
        }
        .appBackground()
        .navigationTitle("Devinez le coup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        // Depuis les parties d'un maître, une recherche, des filtres ou la liste de vos parties, la flèche ramène à
        // l'accueil de « Devinez le coup », pas à celui de l'app (retour de l'utilisateur, 28/11/2026). Un second
        // retour quitte le module. Même règle que la Visualisation.
        .navigationBarBackButtonHidden(isInSubpage)
        .toolbar {
            if isInSubpage {
                ToolbarItem(placement: .topBarLeading) {
                    Button { backToExplorerHome() } label: {
                        Image(systemName: "chevron.left").font(.body.weight(.semibold))
                    }
                    .accessibilityLabel(Text("Retour"))
                    .accessibilityIdentifier("guess_back")
                }
            }
        }
        .sheet(item: $setup) { request in
            GuessSetupSheet(request: request) { settings in
                setup = nil
                onStart(request.pgn, settings)
            }
            .presentationDetents([.height(440), .large])
        }
        .onAppear {
            guard !didOpenInitial, let initialPGN else { return }
            didOpenInitial = true
            setup = SetupRequest(pgn: initialPGN)
        }
        // Un maître appartient à UNE époque : le menu « Époque » disparaît avec lui (retour de l'utilisateur,
        // 28/11/2026), et une époque choisie avant ne doit pas vider sa liste sans qu'on voie pourquoi.
        .onChange(of: filter.player) { _, player in
            if player != nil { filter.era = nil }
        }
    }

    /// L'explorateur montre-t-il une sous-page (maître, recherche, filtres, liste de vos parties) ?
    private var isInSubpage: Bool { !filter.isEmpty || showsAllImported }

    private func backToExplorerHome() {
        withAnimation(Theme.gentle) {
            filter = MasterGameLibrary.Filter()
            showsAllImported = false
        }
    }

    // MARK: En-tête

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(games.count) parties de maîtres")
                .font(.caption.weight(.heavy)).tracking(1.1).textCase(.uppercase)
                .foregroundStyle(accent)
            Text("Rejouez une partie de maître en cachant la suite, et devinez chaque coup. Stockfish dit si votre coup valait celui du maître.")
                .font(.subheadline).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
    }

    /// La partie à la une : une partie célèbre, la même toute la journée.
    private func featuredCard(_ game: MasterGame) -> some View {
        Button { setup = SetupRequest(game: game) } label: {
            HStack(alignment: .top, spacing: 16) {
                GuessThumbnail(fen: game.thumbFEN, size: 132)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Partie à la une")
                        .font(.caption2.weight(.heavy)).tracking(1.2).textCase(.uppercase)
                        .foregroundStyle(accent)
                    Text(GuessGameTitle.title(game))
                        .font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading).lineLimit(2)
                    Text(verbatim: "\(MasterGameLibrary.displayName(game.white)) – \(MasterGameLibrary.displayName(game.black))")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary).lineLimit(2)
                    Text(verbatim: GuessGameTitle.place(game))
                        .font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
                    Spacer(minLength: 4)
                    Label("Deviner cette partie", systemImage: "play.fill")
                        .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Theme.tintGradient(accent), in: Capsule())
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(
                LinearGradient(colors: [accent.opacity(0.20), Theme.surface], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(accent.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .padding(.horizontal, 16)
        .accessibilityIdentifier("guess_featured")
    }

    // MARK: Recherche et filtres — un seul style, une seule teinte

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
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(Theme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
        .padding(.horizontal, 16)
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
                    ], selection: $filter.era, accessibilityLabel: "Époque")
                }
                FilterMenu(options: [
                    .init(value: Optional<MasterGameLibrary.EcoFamily>.none, label: "Toutes ouvertures", systemImage: "book", tint: accent, identifier: "guess_eco_all"),
                    .init(value: .a, label: "A · Ouvertures de flanc", systemImage: "book", tint: accent, identifier: "guess_eco_a"),
                    .init(value: .b, label: "B · Semi-ouvertes", systemImage: "book", tint: accent, identifier: "guess_eco_b"),
                    .init(value: .c, label: "C · Ouvertes et Française", systemImage: "book", tint: accent, identifier: "guess_eco_c"),
                    .init(value: .d, label: "D · Fermées", systemImage: "book", tint: accent, identifier: "guess_eco_d"),
                    .init(value: .e, label: "E · Indiennes", systemImage: "book", tint: accent, identifier: "guess_eco_e"),
                ], selection: $filter.family, accessibilityLabel: "Ouverture")
                FilterMenu(options: [
                    .init(value: Optional<String>.none, label: "Tous résultats", systemImage: "flag", tint: accent, identifier: "guess_result_all"),
                    .init(value: "1-0", label: "Les Blancs gagnent", disc: .white, tint: accent, identifier: "guess_result_white"),
                    .init(value: "0-1", label: "Les Noirs gagnent", disc: .black, tint: accent, identifier: "guess_result_black"),
                    .init(value: "1/2-1/2", label: "Nulle", systemImage: "equal", tint: accent, identifier: "guess_result_draw"),
                ], selection: $filter.result, accessibilityLabel: "Résultat")
                FilterChip(label: "Parties courtes", icon: "bolt.fill", tint: accent, isSelected: filter.miniaturesOnly) {
                    filter.miniaturesOnly.toggle()
                }
                .accessibilityIdentifier("guess_miniatures")
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: Parties célèbres

    @ViewBuilder
    private var famousSection: some View {
        if !famous.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Parties célèbres", count: famous.count) { filter.famousOnly = true }
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(famous) { game in
                            Button { setup = SetupRequest(game: game) } label: { famousCard(game) }
                                .buttonStyle(.pressable)
                                .accessibilityIdentifier("guess_famous_\(game.nickname ?? "game\(game.id)")")
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }

    private func famousCard(_ game: MasterGame) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GuessThumbnail(fen: game.thumbFEN, size: 152)
            Text(GuessGameTitle.title(game))
                .font(.subheadline.weight(.bold)).foregroundStyle(Theme.textPrimary)
                .lineLimit(2).multilineTextAlignment(.leading)
                .frame(height: 40, alignment: .topLeading)
            Text(verbatim: GuessGameTitle.subtitle(game))
                .font(.caption.weight(.semibold)).foregroundStyle(accent).lineLimit(1)
            Text(verbatim: game.year.map(String.init) ?? "")
                .font(.caption2).foregroundStyle(Theme.textTertiary)
        }
        .frame(width: 152)
        .padding(10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
    }

    // MARK: Les maîtres, par époque

    private var mastersSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader("Les maîtres", count: players.count, action: nil)
            ForEach(MasterGameLibrary.Era.allCases) { era in
                let inEra = players.filter { $0.era == era }
                if !inEra.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(Self.eraTitle(era))
                            .font(.caption.weight(.bold)).textCase(.uppercase).tracking(0.8)
                            .foregroundStyle(Theme.textTertiary)
                            .padding(.horizontal, 20)
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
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
        VStack(spacing: 6) {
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
                Circle().strokeBorder(accent.opacity(0.55), lineWidth: 2)
            }
            .frame(width: 66, height: 66)
            Text(verbatim: MasterGameLibrary.surname(player.name))
                .font(.caption.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text("\(player.gameCount) parties")
                .font(.caption2).foregroundStyle(Theme.textTertiary)
        }
        .frame(width: 84)
    }

    // MARK: Vos parties importées

    /// Un carrousel de vos parties les plus récentes, avec leur vignette ; « Tout voir » ouvre la liste complète.
    @ViewBuilder
    private var importedSection: some View {
        if !imported.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                sectionHeader("Vos parties importées", count: imported.count) { showsAllImported = true }
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(imported.prefix(15)) { record in
                            Button { open(record) } label: { importedCard(record) }
                                .buttonStyle(.pressable)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                Text("Importez vos parties (PGN) depuis Analyser › Bibliothèque.")
                    .font(.caption).foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 20)
            }
        }
    }

    private func open(_ record: GameRecord) {
        if let pgn = record.pgn, !pgn.isEmpty { setup = SetupRequest(pgn: pgn) }
    }

    private func importedCard(_ record: GameRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ImportedThumbnail(pgn: record.pgn ?? "", size: 120)
            Text(verbatim: "\(MasterGameLibrary.surname(record.whiteName ?? "?")) – \(MasterGameLibrary.surname(record.blackName ?? "?"))")
                .font(.subheadline.weight(.bold)).foregroundStyle(Theme.textPrimary)
                .lineLimit(2).multilineTextAlignment(.leading)
                .frame(height: 40, alignment: .topLeading)
            Text(verbatim: Self.importedSubtitle(record))
                .font(.caption2).foregroundStyle(Theme.textTertiary).lineLimit(1)
        }
        .frame(width: 120)
        .padding(10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
    }

    private static func importedSubtitle(_ record: GameRecord) -> String {
        let headers = MasterGameLibrary.headers(of: record.pgn ?? "")
        let year = headers["Date"].map { String($0.prefix(4)) }.flatMap { $0.hasPrefix("?") ? nil : $0 }
        return [year, record.resultRaw?.replacingOccurrences(of: "1/2", with: "½")]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// La liste complète de vos parties importées, à vignette.
    private var allImportedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Vos parties importées").font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(imported.count) parties").font(.subheadline).foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 20)
            LazyVStack(spacing: 8) {
                ForEach(imported) { record in
                    Button { open(record) } label: {
                        HStack(spacing: 12) {
                            ImportedThumbnail(pgn: record.pgn ?? "", size: 54)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(verbatim: "\(record.whiteName ?? "?") – \(record.blackName ?? "?")")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                                let subtitle = Self.importedSubtitle(record)
                                if !subtitle.isEmpty {
                                    Text(verbatim: subtitle).font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
                                }
                            }
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.textTertiary)
                        }
                        .padding(10)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: Résultats

    private var resultsSection: some View {
        let found = results
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(found.count) parties")
                    .font(.headline).foregroundStyle(Theme.textPrimary)
                    .accessibilityIdentifier("guess_resultCount")
                Spacer()
                Button("Tout effacer") { filter = MasterGameLibrary.Filter() }
                    .font(.subheadline.weight(.semibold))
                    .tint(accent)
            }
            .padding(.horizontal, 20)
            if found.isEmpty {
                Text("Aucune partie ne correspond.")
                    .font(.subheadline).foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 20)
            }
            LazyVStack(spacing: 8) {
                ForEach(found) { game in
                    Button { setup = SetupRequest(game: game) } label: {
                        gameRow(thumb: game.thumbFEN,
                                title: "\(MasterGameLibrary.surname(game.white)) – \(MasterGameLibrary.surname(game.black))",
                                badge: game.isFamous ? GuessGameTitle.title(game) : nil,
                                subtitle: Self.subtitle(of: game), result: game.result)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("guess_game_\(game.id)")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    static func subtitle(of game: MasterGame) -> String {
        [game.site ?? game.event, game.year.map(String.init), game.eco,
         LocalizationController.string("%lld coups", game.moveCount)]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func gameRow(thumb: String?, title: String, badge: LocalizedStringKey?, subtitle: String, result: String?) -> some View {
        HStack(spacing: 12) {
            if let thumb {
                GuessThumbnail(fen: thumb, size: 54)
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.surfaceElevated)
                    .frame(width: 54, height: 54)
                    .overlay(Image(systemName: "doc.text").foregroundStyle(Theme.textTertiary))
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                if let badge {
                    Label(badge, systemImage: "star.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(accent).lineLimit(1)
                }
                if !subtitle.isEmpty {
                    Text(verbatim: subtitle).font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if let result, !result.isEmpty {
                Text(verbatim: result.replacingOccurrences(of: "1/2", with: "½"))
                    .font(.caption.weight(.bold).monospacedDigit()).foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Theme.surfaceElevated, in: Capsule())
            }
        }
        .padding(10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
    }

    private func sectionHeader(_ title: LocalizedStringKey, count: Int, action: (() -> Void)?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
            Text(verbatim: "\(count)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.textTertiary)
            Spacer()
            if let action {
                Button(action: action) {
                    Text("Tout voir").font(.subheadline.weight(.semibold)).foregroundStyle(accent)
                }
            }
        }
        .padding(.horizontal, 20)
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

/// La vignette d'une partie IMPORTÉE : calculée à l'affichage (le recueil, lui, l'a dans son en-tête).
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

    init(game: MasterGame) {
        pgn = game.pgn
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
    }
}

/// Les réglages d'une partie : le camp à deviner et le coup de départ, retenus d'une partie à l'autre.
struct GuessSetupSheet: View {
    let request: SetupRequest
    let onStart: (GuessTheMove.Settings) -> Void

    @AppStorage("guess.side") private var sideRaw = GuessTheMove.Side.both.rawValue
    @AppStorage("guess.startMove") private var startMove = GuessTheMove.Settings.defaultStartMove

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
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("guess_side")
            }
            Stepper(value: $startMove, in: 1...maxStart) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Deviner à partir du coup \(min(startMove, maxStart))")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    Text("Les coups d'avant sont joués d'office.")
                        .font(.caption).foregroundStyle(Theme.textTertiary)
                }
            }
            .accessibilityIdentifier("guess_startMove")
            Spacer(minLength: 0)
            Button {
                onStart(GuessTheMove.Settings(side: GuessTheMove.Side(rawValue: sideRaw) ?? .both,
                                              startMove: min(startMove, maxStart)))
            } label: {
                Label("Commencer", systemImage: "play.fill")
                    .font(.headline).foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Theme.tintGradient(Theme.gold), in: Capsule())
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
