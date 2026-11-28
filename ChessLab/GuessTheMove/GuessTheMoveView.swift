import ChessKit
import SwiftUI

/// L'écran de jeu de « Devinez le coup », puis son bilan. Pendant Android : `GuessTheMoveScreen.kt`.
struct GuessTheMoveView: View {
    @Bindable var viewModel: GuessTheMoveViewModel
    let onAnalyze: (String) -> Void
    let onRestart: () -> Void

    @State private var appSettings = AppSettings.shared

    var body: some View {
        Group {
            if viewModel.phase == .finished {
                GuessSummaryView(viewModel: viewModel, onAnalyze: onAnalyze, onRestart: onRestart)
            } else {
                GeometryReader { geo in
                    if geo.size.width > geo.size.height * 1.1 {
                        HStack(alignment: .top, spacing: 0) {
                            board.frame(width: min(geo.size.height - 24, geo.size.width * 0.55))
                                .padding(12)
                            ScrollView { panel.padding(.vertical, 12) }
                        }
                    } else {
                        VStack(spacing: 0) {
                            header.padding(.top, 8)
                            board
                                .frame(width: min(geo.size.width - 24, geo.size.height * 0.56))
                                .padding(.vertical, 8)
                            ScrollView { card.padding(.bottom, 16) }
                        }
                        .frame(maxWidth: .infinity)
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

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            card
        }
    }

    // MARK: En-tête

    private var header: some View {
        let summary = viewModel.summary
        let progress = viewModel.progress
        return VStack(spacing: 4) {
            Text(verbatim: "\(MasterGameLibrary.surname(viewModel.line.white)) – \(MasterGameLibrary.surname(viewModel.line.black))")
                .font(.headline).foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            HStack(spacing: 10) {
                if let event = viewModel.line.event {
                    Text(verbatim: [event, viewModel.line.year.map(String.init)].compactMap { $0 }.joined(separator: " "))
                        .lineLimit(1)
                }
                Text("Coup \(progress.current)/\(progress.total)")
                    .monospacedDigit()
                    .accessibilityIdentifier("guess_progress")
                Text("\(summary.right) justes · \(summary.wrong) faux")
                    .monospacedDigit()
                    .accessibilityIdentifier("guess_score")
            }
            .font(.caption).foregroundStyle(Theme.textSecondary)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
    }

    // MARK: Plateau

    private var board: some View {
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
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: Carte sous le plateau

    @ViewBuilder
    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch viewModel.phase {
            case .starting, .replaying:
                HStack(spacing: 10) {
                    ProgressView().tint(Theme.textSecondary)
                    Text("La partie se joue…").font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
            case .awaitingGuess:
                prompt
            case .evaluating:
                HStack(spacing: 10) {
                    ProgressView().tint(Theme.textSecondary)
                    Text("Stockfish compare votre coup à celui du maître…")
                        .font(.subheadline).foregroundStyle(Theme.textSecondary)
                }
                .accessibilityIdentifier("guess_evaluating")
            case .verdict:
                if let answer = viewModel.current { verdictCard(answer) }
            case .finished:
                EmptyView()
            }
            if viewModel.engineUnavailable {
                Label("Stockfish n'a pas démarré : seul le coup du maître compte juste.", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(Theme.warning)
            }
        }
        .cardStyle()
        .padding(.horizontal, 16)
    }

    private var prompt: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let ply = viewModel.currentPly {
                let player = MasterGameLibrary.surname(ply.mover == .white ? viewModel.line.white : viewModel.line.black)
                Text(ply.mover == .white
                     ? "Coup \(ply.moveNumber) des Blancs : que joue \(player) ?"
                     : "Coup \(ply.moveNumber) des Noirs : que joue \(player) ?")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("guess_prompt")
            }
            Button { viewModel.reveal() } label: {
                Label("Montrer le coup", systemImage: "eye.fill").font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.bordered)
            .tint(Theme.info)
            .accessibilityIdentifier("guess_reveal")
        }
    }

    private func verdictCard(_ answer: GuessTheMove.Answer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(GuessVerdictText.title(answer.verdict), systemImage: GuessVerdictText.icon(answer.verdict))
                .font(.headline)
                .foregroundStyle(GuessVerdictText.tint(answer.verdict))
                .accessibilityIdentifier("guess_verdict_\(answer.verdict.rawValue)")
            GuessAnswerLines(answer: answer)
            Button { viewModel.continueAfterVerdict() } label: {
                Label("Continuer", systemImage: "chevron.right")
                    .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(Theme.accentGradient, in: Capsule())
            }
            .buttonStyle(.pressable)
            .accessibilityIdentifier("guess_continue")
        }
    }
}

/// Le détail d'une réponse : votre coup, celui du maître (avec sa qualité), le meilleur du moteur, et
/// pourquoi votre coup était moins bon. Partagé par le verdict et le bilan.
struct GuessAnswerLines: View {
    let answer: GuessTheMove.Answer

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let user = answer.userSAN, answer.verdict != .master {
                row("Votre coup", san: user, tint: GuessVerdictText.tint(answer.verdict))
            }
            HStack(spacing: 8) {
                row("Le maître", san: answer.masterSAN, tint: Theme.accent)
                if let quality = answer.masterQuality, quality != .good, quality != .excellent {
                    MoveQualityBadgeView(quality: quality, squareSize: 40)
                    Text(quality.label).font(.caption).foregroundStyle(quality.tint)
                }
            }
            if let best = answer.engineBestSAN {
                row("Stockfish préférait", san: best, tint: Theme.info)
            }
            if let explanation = answer.explanation, !explanation.isEmpty {
                Text(verbatim: explanation)
                    .font(.subheadline).foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ title: LocalizedStringKey, san: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.subheadline).foregroundStyle(Theme.textSecondary)
            FigurineSANText(san: san, color: answer.mover)
                .foregroundStyle(tint)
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

/// Le bilan d'une partie : justes et faux d'abord (c'est le compte que fait Ron), puis chaque coup, les
/// faux avec leur explication.
struct GuessSummaryView: View {
    let viewModel: GuessTheMoveViewModel
    let onAnalyze: (String) -> Void
    let onRestart: () -> Void

    var body: some View {
        let summary = viewModel.summary
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(verbatim: "\(MasterGameLibrary.surname(viewModel.line.white)) – \(MasterGameLibrary.surname(viewModel.line.black))")
                    .font(.title3.weight(.bold)).foregroundStyle(Theme.textPrimary)
                HStack(spacing: 12) {
                    tile(value: "\(summary.right)", label: "justes", tint: Theme.accent)
                        .accessibilityIdentifier("guess_summary_right")
                    tile(value: "\(summary.wrong)", label: "faux", tint: Theme.danger)
                        .accessibilityIdentifier("guess_summary_wrong")
                    tile(value: "\(summary.percent) %", label: "des points", tint: Theme.gold)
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
                            .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 12)
                    }
                    .buttonStyle(.bordered).tint(Theme.info)
                    .accessibilityIdentifier("guess_restart")
                    Button { onAnalyze(viewModel.pgn) } label: {
                        Label("Analyser la partie", systemImage: "chart.xyaxis.line")
                            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.background)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(Theme.accentGradient, in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityIdentifier("guess_analyze")
                }
            }
            .padding(16)
        }
        .accessibilityIdentifier("guess_summary")
    }

    private func tile(value: String, label: LocalizedStringKey, tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).font(.title.weight(.bold)).foregroundStyle(tint).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func answerRow(_ answer: GuessTheMove.Answer) -> some View {
        VStack(alignment: .leading, spacing: 6) {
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
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
