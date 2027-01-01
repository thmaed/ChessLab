import ChessKit
import SwiftUI
import SwiftData

/// Mode ENTRAÎNER — « ligne guidée » : plateau continu, l'utilisateur joue son
/// camp, l'adversaire répond tout seul. Historique des coups, commentaire au fil
/// des coups, et sur une variante on demande s'il faut la jouer ou rester sur la
/// principale. Voir ``OpeningTrainViewModel``.
struct OpeningTrainView: View {
    @Bindable var viewModel: OpeningTrainViewModel
    let onExit: () -> Void

    @State private var appSettings = AppSettings.shared
    /// Hauteur naturelle du commentaire affiché (la zone défilante ne dépasse pas cette hauteur).
    @State private var commentHeight: CGFloat = 0
    private var boardTheme: BoardTheme { appSettings.boardTheme }

    var body: some View {
        GeometryReader { geo in
            if showsBoard, BoardPanelLayout.usesSidePanel(in: geo.size) {
                wideLayout(size: geo.size)
            } else {
                columnLayout(size: geo.size)
            }
        }
        .appBackground()
        .navigationTitle(modeTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .overlay { promotionOverlay }
    }

    private var showsBoard: Bool {
        viewModel.phase != .empty && viewModel.phase != .complete
    }

    /// Le plateau a une taille CALCULÉE (``columnBoardSide(in:)``), jamais « ce qui reste » : il prenait la place laissée
    /// par le commentaire, donc rétrécissait ou grandissait d'un coup à l'autre selon sa longueur (retour de l'utilisateur,
    /// 08/12/2026, iPhone Duo ouvert comme fermé). Le commentaire défile dans la place restante.
    ///
    /// Les ACTIONS sont en bas de l'écran (01/01/2027, revue d'ergonomie, comme l'écran de puzzle) : « Indice » était une
    /// pastille de 30 points sous le commentaire et le bas de l'écran restait vide. Sous le plateau, ce qui se LIT (le
    /// commentaire, la consigne, le message de variante ou d'erreur) ; ce qui se TOUCHE (``bottomActions``) est sous le
    /// pouce, à la même place d'une phase à l'autre.
    private func columnLayout(size: CGSize) -> some View {
        let side = Self.columnBoardSide(in: size)
        return VStack(spacing: 12) {
            header
            switch viewModel.phase {
            case .empty:
                emptyState
                Spacer(minLength: 0)
            case .complete:
                completeState
                Spacer(minLength: 0)
            default:
                board
                    .frame(width: side, height: side)
                if !viewModel.playedSANs.isEmpty { moveTrail.gameTimeline() }
                commentArea
                readingArea
                Spacer(minLength: 0)
                bottomActions
            }
        }
        .padding(.vertical, 12)
    }

    /// Côté du plateau en colonne : toute la largeur (moins 2 × 16), en laissant à l'en-tête, au fil des coups, au commentaire et aux boutons
    /// environ 250 pt sur une fenêtre courte (jamais moins de 55 % de la hauteur pour le plateau). Ne dépend NI du commentaire NI de la phase.
    static func columnBoardSide(in size: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 0 }
        return max(0, min(size.width - 32, max(size.height * 0.55, size.height - 250)))
    }

