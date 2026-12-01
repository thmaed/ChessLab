import SwiftData
import SwiftUI

/// La séance du jour (A5) : les étapes à faire aujourd'hui, dans l'ordre, et
/// la série de jours. Chaque étape ouvre l'écran existant ; en revenant, le
/// plan est relu — une étape est faite quand il n'y a plus rien à y revoir.
struct DailySessionView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var plan: DailySessionPlan?
    @AppStorage(DailySessionBuilder.openingsCapKey) private var openingsCap = DailySessionBuilder.defaultOpeningsCap

    var onOpenOpenings: () -> Void
    var onOpenPuzzles: (PuzzleSessionFilter) -> Void
    var onOpenEndgame: (String) -> Void
    var onOpenWoodpecker: (UUID) -> Void = { _ in }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let plan {
                    header(plan)
                    ForEach(plan.steps) { step in stepRow(step, plan: plan) }
                    capPicker
                }
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
        .overlay {
            // Un palier de série franchi et la séance finie : on le fête.
            if let plan, plan.isComplete, StreakMedal.isMilestone(plan.streak) { CelebrationView() }
        }
        .navigationTitle("Séance du jour")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear(perform: reload)
        .accessibilityIdentifier("dailySessionScreen")
    }

    /// Combien de positions d'ouverture la séance propose au plus par jour :
    /// une seule ligne discrète, sans carte ni phrase d'explication.
    private var capPicker: some View {
        HStack(spacing: 12) {
            Text("Ouvertures par séance")
                .font(.footnote)
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(2)
            Spacer(minLength: 8)
            Picker("Ouvertures par séance", selection: $openingsCap) {
                ForEach(DailySessionBuilder.openingsCapChoices, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 150)
            .accessibilityIdentifier("daily_openings_cap")
            .onChange(of: openingsCap) { reload() }
        }
        .padding(.horizontal, 4)
    }

    private func reload() {
        plan = DailySessionBuilder.load(in: modelContext)
    }

    @ViewBuilder
    private func header(_ plan: DailySessionPlan) -> some View {
        HStack(spacing: 14) {
            Image(systemName: plan.isComplete ? "checkmark.seal.fill" : "flame.fill")
                .font(.system(size: 34))
                .foregroundStyle(plan.isComplete ? Theme.accent : Theme.warning)
            VStack(alignment: .leading, spacing: 3) {
                Text(plan.isComplete ? "Séance terminée" : "À faire aujourd'hui")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text(Self.streakText(plan.streak))
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("dailySessionStreak")
                if let caption = StreakMedal.caption(forStreak: plan.streak) {
                    Label(caption, systemImage: "medal.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(StreakMedal.earned(forStreak: plan.streak)?.color ?? Theme.textTertiary)
                        .accessibilityIdentifier("dailySessionMedal")
                }
            }
            Spacer()
        }
        .padding(16)
        .cardStyle()
    }

    static func streakText(_ days: Int) -> String {
        switch days {
        case 0: LocalizationController.string("Pas encore de série — commencez aujourd'hui.")
        case 1: LocalizationController.string("1 jour de suite")
        default: LocalizationController.string("%lld jours de suite", days)
        }
    }

    private func stepRow(_ step: DailySessionStep, plan: DailySessionPlan) -> some View {
        let info = Self.info(for: step)
        return Button {
            start(step)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: step.isDone ? "checkmark.circle.fill" : info.icon)
                    .font(.title2)
                    .foregroundStyle(step.isDone ? Theme.accent : info.tint)
                    .frame(width: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text(info.title)
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text(step.isDone ? info.doneText : info.todoText(step.remaining))
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                if !step.isDone {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .padding(16)
            .background(info.tint.opacity(step.isDone ? 0.06 : 0.14), in: Theme.cardShape)
            .overlay(Theme.cardShape.strokeBorder(info.tint.opacity(step.isDone ? 0.15 : 0.35), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .disabled(step.isDone)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dailyStep_\(step.kind.rawValue)")
    }

    private func start(_ step: DailySessionStep) {
        switch step.kind {
        case .openings: onOpenOpenings()
        case .missedPuzzles: onOpenPuzzles(PuzzleSessionFilter(source: nil, missedOnly: true, limit: DailySessionBuilder.puzzlesCap))
        case .ownPuzzles: onOpenPuzzles(PuzzleSessionFilter(source: .ownGames, limit: DailySessionBuilder.puzzlesCap))
        case .woodpecker:
            guard let id = step.programID else { return }
            onOpenWoodpecker(id)
        case .endgame:
            guard let id = step.courseID else { return }
            TrainingDays.markEndgameOpened()
            onOpenEndgame(id)
        }
    }

    struct StepInfo {
        let title: String
        let icon: String
        let tint: Color
        let doneText: String
        let todoText: (Int) -> String
    }

    static func info(for step: DailySessionStep) -> StepInfo {
        switch step.kind {
        case .openings:
            StepInfo(
                title: LocalizationController.string("Ouvertures à revoir"), icon: "books.vertical.fill",
                // La teinte de la tuile Ouvertures de l'accueil (bleu depuis le 01/12/2026).
                tint: Theme.info, doneText: LocalizationController.string("Rien à revoir aujourd'hui."),
                todoText: { LocalizationController.string("Positions dues : %lld", $0) })
        case .missedPuzzles:
            StepInfo(
                title: LocalizationController.string("Puzzles à retenter"), icon: "arrow.counterclockwise.circle.fill",
                tint: Theme.violet, doneText: LocalizationController.string("Aucun puzzle raté en attente."),
                todoText: { LocalizationController.string("Puzzles ratés à rejouer : %lld", $0) })
        case .ownPuzzles:
            StepInfo(
                title: LocalizationController.string("Puzzles de vos parties"), icon: "puzzlepiece.extension.fill",
                tint: Theme.accent, doneText: LocalizationController.string("Aucun puzzle de vos parties en attente."),
                todoText: { LocalizationController.string("Puzzles tirés de vos erreurs : %lld", $0) })
        case .woodpecker:
            StepInfo(
                title: LocalizationController.string("Cycle Woodpecker"), icon: "arrow.triangle.2.circlepath",
                tint: Theme.teal, doneText: LocalizationController.string("Woodpecker travaillé aujourd'hui."),
                todoText: { left in
                    let cycle = step.cycleNumber ?? 1
                    return left == 1
                        ? LocalizationController.string("Cycle %lld : 1 puzzle restant", cycle)
                        : LocalizationController.string("Cycle %lld : %lld puzzles restants", cycle, left)
                })
        case .endgame:
            StepInfo(
                title: LocalizationController.string("Une finale"), icon: "crown.fill",
                tint: Theme.rose, doneText: LocalizationController.string("Finale du jour ouverte."),
                todoText: { _ in LocalizationController.string("La finale du jour vous attend.") })
        }
    }
}

/// C7 / A5 (2.0) : la « Séance du jour » en tête de l'accueil — ce qu'il reste
/// à faire aujourd'hui et la série de jours. Un tap ouvre la séance. Le plan
/// est lu à l'apparition de l'écran, pas à chaque dessin : il interroge les
/// bases de progression.
struct DailySessionCard: View {
    @Environment(\.modelContext) private var modelContext
    @State private var plan: DailySessionPlan?
    /// Les positions du répertoire quittées en partie, à revoir (A3, 2.0) : une ligne dans la carte.
    var repertoireExits = 0
    var onOpen: () -> Void

    /// Une LIGNE de la carte « Aujourd'hui » de l'accueil (01/12/2026) : plus de fond ni de liseré à elle, et les
    /// étapes restantes en pastilles (icône, nombre) plutôt qu'en phrase — la phrase reste pour VoiceOver.
    var body: some View {
        Button(action: onOpen) {
            // Le bouton et la série sur la ligne du TITRE, les pastilles dessous sur toute la largeur (01/12/2026) :
            // à côté du bouton, cinq pastilles s'empilaient sur trois lignes dans une colonne étroite (iPhone 11).
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 14) {
                    Image(systemName: plan?.isComplete == true ? "checkmark.seal.fill" : "flame.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(plan?.isComplete == true ? Theme.accent : Theme.warning)
                        .frame(width: 34)
                    Text("Séance du jour")
                        .font(.headline)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    if let streak = plan?.streak, streak > 0 {
                        Label("\(streak)", systemImage: StreakMedal.earned(forStreak: streak) == nil ? "flame.fill" : "medal.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(StreakMedal.earned(forStreak: streak)?.color ?? Theme.warning)
                            .accessibilityLabel(DailySessionView.streakText(streak))
                    }
                    if let plan, !plan.isComplete {
                        // L'appel à l'action, enfin visible : la séance n'était qu'une carte parmi d'autres.
                        Text(plan.trainedToday ? "Continuer" : "Commencer")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.background)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Theme.accentGradient, in: Capsule())
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    stepChips
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: plan.map(Self.summary) ?? ""))
                        .accessibilityIdentifier("dailySessionSummary")
                    if repertoireExits > 0 {
                        Label {
                            if repertoireExits == 1 {
                                Text("1 position de votre répertoire à revoir")
                            } else {
                                Text("\(repertoireExits) positions de votre répertoire à revoir")
                            }
                        } icon: {
                            Image(systemName: "arrow.uturn.backward.circle.fill")
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.warning)
                        .multilineTextAlignment(.leading)
                        .accessibilityIdentifier("repertoireExitLine")
                    }
                }
                // Alignées sous le titre, pas sous la flamme.
                .padding(.leading, 48)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("dailySessionCard")
        .onAppear { plan = DailySessionBuilder.load(in: modelContext) }
        // Un autre appareil a avancé la séance (Woodpecker, révisions) : relire.
        .onReceive(NotificationCenter.default.publisher(for: CloudImportResponder.didApply)) { _ in
            plan = DailySessionBuilder.load(in: modelContext)
        }
    }

    /// Les étapes restantes, une pastille chacune : l'icône de l'étape (celle de l'écran de la séance) et ce qu'il
    /// reste — sans nombre pour la finale, qui est une. Tout fait : la phrase qui le dit.
    @ViewBuilder private var stepChips: some View {
        if let plan {
            if plan.isComplete {
                Text(Self.summary(plan))
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            } else {
                // Cinq étapes au plus : elles passent à la ligne plutôt que de déborder d'un petit iPhone.
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(plan.pending) { step in
                        let info = DailySessionView.info(for: step)
                        HStack(spacing: 4) {
                            Image(systemName: info.icon)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(info.tint)
                            if step.kind != .endgame {
                                Text(verbatim: "\(step.remaining)")
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(Theme.textPrimary)
                            }
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Theme.surfaceElevated, in: Capsule())
                    }
                }
            }
        } else {
            Text(verbatim: " ").font(.subheadline)
        }
    }

    /// « 12 positions à revoir · 3 puzzles à retenter · une finale », ou le
    /// constat que tout est fait.
    static func summary(_ plan: DailySessionPlan) -> String {
        let parts: [String] = plan.pending.map { step in
            switch step.kind {
            case .openings: LocalizationController.string("Ouvertures : %lld", step.remaining)
            case .missedPuzzles: LocalizationController.string("Puzzles ratés : %lld", step.remaining)
            case .ownPuzzles: LocalizationController.string("Puzzles de vos parties : %lld", step.remaining)
            case .woodpecker: LocalizationController.string("Woodpecker : %lld", step.remaining)
            case .endgame: LocalizationController.string("une finale")
            }
        }
        if parts.isEmpty { return LocalizationController.string("Tout est fait pour aujourd'hui.") }
        let line = parts.joined(separator: " · ")
        return line.prefix(1).uppercased() + line.dropFirst()
    }
}
