import ChessKit
import SwiftData
import SwiftUI

/// L'écran de jeu de « Devinez le coup », puis son bilan. Pendant Android : `GuessTheMoveScreen.kt`.
///
/// Refonte du 28/11/2026 : le plateau prend toute la place disponible (il laissait un grand vide sur l'iPhone Duo
/// ouvert), encadré par les plaques des deux joueurs comme dans une vraie partie ; à côté (écran large) ou dessous,
/// la progression, la carte d'action et le fil des coups — chaque coup deviné y porte sa pastille. Une seule
/// couleur d'accent, l'or du module ; le vert et le rouge ne disent que juste et faux.
struct GuessTheMoveView: View {
    @Bindable var viewModel: GuessTheMoveViewModel
    let onAnalyze: (String) -> Void
    let onRestart: () -> Void
    /// Débranchement de la position affichée vers un autre module (menu « Modes », 28/11/2026).
    var onSwitch: GuessSwitch = .init()

    @State private var appSettings = AppSettings.shared
    @Environment(\.modelContext) private var modelContext
    private var accent: Color { Theme.gold }
    /// Hauteur d'une plaque de joueur : plus fine quand la hauteur manque (iPhone Duo fermé, iPhone SE).
    @State private var plateHeight: CGFloat = 36
    /// La petite aide du score (29/11/2026) : bouton « ? » de la barre, ou toucher le compteur de points.
    @State private var showsScoringHelp = false
    /// Écran BAS (moins de 780 pt de haut) : plaques fines, panneau serré, « Montrer le coup » réduit à l'œil au
    /// besoin — le plateau prend la place gagnée (retour de l'utilisateur sur l'iPhone Duo fermé, 29/11/2026).
    private static func isCompact(_ size: CGSize) -> Bool { size.height < 780 }

