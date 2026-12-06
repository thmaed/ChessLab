import SwiftUI

/// Une PETITE aide, ouverte depuis un module (29/11/2026) : ce qu'il faut savoir pour jouer, en un écran, et un
/// lien vers la rubrique complète de l'Aide. Faite pour « Coup de maître » (le barème), réutilisable par d'autres
/// modules aux règles invisibles (Visualisation, Woodpecker…). Pendant Android : `QuickHelpSheet.kt`.
///
/// Le contenu n'est pas recopié dans l'Aide : la rubrique du module y affiche la MÊME vue (voir
/// ``HelpView/Module/extra``), un seul texte pour les deux endroits.
struct QuickHelpSheet<Content: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    let tint: Color
    /// La rubrique de l'Aide à ouvrir par « Toute l'aide du mode » (``HelpView/focus``).
    let helpModule: String
    @ViewBuilder let content: () -> Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        IconBadge(systemImage: systemImage, tint: tint, size: 36)
                        Text(title).font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                    }
                    content()
                    NavigationLink {
                        HelpView(focus: helpModule, embedded: true)
                    } label: {
                        HStack(spacing: 4) {
                            Text("Toute l'aide du mode")
                            Image(systemName: "arrow.forward")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tint)
                    }
                    .accessibilityIdentifier("quickHelp_more")
                }
                .padding(20)
                .frame(maxWidth: Theme.readableWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .appBackground()
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fermer") { dismiss() }.accessibilityIdentifier("quickHelp_close")
                }
            }
        }
        .accessibilityIdentifier("quickHelp")
    }
}

/// Le barème de « Coup de maître » : ce que rapporte chaque verdict, et ce que comptent le score et le record.
/// Affiché dans la petite aide du module ET dans sa rubrique de l'Aide.
struct GuessScoringTable: View {
    private struct Row: Identifiable {
        let label: LocalizedStringKey
        let verdict: GuessTheMove.Verdict
        var id: String { verdict.rawValue }
    }

    private let rows: [Row] = [
        .init(label: "Le coup du maître", verdict: .master),
        .init(label: "Un coup meilleur que celui du maître", verdict: .better),
        .init(label: "Un coup aussi bon", verdict: .equal),
        .init(label: "Un coup un peu moins bon", verdict: .close),
        .init(label: "Une imprécision ou pire", verdict: .inaccurate),
        .init(label: "« Montrer le coup »", verdict: .revealed),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Divider().overlay(Theme.stroke) }
                    HStack {
                        Text(row.label).font(.subheadline).foregroundStyle(Theme.textPrimary)
                        if row.verdict.isRight {
                            Text("juste").font(.caption2.weight(.bold)).foregroundStyle(Theme.accent)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Theme.accent.opacity(0.14), in: Capsule())
                        }
                        Spacer(minLength: 8)
                        Text(verbatim: row.verdict.points > 0 ? "+\(row.verdict.points)" : "0")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(row.verdict.points > 0 ? Theme.gold : Theme.textTertiary)
                    }
                    .padding(.vertical, 8)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.horizontal, 12)
            .background(Theme.surfaceElevated.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityIdentifier("guess_scoringTable")

            VStack(alignment: .leading, spacing: 6) {
                Text("Stockfish compare votre coup à celui du maître, dans la même position.")
                Text("Votre score : la part des points obtenus sur les coups devinés.")
                Text("Record : votre meilleure partie d'au moins \(GuessStats.minimumMovesForRecord) coups devinés.")
            }
            .font(.footnote)
            .foregroundStyle(Theme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// La petite aide de « Coup de maître » : le barème.
struct GuessScoringHelpSheet: View {
    var body: some View {
        QuickHelpSheet(title: "Le score", systemImage: AppSymbol.masterstroke, tint: Theme.gold, helpModule: "guess") {
            GuessScoringTable()
        }
    }
}
