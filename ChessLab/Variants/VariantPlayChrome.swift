import ChessKit
import SwiftUI

// L'habillage COMMUN des écrans de partie des variantes (refonte du 04/12/2026) : un en-tête qui rappelle la variante
// et sa règle, des barres de joueur qui montrent à qui c'est de jouer, et un bandeau de résultat. Avant, les cinq
// écrans (Chess960, Fairy, Engine, Coup volé, Duck Chess) recopiaient chacun la même rangée de joueur, et rien, une
// fois le plateau ouvert, ne disait à quelle variante on jouait. UNE seule couleur d'accent : la teinte de la variante.

private struct VariantChromeCompactKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Vrai quand la place en hauteur est comptée (iPhone SE, Duo replié, paysage) : l'habillage se resserre pour
    /// laisser le plateau grand — voir ``BoardPanelLayout/compactChromeHeight``.
    var variantChromeCompact: Bool {
        get { self[VariantChromeCompactKey.self] }
        set { self[VariantChromeCompactKey.self] = newValue }
    }
}

/// En-tête : l'icône de la variante, son nom et son accroche, et « i » qui ouvre sa règle complète.
struct VariantHeader: View {
    let entry: VariantEntry
    /// Remplace le nom (Chess960 : « Chess960 · n° 518 »).
    var titleOverride: String? = nil

    @State private var showRules = false
    @Environment(\.variantChromeCompact) private var compact

    var body: some View {
        HStack(spacing: compact ? 8 : 10) {
            IconBadge(systemImage: entry.icon, customGlyph: entry.customGlyph, tint: entry.tint, size: compact ? 24 : 32)
            if compact {
                // Serré : le titre est déjà dans la barre de navigation — il ne reste que l'accroche.
                Text(verbatim: entry.tagline)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            } else {
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: titleOverride ?? entry.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(verbatim: entry.tagline)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            Button { showRules = true } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: compact ? 17 : 20, weight: .regular))
                    .foregroundStyle(entry.tint.lightened(by: 0.3))
                    .frame(width: compact ? 30 : 36, height: compact ? 30 : 36)
                    .tapTargetInset(horizontal: compact ? 7 : 4, vertical: compact ? 7 : 4)
            }
            .tapTargetOutset(horizontal: compact ? 7 : 4, vertical: compact ? 7 : 4)
            .accessibilityLabel("Règles de la variante")
            .accessibilityIdentifier("variant_rules_button")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, compact ? 2 : 6)
        .background {
            ZStack {
                Theme.surface
                LinearGradient(colors: [entry.tint.opacity(0.22), entry.tint.opacity(0.03)],
                               startPoint: .leading, endPoint: .trailing)
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(entry.tint.opacity(0.28), lineWidth: 1))
        .sheet(isPresented: $showRules) { VariantRulesSheet(entry: entry) }
    }
}

/// La règle complète de la variante, en feuille.
struct VariantRulesSheet: View {
    let entry: VariantEntry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        IconBadge(systemImage: entry.icon, customGlyph: entry.customGlyph, tint: entry.tint, size: 52)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: entry.title).font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                            Text(verbatim: entry.tagline).font(.subheadline).foregroundStyle(Theme.textSecondary)
                        }
                    }
                    HStack {
                        Spacer()
                        VariantMiniBoard(fen: entry.fen, variantID: entry.id, tint: entry.tint, side: 150)
                        Spacer()
                    }
                    Text(verbatim: entry.rules)
                        .font(.body)
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            .appBackground()
            .navigationTitle("Règles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// La barre d'un joueur : pastille de couleur du camp, avatar, nom, ce qui est propre à la variante, et la pendule.
/// Le camp AU TRAIT porte la teinte de la variante (liseré + voile) ; l'autre reste neutre.
struct VariantPlayerBar<Accessory: View, Trailing: View>: View {
    let name: String
    let side: Piece.Color
    let isEngine: Bool
    let tint: Color
    var isThinking = false
    var isToMove = false
    @ViewBuilder var accessory: () -> Accessory
    @ViewBuilder var trailing: () -> Trailing
    @Environment(\.variantChromeCompact) private var compact

    /// Le camp, en clair : on ne devine pas sa couleur à la position quand le plateau est retourné.
    @ViewBuilder private var sideLabel: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(side == .white ? Color.white : Color.black)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                .frame(width: 9, height: 9)
            Text(side == .white ? "Blancs" : "Noirs")
                .font(.caption2)
                .foregroundStyle(Theme.textTertiary)
            if isToMove {
                (Text(verbatim: "· ") + Text("au trait"))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(tint.lightened(by: 0.3))
            }
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(isToMove ? tint.opacity(0.24) : Color.white.opacity(0.07))
                Image(systemName: isEngine ? "cpu" : "person.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isToMove ? tint.lightened(by: 0.3) : Theme.textSecondary)
            }
            .frame(width: compact ? 26 : 32, height: compact ? 26 : 32)
            .accessibilityHidden(true)

            if compact {
                // Serré : tout sur UNE ligne.
                HStack(spacing: 8) {
                    Text(verbatim: name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    if isThinking { ProgressView().controlSize(.mini).tint(Theme.textSecondary) }
                    sideLabel
                }
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(verbatim: name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        if isThinking { ProgressView().controlSize(.mini).tint(Theme.textSecondary) }
                    }
                    sideLabel
                }
            }
            accessory()
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, compact ? 4 : 8)
        .background {
            ZStack {
                Theme.surface
                if isToMove { tint.opacity(0.10) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isToMove ? tint.opacity(0.55) : Theme.stroke, lineWidth: 1)
        )
        .animation(Theme.gentle, value: isToMove)
    }
}

extension VariantPlayerBar where Accessory == EmptyView {
    init(name: String, side: Piece.Color, isEngine: Bool, tint: Color, isThinking: Bool = false, isToMove: Bool = false,
         @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(name: name, side: side, isEngine: isEngine, tint: tint, isThinking: isThinking, isToMove: isToMove,
                  accessory: { EmptyView() }, trailing: trailing)
    }
}

/// Le haut du bandeau de fin de partie : une grande pastille (trophée, drapeau ou égalité) et la phrase du résultat.
struct VariantResultBanner: View {
    enum Verdict { case win, loss, draw }
    let summary: String
    let verdict: Verdict
    let tint: Color

    private var symbol: String {
        switch verdict {
        case .win: "trophy.fill"
        case .loss: "flag.fill"
        case .draw: "equal.circle.fill"
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(verdict == .win ? tint.opacity(0.28) : Color.white.opacity(0.08))
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(verdict == .win ? tint.lightened(by: 0.3) : Theme.textSecondary)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            Text(verbatim: summary)
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}