    var body: some View {
        Group {
            if viewModel.phase == .finished {
                GuessSummaryView(viewModel: viewModel, onAnalyze: onAnalyze, onRestart: onRestart)
            } else {
                GeometryReader { geo in
                    if geo.size.width > geo.size.height * 0.95 {
                        wideLayout(geo.size)
                    } else {
                        tallLayout(geo.size)
                    }
                }
            }
        }
        .appBackground()
        .navigationTitle("Coup de maître")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsScoringHelp = true } label: { Image(systemName: "questionmark.circle") }
                    .accessibilityLabel(Text("Le score"))
                    .accessibilityIdentifier("guess_help")
            }
            // Le menu commun des autres modules (Ouvertures, Finales, Puzzles) : la position affichée part vers
            // une partie, l'analyse ou le Laboratoire ; le retour retrouve la partie là où elle en était.
            if viewModel.phase != .finished {
                ToolbarItem(placement: .topBarTrailing) {
                    QuickSwitchMenu(
                        onPlayVsEngine: { onSwitch.playVsEngine(viewModel.currentFEN) },
                        onOpenTwoPlayer: { onSwitch.twoPlayer(viewModel.currentFEN) },
                        onAnalyze: { onSwitch.analyzePosition(viewModel.currentFEN) },
                        onOpenLab: { onSwitch.lab(viewModel.currentFEN) }
                    )
                }
            }
        }
        .sheet(isPresented: $showsScoringHelp) {
            GuessScoringHelpSheet().presentationDetents([.medium, .large])
        }
        .onAppear { viewModel.viewDidAppear() }
        .onChange(of: viewModel.phase) { _, phase in
            if phase == .finished { recordAttempt() }
        }
        .onDisappear { viewModel.viewDidDisappear() }
    }

    /// La partie terminée laisse son essai (score du bilan) : une fois, et seulement si un coup a été deviné.
    private func recordAttempt() {
        let summary = viewModel.summary
        guard viewModel.recordedAttemptID == nil, summary.maxPoints > 0 else { return }
        let record = GuessAttemptRecord(gameKey: viewModel.scoreKey, points: summary.points, maxPoints: summary.maxPoints,
                                        rightCount: summary.right, masterCount: summary.master,
                                        detail: GuessDetail.encode(viewModel.answers))
        modelContext.insert(record)
        try? modelContext.save()
        viewModel.recordedAttemptID = record.id
    }

    // MARK: Dispositions

    /// Debout : plateau et plaques en haut, le plus grand possible. Le panneau tient en trois lignes : ~150 pt sur
    /// un écran bas, ~190 ailleurs (il en réservait 210, et la question passait sur deux lignes : sur l'iPhone Duo
    /// fermé, le plateau ne faisait que 280 pt de large pour 390 disponibles — 29/11/2026).
    private func tallLayout(_ size: CGSize) -> some View {
        let compact = Self.isCompact(size)
        let plate: CGFloat = compact ? 30 : 36
        let reservedPanel: CGFloat = compact ? 150 : 190
        let spacing: CGFloat = compact ? 8 : 12
        let side = max(240, min(size.width - 16, size.height - 2 * plate - reservedPanel))
        // Le plateau à une place FIXE (retour de l'utilisateur sur l'iPhone 11, 30/11/2026) : l'ensemble était centré
        // d'après la hauteur RÉELLE du panneau, et chaque verdict plus haut ou plus bas déplaçait le plateau. Le
        // décalage se calcule désormais sur la place RÉSERVÉE au panneau — toujours la même — : le plateau reste
        // centré sur un écran haut (iPhone Duo ouvert, iPad) sans bouger d'un coup à l'autre ; un panneau plus haut
        // que prévu se fait défiler.
        let boardBlock = side + 2 * plate + 2 * (plate < 36 ? 5 : 8)
        let top = max(compact ? 2 : 8, (size.height - boardBlock - spacing - reservedPanel) / 2)
        return ScrollView {
            VStack(spacing: spacing) {
                boardColumn(side: side)
                panel(compact: compact).frame(maxWidth: max(side, 360))
            }
            .padding(.top, top)
            .onAppear { plateHeight = plate }
            .onChange(of: plate) { _, value in plateHeight = value }
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Couché ou écran large : le plateau à gauche, le panneau à droite.
    private func wideLayout(_ size: CGSize) -> some View {
        let side = max(240, min(size.height - 2 * plateHeight - 40, size.width * 0.58))
        return HStack(alignment: .center, spacing: 24) {
            boardColumn(side: side)
            ScrollView { panel(compact: Self.isCompact(size)).padding(.vertical, 8) }
                .frame(maxWidth: 440)
                .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func boardColumn(side: CGFloat) -> some View {
        VStack(spacing: plateHeight < 36 ? 5 : 8) {
            plate(for: viewModel.orientation.opposite)
            ChessBoardView(
                board: viewModel.displayedBoard,
                orientation: viewModel.orientation,
                theme: appSettings.boardTheme,
                selectedSquare: viewModel.selectedSquare,
                legalTargetSquares: viewModel.legalTargetSquares,
                lastMove: viewModel.displayedLastMove,
                hintMoves: viewModel.displayedHintMoves,
                qualityBadge: viewModel.masterQualityBadge,
                interactionEnabled: viewModel.acceptsMove,
                showCoordinates: true,
                draggableColor: viewModel.board.position.sideToMove,
                onTapSquare: { viewModel.selectSquare($0) },
                onDropPiece: { viewModel.attemptMove(from: $0, to: $1) }
            )
            .frame(width: side, height: side)
            // Pendant la roulette du coup du maître, toucher le plateau garde la position (30/11/2026).
            .overlay {
                if viewModel.phase == .verdict, viewModel.autoAdvancing {
                    Color.clear.contentShape(Rectangle())
                        .onTapGesture { viewModel.holdVerdict() }
                        .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
            plate(for: viewModel.orientation)
        }
        .frame(width: side)
    }

    /// ‹ et › de part et d'autre du fil : revoir les coups DÉJÀ joués, jamais au-delà (28/11/2026).
    private func stepButton(_ systemImage: String, label: LocalizedStringKey, id: String, enabled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.bold))
                .foregroundStyle(enabled ? Theme.textPrimary : Theme.textTertiary.opacity(0.4))
                .frame(width: 34, height: 30)
                .background(Theme.surface, in: Capsule())
                .tapTargetInset(horizontal: 5, vertical: 7)
        }
        .buttonStyle(.pressable)
        .tapTargetOutset(horizontal: 5, vertical: 7)
        .disabled(!enabled)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(id)
    }

    /// La plaque d'un joueur : sa couleur, son nom ; « À vous » quand c'est son coup qu'on devine.
    private func plate(for color: Piece.Color) -> some View {
        let name = color == .white ? viewModel.line.white : viewModel.line.black
        let isGuessing = viewModel.acceptsMove && viewModel.sideToMove == color
        return HStack(spacing: 10) {
            Circle()
                .fill(color == .white ? Color.white : Color.black)
                .overlay(Circle().strokeBorder(Theme.strokeStrong, lineWidth: 1))
                .frame(width: 14, height: 14)
            // Une seule ligne (28/11/2026, « l'interface reste chargée ») : le nom, le prénom en retrait.
            (Text(verbatim: MasterGameLibrary.surname(name)).font(.subheadline.weight(.bold)).foregroundStyle(Theme.textPrimary)
             + Text(verbatim: MasterGameLibrary.givenName(name).isEmpty ? "" : "  " + MasterGameLibrary.givenName(name))
                .font(.caption).foregroundStyle(Theme.textTertiary))
                .lineLimit(1)
            Spacer(minLength: 4)
            if isGuessing {
                Text("À vous")
                    .font(.caption.weight(.heavy)).foregroundStyle(Theme.background)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Theme.tintGradient(accent), in: Capsule())
            }
        }
        .padding(.horizontal, 12)
        .frame(height: plateHeight)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isGuessing ? accent.opacity(0.7) : Theme.stroke, lineWidth: isGuessing ? 1.5 : 1)
        )
        .animation(Theme.gentle, value: isGuessing)
    }

    // MARK: Panneau

    /// Trois lignes, pas davantage (28/11/2026) : où l'on en est et le score ; ce qu'il faut faire ; le fil.
    private func panel(compact: Bool) -> some View {
        VStack(spacing: compact ? 8 : 12) {
            statusLine
            actionCard(compact: compact)
            movesRow.gameTimeline()
        }
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.bottom, compact ? 8 : 16)
    }

    /// Le coup en cours, la progression, le score — une ligne. Le détail justes / faux est au bilan.
    private var statusLine: some View {
        let progress = viewModel.progress
        let fraction = progress.total == 0 ? 0 : Double(viewModel.answers.count) / Double(progress.total)
        return HStack(spacing: 10) {
            Text("Coup \(progress.current)/\(progress.total)")
                .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.textSecondary)
                .fixedSize()
                .accessibilityIdentifier("guess_progress")
            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surfaceElevated)
                    Capsule().fill(Theme.tintGradient(accent))
                        .frame(width: max(4, bar.size.width * fraction))
                }
            }
            .frame(height: 4)
            .animation(Theme.gentle, value: fraction)
            // La pastille fait 22 points de haut : sa zone de toucher en fait 44 (31/12/2026).
            Button { showsScoringHelp = true } label: {
                pointsChip(viewModel.summary).tapTargetInset(horizontal: 5, vertical: 11)
            }
                .buttonStyle(.plain)
                .fixedSize()
                .tapTargetOutset(horizontal: 5, vertical: 11)
        }
        .padding(.horizontal, 4)
    }

    /// Le score EN DIRECT (28/11/2026) : les points obtenus sur les points possibles, et leur part. Le toucher ouvre
    /// le barème (``GuessScoringHelpSheet``).
    private func pointsChip(_ summary: GuessTheMove.Summary) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "star.fill").font(.caption2.weight(.heavy))
            // Avant la première réponse, « 0/0 pts » n'apprenait rien : l'étoile seule reste, et ouvre le barème.
            if summary.maxPoints > 0 {
                Text("\(summary.points)/\(summary.maxPoints) pts").font(.caption.weight(.bold).monospacedDigit())
            }
            if summary.maxPoints > 0 {
                Text(verbatim: "· \(summary.percent) %").font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(accent.opacity(0.8))
            }
        }
        .foregroundStyle(accent)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(accent.opacity(0.14), in: Capsule())
        .contentTransition(.numericText())
        .animation(Theme.gentle, value: summary.points)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(summary.maxPoints > 0 ? Text("\(summary.points)/\(summary.maxPoints) pts") : Text("Points"))
        .accessibilityIdentifier("guess_points")
    }

    @ViewBuilder
    private func actionCard(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            if viewModel.isReviewing {
                reviewCard
            } else {
                // Le dernier verdict reste là, au-dessus de la suite.
                if let answer = viewModel.current, viewModel.phase != .evaluating {
                    verdict(answer, live: viewModel.phase == .verdict)
                    if viewModel.phase != .verdict { Divider().overlay(Theme.stroke) }
                }
                switch viewModel.phase {
                case .starting, .replaying:
                    if viewModel.current == nil { waiting("La partie se joue…") }
                case .awaitingGuess:
                    prompt
                case .evaluating:
                    waiting("Stockfish compare votre coup à celui du maître…")
                        .accessibilityIdentifier("guess_evaluating")
                case .verdict, .finished:
                    // Après un autre coup que celui du maître, « Continuer » est dans l'en-tête du verdict.
                    EmptyView()
                }
            }
            if viewModel.engineUnavailable {
                Label("Stockfish n'a pas démarré : seul le coup du maître compte juste.", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(Theme.warning)
            }
        }
        .padding(compact ? 10 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(cardStroke, lineWidth: 1))
        .animation(Theme.gentle, value: viewModel.phase)
    }

    private var cardStroke: Color {
        if viewModel.phase != .evaluating, let answer = viewModel.current {
            return GuessVerdictText.tint(answer.verdict).opacity(0.5)
        }
        return Theme.stroke
    }

    /// La consultation : ce qu'on regarde, et le chemin du retour. Le verdict et la question attendent.
    private var reviewCard: some View {
        HStack(spacing: 10) {
            Label("Vous revoyez la partie", systemImage: "clock.arrow.circlepath")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textSecondary)
                .accessibilityIdentifier("guess_reviewing")
            Spacer(minLength: 6)
            Button { viewModel.goLive() } label: {
                Text("Revenir à la partie")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Theme.tintGradient(accent), in: Capsule())
            }
            .buttonStyle(.pressable)
            .accessibilityIdentifier("guess_backToGame")
        }
        .frame(minHeight: 40)
    }

    private func waiting(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            ProgressView().tint(Theme.textSecondary)
            Text(text).font(.subheadline).foregroundStyle(Theme.textSecondary)
        }
        .frame(minHeight: 40)
    }

    /// La question, et « Montrer le coup » à côté. Pas de titre « À vous de jouer » : la plaque le dit déjà.
    /// Sur une ligne de préférence : le bouton se réduit à l'œil avant que la question ne passe au-dessus de lui.
    private var prompt: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { promptText.fixedSize(); Spacer(minLength: 6); revealButton }
            HStack(spacing: 8) { promptText; Spacer(minLength: 4); revealIconButton }
        }
        .frame(minHeight: 36)
    }

    /// « Montrer le coup » réduit à l'œil, quand la place manque.
    private var revealIconButton: some View {
        Button { viewModel.reveal() } label: {
            Image(systemName: "eye")
                .font(.footnote.weight(.bold)).foregroundStyle(accent)
                .frame(width: 40, height: 32)
                .background(accent.opacity(0.12), in: Capsule())
                .tapTargetInset(horizontal: 2, vertical: 6)
        }
        .buttonStyle(.pressable)
        .tapTargetOutset(horizontal: 2, vertical: 6)
        .accessibilityLabel(Text("Montrer le coup"))
        .accessibilityIdentifier("guess_reveal")
    }

    @ViewBuilder
    private var promptText: some View {
        if let ply = viewModel.currentPly {
            let player = MasterGameLibrary.surname(ply.mover == .white ? viewModel.line.white : viewModel.line.black)
            Text(ply.mover == .white
                 ? "Coup \(ply.moveNumber) des Blancs : que joue \(player) ?"
                 : "Coup \(ply.moveNumber) des Noirs : que joue \(player) ?")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("guess_prompt")
        }
    }

    private var revealButton: some View {
        Button { viewModel.reveal() } label: {
            Label("Montrer le coup", systemImage: "eye")
                .font(.footnote.weight(.semibold)).foregroundStyle(accent)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(accent.opacity(0.12), in: Capsule())
                .fixedSize()
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("guess_reveal")
    }

    /// « Continuer » : la pause après un autre coup que celui du maître (30/11/2026), dans l'en-tête du verdict.
    private var continueButton: some View {
        Button { viewModel.continueAfterVerdict() } label: {
            HStack(spacing: 4) {
                Text("Continuer")
                Image(systemName: "chevron.forward")
            }
            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Theme.tintGradient(accent), in: Capsule())
            .fixedSize()
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("guess_continue")
    }

    /// Le verdict : juste / presque / faux et ce qu'il rapporte ; le détail (votre coup, le maître, Stockfish, pourquoi)
    /// dès que votre coup n'était pas celui du maître. `live` : c'est le verdict en cours — le coup du maître y porte
    /// sa roulette (la toucher avance tout de suite ; toucher le verdict le garde).
    private func verdict(_ answer: GuessTheMove.Answer, live: Bool) -> some View {
        let rolling = live && viewModel.autoAdvancing
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: GuessVerdictText.icon(answer.verdict))
                        .font(.title3).foregroundStyle(GuessVerdictText.tint(answer.verdict))
                    Text(GuessVerdictText.title(answer.verdict))
                        .font(.headline).foregroundStyle(GuessVerdictText.tint(answer.verdict))
                        .fixedSize(horizontal: false, vertical: true)
                    // Le coup du maître deviné : sa qualité quand elle se remarque, comme sur l'échiquier (30/11/2026).
                    if answer.verdict == .master, let quality = answer.masterQuality, GuessTheMove.isKeyMoment(quality) {
                        MoveQualityBadgeView(quality: quality, squareSize: 44)
                    }
                    Spacer(minLength: 4)
                    // Ce que ce coup rapporte au score en direct.
                    Text(verbatim: "+\(answer.verdict.points)")
                        .font(.subheadline.weight(.heavy).monospacedDigit())
                        .foregroundStyle(answer.verdict.points > 0 ? Theme.background : Theme.textSecondary)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(answer.verdict.points > 0 ? AnyShapeStyle(Theme.tintGradient(accent)) : AnyShapeStyle(Theme.surfaceElevated), in: Capsule())
                        .accessibilityLabel(Text("+\(answer.verdict.points) pts"))
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("guess_verdict_\(answer.verdict.rawValue)")
                if rolling {
                    GuessAdvanceRing(duration: Double(GuessTheMoveViewModel.masterAdvanceNanoseconds) / 1e9, tint: accent) {
                        viewModel.continueAfterVerdict()
                    }
                    .transition(.opacity)
                } else if live {
                    // En haut à droite, à la place de la roulette : pas besoin de descendre jusqu'à lui (30/11/2026).
                    continueButton
                }
            }
            if answer.verdict != .master {
                GuessAnswerLines(answer: answer, compact: true)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if rolling { viewModel.holdVerdict() } }
    }

    /// ‹ le fil des coups ›.
    private var movesRow: some View {
        HStack(spacing: 6) {
            stepButton("chevron.backward", label: "Coup précédent", id: "guess_prev", enabled: viewModel.canGoBack) { viewModel.goBack() }
            moveStrip.frame(maxWidth: .infinity)
            stepButton("chevron.forward", label: "Coup suivant", id: "guess_next", enabled: viewModel.canGoForward) { viewModel.goForward() }
        }
    }

    /// Le fil de la partie : les coups joués, chaque coup deviné marqué juste ou faux.
    @ViewBuilder
    private var moveStrip: some View {
        let plies = Array(viewModel.playedPlies.enumerated())
        if !plies.isEmpty {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(plies, id: \.offset) { index, ply in
                            Button { viewModel.showPosition(afterPly: index) } label: { moveChip(index: index, ply: ply) }
                                .buttonStyle(.plain)
                                .id(index)
                                .accessibilityIdentifier("guess_move_\(index)")
                        }
                    }
                    .padding(.horizontal, 2)
                }
                .onAppear { proxy.scrollTo(plies.count - 1, anchor: .trailing) }
                .onChange(of: plies.count) { _, count in
                    withAnimation(Theme.gentle) { proxy.scrollTo(count - 1, anchor: .trailing) }
                }
            }
        }
    }

    private func moveChip(index: Int, ply: GuessTheMove.Ply) -> some View {
        let answer = viewModel.answer(at: index)
        // Le coup qui mène à la position consultée est cerclé.
        let shown = viewModel.reviewIndex.map { $0 == index + 1 } ?? false
        return HStack(spacing: 3) {
            if ply.mover == .white {
                Text(verbatim: "\(ply.moveNumber).").font(.caption2.monospacedDigit()).foregroundStyle(Theme.textTertiary)
            }
            FigurineSANText(san: ply.san, color: ply.mover, font: .caption.weight(.semibold).monospaced(), glyphSize: 12)
                .foregroundStyle(answer == nil ? Theme.textSecondary : Theme.textPrimary)
            if let answer {
                Circle().fill(GuessVerdictText.tint(answer.verdict)).frame(width: 6, height: 6)
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(answer == nil ? Theme.surface : GuessVerdictText.tint(answer!.verdict).opacity(0.14), in: Capsule())
        .overlay(Capsule().strokeBorder(shown ? accent : .clear, lineWidth: 1.5))
    }
}

/// La roulette du coup du maître deviné (30/11/2026) : elle se remplit le temps de voir le coup, puis la partie
/// avance ; la toucher avance tout de suite. Pendant Android : `GuessAdvanceRing` (GuessTheMoveScreen.kt).
struct GuessAdvanceRing: View {
    let duration: Double
    let tint: Color
    let action: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().stroke(tint.opacity(0.2), lineWidth: 3)
                Circle().trim(from: 0, to: progress)
                    .stroke(tint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.bold)).foregroundStyle(tint)
            }
            .frame(width: 28, height: 28)
            .padding(4)
            .tapTargetInset(horizontal: 4, vertical: 4)
        }
        .buttonStyle(.pressable)
        .tapTargetOutset(horizontal: 4, vertical: 4)
        .accessibilityLabel(Text("Continuer"))
        .accessibilityIdentifier("guess_continue_auto")
        .onAppear { withAnimation(.linear(duration: duration)) { progress = 1 } }
    }
}

