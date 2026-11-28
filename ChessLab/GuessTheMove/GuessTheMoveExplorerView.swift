import SwiftData
import SwiftUI

/// L'entrée de « Devinez le coup » : un EXPLORATEUR plutôt qu'une liste de centaines de parties.
///
/// Sans filtre, l'écran présente le recueil : les parties célèbres, les grands maîtres (un toucher ouvre
/// leurs parties) et vos parties importées. Dès qu'on cherche ou qu'on filtre — époque, famille d'ouvertures,
/// résultat —, il montre les parties qui correspondent. Toucher une partie ouvre ses réglages (camp à deviner,
/// coup de départ). Pendant Android : `GuessTheMoveExplorerScreen.kt`.
struct GuessTheMoveExplorerView: View {
    /// Une partie à ouvrir d'emblée dans les réglages (action « Deviner les coups » de la bibliothèque).
    var initialPGN: String?
    let onStart: (String, GuessTheMove.Settings) -> Void

    @Query(filter: #Predicate<GameRecord> { $0.modeRaw == "imported" }, sort: \GameRecord.playedAt, order: .reverse)
    private var imported: [GameRecord]

    @State private var filter = MasterGameLibrary.Filter()
    @State private var setup: SetupRequest?
    @State private var didOpenInitial = false

    private let games = MasterGameLibrary.games
    private var players: [MasterGameLibrary.Player] { MasterGameLibrary.players(in: games) }
    /// Les parties à surnom traduit d'abord (« La partie immortelle »), puis les autres, chacune par année.
    private var famous: [MasterGame] {
        games.filter(\.isFamous).sorted { ($0.nickname == nil ? 1 : 0, $0.year ?? 0) < ($1.nickname == nil ? 1 : 0, $1.year ?? 0) }
    }
    private var results: [MasterGame] { games.filter(filter.matches) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                intro
                searchField
                filters
                if filter.isEmpty {
                    famousSection
                    playersSection
                    importedSection
                } else {
                    resultsSection
                }
            }
            .padding(.vertical, 16)
        }
        .appBackground()
        .navigationTitle("Devinez le coup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .sheet(item: $setup) { request in
            GuessSetupSheet(request: request) { settings in
                setup = nil
                onStart(request.pgn, settings)
            }
            .presentationDetents([.medium, .large])
        }
        .onAppear {
            guard !didOpenInitial, let initialPGN else { return }
            didOpenInitial = true
            setup = SetupRequest(pgn: initialPGN)
        }
    }

    // MARK: En-tête et filtres

    private var intro: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(systemImage: "questionmark.square.dashed", tint: Theme.gold, size: 40)
            Text("Rejouez une partie de maître en cachant la suite, et devinez chaque coup. Stockfish dit si votre coup valait celui du maître.")
                .font(.subheadline).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
    }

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
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                        .background(Capsule().fill(Theme.tintGradient(Theme.gold)))
                    }
                    .accessibilityIdentifier("guess_playerChip")
                }
                FilterMenu(options: [
                    .init(value: Optional<MasterGameLibrary.Era>.none, label: "Toutes époques", systemImage: "clock", tint: Theme.gold, identifier: "guess_era_all"),
                    .init(value: .romantic, label: "Avant 1900", systemImage: "clock", tint: Theme.gold, identifier: "guess_era_romantic"),
                    .init(value: .classical, label: "1900–1945", systemImage: "clock", tint: Theme.gold, identifier: "guess_era_classical"),
                    .init(value: .modern, label: "1946–1989", systemImage: "clock", tint: Theme.gold, identifier: "guess_era_modern"),
                ], selection: $filter.era, accessibilityLabel: "Époque")
                FilterMenu(options: [
                    .init(value: Optional<MasterGameLibrary.EcoFamily>.none, label: "Toutes ouvertures", systemImage: "book", tint: Theme.warning, identifier: "guess_eco_all"),
                    .init(value: .a, label: "A · Ouvertures de flanc", systemImage: "book", tint: Theme.warning, identifier: "guess_eco_a"),
                    .init(value: .b, label: "B · Semi-ouvertes", systemImage: "book", tint: Theme.warning, identifier: "guess_eco_b"),
                    .init(value: .c, label: "C · Ouvertes et Française", systemImage: "book", tint: Theme.warning, identifier: "guess_eco_c"),
                    .init(value: .d, label: "D · Fermées", systemImage: "book", tint: Theme.warning, identifier: "guess_eco_d"),
                    .init(value: .e, label: "E · Indiennes", systemImage: "book", tint: Theme.warning, identifier: "guess_eco_e"),
                ], selection: $filter.family, accessibilityLabel: "Ouverture")
                FilterMenu(options: [
                    .init(value: Optional<String>.none, label: "Tous résultats", systemImage: "flag", tint: Theme.info, identifier: "guess_result_all"),
                    .init(value: "1-0", label: "Les Blancs gagnent", disc: .white, tint: Theme.info, identifier: "guess_result_white"),
                    .init(value: "0-1", label: "Les Noirs gagnent", disc: .black, tint: Theme.info, identifier: "guess_result_black"),
                    .init(value: "1/2-1/2", label: "Nulle", systemImage: "equal", tint: Theme.info, identifier: "guess_result_draw"),
                ], selection: $filter.result, accessibilityLabel: "Résultat")
                FilterChip(label: "Miniatures", icon: "bolt.fill", tint: Theme.rose, isSelected: filter.miniaturesOnly) {
                    filter.miniaturesOnly.toggle()
                }
                .accessibilityIdentifier("guess_miniatures")
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: Le recueil, sans filtre

    @ViewBuilder
    private var famousSection: some View {
        if !famous.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionHeader("Parties célèbres", icon: "star.fill", tint: Theme.gold)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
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
        VStack(alignment: .leading, spacing: 6) {
            // Un surnom traduit (« La partie immortelle ») quand il y en a un ; sinon les joueurs, puis le tournoi.
            if let nickname = game.nickname {
                Text(GuessTheMoveNames.nickname(nickname))
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.textPrimary)
                    .lineLimit(2).multilineTextAlignment(.leading)
                Text(verbatim: "\(MasterGameLibrary.surname(game.white)) – \(MasterGameLibrary.surname(game.black))")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
                    .lineLimit(1)
            } else {
                Text(verbatim: "\(MasterGameLibrary.surname(game.white)) – \(MasterGameLibrary.surname(game.black))")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.textPrimary)
                    .lineLimit(2).multilineTextAlignment(.leading)
                Text(verbatim: game.event ?? game.site ?? "")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Text(verbatim: [game.site ?? game.event, game.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                .font(.caption2).foregroundStyle(Theme.textTertiary).lineLimit(1)
        }
        .frame(width: 170, height: 104, alignment: .topLeading)
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.gold.opacity(0.35), lineWidth: 1))
    }

    private var playersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Les maîtres", icon: "person.crop.square.fill", tint: Theme.accent)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                ForEach(players) { player in
                    Button { filter.player = player.name } label: { playerCard(player) }
                        .buttonStyle(.pressable)
                        .accessibilityIdentifier("guess_player_\(MasterGameLibrary.surname(player.name))")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func playerCard(_ player: MasterGameLibrary.Player) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: player.displayName)
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                .lineLimit(1).minimumScaleFactor(0.8)
            HStack(spacing: 6) {
                if let first = player.firstYear, let last = player.lastYear {
                    Text(verbatim: first == last ? "\(first)" : "\(first)–\(last)")
                }
                Text(verbatim: "·")
                Text("\(player.gameCount) parties")
            }
            .font(.caption).foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private var importedSection: some View {
        if !imported.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                sectionHeader("Vos parties importées", icon: "square.and.arrow.down", tint: Theme.info)
                ForEach(imported.prefix(30)) { record in
                    Button {
                        if let pgn = record.pgn, !pgn.isEmpty { setup = SetupRequest(pgn: pgn) }
                    } label: {
                        gameRow(title: "\(record.whiteName ?? "?") – \(record.blackName ?? "?")",
                                subtitle: record.resultRaw ?? "", nickname: nil)
                    }
                    .buttonStyle(.pressable)
                }
                .padding(.horizontal, 16)
                Text("Importez vos parties (PGN) depuis Analyser › Bibliothèque.")
                    .font(.caption).foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 16)
            }
        }
    }

    // MARK: Résultats

    private var resultsSection: some View {
        let found = results
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(found.count) parties")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("guess_resultCount")
                Spacer()
                Button("Tout effacer") { filter = MasterGameLibrary.Filter() }
                    .font(.subheadline)
                    .tint(Theme.accent)
            }
            .padding(.horizontal, 16)
            if found.isEmpty {
                Text("Aucune partie ne correspond.")
                    .font(.subheadline).foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 16)
            }
            LazyVStack(spacing: 8) {
                ForEach(found) { game in
                    Button { setup = SetupRequest(game: game) } label: {
                        gameRow(title: "\(MasterGameLibrary.surname(game.white)) – \(MasterGameLibrary.surname(game.black))",
                                subtitle: Self.subtitle(of: game), nickname: game.nickname,
                                famous: game.isFamous)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("guess_game_\(game.id)")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    static func subtitle(of game: MasterGame) -> String {
        [game.site ?? game.event, game.year.map(String.init), game.eco, game.result,
         LocalizationController.string("%lld coups", game.moveCount)]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func gameRow(title: String, subtitle: String, nickname: String?, famous: Bool = false) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                if let nickname {
                    Text(GuessTheMoveNames.nickname(nickname))
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold).lineLimit(1)
                } else if famous {
                    Label("Partie célèbre", systemImage: "star.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.gold).lineLimit(1)
                }
                Text(verbatim: subtitle).font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Theme.textTertiary)
        }
        .padding(12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func sectionHeader(_ title: LocalizedStringKey, icon: String, tint: Color) -> some View {
        Label(title, systemImage: icon)
            .font(.headline).foregroundStyle(Theme.textPrimary)
            .labelStyle(TintedIconLabelStyle(tint: tint))
            .padding(.horizontal, 16)
    }
}

private struct TintedIconLabelStyle: LabelStyle {
    let tint: Color
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.foregroundStyle(tint)
            configuration.title
        }
    }
}

/// Une partie dont on ouvre les réglages.
struct SetupRequest: Identifiable {
    let id = UUID()
    let pgn: String
    var title: String
    var subtitle: String
    var moveCount: Int

    init(game: MasterGame) {
        pgn = game.pgn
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
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: request.title).font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                if !request.subtitle.isEmpty {
                    Text(verbatim: request.subtitle).font(.subheadline).foregroundStyle(Theme.textSecondary)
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
                    .background(Theme.accentGradient, in: Capsule())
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
        default: LocalizedStringKey(id)
        }
    }
}
