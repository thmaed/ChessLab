import SwiftUI

/// « Médailles » (2.8) : la prochaine médaille et sa progression, les cinq paliers avec ce qui a été gagné et quand, le
/// record et le total des jours. Tout vient de ``MedalHistory``, recalculé à chaque apparition. Pendant Android :
/// `MedalsScreen.kt`.
struct MedalsView: View {
    @State private var history = MedalHistory.empty

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                hero
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(history.entries) { entry in row(entry) }
                }
                .padding(.vertical, 6)
                .cardStyle()
                HStack(spacing: 12) {
                    figure(Self.daysShort(history.bestStreak), "Record", identifier: "medalsBest")
                    figure("\(history.totalDays)", "Jours d'entraînement", identifier: "medalsTotal")
                }
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
        .navigationTitle("Médailles")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear { history = MedalHistory.compute(days: TrainingDays.all()) }
        .accessibilityIdentifier("medalsScreen")
    }

    /// « 34 j ».
    static func daysShort(_ days: Int) -> String { LocalizationController.string("%lld j", days) }

    /// La prochaine médaille de la série en cours ; le diamant acquis, la série elle-même.
    @ViewBuilder private var hero: some View {
        HStack(spacing: 16) {
            if let next = history.nextMedal {
                MedalBadge(medal: next, status: .next(progress: Double(history.currentStreak) / Double(next.days)), size: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Prochaine médaille")
                        .font(.caption.weight(.bold))
                        .textCase(.uppercase)
                        .foregroundStyle(Theme.textSecondary)
                    Text(verbatim: next.name)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(verbatim: LocalizationController.string("%lld / %lld jours", history.currentStreak, next.days))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                MedalBadge(medal: .diamond, size: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: StreakMedal.diamond.name)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(verbatim: DailySessionView.streakText(history.currentStreak))
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(2)
        .cardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("medalsHero")
    }

    private func row(_ entry: MedalHistory.Entry) -> some View {
        HStack(spacing: 14) {
            MedalBadge(medal: entry.medal, status: status(of: entry), size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: entry.medal.name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(verbatim: detail(of: entry))
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("medalRow_\(entry.medal.days)")
    }

    /// Pleine si gagnée un jour ; sinon l'anneau pour le premier palier jamais atteint, un contour pour les suivants.
    private func status(of entry: MedalHistory.Entry) -> MedalBadge.Status {
        Self.status(of: entry.medal, in: history)
    }

    static func status(of medal: StreakMedal, in history: MedalHistory) -> MedalBadge.Status {
        if history.entry(for: medal).isEarned { return .earned }
        let firstUnearned = history.entries.first { !$0.isEarned }?.medal
        return medal == firstUnearned
            ? .next(progress: Double(history.currentStreak) / Double(medal.days))
            : .locked
    }

    /// « Obtenue le 9 sept. 2026 », « 4 fois · première le 2 sept. 2026 », « Encore 18 jours », « Pas encore obtenue ».
    private func detail(of entry: MedalHistory.Entry) -> String {
        if let first = entry.firstEarned, entry.count > 0 {
            let date = first.appFormatted(date: .abbreviated)
            return entry.count == 1
                ? LocalizationController.string("Obtenue le %@", date)
                : LocalizationController.string("%lld fois · première le %@", entry.count, date)
        }
        guard case .next = status(of: entry) else { return LocalizationController.string("Pas encore obtenue") }
        let left = entry.medal.days - history.currentStreak
        return left == 1
            ? LocalizationController.string("Encore 1 jour")
            : LocalizationController.string("Encore %lld jours", left)
    }

    private func figure(_ value: String, _ label: LocalizedStringKey, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
                .accessibilityIdentifier(identifier)
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}