/// Le détail d'une réponse : votre coup, celui du maître (avec sa qualité), le meilleur du moteur, et
/// pourquoi votre coup était moins bon. Partagé par le verdict et le bilan.
struct GuessAnswerLines: View {
    let answer: GuessTheMove.Answer
    /// Sous le plateau, pendant la partie (30/11/2026) : votre coup et celui du maître sur UNE ligne, sans colonne
    /// de titres, l'explication en plus petit — tout tient sans faire défiler. Le bilan garde la mise en page large.
    var compact = false

    private var masterQualityShown: MoveQuality? {
        answer.masterQuality.flatMap { $0 == .good || $0 == .excellent ? nil : $0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 8) {
            if compact {
                FlowLayout(spacing: 14, lineSpacing: 6) { compactMoves }
            } else {
                if let user = answer.userSAN, answer.verdict != .master {
                    row("Votre coup", san: user, tint: GuessVerdictText.tint(answer.verdict), quality: nil)
                }
                row("Le maître", san: answer.masterSAN, tint: Theme.accent, quality: masterQualityShown)
            }
            if !answer.engineTop.isEmpty {
                engineRow
            }
            if let explanation = answer.explanation, !explanation.isEmpty {
                Text(verbatim: explanation)
                    .font(compact ? .footnote : .subheadline).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Votre coup, puis celui du maître : côte à côte, ou l'un sous l'autre si la largeur manque (`FlowLayout`).
    @ViewBuilder
    private var compactMoves: some View {
        if let user = answer.userSAN, answer.verdict != .master {
            pair("Votre coup", san: user, tint: GuessVerdictText.tint(answer.verdict), quality: nil)
        }
        pair("Le maître", san: answer.masterSAN, tint: Theme.accent, quality: masterQualityShown)
    }

    private func pair(_ title: LocalizedStringKey, san: String, tint: Color, quality: MoveQuality?) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.footnote).foregroundStyle(Theme.textSecondary)
            FigurineSANText(san: san, color: answer.mover)
                .foregroundStyle(tint)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(tint.opacity(0.14), in: Capsule())
            if let quality {
                MoveQualityBadgeView(quality: quality, squareSize: 34)
            }
        }
        .fixedSize()
    }

