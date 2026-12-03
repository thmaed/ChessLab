import Charts
import SwiftData
import SwiftUI

/// Les statistiques détaillées de « Coup de maître » (01/12/2026) : ouvertes depuis les chiffres en tête de l'écran
/// de choix et depuis la carte de Progression. Les chiffres viennent de ``GuessInsights``. Pendant Android :
/// `GuessStatsScreen.kt`.
struct GuessStatsView: View {
    @Query private var attempts: [GuessAttemptRecord]
    @Environment(\.modelContext) private var modelContext

    private static let masters = MasterGameLibrary.players(in: MasterGameLibrary.games)

    var body: some View {
        let stats = GuessStats.compute(attempts)
        let insights = GuessInsights.compute(attempts, games: MasterGameLibrary.games, keys: MasterGameLibrary.scoreKeys,
                                             masters: Self.masters)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let stats, let insights {
                    summaryCard(stats)
                    if insights.history.count >= 2 { historyCard(insights) }
                    answersCard(insights)
                    keyMomentsCard(insights)
                    mastersCard(insights)
                    if !insights.eras.isEmpty { sharesCard(title: "Par époque", icon: "clock", rows: insights.eras.map { (GuessStatsText.era($0.era), $0.share) }, id: "guess_stats_eras") }
                    if !insights.families.isEmpty { sharesCard(title: "Par ouverture", icon: "book", rows: insights.families.map { (GuessStatsText.family($0.family), $0.share) }, id: "guess_stats_openings") }
                    collectionCard(insights)
                } else {
                    Text("Jouez une partie jusqu'au bilan : vos statistiques apparaîtront ici.")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .cardStyle()
                }
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
        .navigationTitle("Statistiques")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .accessibilityIdentifier("guess_stats_screen")
        .onAppear { GuessStatsSampleSeeder.seedIfRequested(in: modelContext) }
    }

    // MARK: Les cartes

