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
    /// L'écran « Médailles » (2.8) : la ligne de médaille y mène.
    var onOpenMedals: () -> Void = {}
    /// Une médaille a-t-elle déjà été gagnée, par cette série ou une autre ? (« Première médaille » serait faux sinon.)
    @State private var hasPastMedal = false
    /// La fête du palier : une seule fois (voir ``MedalCelebration``).
    @State private var celebrates = false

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
            // Un palier de série atteint : on le fête, une fois (2.8 — avant : à chaque ouverture, séance finie).
            if celebrates { CelebrationView() }
        }
        .navigationTitle("Séance du jour")
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear {
            DueOnVariationSeeder.seedIfRequested(in: modelContext)
            reload()
        }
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
        let loaded = DailySessionBuilder.load(in: modelContext)
        plan = loaded
        hasPastMedal = MedalHistory.compute(days: TrainingDays.all()).hasAnyMedal
        if MedalCelebration.shouldCelebrate(streak: loaded.streak, trainedToday: loaded.trainedToday) { celebrates = true }
    }

    @ViewBuilder
    private func header(_ plan: DailySessionPlan) -> some View {
        let total = max(plan.steps.count, 1)
        let done = plan.steps.filter(\.isDone).count
        HStack(spacing: 18) {
            // Un ANNEAU qui se remplit à chaque étape faite (03/12/2026), la flamme (ou le sceau) au centre.
            ZStack {
                Circle().stroke(Theme.surfaceElevated, lineWidth: 9)
                Circle()
                    .trim(from: 0, to: plan.isComplete ? 1 : CGFloat(done) / CGFloat(total))
                    .stroke(Theme.tintGradient(plan.isComplete ? Theme.accent : Theme.warning),
                            style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: done)
                Image(systemName: plan.isComplete ? "checkmark" : "flame.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(plan.isComplete ? Theme.accent : Theme.warning)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 82, height: 82)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.isComplete ? "Séance terminée" : "À faire aujourd'hui")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                Text(Self.streakText(plan.streak))
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityIdentifier("dailySessionStreak")
                if let caption = StreakMedal.caption(forStreak: plan.streak, hasPastMedal: hasPastMedal) {
                    // La ligne de médaille mène à « Médailles » (2.8) : ce qu'on a gagné, et quand.
                    Button(action: onOpenMedals) {
                        HStack(spacing: 6) {
                            if let medal = StreakMedal.earned(forStreak: plan.streak) {
                                MedalBadge(medal: medal, size: 16).accessibilityHidden(true)
                            } else {
                                Image(systemName: "medal.fill").accessibilityHidden(true)
                            }
                            // Écran étroit (iPhone Duo fermé, petit iPhone en allemand) : deux lignes au plus, quitte à
                            // rétrécir un peu — trois lignes serraient l'en-tête (vu le 10/12/2026).
                            Text(verbatim: caption).multilineTextAlignment(.leading)
                                .lineLimit(2).minimumScaleFactor(0.8)
                            Image(systemName: "chevron.forward").font(.caption2.weight(.bold)).accessibilityHidden(true)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(StreakMedal.earned(forStreak: plan.streak)?.color ?? Theme.textSecondary)
                        .frame(minHeight: 28, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("dailySessionMedal")
                }
            }
            Spacer(minLength: 0)
        }
        .padding(18)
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
                IconBadge(systemImage: step.isDone ? "checkmark" : info.icon, tint: step.isDone ? Theme.accent : info.tint, size: 40)
                    .opacity(step.isDone ? 0.85 : 1)
                    .contentTransition(.symbolEffect(.replace))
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
                    Image(systemName: "chevron.forward")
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var plan: DailySessionPlan?
    @State private var rings: DailyRings?
    /// Les anneaux se remplissent à l'apparition : faux d'abord, vrai ensuite.
    @State private var shown = false
    /// Les positions du répertoire quittées en partie, à revoir (A3, 2.0) : une ligne dans la carte.
    var repertoireExits = 0
    var onOpen: () -> Void

    /// Une LIGNE de la carte « Aujourd'hui » de l'accueil, sur deux niveaux (01/12/2026) : trois anneaux — Ouvertures,
    /// Puzzles, Finale, dans les couleurs de leurs tuiles — ce qui est fait sur ce qu'il y avait à faire aujourd'hui ;
    /// à droite le titre et le bouton, dessous les trois comptes en pastilles. La phrase reste pour VoiceOver.
    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 12) {
                ringsView
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Text("Séance du jour")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        callToAction
                    }
                    countChips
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
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityIdentifier("dailySessionCard")
        .onAppear { reload() }
        // Un autre appareil a avancé la séance (Woodpecker, révisions) : relire.
        .onReceive(NotificationCenter.default.publisher(for: CloudImportResponder.didApply)) { _ in reload() }
    }

    private func reload() {
        let loaded = DailySessionBuilder.load(in: modelContext)
        plan = loaded
        rings = DailyRingsBuilder.current(plan: loaded)
        if reduceMotion { shown = true } else {
            // Un tour de run loop : les anneaux partent de zéro avant de se remplir.
            DispatchQueue.main.async { shown = true }
        }
    }

    /// Les trois anneaux, du plus grand (Ouvertures) au plus petit (Finale).
    private var ringsView: some View {
        let tints = [Theme.info, Theme.violet, Theme.rose]
        let sizes: [CGFloat] = [52, 37, 22]
        let values = rings?.all ?? []
        return ZStack {
            ForEach(0..<3, id: \.self) { index in
                Circle().stroke(Color.white.opacity(0.10), lineWidth: 5.5)
                    .frame(width: sizes[index], height: sizes[index])
                Circle()
                    .trim(from: 0, to: shown && index < values.count ? max(values[index].fraction, values[index].total > 0 ? 0.001 : 0) : 0)
                    .stroke(tints[index], style: StrokeStyle(lineWidth: 5.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: sizes[index], height: sizes[index])
                    .animation(reduceMotion ? nil : .easeOut(duration: 1.1).delay(Double(index) * 0.12), value: shown)
            }
        }
        .frame(width: 52, height: 52)
        .accessibilityHidden(true)
    }

    /// L'appel à l'action, enfin visible : la séance n'était qu'une carte parmi d'autres. Tout fait : une flèche.
    @ViewBuilder private var callToAction: some View {
        if let plan, !plan.isComplete {
            Text(plan.trainedToday ? "Continuer" : "Commencer")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(Theme.background)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(Theme.accentGradient, in: Capsule())
        } else {
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    /// « Ouvertures 3/5 · Puzzles 2/5 · Finale 0/1 », une pastille par groupe qui a du travail aujourd'hui ; tout fait :
    /// la phrase qui le dit.
    @ViewBuilder private var countChips: some View {
        if let rings, let plan, !plan.isComplete {
            FlowLayout(spacing: 4, lineSpacing: 4) {
                if rings.openings.total > 0 { chip("Ouvertures", rings.openings, Theme.info) }
                if rings.puzzles.total > 0 { chip("Puzzles", rings.puzzles, Theme.violet) }
                if rings.finale.total > 0 { chip("Finale", rings.finale, Theme.rose) }
            }
        } else if plan != nil {
            Text("Tout est fait pour aujourd'hui.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textSecondary)
        } else {
            Text(verbatim: " ").font(.system(size: 12.5))
        }
    }

    private func chip(_ label: LocalizedStringKey, _ ring: DailyRing, _ tint: Color) -> some View {
        HStack(spacing: 3) {
            Circle().fill(tint).frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(Theme.textSecondary)
            Text(verbatim: "\(min(ring.done, ring.total))/\(ring.total)")
                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
        }
        .lineLimit(1)
        .padding(.leading, 5)
        .padding(.trailing, 6)
        .padding(.vertical, 2)
        .background(Color.white.opacity(0.07), in: Capsule())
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