    /// Les meilleurs coups de Stockfish, avec leur valeur ; à la ligne si la largeur manque. `FlowLayout` et pas
    /// `ViewThatFits` : celui-ci mesure ses variantes sur le fil de rendu asynchrone de SwiftUI, où le `ForEach` de
    /// `FigurineSANText` (isolé au fil principal) fait planter l'app dès qu'un coup autre que celui du maître affiche
    /// Stockfish (`dispatch_assert_queue`, simulateur iOS 27 ; présent dans le build 34, trouvé le 30/11/2026).
    private var engineRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: compact ? 6 : 8) {
            Text(verbatim: "Stockfish").font(compact ? .footnote : .subheadline).foregroundStyle(Theme.textSecondary)
                .frame(minWidth: compact ? nil : 96, alignment: .leading)
            FlowLayout(spacing: 6, lineSpacing: 4) { engineCapsules }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("guess_engineTop")
    }

    @ViewBuilder
    private var engineCapsules: some View {
        ForEach(Array(answer.engineTop.enumerated()), id: \.offset) { rank, move in
            HStack(spacing: 4) {
                FigurineSANText(san: move.san, color: answer.mover)
                    .foregroundStyle(Theme.info)
                Text(verbatim: move.eval).font(.caption.monospacedDigit()).foregroundStyle(Theme.textSecondary)
            }
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Theme.info.opacity(rank == 0 ? 0.18 : 0.08), in: Capsule())
            .fixedSize()
        }
    }

    private func row(_ title: LocalizedStringKey, san: String, tint: Color, quality: MoveQuality?) -> some View {
        HStack(spacing: 8) {
            Text(title).font(.subheadline).foregroundStyle(Theme.textSecondary)
                .frame(minWidth: 96, alignment: .leading)
            FigurineSANText(san: san, color: answer.mover)
                .foregroundStyle(tint)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(tint.opacity(0.14), in: Capsule())
            if let quality {
                MoveQualityBadgeView(quality: quality, squareSize: 40)
                Text(quality.label).font(.caption).foregroundStyle(quality.tint)
            }
            Spacer(minLength: 0)
        }
    }
}

