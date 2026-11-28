import ChessKit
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

    @State private var appSettings = AppSettings.shared
    private var accent: Color { Theme.gold }
    /// Hauteur d'une plaque de joueur.
    private let plateHeight: CGFloat = 44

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
        .navigationTitle("Devinez le coup")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear { viewModel.start() }
        .onDisappear { viewModel.handleDisappear() }
    }

    // MARK: Dispositions

    /// Debout : plateau et plaques en haut, le plus grand possible en laissant ~250 pt au panneau.
    private func tallLayout(_ size: CGSize) -> some View {
        let side = max(240, min(size.width - 24, size.height - 2 * plateHeight - 270))
        // Un seul défilement, et le tout CENTRÉ quand l'écran est plus haut que le contenu (iPhone Duo ouvert,
        // iPad) : le plateau ne reste plus collé en haut au-dessus d'un grand vide.
        return ScrollView {
            VStack(spacing: 12) {
                boardColumn(side: side)
                panel.frame(maxWidth: max(side, 360))
            }
            .padding(.top, 8)
            .frame(maxWidth: .infinity, minHeight: size.height, alignment: .center)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    /// Couché ou écran large : le plateau à gauche, le panneau à droite.
    private func wideLayout(_ size: CGSize) -> some View {
        let side = max(240, min(size.height - 2 * plateHeight - 40, size.width * 0.58))
        return HStack(alignment: .center, spacing: 24) {
            boardColumn(side: side)
            ScrollView { panel.padding(.vertical, 8) }
                .frame(maxWidth: 440)
                .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func boardColumn(side: CGFloat) -> some View {
        VStack(spacing: 8) {
            plate(for: viewModel.orientation.opposite)
            ChessBoardView(
                board: viewModel.board,
                orientation: viewModel.orientation,
                theme: appSettings.boardTheme,
                selectedSquare: viewModel.selectedSquare,
                legalTargetSquares: viewModel.legalTargetSquares,
                lastMove: viewModel.lastMove,
                hintMoves: viewModel.hintMoves,
                interactionEnabled: viewModel.acceptsMove,
                showCoordinates: true,
                draggableColor: viewModel.board.position.sideToMove,
                onTapSquare: { viewModel.selectSquare($0) },
                onDropPiece: { viewModel.attemptMove(from: $0, to: $1) }
            )
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
            plate(for: viewModel.orientation)
        }
        .frame(width: side)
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
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: MasterGameLibrary.surname(name))
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.textPrimary).lineLimit(1)
                let given = MasterGameLibrary.givenName(name)
                if !given.isEmpty {
                    Text(verbatim: given).font(.caption2).foregroundStyle(Theme.textTertiary).lineLimit(1)
                }
            }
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

    private var panel: some View {
        VStack(spacing: 12) {
            progressHeader
            actionCard
            moveStrip
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 16)
    }

    private var progressHeader: some View {
        let summary = viewModel.summary
        let progress = viewModel.progress
        let fraction = progress.total == 0 ? 0 : Double(viewModel.answers.count) / Double(progress.total)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(verbatim: [viewModel.line.event, viewModel.line.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Theme.textTertiary).lineLimit(1)
                Spacer(minLength: 4)
                Text("Coup \(progress.current)/\(progress.total)")
                    .font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("guess_progress")
            }
            GeometryReader { bar in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.surfaceElevated)
                    Capsule().fill(Theme.tintGradient(accent))
                        .frame(width: max(6, bar.size.width * fraction))
                }
            }
            .frame(height: 6)
            .animation(Theme.gentle, value: fraction)
            HStack(spacing: 8) {
                counter(systemImage: "checkmark", value: summary.right, tint: Theme.accent)
                counter(systemImage: "xmark", value: summary.wrong, tint: Theme.danger)
                Spacer()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(summary.right) justes · \(summary.wrong) faux"))
            .accessibilityIdentifier("guess_score")
        }
    }

    private func counter(systemImage: String, value: Int, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage).font(.caption2.weight(.heavy))
            Text(verbatim: "\(value)").font(.caption.weight(.bold).monospacedDigit())
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(tint.opacity(0.14), in: Capsule())
    }

    @ViewBuilder
    private var actionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch viewModel.phase {
            case .starting, .replaying:
                waiting("La partie se joue…")
            case .awaitingGuess:
                prompt
            case .evaluating:
                waiting("Stockfish compare votre coup à celui du maître…")
                    .accessibilityIdentifier("guess_evaluating")
            case .verdict:
                if let answer = viewModel.current { verdict(answer) }
            case .finished:
                EmptyView()
            }
            if viewModel.engineUnavailable {
                Label("Stockfish n'a pas démarré : seul le coup du maître compte juste.", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(Theme.warning)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(cardStroke, lineWidth: 1))
        .animation(Theme.gentle, value: viewModel.phase)
    }

    private var cardStroke: Color {
        if viewModel.phase == .verdict, let answer = viewModel.current {
            return GuessVerdictText.tint(answer.verdict).opacity(0.5)
        }
        return Theme.stroke
    }

    private func waiting(_ text: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            ProgressView().tint(Theme.textSecondary)
            Text(text).font(.subheadline).foregroundStyle(Theme.textSecondary)
        }
        .frame(minHeight: 60)
    }

    private var prompt: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("À vous de jouer").font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                if let ply = viewModel.currentPly {
                    let player = MasterGameLibrary.surname(ply.mover == .white ? viewModel.line.white : viewModel.line.black)
                    Text(ply.mover == .white
                         ? "Coup \(ply.moveNumber) des Blancs : que joue \(player) ?"
                         : "Coup \(ply.moveNumber) des Noirs : que joue \(player) ?")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("guess_prompt")
                }
            }
            Button { viewModel.reveal() } label: {
                Label("Montrer le coup", systemImage: "eye")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(accent)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(accent.opacity(0.12), in: Capsule())
                    .overlay(Capsule().strokeBorder(accent.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.pressable)
            .accessibilityIdentifier("guess_reveal")
        }
    }

    private func verdict(_ answer: GuessTheMove.Answer) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: GuessVerdictText.icon(answer.verdict))
                    .font(.title2).foregroundStyle(GuessVerdictText.tint(answer.verdict))
                Text(GuessVerdictText.title(answer.verdict))
                    .font(.headline).foregroundStyle(GuessVerdictText.tint(answer.verdict))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("guess_verdict_\(answer.verdict.rawValue)")
            GuessAnswerLines(answer: answer)
            Button { viewModel.continueAfterVerdict() } label: {
                Label("Continuer", systemImage: "chevron.right")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(Theme.tintGradient(accent), in: Capsule())
            }
            .buttonStyle(.pressable)
            .accessibilityIdentifier("guess_continue")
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
                            moveChip(index: index, ply: ply).id(index)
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
    }
}

