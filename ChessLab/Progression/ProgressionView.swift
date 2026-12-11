import SwiftData
import SwiftUI

/// Tableau de bord « Progression » (1.3) : une vue d'ensemble transversale
/// de ce que l'utilisateur a accompli, agrégée depuis ce qui est **déjà**
/// en base (voir ``ProgressionSummary``). Aucune nouvelle donnée collectée.
///
/// - important: Ne charge JAMAIS toute la table `Puzzle` — la bibliothèque
///   Lichess embarquée en compte des dizaines de milliers. Comme
///   ``PuzzleQueueView``, un `FetchDescriptor` filtré laisse SQLite ne
///   remonter que les puzzles réellement TENTÉS. Les `GameRecord`, eux,
///   forment une petite table : un chargement complet est sans danger.

/// Fenêtre temporelle du bilan « Contre l'ordinateur » — chaque
/// ``GameRecord`` porte un ``GameRecord/playedAt`` réel, donc un filtre par
/// date y est honnête. Les puzzles, eux, ne stockent que des compteurs
/// CUMULÉS (voir la note sur ``ProgressionSummary``) : pas de date par
/// tentative, donc pas de filtre là — mieux vaut ne rien proposer qu'une
/// fausse fenêtre temporelle.
enum ProgressionTimeRange: String, CaseIterable, Identifiable {
    case last7Days, last30Days, allTime

    var id: String { rawValue }

    var label: LocalizedStringKey {
        switch self {
        case .last7Days: "7 jours"
        case .last30Days: "30 jours"
        case .allTime: "Tout"
        }
    }

    /// `nil` = pas de borne (tout l'historique).
    var cutoff: Date? {
        switch self {
        case .last7Days: Calendar.current.date(byAdding: .day, value: -7, to: Date())
        case .last30Days: Calendar.current.date(byAdding: .day, value: -30, to: Date())
        case .allTime: nil
        }
    }
}