/// Libellés, icônes et teintes des verdicts.
enum GuessVerdictText {
    static func title(_ verdict: GuessTheMove.Verdict) -> LocalizedStringKey {
        switch verdict {
        case .master: "Le coup du maître !"
        case .better: "Meilleur que le coup du maître !"
        case .equal: "Aussi bon que le coup du maître"
        case .close: "Presque : un peu moins bon"
        case .inaccurate: "Imprécis"
        case .wrong: "Faux"
        case .revealed: "Coup montré"
        }
    }

    static func icon(_ verdict: GuessTheMove.Verdict) -> String {
        switch verdict {
        case .master, .better, .equal: "checkmark.circle.fill"
        case .close: "circle.lefthalf.filled"
        case .inaccurate, .wrong: "xmark.circle.fill"
        case .revealed: "eye.fill"
        }
    }

    static func tint(_ verdict: GuessTheMove.Verdict) -> Color {
        switch verdict {
        case .master, .better, .equal: Theme.accent
        case .close: Theme.warning
        case .inaccurate, .wrong: Theme.danger
        case .revealed: Theme.textSecondary
        }
    }
}

/// Le bilan d'une partie : un anneau de score, justes et faux (le compte que fait Ron), puis chaque coup, les
/// faux avec leur explication.
struct GuessSummaryView: View {
    let viewModel: GuessTheMoveViewModel
    let onAnalyze: (String) -> Void
    let onRestart: () -> Void
    /// Tous les essais : une petite table (un enregistrement par partie jouée jusqu'au bout).
    @Query private var attempts: [GuessAttemptRecord]

