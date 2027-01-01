import SwiftData
import SwiftUI

/// « Mes erreurs » : où en sont les puzzles tirés de vos parties, et où les erreurs reviennent (02/12/2026).
/// Un toucher sur un thème ou une phase lance la série correspondante. Pendant Android : `MyMistakesScreen.kt`.
struct MyMistakesView: View {
    let onStartSession: (PuzzleSessionFilter) -> Void
    /// « Tous mes puzzles » (18/12/2026, demande de Mohammed) : la liste, pour trier, marquer, supprimer.
    var onOpenList: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @State private var summary = MyMistakesSummary()
    @State private var starredCount = 0
    @State private var loaded = false

    var body: some View {
        ScrollView {
            if summary.total == 0, loaded {
                EmptyStateView(
                    "Aucune erreur pour l'instant",
                    systemImage: "checkmark.seal",
                    description: Text("Analysez une partie : vos erreurs apparaîtront ici, et reviendront dans la séance du jour.")
                )
                .padding(.top, 60)
            } else {
                VStack(alignment: .leading, spacing: 22) {
                    hero
                    listRow
                    if !summary.themes.isEmpty { breakdown("Par thème", buckets: summary.themes, tint: Theme.violet, isPhase: false) }
                    breakdown("Par phase de la partie", buckets: summary.phases, tint: Theme.info, isPhase: true)
                }
                .padding(20)
                .frame(maxWidth: Theme.readableWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .appBackground()
        .navigationTitle("Mes erreurs")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear(perform: load)
        .onReceive(NotificationCenter.default.publisher(for: CloudImportResponder.didApply)) { _ in load() }
    }

    private func load() {
        // Aucun puzzle n'est ouvert ici : les puzzles venus d'ailleurs, et leurs suppressions, s'appliquent.
        OwnPuzzleSync.sync(in: modelContext)
        let own = PuzzleSource.ownGames.rawValue
        let all = (try? modelContext.fetch(FetchDescriptor<Puzzle>(predicate: #Predicate { ($0.sourceRaw ?? "") == own }))) ?? []
        summary = MyMistakesSummary.make(from: all.map {
            MistakeRecord(theme: $0.themeRaw ?? PuzzleTheme.tactic.rawValue, phase: $0.phaseRaw, repetitions: $0.repetitions ?? 0, dueDate: $0.dueDate)
        })
        starredCount = all.filter { $0.isStarred ?? false }.count
        loaded = true
    }

    // MARK: Le bilan

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(summary.due)")
                    .font(.system(size: 54, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(summary.due > 0 ? Theme.warning : Theme.accent)
                    .accessibilityIdentifier("mistakesDue")
                Text("à revoir")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
            }
            gauge
            HStack(spacing: 16) {
                legend("\(summary.acquired)", "acquises", Theme.accent)
                legend("\(summary.waiting)", "en attente", Theme.violet)
                legend("\(summary.due)", "à revoir", Theme.warning)
            }
            Button {
                onStartSession(PuzzleSessionFilter(source: .ownGames))
            } label: {
                Label("S'entraîner", systemImage: "play.fill")
                    .font(.headline)
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Capsule().fill(Theme.accentGradient))
            }
            .buttonStyle(.pressable)
            .accessibilityIdentifier("mistakesTrain")
            VStack(spacing: 8) {
                Button {
                    onStartSession(PuzzleSessionFilter(source: .ownGames, drill: true))
                } label: {
                    Label("Répéter", systemImage: "repeat")
                        .font(.headline)
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Theme.accent.opacity(0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("mistakesRepeat")
                if starredCount > 0 {
                    Button {
                        onStartSession(PuzzleSessionFilter(source: .ownGames, drill: true, starredOnly: true))
                    } label: {
                        Label("Répéter les marqués · \(starredCount)", systemImage: "star.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.warning)
                            .frame(maxWidth: .infinity).padding(.vertical, 11)
                            .background(Theme.warning.opacity(0.10), in: Capsule())
                            .overlay(Capsule().strokeBorder(Theme.warning.opacity(0.40), lineWidth: 1))
                            .tapTargetInset(vertical: 2)
                    }
                    .buttonStyle(.pressable)
                    .tapTargetOutset(vertical: 2)
                    .accessibilityIdentifier("mistakesRepeatStarred")
                }
                Text("Tous vos puzzles, à volonté. Vos révisions programmées ne changent pas.")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
        .cardStyle()
    }

    /// L'entrée de la liste : tous les puzzles un par un.
    private var listRow: some View {
        Button(action: onOpenList) {
            HStack(spacing: 12) {
                Image(systemName: "list.bullet.rectangle")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tous mes puzzles")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Trier, marquer d'une étoile, supprimer")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                }
                // Le texte d'abord : sans priorité, la pile partage la place avec le `Spacer` qui suit et repliait
                // « Trier, marquer d'une étoile, supprimer » à mi-largeur (vu le 31/12/2026).
                .layoutPriority(1)
                Spacer()
                Text("\(summary.total)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Theme.textTertiary)
                Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(Theme.textTertiary)
            }
            .padding(16)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("mistakesAllPuzzles")
    }

    /// Une barre en trois tronçons : acquises, en attente, à revoir.
    private var gauge: some View {
        GeometryReader { proxy in
            let total = max(summary.total, 1)
            HStack(spacing: 3) {
                segment(summary.acquired, of: total, width: proxy.size.width, Theme.accent)
                segment(summary.waiting, of: total, width: proxy.size.width, Theme.violet)
                segment(summary.due, of: total, width: proxy.size.width, Theme.warning)
            }
        }
        .frame(height: 12)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func segment(_ count: Int, of total: Int, width: CGFloat, _ tint: Color) -> some View {
        if count > 0 { Capsule().fill(tint).frame(width: max(8, width * CGFloat(count) / CGFloat(total))) }
    }

    private func legend(_ value: String, _ label: LocalizedStringKey, _ tint: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(tint).frame(width: 8, height: 8)
            Text(value).font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Theme.textPrimary)
            Text(label).font(.footnote).foregroundStyle(Theme.textSecondary)
        }
    }

    // MARK: La répartition

    private func breakdown(_ title: LocalizedStringKey, buckets: [MyMistakesSummary.Bucket], tint: Color, isPhase: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .textCase(.uppercase)
                .tracking(0.4)
            VStack(spacing: 8) {
                ForEach(buckets) { bucket in row(bucket, tint: tint, isPhase: isPhase) }
            }
        }
    }

    private func row(_ bucket: MyMistakesSummary.Bucket, tint: Color, isPhase: Bool) -> some View {
        let maxTotal = max((isPhase ? summary.phases : summary.themes).map(\.total).max() ?? 1, 1)
        let phase = isPhase ? GamePhase(rawValue: bucket.key) : nil
        let theme = isPhase ? nil : PuzzleTheme(rawValue: bucket.key)
        return Button {
            onStartSession(PuzzleSessionFilter(phase: phase, theme: theme, source: .ownGames))
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: phase?.icon ?? theme?.icon ?? "puzzlepiece")
                        .foregroundStyle(tint)
                        .frame(width: 22)
                    Text(LocalizedStringKey(phase?.label ?? theme?.label ?? bucket.key))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    if bucket.due > 0 {
                        Text("\(bucket.due)")
                            .font(.caption.weight(.bold).monospacedDigit())
                            .foregroundStyle(Theme.background)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(Theme.warning, in: Capsule())
                    }
                    Text("\(bucket.acquired)/\(bucket.total)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Theme.textTertiary)
                    Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(Theme.textTertiary)
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule().fill(tint.opacity(0.35))
                            .frame(width: proxy.size.width * CGFloat(bucket.total) / CGFloat(maxTotal))
                        Capsule().fill(tint)
                            .frame(width: proxy.size.width * CGFloat(bucket.acquired) / CGFloat(maxTotal))
                    }
                }
                .frame(height: 6)
            }
            .padding(14)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
            .opacity(bucket.total == 0 ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(bucket.total == 0)
        .accessibilityIdentifier(isPhase ? "mistakesPhase-\(bucket.key)" : "mistakesTheme-\(bucket.key)")
    }
}