struct ProgressionView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var allGames: [GameRecord] = []
    @State private var puzzles: [Puzzle] = []
    @State private var memory: TrainingStats?
    @State private var guess: GuessStats?
    @State private var medals = MedalHistory.empty
    @State private var timeRange: ProgressionTimeRange = .allTime

    /// Passe une session de puzzles filtrée sur le thème le plus faible —
    /// branché par l'hôte de navigation. No-op par défaut (aperçus/tests).
    var onTrainTheme: (PuzzleTheme) -> Void = { _ in }
    /// Les statistiques détaillées de « Coup de maître » (01/12/2026).
    var onOpenGuessStats: () -> Void = {}
    /// L'écran « Médailles » (2.8).
    var onOpenMedals: () -> Void = {}

    private var summary: ProgressionSummary {
        let cutoff = timeRange.cutoff
        let games = cutoff.map { bound in allGames.filter { ($0.playedAt ?? .distantPast) >= bound } } ?? allGames
        return ProgressionSummary.compute(games: games, puzzles: puzzles)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                let hasMemory = !(memory?.isEmpty ?? true)
                if summary.hasAnyData || !allGames.isEmpty || hasMemory || guess != nil || medals.totalDays > 0 {
                    if medals.totalDays > 0 {
                        regularityCard(medals)
                    }
                    if !allGames.isEmpty {
                        engineCard(summary)
                    }
                    let profile = PlayerProfile.compute(games: allGames)
                    if profile.isMeaningful {
                        profileCard(profile)
                    }
                    if summary.puzzleAttempts > 0 {
                        puzzleCard(summary)
                    }
                    if let memory, !memory.isEmpty {
                        memoryCard(memory)
                    }
                    if let guess {
                        guessCard(guess)
                    }
                } else {
                    emptyState
                }
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
        .navigationTitle("Progression")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: CloudImportResponder.didApply)) { _ in load() }
    }

    // MARK: Régularité (2.8)

    /// La série, le record, le total des jours et les cinq médailles ; toute la carte ouvre « Médailles ».
    private func regularityCard(_ history: MedalHistory) -> some View {
        Button(action: onOpenMedals) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    cardHeader("Régularité", systemImage: "flame.fill", tint: Theme.warning)
                    Spacer(minLength: 8)
                    HStack(spacing: 4) {
                        Text("Médailles")
                        Image(systemName: "chevron.forward").font(.caption.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.info)
                }
                // Trois tuiles de MÊME hauteur, même quand un libellé passe sur deux lignes (« Jours d'entraînement »).
                HStack(spacing: 10) {
                    regularityTile(MedalsView.daysShort(history.currentStreak), "Série en cours")
                    regularityTile(MedalsView.daysShort(history.bestStreak), "Record")
                    regularityTile("\(history.totalDays)", "Jours d'entraînement")
                }
                .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 0) {
                    ForEach(history.entries) { entry in
                        MedalBadge(medal: entry.medal, status: MedalsView.status(of: entry.medal, in: history), size: 40)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .cardStyle()
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("regularityCard")
    }

    private func regularityTile(_ value: String, _ label: LocalizedStringKey) -> some View {
        VStack(spacing: 3) {
            Text(verbatim: value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                // Tuile ÉTROITE (iPhone de 375 pt, iPhone Duo fermé) : deux lignes au plus, et le texte rétrécit plutôt que
                // de couper un mot (« Jours d'entraîne-ment », vu le 10/12/2026).
                .lineLimit(2)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 12)
        .background(Theme.surfaceElevated.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: Vos parties (A4)

    /// Le profil de faiblesses, tiré des parties analysées : où l'on perd des
    /// points, quelles tactiques on manque, quelles ouvertures coûtent.
    @ViewBuilder
    private func profileCard(_ profile: PlayerProfile) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader("Vos parties", systemImage: "chart.xyaxis.line", tint: Theme.teal)

            if let trend = profile.accuracy {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(Int(trend.recentAverage.rounded())) %")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Précision sur vos \(trend.recent.count) dernières parties")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                        if let delta = trend.delta {
                            let sign = delta >= 0 ? "+" : "\u{2212}"
                            Text(LocalizationController.string(
                                "%@ points par rapport aux dix précédentes",
                                "\(sign)\(Int(abs(delta).rounded()))"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(delta >= 0 ? Theme.accent : Theme.danger)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("profileAccuracy")
            }

            if let weakest = profile.weakestPhase {
                Divider().overlay(Theme.stroke)
                Text(LocalizationController.string(
                    "Votre point faible : %@ (%@ points perdus par coup).",
                    LocalizationController.string(weakest.phase.label).lowercased(), Self.oneDecimal(weakest.averageLoss)))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityIdentifier("profileWeakestPhase")
                ForEach(profile.phases) { stat in
                    HStack {
                        Text(LocalizedStringKey(stat.phase.label))
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                        Spacer()
                        Text(Self.oneDecimal(stat.averageLoss))
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(stat.phase == weakest.phase ? Theme.warning : Theme.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            if !profile.themes.isEmpty {
                Divider().overlay(Theme.stroke)
                Text("Tactiques manquées")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                ForEach(profile.themes) { stat in
                    HStack {
                        Text(Self.themeLabel(stat.theme))
                            .font(.footnote)
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text("×\(stat.count)")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            if !profile.openings.isEmpty {
                Divider().overlay(Theme.stroke)
                Text("Ouvertures coûteuses")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                ForEach(profile.openings) { stat in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(EcoOpeningLoader.displayName(forStored: stat.name, AppSettings.shared.appLanguage.resolvedCode))
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                        Text(LocalizationController.string(
                            "%@ points perdus par coup · %lld parties", Self.oneDecimal(stat.averageLoss), stat.games))
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .cardStyle()
        .accessibilityIdentifier("profileCard")
    }

    private static func oneDecimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    private static func themeLabel(_ theme: String) -> String {
        switch theme {
        case "mate": LocalizationController.string("Mat")
        case "hanging": LocalizationController.string("Pièce en prise")
        case "fork": LocalizationController.string("Fourchette")
        case "discovery": LocalizationController.string("Échec à la découverte")
        case "pin": LocalizationController.string("Clouage")
        default: LocalizationController.string("Autres fautes")
        }
    }

    // MARK: Contre Stockfish

    @ViewBuilder
    private func engineCard(_ summary: ProgressionSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader("Contre l'ordinateur", systemImage: "cpu", tint: Theme.accent)

            HStack(spacing: 8) {
                ForEach(ProgressionTimeRange.allCases) { range in
                    FilterChip(
                        label: range.label, tint: Theme.accent,
                        isSelected: timeRange == range
                    ) {
                        timeRange = range
                    }
                }
            }
            .accessibilityIdentifier("progressionTimeRange")

            if summary.engineGames == 0 {
                Text("Aucune partie sur cette période.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }

            // La répartition d'un coup d'œil (03/12/2026) : une barre vert / gris / rouge, proportionnelle aux résultats.
            if summary.engineGames > 0 {
                GeometryReader { proxy in
                    let total = CGFloat(max(summary.engineGames, 1))
                    HStack(spacing: 3) {
                        if summary.engineWins > 0 { Capsule().fill(Theme.tintGradient(Theme.accent)).frame(width: max(8, proxy.size.width * CGFloat(summary.engineWins) / total)) }
                        if summary.engineDraws > 0 { Capsule().fill(Theme.textTertiary.opacity(0.7)).frame(width: max(8, proxy.size.width * CGFloat(summary.engineDraws) / total)) }
                        if summary.engineLosses > 0 { Capsule().fill(Theme.tintGradient(Theme.danger)).frame(width: max(8, proxy.size.width * CGFloat(summary.engineLosses) / total)) }
                    }
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: summary.engineGames)
                }
                .frame(height: 8)
                .accessibilityHidden(true)
            }

            HStack(spacing: 10) {
                statTile("\(summary.engineWins)", "Victoires", tint: Theme.accent)
                statTile("\(summary.engineDraws)", "Nulles", tint: Theme.textSecondary)
                statTile("\(summary.engineLosses)", "Défaites", tint: Theme.danger)
            }

            if let best = summary.bestWinElo {
                HStack(spacing: 8) {
                    Image(systemName: "trophy.fill")
                        .font(.footnote)
                        .foregroundStyle(Theme.warning)
                    Text("Meilleure victoire : ~\(best) Elo")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                }
                .accessibilityElement(children: .combine)
            }

            if !summary.engineByBand.isEmpty {
                Divider().overlay(Theme.stroke)
                Text("Par niveau d'adversaire")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                ForEach(summary.engineByBand) { record in
                    bandRow(record)
                }
            }

            if !summary.engineByOpponent.isEmpty {
                Divider().overlay(Theme.stroke)
                Text("Par personnage")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                ForEach(summary.engineByOpponent) { record in
                    opponentRow(record)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityIdentifier("progressionEngine")
    }

    @ViewBuilder
    private func opponentRow(_ record: ProgressionSummary.OpponentRecord) -> some View {
        if let profile = OpponentProfile.named(record.profileID) {
            HStack(spacing: 10) {
                OpponentAvatar(profile: profile, size: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(profile.displayFirstName)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textPrimary)
                    if let best = record.bestWinLevel {
                        Text("Battu jusqu'à \(best)")
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                Spacer()
                HStack(spacing: 6) {
                    pill("\(record.wins)", tint: Theme.accent)
                    pill("\(record.draws)", tint: Theme.textSecondary)
                    pill("\(record.losses)", tint: Theme.danger)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text("\(profile.displayFirstName) : \(record.wins) victoires, \(record.draws) nulles, \(record.losses) défaites"))
        }
    }

    private func bandRow(_ record: ProgressionSummary.BandRecord) -> some View {
        HStack(spacing: 10) {
            Text(LocalizedStringKey(record.band.label))
                .font(.subheadline)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            // V · N · D compact, la couleur dit le sens sans légende.
            HStack(spacing: 6) {
                pill("\(record.wins)", tint: Theme.accent)
                pill("\(record.draws)", tint: Theme.textSecondary)
                pill("\(record.losses)", tint: Theme.danger)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(record.band.label) : \(record.wins) victoires, \(record.draws) nulles, \(record.losses) défaites"))
    }

    // MARK: Puzzles

    @ViewBuilder
    private func puzzleCard(_ summary: ProgressionSummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader("Puzzles", systemImage: "puzzlepiece.fill", tint: Theme.violet)

            HStack(alignment: .firstTextBaseline) {
                Text(summary.puzzleSuccessRate.map { "\(Int(($0 * 100).rounded())) %" } ?? "—")
                    // Même bride que le chiffre de précision du bilan de
                    // partie : il suit Dynamic Type, plafonné à 1,5×.
                    .scaledSystemFont(
                        size: 40, relativeTo: .largeTitle,
                        weight: .bold, maximumScale: 1.5
                    )
                    .monospacedDigit()
                    .foregroundStyle(Theme.violet)
                VStack(alignment: .leading, spacing: 2) {
                    Text("de réussite")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                    Text("\(summary.puzzleSuccesses) sur \(summary.puzzleAttempts) tentatives")
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer()
            }
            .accessibilityElement(children: .combine)

            if let tier = summary.reachedTier {
                HStack(spacing: 8) {
                    Image(systemName: "flag.checkered")
                        .font(.footnote)
                        .foregroundStyle(Theme.accent)
                    Text("Niveau atteint : ")
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                    + Text(LocalizedStringKey(tier.label))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
                .accessibilityElement(children: .combine)
            }

            if !summary.puzzlesByTier.isEmpty {
                Divider().overlay(Theme.stroke)
                Text("Réussite par difficulté")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                ForEach(summary.puzzlesByTier) { record in
                    tierRow(record)
                }
            }

            if !summary.weakestThemes.isEmpty {
                Divider().overlay(Theme.stroke)
                HStack {
                    Text("À travailler")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                }
                ForEach(summary.weakestThemes.prefix(3)) { record in
                    Button {
                        onTrainTheme(record.theme)
                    } label: {
                        weakThemeRow(record)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityIdentifier("progressionPuzzles")
    }

    private func tierRow(_ record: ProgressionSummary.TierRecord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(LocalizedStringKey(record.tier.label))
                    .font(.subheadline)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text("\(Int((record.successRate * 100).rounded())) %")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }
            // Barre de réussite : lecture d'un coup d'œil, pas besoin d'un
            // graphe pour un simple ratio.
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surfaceElevated)
                    Capsule()
                        .fill(Theme.tintGradient(Theme.violet))
                        .frame(width: max(4, geo.size.width * record.successRate))
                }
            }
            .frame(height: 6)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(record.tier.label) : \(Int((record.successRate * 100).rounded())) % de réussite sur \(record.attempts)"))
    }

    private func weakThemeRow(_ record: PuzzleStats.ThemeRecord) -> some View {
        HStack(spacing: 8) {
            Image(systemName: record.theme.icon)
                .font(.caption)
                .foregroundStyle(Theme.warning)
            Text(LocalizedStringKey(record.theme.label))
                .font(.caption)
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Text("\(Int((record.failureRate * 100).rounded())) % d'échecs")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Theme.textTertiary)
            Image(systemName: "chevron.forward")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.accent)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("Lancer une série sur ce thème"))
    }

    // MARK: État vide

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 46))
                .foregroundStyle(Theme.textTertiary)
            Text("Rien à afficher pour l'instant")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text("Jouez une partie contre l'ordinateur ou résolvez quelques puzzles : votre progression apparaîtra ici.")
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
        .padding(.horizontal, 24)
    }

    // MARK: Briques

    private func cardHeader(_ title: LocalizedStringKey, systemImage: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            IconBadge(systemImage: systemImage, tint: tint, size: 34)
            Text(title)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
        }
    }

    private func statTile(_ value: String, _ label: LocalizedStringKey, tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Theme.surfaceElevated.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func pill(_ value: String, tint: Color) -> some View {
        Text(value)
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(tint)
            .frame(minWidth: 26)
            .padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
    }

    // MARK: Chargement

    // MARK: Mémorisation

    /// Ce que la répétition espacée a produit. Une mémorisation sans bilan
    /// demande de la confiance sans jamais rien montrer en retour — et c'est
    /// justement ce dont on a besoin pour s'y tenir. (Écran porté depuis
    /// Android, où il existait d'abord.)
    @ViewBuilder
    private func memoryCard(_ memory: TrainingStats) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader("Mémorisation", systemImage: "brain.head.profile", tint: Theme.accent)

            HStack(spacing: 10) {
                statTile("\(memory.studied)", "positions", tint: Theme.textPrimary)
                statTile("\(memory.solid)", "acquises", tint: Theme.accent)
                statTile("\(memory.hard)", "à raffermir", tint: Theme.danger)
            }
            HStack(spacing: 10) {
                statTile("\(memory.due)", "à réviser", tint: Theme.warning)
                statTile("\(memory.reviewsThisWeek)", "cette semaine", tint: Theme.info)
                statTile(memory.retentionLabel, "réussite", tint: Theme.violet)
            }
            if let next = memory.nextDueLabel() {
                Text(next)
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .accessibilityIdentifier("nextReview")
            }
        }
        .cardStyle()
    }

    // MARK: Devinez le coup

    /// Les parties de maîtres devinées (29/11/2026) : la part des points sur les dernières parties et sa tendance,
    /// puis les compteurs. Mêmes chiffres qu'en tête de l'explorateur (``GuessStats``).
    @ViewBuilder
    private func guessCard(_ stats: GuessStats) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader("Coup de maître", systemImage: AppSymbol.masterstroke, tint: Theme.gold)

            if let recent = stats.recentAverage {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(recent) %")
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(Theme.textPrimary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("des points sur vos \(stats.recentCount) dernières parties")
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                        if let delta = stats.delta {
                            let sign = delta >= 0 ? "+" : "\u{2212}"
                            Text(LocalizationController.string("%@ points par rapport aux dix précédentes", "\(sign)\(abs(delta))"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(delta >= 0 ? Theme.accent : Theme.danger)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("progressionGuessRecent")
            }

            HStack(spacing: 10) {
                statTile("\(stats.games)", "parties", tint: Theme.textPrimary)
                statTile("\(stats.moves)", "coups devinés", tint: Theme.gold)
                statTile("\(stats.percent) %", "des points", tint: Theme.accent)
            }
            HStack(spacing: 10) {
                statTile("\(stats.rightPercent) %", "justes", tint: Theme.accent)
                statTile("\(stats.masterPercent) %", "coups du maître", tint: Theme.gold)
                statTile(stats.record.map { "\($0) %" } ?? "—", "record", tint: Theme.warning)
            }
            Text("Record : la meilleure partie d'au moins \(GuessStats.minimumMovesForRecord) coups devinés.")
                .font(.caption)
                .foregroundStyle(Theme.textTertiary)
            Button(action: onOpenGuessStats) {
                HStack(spacing: 6) {
                    Text("Toutes les statistiques").font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.forward").font(.caption.weight(.bold))
                }
                .foregroundStyle(Theme.gold)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(Theme.gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("progressionGuessAllStats")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
        .accessibilityIdentifier("progressionGuess")
    }

    private func load() {
        medals = MedalHistory.compute(days: TrainingDays.all())
        // Fusionne d'abord la progression puzzles synchronisée (autres
        // appareils) dans les Puzzle locaux, pour que le bilan la reflète.
        PuzzleProgressSync.reconcileIfStale(in: modelContext)
        // Parties : petite table, chargement complet sans risque. `playedAt`
        // reste chargée (pas dans `propertiesToFetch` réduit, contrairement
        // aux puzzles ci-dessous) : c'est elle qui alimente le sélecteur de
        // période ci-dessus.
        allGames = (try? modelContext.fetch(FetchDescriptor<GameRecord>())) ?? []

        // Puzzles : UNIQUEMENT ceux tentés (voir l'avertissement d'en-tête).
        // Hors collections importées : voir ``PuzzleQueueView/refresh()``.
        let importedRaw = PuzzleSource.imported.rawValue
        var attempted = FetchDescriptor<Puzzle>(predicate: #Predicate { puzzle in
            ((puzzle.successCount ?? 0) > 0 || (puzzle.failureCount ?? 0) > 0)
                && (puzzle.sourceRaw ?? "") != importedRaw
        })
        attempted.propertiesToFetch = [\.successCount, \.failureCount, \.themeRaw, \.rating]
        puzzles = (try? modelContext.fetch(attempted)) ?? []

        // La mémorisation : l'état courant des positions, et le JOURNAL pour
        // la rétention — la table ne porte que l'état, le journal les notes.
        let progress = (try? modelContext.fetch(FetchDescriptor<OpeningPositionProgress>())) ?? []
        let logs = (try? modelContext.fetch(FetchDescriptor<OpeningReviewLog>())) ?? []
        memory = TrainingStats.compute(progress: progress, logs: logs)

        // « Devinez le coup » : un essai par partie jouée, petite table.
        guess = GuessStats.compute((try? modelContext.fetch(FetchDescriptor<GuessAttemptRecord>())) ?? [])
    }
}