    var body: some View {
        let summary = viewModel.summary
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 4) {
                    Text(verbatim: "\(MasterGameLibrary.surname(viewModel.line.white)) – \(MasterGameLibrary.surname(viewModel.line.black))")
                        .font(.title2.weight(.bold)).foregroundStyle(Theme.textPrimary)
                    Text(verbatim: [viewModel.line.event, viewModel.line.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Theme.textTertiary)
                    if let outcome = viewModel.line.outcome {
                        endingRow(outcome).padding(.top, 8)
                    }
                }
                VStack(spacing: 8) {
                    scoreRing(percent: summary.percent)
                    Text("\(summary.points)/\(summary.maxPoints) pts")
                        .font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Theme.gold)
                        .accessibilityIdentifier("guess_summary_points")
                    personalBest
                }
                HStack(spacing: 12) {
                    tile(value: "\(summary.right)", label: "justes", tint: Theme.accent)
                        .accessibilityIdentifier("guess_summary_right")
                    tile(value: "\(summary.wrong)", label: "faux", tint: Theme.danger)
                        .accessibilityIdentifier("guess_summary_wrong")
                }
                if let exit = viewModel.theoryExitIndex, viewModel.line.plies.indices.contains(exit) {
                    let ply = viewModel.line.plies[exit]
                    Label(ply.mover == .white
                          ? "La partie quitte la théorie au coup \(ply.moveNumber) des Blancs."
                          : "La partie quitte la théorie au coup \(ply.moveNumber) des Noirs.",
                          systemImage: "book.closed")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(viewModel.answers, id: \.plyIndex) { answer in
                        answerRow(answer)
                    }
                }
                HStack(spacing: 12) {
                    Button { onRestart() } label: {
                        Label("Rejouer", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.gold)
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                            .background(Theme.gold.opacity(0.12), in: Capsule())
                            .overlay(Capsule().strokeBorder(Theme.gold.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("guess_restart")
                    Button { onAnalyze(viewModel.pgn) } label: {
                        Label("Analyser la partie", systemImage: "chart.xyaxis.line")
                            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                            .background(Theme.tintGradient(Theme.gold), in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("guess_analyze")
                }
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("guess_summary")
    }

    /// Votre meilleur score sur CETTE partie, essais précédents compris (28/11/2026).
    @ViewBuilder
    private var personalBest: some View {
        let previous = attempts.filter { $0.gameKey == viewModel.scoreKey && $0.id != viewModel.recordedAttemptID }
        if let best = GuessScores.best(of: previous)[viewModel.scoreKey] {
            let summary = viewModel.summary
            let now = GuessScores.Best(attempts: 1, bestPoints: summary.points, bestMaxPoints: summary.maxPoints)
            Group {
                if GuessScores.isBetter(now, than: best) {
                    Label("Nouveau record ! Votre meilleur était \(best.percent) %.", systemImage: "trophy.fill")
                        .foregroundStyle(Theme.gold)
                } else {
                    Label("Votre meilleur : \(best.percent) % · \(best.attempts + 1) essais", systemImage: "trophy")
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityIdentifier("guess_personalBest")
        }
    }

    /// Comment la partie s'est terminée (29/11/2026) : le résultat, le vainqueur, et le motif — l'abandon et le
    /// temps nomment le joueur qui a perdu.
    private func endingRow(_ outcome: GameOutcome) -> some View {
        let white = MasterGameLibrary.surname(viewModel.line.white)
        let black = MasterGameLibrary.surname(viewModel.line.black)
        let loser = outcome.winner == .white ? black : white
        let score = switch outcome.winner {
        case .white: "1-0"
        case .black: "0-1"
        case nil: "½-½"
        }
        let headline: Text = switch outcome.winner {
        case .white: Text("\(white) gagne")
        case .black: Text("\(black) gagne")
        case nil: Text("Partie nulle")
        }
        let detail: Text = switch outcome.reason {
        case .resignation: Text("\(loser) abandonne")
        case .timeout: Text("\(loser) perd au temps")
        default: Text(verbatim: outcome.reasonText.prefix(1).uppercased() + outcome.reasonText.dropFirst())
        }
        let icon = switch outcome.reason {
        // Les mêmes sur Android : EmojiEvents, Flag, Timer, DragHandle.
        case .checkmate: "trophy.fill"
        case .resignation: "flag.fill"
        case .timeout: "timer"
        default: "equal"
        }
        return HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(Theme.gold)
            Text(verbatim: score).fontWeight(.bold).monospacedDigit().foregroundStyle(Theme.textPrimary)
            (headline.fontWeight(.semibold).foregroundStyle(Theme.textPrimary)
                + Text(verbatim: " · ").foregroundStyle(Theme.textTertiary)
                + detail.foregroundStyle(Theme.textSecondary))
        }
        .font(.subheadline)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("guess_summary_ending")
    }

    private func scoreRing(percent: Int) -> some View {
        ZStack {
            Circle().stroke(Theme.surfaceElevated, lineWidth: 12)
            Circle()
                .trim(from: 0, to: CGFloat(percent) / 100)
                .stroke(Theme.tintGradient(Theme.gold), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(verbatim: "\(percent) %").font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary).monospacedDigit()
                Text("des points").font(.caption).foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(width: 150, height: 150)
        .padding(.vertical, 4)
    }

    private func tile(value: String, label: LocalizedStringKey, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).font(.title.weight(.bold)).foregroundStyle(tint).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(tint.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func answerRow(_ answer: GuessTheMove.Answer) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: GuessVerdictText.icon(answer.verdict))
                    .foregroundStyle(GuessVerdictText.tint(answer.verdict))
                Text(verbatim: answer.mover == .white ? "\(answer.moveNumber)." : "\(answer.moveNumber)…")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(Theme.textTertiary)
                Text(GuessVerdictText.title(answer.verdict))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(GuessVerdictText.tint(answer.verdict))
            }
            GuessAnswerLines(answer: answer)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
    }
}

/// Héberge une partie à deviner : le modèle survit aux allers-retours (``SessionStore``).
/// Les destinations du menu « Modes » : chacune reçoit la FEN de la position affichée.
struct GuessSwitch {
    var playVsEngine: (String) -> Void = { _ in }
    var twoPlayer: (String) -> Void = { _ in }
    var analyzePosition: (String) -> Void = { _ in }
    var lab: (String) -> Void = { _ in }
}

struct GuessTheMoveHost: View {
    let pgn: String
    let settings: GuessTheMove.Settings
    let sessionKey: String
    var onSwitch: GuessSwitch = .init()
    let onAnalyze: (String) -> Void

    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: GuessTheMoveViewModel?
    @State private var generation = 0

    var body: some View {
        Group {
            if let viewModel {
                GuessTheMoveView(viewModel: viewModel, onAnalyze: onAnalyze, onRestart: {
                    // Rejouer : un modèle neuf, mêmes réglages — rangé AUSSI dans le coffre (revue du 28/11/2026) :
                    // sinon une reconstruction de l'écran (rotation d'un iPhone Plus / Pro Max) rendait l'ancien,
                    // partie terminée comprise.
                    viewModel.handleDisappear()
                    generation += 1
                    sessionStore.remove(sessionKey)
                    GuessProgressStore.shared.remove(key: viewModel.scoreKey)
                    self.viewModel = sessionStore.value(for: sessionKey) {
                        let fresh = GuessTheMoveViewModel(pgn: pgn, settings: settings)
                        fresh?.progressStore = .shared
                        return fresh
                    }
                }, onSwitch: onSwitch)
                .id(generation)
            } else {
                EmptyStateView("Partie illisible", systemImage: "questionmark.folder")
                    .appBackground()
            }
        }
        .onAppear {
            guard viewModel == nil else { return }
            viewModel = sessionStore.value(for: sessionKey) { Self.makeModel(pgn: pgn, settings: settings) }
        }
    }

    /// La partie interrompue s'il y en a une, aux MÊMES réglages ; sinon une partie neuve. L'écran de choix efface
    /// la sauvegarde avant un nouveau départ (« Commencer ») : on ne reprend que sur « Reprendre » (01/12/2026).
    static func makeModel(pgn: String, settings: GuessTheMove.Settings,
                          store: GuessProgressStore = .shared) -> GuessTheMoveViewModel? {
        let model: GuessTheMoveViewModel?
        if let saved = store.progress(for: GuessScores.key(pgn: pgn)), saved.settings == settings,
           let resumed = GuessTheMoveViewModel(resuming: saved) {
            model = resumed
        } else {
            model = GuessTheMoveViewModel(pgn: pgn, settings: settings)
        }
        model?.progressStore = store
        return model
    }
}