    /// Côté du plateau quand le panneau passe à droite : toute la hauteur, bornée par la colonne de gauche.
    static func wideBoardSide(in size: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 0 }
        return max(0, min(BoardPanelLayout.boardColumnWidth(in: size), size.height - 24))
    }

    /// Place nettement plus large que haute (l'iPhone Duo ouvert, une fenêtre
    /// Mac) : le plateau prend toute la hauteur à gauche, le reste passe à
    /// droite. En colonne, il n'avait plus que ce que laissaient l'en-tête, le
    /// fil des coups et le commentaire — 320 pt sur le Duo ouvert, mesuré le
    /// 13/10/2026. Même seuil que ``BoardWithPanel``.
    private func wideLayout(size: CGSize) -> some View {
        let side = Self.wideBoardSide(in: size)
        return HStack(alignment: .top, spacing: BoardPanelLayout.gap) {
            board
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            VStack(spacing: 12) {
                header
                if !viewModel.playedSANs.isEmpty { moveTrail.gameTimeline() }
                commentArea
                controlsArea
                Spacer(minLength: 0)
            }
            .frame(width: BoardPanelLayout.panelWidth(in: size))
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
    }

    // MARK: En-tête

    /// Le nom du cours, une ligne : le titre du mode est dans la barre de navigation, l'état (« À vous de jouer »)
    /// avec l'indice sous le commentaire (comme sur Android) — l'en-tête ne change plus de hauteur d'un coup à l'autre
    /// et rend sa place à l'échiquier.
    private var header: some View {
        VStack(spacing: 4) {
            if viewModel.phase != .empty && viewModel.phase != .complete {
                Text(LocalizedStringKey(viewModel.courseName))
                    .font(.headline).foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8)
            } else {
                Text(modeTitle)
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.accent).textCase(.uppercase).tracking(0.4)
            }
        }
        .padding(.horizontal, 20)
    }

    /// « À vous de jouer » / « L'adversaire joue… » : une ligne de hauteur constante, l'indice à droite.
    private var statusRow: some View {
        HStack(spacing: 10) {
            switch viewModel.phase {
            case .awaiting:
                Label("À vous de jouer", systemImage: "hand.point.up.left.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                Spacer(minLength: 0)
                Button { viewModel.showHint() } label: {
                    Label("Indice", systemImage: "lightbulb")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Theme.surfaceElevated, in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                        .tapTargetInset(vertical: 7)
                }
                .buttonStyle(.pressable)
                .tapTargetOutset(vertical: 7)
            case .opponentMoving:
                Text("L'adversaire joue…")
                    .font(.caption.weight(.medium)).foregroundStyle(Theme.textTertiary)
                Spacer(minLength: 0)
            default:
                EmptyView()
            }
        }
        .frame(minHeight: 34)
    }

    private var modeTitle: LocalizedStringKey {
        switch viewModel.mode {
        case .daily: "Révision du jour"
        case .hardest: "Positions difficiles"
        case .fullLine: "Entraîner la ligne"
        }
    }

    // MARK: Plateau + historique

    private var board: some View {
        ChessBoardView(
            board: viewModel.board,
            orientation: viewModel.orientation,
            theme: boardTheme,
            selectedSquare: viewModel.selectedSquare,
            legalTargetSquares: viewModel.legalTargetSquares,
            lastMove: viewModel.lastMove,
            hintMoves: viewModel.hintMoves,
            interactionEnabled: viewModel.isUserTurn,
            showCoordinates: true,
            draggableColor: viewModel.orientation,
            onTapSquare: { viewModel.selectSquare($0) },
            onDropPiece: { viewModel.attemptMove(from: $0, to: $1) }
        )
    }

    /// Fil des coups joués (affichage seul), le dernier mis en évidence.
    private var moveTrail: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(viewModel.playedSANs.enumerated()), id: \.offset) { index, san in
                        let isCurrent = index == viewModel.playedSANs.count - 1
                        Text(trailLabel(index: index, san: san))
                            .font(.caption.weight(.semibold).monospaced())
                            .foregroundStyle(isCurrent ? Theme.background : Theme.textSecondary)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(isCurrent ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(Theme.surface),
                                        in: Capsule())
                            .id(index)
                            .accessibilityIdentifier("train_move_\(index)")
                    }
                }
                .padding(.horizontal, 16)
            }
            .onChange(of: viewModel.playedSANs.count) { _, count in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(count - 1, anchor: .trailing) }
            }
        }
    }

    private func trailLabel(index: Int, san: String) -> String {
        index % 2 == 0 ? "\(index / 2 + 1). \(san)" : san
    }

    // MARK: Bas de l'écran (selon la phase)

    /// Le commentaire du coup : sa hauteur, c'est la sienne tant qu'il tient dans la place restante, sinon il défile.
    /// Il ne pousse jamais le plateau (voir ``columnLayout(size:)``).
    @ViewBuilder
    private var commentArea: some View {
        if let comment = viewModel.currentComment, !comment.isEmpty {
            ScrollView {
                commentCard(comment)
                    .padding(.horizontal, 16)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { commentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: commentHeight > 0 ? commentHeight : nil)
            .id(comment)   // un autre commentaire : on repart du haut
            .accessibilityIdentifier("train_comment")
        }
    }

    /// Panneau de DROITE (fenêtre large) : la consigne et les boutons de la phase, sous le commentaire. En colonne,
    /// ils sont séparés : ``readingArea`` sous le commentaire, ``bottomActions`` en bas de l'écran.
    @ViewBuilder
    private var controlsArea: some View {
        VStack(spacing: 12) {
            switch viewModel.phase {
            case .awaiting, .opponentMoving:
                statusRow
            case .variation:
                variationPrompt
            case .wrong:
                wrongControls
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
    }

    /// EN COLONNE, sous le commentaire : ce qui se lit. La consigne (« À vous de jouer »), le message de variante, le
    /// bon coup après une erreur. Les boutons sont dans ``bottomActions``.
    @ViewBuilder
    private var readingArea: some View {
        Group {
            switch viewModel.phase {
            case .awaiting:
                Label("À vous de jouer", systemImage: "hand.point.up.left.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
            case .opponentMoving:
                Text("L'adversaire joue…")
                    .font(.caption.weight(.medium)).foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            case .variation:
                variationCard
            case .wrong:
                wrongText
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
    }

    /// EN COLONNE, en bas de l'écran : ce qui se touche, 48 points de haut. Pendant que l'adversaire joue, la place
    /// d'« Indice » reste (vide) : rien ne bouge au-dessus d'un coup à l'autre.
    @ViewBuilder
    private var bottomActions: some View {
        Group {
            switch viewModel.phase {
            case .awaiting:
                Button { viewModel.showHint() } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "lightbulb")
                        Text("Indice")
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .background(Theme.surfaceElevated, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                    .contentShape(Capsule())
                }
                .buttonStyle(.pressable)
            case .opponentMoving:
                Color.clear.frame(height: 48)
            case .variation:
                variationButtons(height: 48)
            case .wrong:
                continueButton(height: 48)
            default:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
    }

    /// Panneau de DROITE (fenêtre large) : message et boutons ensemble, comme avant.
    private var variationPrompt: some View {
        VStack(spacing: 10) {
            variationCard
            variationButtons(height: nil)
        }
    }

    private var variationCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "arrow.triangle.branch").foregroundStyle(Theme.info)
            Text(variationMessage)
                .font(.subheadline).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("train_variationMessage")
            Spacer(minLength: 0)
        }
        .cardStyle()
    }

    /// `height` : 48 points en bas de l'écran (colonne) ; `nil` dans le panneau de droite, où le bouton garde sa
    /// hauteur d'origine (12 points de marge autour du texte).
    private func variationButtons(height: CGFloat?) -> some View {
        HStack(spacing: 10) {
            Button { viewModel.keepMainLine() } label: {
                Text(viewModel.variationTargetIsMainLine ? "Rester sur la principale" : "Rester sur ma ligne")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).frame(height: height).padding(.vertical, height == nil ? 12 : 0)
                    .background(Theme.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
            }
            .buttonStyle(.pressable)
            .accessibilityIdentifier("train_keepMain")
            Button { viewModel.playVariation() } label: {
                Text("Jouer la variante")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                    .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).frame(height: height).padding(.vertical, height == nil ? 12 : 0)
                    .background(Theme.accentGradient, in: Capsule())
                    .glow(Theme.accent, radius: 6)
            }
            .buttonStyle(.pressable)
        }
    }

    private var variationMessage: String {
        let played = viewModel.variationPlayedSAN ?? "?"
        let main = viewModel.variationMainSAN ?? "?"
        if !viewModel.variationTargetIsMainLine {
            // Entraînement d'une variante choisie : le coup attendu n'est pas la principale.
            return LocalizationController.string(
                "« %@ » est une autre variante du répertoire — la ligne que vous travaillez passe par %@. Que voulez-vous faire ?",
                played, main)
        }
        return LocalizationController.string(
            "« %@ » est une variante du répertoire — la ligne principale est %@. Que voulez-vous faire ?",
            played, main)
    }

    /// Panneau de DROITE (fenêtre large) : le bon coup puis « Continuer », comme avant.
    @ViewBuilder
    private var wrongControls: some View {
        wrongText
        continueButton(height: nil)
    }

    @ViewBuilder
    private var wrongText: some View {
        if let correct = viewModel.wrongCorrectSAN {
            Text(wrongMessage(correct))
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.danger)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    private func continueButton(height: CGFloat?) -> some View {
        Button { viewModel.continueAfterWrong() } label: {
            Text("Continuer")
                .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                .frame(maxWidth: .infinity).frame(height: height).padding(.vertical, height == nil ? 14 : 0)
                .background(Theme.accentGradient, in: Capsule())
                .glow(Theme.accent, radius: 8)
        }
        .buttonStyle(.pressable)
    }

    private func wrongMessage(_ correct: String) -> String {
        LocalizationController.string("Le bon coup était %@.", correct)
    }

    private func commentCard(_ comment: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "text.bubble.fill").foregroundStyle(Theme.accent)
            Text(comment).font(.subheadline).foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .cardStyle()
    }

    // MARK: États de fin

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal").font(.largeTitle).foregroundStyle(Theme.accent)
            Text("Rien à réviser").font(.title3.bold()).foregroundStyle(Theme.textPrimary)
            Text("Aucune position due pour l'instant. Ouvrez une ouverture et entraînez-la pour remplir votre file.")
                .font(.subheadline).foregroundStyle(Theme.textTertiary).multilineTextAlignment(.center)
            backButton
        }
        .padding(24)
    }

    private var completeState: some View {
        VStack(spacing: 12) {
            Image(systemName: "party.popper").font(.largeTitle).foregroundStyle(Theme.accent)
            Text("Séance terminée !").font(.title3.bold()).foregroundStyle(Theme.textPrimary)
            if viewModel.reviewLimit != nil {
                // En séance du jour, ce qui compte est le nombre de positions à revoir faites.
                Text("\(viewModel.dueReviewedCount) position(s) revue(s) — objectif du jour atteint.")
                    .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("sessionDoneSummary")
            } else {
                Text("\(viewModel.reviewedCount) coup(s) joué(s).")
                    .font(.subheadline).foregroundStyle(Theme.textSecondary)
            }
            HStack(spacing: 12) {
                Button { viewModel.restart() } label: {
                    Label("Recommencer", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 20).padding(.vertical, 12)
                        .background(Theme.surface, in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                }
                .buttonStyle(.pressable)
                Button(action: onExit) {
                    Text("Retour").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.background)
                        .padding(.horizontal, 24).padding(.vertical, 12)
                        .background(Theme.accentGradient, in: Capsule())
                }
                .buttonStyle(.pressable)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .overlay { CelebrationView() }
    }

    private var backButton: some View {
        Button(action: onExit) {
            Text("Retour").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.background)
                .padding(.horizontal, 28).padding(.vertical, 12)
                .background(Theme.accentGradient, in: Capsule())
        }
        .buttonStyle(.pressable)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var promotionOverlay: some View {
        if let pending = viewModel.pendingPromotion {
            Color.black.opacity(0.55).ignoresSafeArea()
                .onTapGesture { viewModel.cancelPromotion() }
                .overlay {
                    PromotionPickerView(color: pending.move.piece.color) { kind in
                        viewModel.completePromotion(to: kind)
                    }
                }
        }
    }
}

/// Héberge l'entraînement : construit le ViewModel avec le `ModelContext` (pour
/// lire/écrire la progression synchronisée).
struct OpeningTrainHost: View {
    let mode: OpeningTrainViewModel.Mode
    /// Identité de session — voir ``SessionStore``.
    let sessionKey: String
    var reviewLimit: Int? = nil
    let onExit: () -> Void
    @Environment(\.modelContext) private var modelContext
    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: OpeningTrainViewModel?

    var body: some View {
        Group {
            if let viewModel {
                OpeningTrainView(viewModel: viewModel, onExit: onExit)
            } else {
                ProgressView().appBackground()
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = sessionStore.value(for: sessionKey) {
                    // En séance du jour : uniquement les positions dues, pas de nouvelles.
                    let model = OpeningTrainViewModel(mode: mode, context: modelContext, newLimit: reviewLimit == nil ? 20 : 0)
                    model.reviewLimit = reviewLimit
                    return model
                }
            }
        }
    }
}