    private func summaryCard(_ stats: GuessStats) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            header("Coup de maître", icon: AppSymbol.masterstroke, tint: Theme.gold)
            HStack(spacing: 10) {
                tile("\(stats.games)", "parties", tint: Theme.textPrimary)
                tile("\(stats.moves)", "coups devinés", tint: Theme.gold)
                tile("\(stats.percent) %", "des points", tint: Theme.accent)
            }
            HStack(spacing: 10) {
                tile("\(stats.rightPercent) %", "justes", tint: Theme.accent)
                tile("\(stats.masterPercent) %", "coups du maître", tint: Theme.gold)
                tile(stats.record.map { "\($0) %" } ?? "—", "record", tint: Theme.warning)
            }
        }
        .cardStyle()
    }

    private func historyCard(_ insights: GuessInsights) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            header("Votre progression", icon: "chart.xyaxis.line", tint: Theme.accent)
            Chart(insights.history, id: \.index) { point in
                if insights.history.count <= 60 {
                    PointMark(x: .value("Partie", point.index), y: .value("Points", point.percent))
                        .foregroundStyle(Theme.textTertiary)
                        .symbolSize(16)
                }
                LineMark(x: .value("Partie", point.index), y: .value("Moyenne", point.rolling))
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5))
                    .interpolationMethod(.monotone)
            }
            // Un axe resserré sur ce qui est joué (45–85 % tenait dans la moitié du cadre) : la progression se lit.
            .chartYScale(domain: insights.chartRange)
            .chartYAxis { AxisMarks(values: insights.chartRange.axisValues) }
            .frame(height: 160)
            Text("Chaque point est une partie ; la ligne, la moyenne des \(GuessInsights.rollingWindow) dernières.")
                .font(.caption).foregroundStyle(Theme.textTertiary)
        }
        .cardStyle()
        .accessibilityIdentifier("guess_stats_history")
    }

    @ViewBuilder
    private func answersCard(_ insights: GuessInsights) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            header("Vos réponses", icon: "checklist", tint: Theme.accent)
            if insights.detailedMoves == 0 {
                Text("Le détail de vos réponses se remplit à partir de votre prochaine partie.")
                    .font(.subheadline).foregroundStyle(Theme.textSecondary)
            } else {
                let order = GuessStatsText.verdictOrder.filter { (insights.verdicts[$0] ?? 0) > 0 }
                GeometryReader { geometry in
                    HStack(spacing: 2) {
                        ForEach(order, id: \.self) { verdict in
                            let share = Double(insights.verdicts[verdict] ?? 0) / Double(insights.detailedMoves)
                            Rectangle().fill(GuessStatsText.tint(verdict))
                                .frame(width: max(2, (geometry.size.width - CGFloat(order.count - 1) * 2) * share))
                        }
                    }
                }
                .frame(height: 14)
                .clipShape(Capsule())
                VStack(spacing: 6) {
                    ForEach(GuessStatsText.verdictOrder, id: \.self) { verdict in
                        let count = insights.verdicts[verdict] ?? 0
                        HStack(spacing: 8) {
                            Circle().fill(GuessStatsText.tint(verdict)).frame(width: 10, height: 10)
                            Text(GuessStatsText.verdictLabel(verdict)).font(.subheadline).foregroundStyle(Theme.textPrimary)
                            Spacer(minLength: 8)
                            Text(verbatim: "\(count)").font(.subheadline.monospacedDigit()).foregroundStyle(Theme.textSecondary)
                            Text(verbatim: "\(GuessStats.percent(count, insights.detailedMoves)) %")
                                .font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.textPrimary)
                                .frame(minWidth: 48, alignment: .trailing)
                        }
                    }
                }
                Text("Sur \(insights.detailedMoves) coups devinés depuis la version 2.5.")
                    .font(.caption).foregroundStyle(Theme.textTertiary)
            }
        }
        .cardStyle()
        .accessibilityIdentifier("guess_stats_answers")
    }

    @ViewBuilder
    private func keyMomentsCard(_ insights: GuessInsights) -> some View {
        if insights.brilliantTotal + insights.masterErrorsTotal > 0 {
            VStack(alignment: .leading, spacing: 12) {
                header("Moments clés", icon: "sparkles", tint: Theme.gold)
                if insights.brilliantTotal > 0 {
                    momentRow(symbol: "!!", tint: MoveQuality.brilliant.tint, title: "Coups brillants trouvés",
                              detail: "Le maître joue « !! » ou « ! », et vous trouvez son coup ou un aussi bon.",
                              found: insights.brilliantFound, total: insights.brilliantTotal)
                }
                if insights.masterErrorsTotal > 0 {
                    momentRow(symbol: "?", tint: MoveQuality.mistake.tint, title: "Erreurs du maître corrigées",
                              detail: "Le maître se trompe (« ?! », « ? », « ?? »), et vous jouez mieux que lui.",
                              found: insights.masterErrorsImproved, total: insights.masterErrorsTotal)
                }
            }
            .cardStyle()
            .accessibilityIdentifier("guess_stats_moments")
        }
    }

    private func momentRow(symbol: String, tint: Color, title: LocalizedStringKey, detail: LocalizedStringKey,
                           found: Int, total: Int) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(verbatim: symbol)
                .font(.headline.weight(.heavy)).foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(Circle().fill(tint.opacity(0.16)))
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 8)
                    Text(verbatim: "\(found) / \(total)").font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(tint)
                }
                Text(detail).font(.caption).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func mastersCard(_ insights: GuessInsights) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            header("Par maître", icon: "person.2", tint: Theme.gold)
            if insights.masters.isEmpty {
                Text("Devinez au moins \(GuessInsights.minimumMovesPerMaster) coups dans les parties d'un même maître pour le voir ici.")
                    .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                let extremes = insights.masterExtremes()
                if !extremes.toughest.isEmpty {
                    Text("Ceux que vous lisez le mieux").font(.caption.weight(.semibold)).foregroundStyle(Theme.textTertiary)
                }
                ForEach(extremes.best, id: \.name) { master in
                    shareRow(Text(verbatim: MasterGameLibrary.displayName(master.name)), master.share, tint: Theme.accent)
                }
                if !extremes.toughest.isEmpty {
                    Text("Ceux qui vous résistent").font(.caption.weight(.semibold)).foregroundStyle(Theme.textTertiary)
                        .padding(.top, 4)
                    ForEach(extremes.toughest, id: \.name) { master in
                        shareRow(Text(verbatim: MasterGameLibrary.displayName(master.name)), master.share, tint: Theme.warning)
                    }
                }
            }
        }
        .cardStyle()
        .accessibilityIdentifier("guess_stats_masters")
    }

    private func sharesCard(title: LocalizedStringKey, icon: String, rows: [(LocalizedStringKey, GuessInsights.Share)],
                            id: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            header(title, icon: icon, tint: Theme.teal)
            ForEach(rows.indices, id: \.self) { index in
                shareRow(Text(rows[index].0), rows[index].1, tint: Theme.teal)
            }
        }
        .cardStyle()
        .accessibilityIdentifier(id)
    }

    private func collectionCard(_ insights: GuessInsights) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            header("Votre collection", icon: "square.stack.3d.up", tint: Theme.gold)
            progressRow("Parties du recueil", insights.libraryPlayed, insights.libraryTotal)
            progressRow("Parties célèbres", insights.famousPlayed, insights.famousTotal)
            progressRow("Maîtres rencontrés", insights.mastersMet, insights.mastersTotal)
            if insights.importedPlayed > 0 {
                HStack {
                    Text("Vos parties importées").font(.subheadline).foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Text(verbatim: "\(insights.importedPlayed)").font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.textPrimary)
                }
            }
        }
        .cardStyle()
        .accessibilityIdentifier("guess_stats_collection")
    }

    // MARK: Briques

    private func header(_ title: LocalizedStringKey, icon: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            IconBadge(systemImage: icon, tint: tint, size: 34)
            Text(title).font(.headline).foregroundStyle(Theme.textPrimary)
        }
    }

    private func tile(_ value: String, _ label: LocalizedStringKey, tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(verbatim: value).font(.title2.weight(.bold).monospacedDigit()).foregroundStyle(tint)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.caption).foregroundStyle(Theme.textSecondary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Theme.surfaceElevated.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// Un nom, la barre de sa part des points, et le nombre de coups devinés.
    private func shareRow(_ title: Text, _ share: GuessInsights.Share, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                title.font(.subheadline).foregroundStyle(Theme.textPrimary).lineLimit(1)
                Spacer(minLength: 8)
                Text("\(share.moves) coups devinés").font(.caption.monospacedDigit()).foregroundStyle(Theme.textTertiary)
                Text(verbatim: "\(share.percent) %").font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary).frame(minWidth: 48, alignment: .trailing)
            }
            bar(Double(share.percent) / 100, tint: tint)
        }
    }

    private func progressRow(_ title: LocalizedStringKey, _ value: Int, _ total: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.subheadline).foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 8)
                Text(verbatim: "\(value) / \(total)").font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
            }
            bar(total == 0 ? 0 : Double(value) / Double(total), tint: Theme.gold)
        }
    }

    private func bar(_ fraction: Double, tint: Color) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceElevated)
                Capsule().fill(tint).frame(width: max(fraction > 0 ? 4 : 0, geometry.size.width * min(1, fraction)))
            }
        }
        .frame(height: 6)
    }
}

