import SwiftUI

/// Le hub des variantes d'échecs — l'écran qu'ouvre la tuile « Variantes » de l'accueil.
///
/// Refonte du 04/12/2026 : chaque tuile montre la POSITION de départ de la variante en petit, avec son signe vivant
/// (``VariantMiniBoard``) ; les douze sont rangées en trois familles (départs, façons de gagner, règles de jeu) ; et la
/// dernière variante ouverte passe en tête, en grand, avec sa règle en deux lignes (``VariantHeroCard``).
struct VariantsHubView: View {
    let onOpenChess960: () -> Void
    let onOpenFairyVariant: (FairyVariant) -> Void
    let onOpenEngineLegalityVariant: (EngineLegalityVariant) -> Void
    let onOpenStolenMove: () -> Void
    let onOpenDuckChess: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var lastOpenedID = VariantsMemory.lastOpenedID

    /// Deux colonnes sur iPhone, trois sur iPad et Mac (la mesure de lecture borne la largeur à 680 pt).
    private var columnCount: Int { horizontalSizeClass == .regular ? 3 : 2 }

    private var entries: [VariantEntry] { VariantEntry.all }

    /// Les douze, famille par famille.
    private var ordered: [VariantEntry] {
        VariantFamily.allCases.flatMap { family in entries.filter { $0.family == family } }
    }

    /// La vedette : la dernière variante ouverte, sinon Chess960 pour commencer.
    private var hero: VariantEntry? {
        if let id = lastOpenedID, let entry = VariantEntry.entry(id: id) { return entry }
        return entries.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("D'autres façons de jouer aux échecs, contre l'ordinateur — mêmes réglages de force et de cadence que le mode classique.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let hero {
                    VariantHeroCard(entry: hero, isResume: lastOpenedID != nil) { open(hero) }
                }

                // Une seule grille, sans titres de famille (retour du 04/12/2026 : la séparation gênait) ; l'ORDRE
                // reste celui des familles, de la plus familière à la plus dépaysante.
                VStack(spacing: ModeGridMetrics.spacing) {
                    ForEach(Array(stride(from: 0, to: ordered.count, by: columnCount)), id: \.self) { start in
                        HStack(spacing: ModeGridMetrics.spacing) {
                            ForEach(ordered[start..<min(start + columnCount, ordered.count)]) { entry in
                                tile(entry).frame(maxWidth: .infinity)
                            }
                            ForEach(0..<(start + columnCount - min(start + columnCount, ordered.count)), id: \.self) { _ in
                                Color.clear.frame(maxWidth: .infinity)
                            }
                        }
                    }
                }
            }
            .padding(20)
            // Même mesure de lecture que l'Aide et les Réglages (voir ``Theme/readableWidth``).
            .frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
        .navigationTitle("Variantes d'échecs")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear { lastOpenedID = VariantsMemory.lastOpenedID }
    }

    private func tile(_ entry: VariantEntry) -> some View {
        ModeCard(
            title: LocalizedStringKey(entry.title),
            shortTitle: LocalizedStringKey(entry.shortTitle),
            subtitle: LocalizedStringKey(entry.tagline),
            shortSubtitle: LocalizedStringKey(entry.shortTagline),
            systemImage: entry.icon,
            customGlyph: entry.customGlyph,
            tint: entry.tint,
            isEnabled: true,
            accessibilityID: "variant_\(entry.id)",
            trailingArt: AnyView(VariantMiniBoard(fen: entry.fen, variantID: entry.id, tint: entry.tint, side: 54)),
            tileHeight: 120,
            action: { open(entry) }
        )
    }

    private func open(_ entry: VariantEntry) {
        VariantsMemory.lastOpenedID = entry.id
        switch entry.route {
        case .chess960: onOpenChess960()
        case .fairy(let variant): onOpenFairyVariant(variant)
        case .engine(let variant): onOpenEngineLegalityVariant(variant)
        case .stolenMove: onOpenStolenMove()
        case .duck: onOpenDuckChess()
        }
    }
}

/// La grande carte du haut : le mini-plateau plus grand, le nom, la règle, et un bouton.
struct VariantHeroCard: View {
    let entry: VariantEntry
    let isResume: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 16) {
                VariantMiniBoard(fen: entry.fen, variantID: entry.id, tint: entry.tint, side: 112)
                VStack(alignment: .leading, spacing: 6) {
                    Text(isResume ? "Dernière variante" : "Pour commencer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(entry.tint.lightened(by: 0.3))
                    Text(verbatim: entry.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(verbatim: entry.tagline)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill").font(.system(size: 11, weight: .bold))
                        Text(isResume ? "Rejouer" : "Essayer").font(.footnote.weight(.semibold))
                    }
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.tintGradient(entry.tint), in: Capsule())
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background {
                ZStack {
                    Theme.cardGradient
                    LinearGradient(colors: [entry.tint.opacity(0.28), entry.tint.opacity(0.04)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
            .clipShape(Theme.cardShape)
            .overlay(
                Theme.cardShape.strokeBorder(
                    LinearGradient(colors: [entry.tint.opacity(0.5), Theme.stroke], startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("variant_hero")
    }
}