/// Le détail d'une réponse : votre coup, celui du maître (avec sa qualité), le meilleur du moteur, et
/// pourquoi votre coup était moins bon. Partagé par le verdict et le bilan.
struct GuessAnswerLines: View {
    let answer: GuessTheMove.Answer

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let user = answer.userSAN, answer.verdict != .master {
                row("Votre coup", san: user, tint: GuessVerdictText.tint(answer.verdict), quality: nil)
            }
            row("Le maître", san: answer.masterSAN, tint: Theme.accent,
                quality: answer.masterQuality.flatMap { $0 == .good || $0 == .excellent ? nil : $0 })
            if let best = answer.engineBestSAN {
                row("Stockfish préférait", san: best, tint: Theme.info, quality: nil)
            }
            if let explanation = answer.explanation, !explanation.isEmpty {
                Text(verbatim: explanation)
                    .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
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

    var body: some View {
        let summary = viewModel.summary
        ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 4) {
                    Text(verbatim: "\(MasterGameLibrary.surname(viewModel.line.white)) – \(MasterGameLibrary.surname(viewModel.line.black))")
                        .font(.title2.weight(.bold)).foregroundStyle(Theme.textPrimary)
                    Text(verbatim: [viewModel.line.event, viewModel.line.year.map(String.init)].compactMap { $0 }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Theme.textTertiary)
                }
                scoreRing(percent: summary.percent)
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
struct GuessTheMoveHost: View {
    let pgn: String
    let settings: GuessTheMove.Settings
    let sessionKey: String
    let onAnalyze: (String) -> Void

    @Environment(\.sessionStore) private var sessionStore
    @State private var viewModel: GuessTheMoveViewModel?
    @State private var generation = 0

    var body: some View {
        Group {
            if let viewModel {
                GuessTheMoveView(viewModel: viewModel, onAnalyze: onAnalyze) {
                    // Rejouer : un modèle neuf, mêmes réglages.
                    viewModel.handleDisappear()
                    generation += 1
                    self.viewModel = GuessTheMoveViewModel(pgn: pgn, settings: settings)
                }
                .id(generation)
            } else {
                ContentUnavailableView("Partie illisible", systemImage: "questionmark.folder")
                    .appBackground()
            }
        }
        .onAppear {
            guard viewModel == nil else { return }
            viewModel = sessionStore.value(for: sessionKey) {
                GuessTheMoveViewModel(pgn: pgn, settings: settings)
            }
        }
    }
}