/// Libellés et teintes des statistiques détaillées.
enum GuessStatsText {
    static let verdictOrder: [GuessTheMove.Verdict] = [.master, .better, .equal, .close, .inaccurate, .wrong, .revealed]

    static func verdictLabel(_ verdict: GuessTheMove.Verdict) -> LocalizedStringKey {
        switch verdict {
        case .master: "Coup du maître"
        case .better: "Meilleur que le maître"
        case .equal: "Aussi bon"
        case .close: "Presque"
        case .inaccurate: "Imprécis"
        case .wrong: "Faux"
        case .revealed: "Coup montré"
        }
    }

    /// Une couleur par verdict : l'or du maître, le vert des coups justes, puis l'orange et le rouge.
    static func tint(_ verdict: GuessTheMove.Verdict) -> Color {
        switch verdict {
        case .master: Theme.gold
        case .better: Theme.accent
        case .equal: Theme.accent.opacity(0.55)
        case .close: Theme.warning
        case .inaccurate: Theme.danger.opacity(0.6)
        case .wrong: Theme.danger
        case .revealed: Theme.textTertiary
        }
    }

    static func era(_ era: MasterGameLibrary.Era) -> LocalizedStringKey {
        switch era {
        case .romantic: "Avant 1900"
        case .classical: "1900–1945"
        case .modern: "1946–1999"
        case .contemporary: "Depuis 2000"
        }
    }

    static func family(_ family: MasterGameLibrary.EcoFamily) -> LocalizedStringKey {
        switch family {
        case .a: "A · Ouvertures de flanc"
        case .b: "B · Semi-ouvertes"
        case .c: "C · Ouvertes et Française"
        case .d: "D · Fermées"
        case .e: "E · Indiennes"
        }
    }
}

/// Des essais d'exemple pour regarder l'écran sans jouer quinze parties : `-seedGuessStats` (captures, tests
/// d'interface). Même parti pris que ``LibrarySampleSeeder`` : compilé sous `#if DEBUG` seulement.
enum GuessStatsSampleSeeder {
    @MainActor
    static func seedIfRequested(in context: ModelContext) {
        #if DEBUG
        guard CommandLine.arguments.contains("-seedGuessStats") else { return }
        let games = MasterGameLibrary.games
        guard !games.isEmpty else { return }
        let marker = UUID(uuidString: "6E0D5EED-0000-4000-8000-000000000000")!
        let existing = (try? context.fetch(FetchDescriptor<GuessAttemptRecord>())) ?? []
        guard !existing.contains(where: { $0.id == marker }) else { return }
        // Seize parties, des maîtres les plus présents, des résultats qui montent peu à peu.
        let masters = Set(MasterGameLibrary.players(in: games).prefix(6).map(\.name))
        let chosen = games.filter { masters.contains($0.white) || masters.contains($0.black) }.prefix(16)
        let pattern = "mBmSeSmEcIwMbUmGrSiOmSeEcSwBmKbI"
        for (index, game) in chosen.enumerated() {
            let moves = 10 + index % 5
            var detail = ""
            for move in 0..<moves {
                let at = ((index * 7 + move * 3) % (pattern.count / 2)) * 2
                let start = pattern.index(pattern.startIndex, offsetBy: at)
                detail += pattern[start..<pattern.index(start, offsetBy: 2)]
            }
            let answers = GuessDetail.decode(detail)
            let points = answers.reduce(0) { $0 + $1.verdict.points } + (index > 8 ? 4 : 0)
            let record = GuessAttemptRecord(
                gameKey: MasterGameLibrary.scoreKey(game), points: min(points, moves * 3), maxPoints: moves * 3,
                rightCount: answers.filter(\.verdict.isRight).count,
                masterCount: answers.filter { $0.verdict == .master }.count,
                detail: detail, playedAt: Date().addingTimeInterval(TimeInterval((index - 20) * 86_400))
            )
            if index == 0 { record.id = marker }
            context.insert(record)
        }
        try? context.save()
        #endif
    }
}
