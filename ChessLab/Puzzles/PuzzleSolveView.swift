import ChessKit
import StoreKit
import SwiftUI

/// Écran de résolution d'un puzzle : plateau + bandeau "Trouvez mieux
/// que...", compteur d'essais, et overlay de résultat (réussite ou
/// solution révélée après 3 essais) avec lien vers la partie d'origine.
struct PuzzleSolveView: View {
    @Bindable var viewModel: PuzzleSolveViewModel
    let onExit: () -> Void
    let onViewSourceGame: (String) -> Void
    var onOpenLab: (String) -> Void = { _ in }
    var onPlayVsEngine: (String) -> Void = { _ in }
    var onOpenTwoPlayer: (String) -> Void = { _ in }
    /// La position du puzzle sur un échiquier d'analyse, moteur allumé : savoir POURQUOI c'est le bon coup
    /// (retour de Nils : « on voit la solution sans savoir pourquoi »). Empilé, donc le retour revient ici.
    var onAnalyzePosition: (String) -> Void = { _ in }

    @State private var appSettings = AppSettings.shared
    private var boardTheme: BoardTheme { appSettings.boardTheme }
    /// Le chrono d'un programme Woodpecker ne compte que le temps ACTIF.
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    /// iPad plein écran & Mac en paysage : deux colonnes (plateau | infos).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                GeometryReader { geo in
                    if geo.size.width > geo.size.height {
                        wideLayout
                    } else {
                        singleColumn
                    }
                }
            } else {
                singleColumn
            }
        }
        .appBackground()
        .navigationTitle("Puzzle")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                QuickSwitchMenu(
                    onPlayVsEngine: { onPlayVsEngine(viewModel.currentFEN) },
                    onOpenTwoPlayer: { onOpenTwoPlayer(viewModel.currentFEN) },
                    onOpenLab: { onOpenLab(viewModel.currentFEN) }
                )
            }
        }
        .overlay { promotionOverlay }
        .onAppear { viewModel.resumeClock() }
        .onDisappear { viewModel.pauseClock() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { viewModel.resumeClock() } else { viewModel.pauseClock() }
        }
        // Un cycle Woodpecker bouclé : une réussite, et le bon moment, le cas
        // échéant, pour demander un avis (voir ``ReviewPrompt``).
        .onChange(of: viewModel.isCycleComplete) { _, complete in
            if complete { ReviewPrompt.celebrate(with: requestReview) }
        }
        .overlay {
            // Confettis par-dessus tout l'écran à la résolution (une seule
            // fois par puzzle : l'overlay disparaît puis réapparaît au
            // suivant, rejouant l'animation).
            if viewModel.isFinished, viewModel.isSolved {
                CelebrationView()
            }
        }
    }

    // MARK: Dispositions

    /// iPhone, et iPad en portrait : une colonne, plateau carré au centre, et
    /// les ACTIONS en bas (31/12/2026, revue d'ergonomie). « Indice » était
    /// une pastille de 30 points au milieu de l'écran et le tiers du bas
    /// restait vide : la main qui tient le téléphone n'y arrivait pas sans se
    /// déplacer. Sous le plateau, il ne reste que ce qui se LIT (les essais,
    /// puis le verdict) ; ce qui se TOUCHE est sous le pouce, à la même place
    /// avant et après la réponse.
    private var singleColumn: some View {
        VStack(spacing: 14) {
            header
            boardSquare
                .padding(.horizontal, 16)
            if viewModel.isFinished {
                resultCard(includesActions: false)
            } else {
                attemptsIndicator
            }
            Spacer(minLength: 0)
            bottomActions
                .padding(.horizontal, 16)
        }
        .padding(.top, 12)
        .padding(.bottom, 12)
    }

    /// La rangée du bas, en portrait. Sa hauteur ne change pas quand l'indice
    /// est donné (le bouton s'efface, sa place reste) : le plateau, au-dessus,
    /// ne bouge pas d'un point.
    @ViewBuilder
    private var bottomActions: some View {
        if viewModel.isFinished {
            resultActions(tall: true)
        } else if viewModel.hintMoves.isEmpty {
            hintButton(wide: true)
        } else {
            Color.clear.frame(height: 48)
        }
    }

    /// iPad plein écran & Mac en paysage : plateau à gauche (toute la hauteur),
    /// consigne + essais + indice/résultat dans une colonne de droite — sinon
    /// le plateau carré laissait toute la moitié droite de l'écran vide.
    private var wideLayout: some View {
        HStack(alignment: .center, spacing: 0) {
            boardSquare
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 6)
                .padding(.leading, 6)
                // Le plateau descendait jusqu'au dernier pixel de la fenêtre :
                // aucune marge sous les lettres de colonnes, il touchait le
                // bord. 16 pt lui rendent son assise.
                .padding(.bottom, 16)

            // Colonne élastique plutôt que figée à 360 pt : à cette largeur
            // fixe elle affamait le plateau dans les fenêtres moyennes et
            // restait à moitié vide dans les grandes.
            ScrollView {
                VStack(spacing: 18) {
                    header
                    puzzleControls
                }
                .frame(maxWidth: .infinity)
                .padding(24)
            }
            .frame(minWidth: 300, maxWidth: 380)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Plateau carré, borné au plus petit côté de la place offerte.
    private var boardSquare: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            board
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    /// Dans la colonne de droite (paysage large) : résultat une fois fini,
    /// sinon compteur d'essais et bouton d'indice. En portrait, voir
    /// ``singleColumn`` : les actions y sont en bas de l'écran.
    @ViewBuilder
    private var puzzleControls: some View {
        if viewModel.isFinished {
            resultCard(includesActions: true)
        } else {
            VStack(spacing: 12) {
                attemptsIndicator
                if viewModel.hintMoves.isEmpty {
                    hintButton(wide: false)
                }
            }
        }
    }

    /// Deux lignes au lieu de quatre.
    ///
    /// Il y avait ici quatre lignes empilées — capsules de contexte, consigne,
    /// « Trait aux blancs », avancement — toutes de tailles et de gris
    /// différents : aucune ne ressortait, et le regard devait les lire l'une
    /// après l'autre pour trouver LA seule qui dit quoi faire. Le camp au
    /// trait, en particulier, n'est pas une phrase à part : c'est un attribut
    /// de la consigne, et une pastille le dit plus vite qu'un mot.
    ///
    /// Reste donc : la consigne, seule en gros ; puis tout le contexte sur
    /// une ligne discrète.
    private var header: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(viewModel.orientation == .white ? Color.white : Color.black)
                    .frame(width: 13, height: 13)
                    .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                Text(instruction)
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(sideToMoveLabel))
            .accessibilityValue(Text(instruction))

            // Une ligne qui PASSE À LA LIGNE (comme le `FlowRow` d'Android) : en
            // `HStack` sur une ligne, un thème long (« ATTAQUE À LA DÉCOUVERTE »)
            // se rognait en « ATTAQUE À LA DÉ… » et la phase en « Milieu de… »
            // (vu sur iPhone 17 Pro, 31/12/2026). `FlowLayout`, pas
            // `ViewThatFits` : voir le plantage d'iOS 27 avec `ForEach`.
            FlowLayout(spacing: 7, lineSpacing: 5, centersVertically: true) {
                if appSettings.showPuzzleTheme {
                    Text(LocalizedStringKey(viewModel.puzzle.theme.label))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.accent)
                        .textCase(.uppercase)
                }

                // Niveau et phase en PASTILLES colorées (plus grandes que
                // l'ancien texte gris minuscule, à la demande) : la difficulté
                // se lit à sa couleur (vert → rouge), la phase à son icône.
                if let tier = viewModel.puzzle.difficultyTier {
                    contextPill(LocalizedStringKey(tier.label), tint: tint(for: tier))
                }
                contextPill(
                    LocalizedStringKey(viewModel.puzzle.phase.label),
                    icon: viewModel.puzzle.phase.icon,
                    tint: tint(for: viewModel.puzzle.phase)
                )
                // Une reprise dans la séance, et la maîtrise d'un puzzle de vos parties : trois points, sans mot.
                if viewModel.isRetry {
                    contextPill("À revoir", icon: "arrow.counterclockwise", tint: Theme.warning)
                }
                // En répétition libre la maîtrise ne bouge pas : ses points resteraient figés.
                if !viewModel.isWoodpecker, !viewModel.isDrill, viewModel.puzzle.source == .ownGames {
                    masteryDots
                }
                if !viewModel.isWoodpecker, let progress = viewModel.sessionProgressText {
                    Text(progress)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)

            // Programme : le rang dans le lot et le chrono sur leur PROPRE
            // ligne — ajoutés à la précédente, ils tronquaient les pastilles.
            if viewModel.isWoodpecker {
                HStack(spacing: 10) {
                    if let progress = viewModel.sessionProgressText {
                        Text(progress)
                            .font(.caption.weight(.medium).monospacedDigit())
                            .foregroundStyle(Theme.textSecondary)
                    }
                    // Le temps du CYCLE, en direct : c'est lui que la méthode
                    // demande de faire baisser d'un passage à l'autre.
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Label(
                            WoodpeckerPlan.formatDuration(viewModel.cycleElapsed(at: context.date)),
                            systemImage: "stopwatch"
                        )
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.warning)
                    }
                    .accessibilityIdentifier("woodpeckerClock")
                    Spacer(minLength: 0)
                }
                .lineLimit(1)
            }
        }
        .padding(.horizontal, 20)
    }

    /// « Réussi 2 fois sur 3 » en trois points ; trois points pleins : acquis (01/12/2026).
    private var masteryDots: some View {
        let count = PuzzleMastery.count(repetitions: viewModel.puzzle.repetitions)
        let acquired = count >= PuzzleMastery.target
        return HStack(spacing: 3) {
            ForEach(0..<PuzzleMastery.target, id: \.self) { index in
                Circle()
                    .fill(index < count ? (acquired ? Theme.accent : Theme.violet) : Color.white.opacity(0.16))
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Réussi \(count) fois sur \(PuzzleMastery.target)"))
        .accessibilityIdentifier("puzzleMastery")
    }

    /// Pastille capsule teintée pour le niveau / la phase.
    private func contextPill(_ label: LocalizedStringKey, icon: String? = nil, tint: Color) -> some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon).font(.caption2.weight(.bold))
            }
            Text(label).font(.caption.weight(.semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tint.opacity(0.15), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.30), lineWidth: 1))
    }

    /// Difficulté : progression verte → rouge, pour la lire d'un coup d'œil.
    private func tint(for tier: DifficultyTier) -> Color {
        switch tier {
        case .beginner: Theme.accent
        case .intermediate: Theme.info
        case .advanced: Theme.warning
        case .expert: Theme.rose
        }
    }

    /// Phase : une teinte par moment de la partie.
    private func tint(for phase: GamePhase) -> Color {
        switch phase {
        case .opening: Theme.teal
        case .middlegame: Theme.violet
        case .endgame: Theme.warning
        }
    }

    private var instruction: LocalizedStringKey {
        if let playedMoveSAN = viewModel.puzzle.playedMoveSAN {
            "Trouvez mieux que \(SANFormatter.display(playedMoveSAN))"
        } else {
            "Trouvez le meilleur coup"
        }
    }

    private var sideToMoveLabel: LocalizedStringKey {
        viewModel.orientation == .white ? "Trait aux blancs" : "Trait aux noirs"
    }


    private var board: some View {
        ChessBoardView(
            board: viewModel.board,
            orientation: viewModel.orientation,
            theme: boardTheme,
            selectedSquare: viewModel.selectedSquare,
            legalTargetSquares: viewModel.legalTargetSquares,
            lastMove: viewModel.lastMove,
            hintMoves: viewModel.hintMoves,
            interactionEnabled: !viewModel.isFinished && !viewModel.isAutoPlaying,
            showCoordinates: true,
            draggableColor: viewModel.board.position.sideToMove,
            rejectedMove: viewModel.rejectedMove,
            onRejectedAnimationEnd: { viewModel.finishRejectedAttempt() },
            onTapSquare: { viewModel.selectSquare($0) },
            onDropPiece: { viewModel.attemptMove(from: $0, to: $1) }
        )
    }

    /// Autant de pastilles que d'essais accordés — une seule dans le régime par
    /// défaut, où l'intitulé le dit franchement plutôt que d'afficher un
    /// compteur à un cran.
    private var attemptsIndicator: some View {
        HStack(spacing: 8) {
            Text(viewModel.allowedAttempts == 1 ? "Un seul essai" : "Essais")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Theme.textTertiary)
                .textCase(.uppercase)
                .tracking(0.4)
            ForEach(0..<viewModel.allowedAttempts, id: \.self) { i in
                Circle()
                    .fill(i < viewModel.attemptsRemaining ? Theme.accent : Color.white.opacity(0.12))
                    .frame(width: 9, height: 9)
                    .glow(Theme.accent, radius: 5, isActive: i < viewModel.attemptsRemaining)
                    .animation(Theme.spring, value: viewModel.attemptsRemaining)
            }
        }
    }

    /// Flèche le coup à jouer sans le jouer ni terminer le puzzle — se
    /// masque une fois affiché (voir `viewModel.hintMoves`, remis à zéro
    /// au coup suivant).
    private func hintButton(wide: Bool) -> some View {
        Button {
            viewModel.showHint()
        } label: {
            if wide {
                // En bas de l'écran : toute la largeur, 48 points de haut.
                HStack(spacing: 8) {
                    Image(systemName: "lightbulb")
                    Text("Indice")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Theme.surfaceElevated, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                .contentShape(Capsule())
            } else {
                HStack(spacing: 6) {
                    Image(systemName: "lightbulb")
                    Text("Indice")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Theme.surfaceElevated, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
                // La pastille fait 30 points de haut : la zone de toucher en fait 44 (31/12/2026).
                .tapTargetInset(vertical: 7)
            }
        }
        .accessibilityIdentifier("puzzleHint")
        .buttonStyle(.pressable)
        .tapTargetOutset(vertical: wide ? 0 : 7)
    }

    @ViewBuilder
    private var promotionOverlay: some View {
        if let pending = viewModel.pendingPromotion {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                // Taper en dehors du sélecteur annule la promotion, comme en
                // mode Jouer : sans cela, un pion glissé par erreur sur la
                // dernière rangée coûtait un essai.
                .onTapGesture { viewModel.cancelPromotion() }
                .overlay {
                    PromotionPickerView(color: pending.move.piece.color) { kind in
                        viewModel.completePromotion(to: kind)
                    }
                }
        }
    }

    /// « Retour » et la suite (puzzle suivant, réessayer, cycle suivant).
    ///
    /// - Parameter tall: en bas de l'écran (portrait), 48 points de haut comme
    ///   « Indice » dont elle prend la place ; dans la carte, 42.
    private func resultActions(tall: Bool) -> some View {
        HStack(spacing: 10) {
            Button(action: onExit) {
                Text("Retour")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, tall ? 15 : 12)
                    .background(Theme.surface, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.stroke, lineWidth: 1))
            }
            .buttonStyle(.pressable)

            if viewModel.isCycleComplete, let plan = viewModel.plan {
                Button { viewModel.startNextCycle() } label: {
                    Text("Commencer le cycle \(plan.currentCycle.number + 1)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.background)
                        // Le plus long libellé de la rangée : il touchait
                        // les bords de sa capsule.
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, tall ? 15 : 12)
                        .background(Theme.accentGradient, in: Capsule())
                        .glow(Theme.accent, radius: 9)
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("woodpeckerNextCycle")
            } else if viewModel.hasNextPuzzle {
                Button { viewModel.loadNextPuzzle() } label: {
                    Text(
                        viewModel.isSinglePuzzleDrill ? "Réessayer"
                            : viewModel.isWoodpecker || viewModel.isDrill ? "Puzzle suivant" : "Nouveau puzzle"
                    )
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.background)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, tall ? 15 : 12)
                        .background(Theme.accentGradient, in: Capsule())
                        .glow(Theme.accent, radius: 9)
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("puzzleNext")
            }
        }
    }

    /// Affiché SOUS l'échiquier une fois le puzzle terminé (jamais en
    /// overlay par-dessus) : la position reste visible, notamment la
    /// flèche de solution quand elle a été révélée après le 3e échec.
    /// "Nouveau puzzle" tire un puzzle suivant et réinitialise l'état
    /// directement dans ce même écran, sans repasser par la file.
    ///
    /// - Parameter includesActions: `false` en portrait, où « Retour » et le
    ///   puzzle suivant sont en bas de l'écran (``bottomActions``).
    private func resultCard(includesActions: Bool) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill((viewModel.isSolved ? Theme.accent : Theme.textSecondary).opacity(0.16))
                        .frame(width: 46, height: 46)
                    Image(systemName: viewModel.isSolved ? "checkmark.circle.fill" : "flag.checkered")
                        .font(.title2)
                        .foregroundStyle(viewModel.isSolved ? Theme.accent : Theme.textSecondary)
                }
                .glow(Theme.accent, radius: 10, isActive: viewModel.isSolved)
                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.isSolved ? "Résolu !" : "Solution révélée")
                        .font(.title3.bold())
                        .foregroundStyle(Theme.textPrimary)
                    // Un puzzle partiel revient vite : le dire, plutôt que de
                    // laisser « Résolu ! » promettre un puzzle acquis.
                    if viewModel.outcome == .partial, !viewModel.isWoodpecker, !viewModel.isDrill {
                        Text("À revoir : il reviendra dans 2 jours.")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.warning)
                            .accessibilityIdentifier("puzzlePartialNote")
                    }
                }
                Spacer()
            }

            // Le bilan du cycle APRÈS le verdict du dernier puzzle, juste
            // au-dessus de « Commencer le cycle n+1 » — même ordre qu'Android.
            if viewModel.isCycleComplete, let plan = viewModel.plan {
                WoodpeckerCycleSummary(plan: plan)
            }

            if includesActions {
                resultActions(tall: false)
            }

            // Sous le verdict, quel qu'il soit : une solution révélée ne dit pas pourquoi, une réussite
            // peut aussi vouloir creuser. Le retour de l'analyse ramène à ce puzzle.
            if let fen = viewModel.puzzle.fen, !fen.isEmpty {
                Button { onAnalyzePosition(fen) } label: {
                    Label("Analyser cette position", systemImage: "chart.xyaxis.line")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Theme.accent.opacity(0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.pressable)
                .accessibilityIdentifier("puzzleAnalyze")
            }

            if let sourcePGN = viewModel.puzzle.sourceGamePGN {
                Button("Voir dans la partie d'origine") {
                    onViewSourceGame(sourcePGN)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.strokeStrong, lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
        .padding(.horizontal, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

/// Le bilan d'un cycle Woodpecker bouclé : le score et le temps, comparés au
/// cycle d'avant, et l'objectif du suivant — moitié moins de temps, la cible
/// classique de la méthode.
private struct WoodpeckerCycleSummary: View {
    let plan: WoodpeckerPlan

    var body: some View {
        let cycle = plan.currentCycle
        VStack(alignment: .leading, spacing: 8) {
            Text("Cycle \(cycle.number) terminé")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
            Text(line(for: cycle))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(Theme.accent)
            if let previous = plan.previousCycle {
                Text(LocalizationController.string("Cycle %lld : ", previous.number) + line(for: previous))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
                if let comparison = plan.cycleComparison {
                    comparisonBars(comparison, previous: previous.number, current: cycle.number)
                }
            }
            if let target = plan.nextCycleTargetSeconds {
                Text(LocalizationController.string("Objectif du cycle suivant : moins de %@", WoodpeckerPlan.formatDuration(target)))
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("woodpeckerCycleSummary")
    }

    private func comparisonBars(_ c: CycleComparison, previous: Int, current: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            bar(LocalizationController.string("Trouvés"), c.previousScore, c.currentScore, tint: Theme.accent, previous: previous, current: current)
            bar(LocalizationController.string("Temps"), c.previousTime, c.currentTime, tint: Theme.info, previous: previous, current: current)
            if c.isProgress {
                Label(LocalizationController.string("Plus rapide de %@ — bien joué", WoodpeckerPlan.formatDuration(c.secondsSaved)), systemImage: "medal.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.warning)
                    .accessibilityIdentifier("woodpeckerCycleProgress")
            }
        }
        .accessibilityIdentifier("woodpeckerCycleBars")
    }

    private func bar(_ title: String, _ before: Double, _ after: Double, tint: Color, previous: Int, current: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Theme.textTertiary)
            GeometryReader { geo in
                VStack(alignment: .leading, spacing: 3) {
                    Capsule().fill(tint.opacity(0.35)).frame(width: max(4, geo.size.width * before), height: 6)
                    Capsule().fill(tint).frame(width: max(4, geo.size.width * after), height: 6)
                }
            }
            .frame(height: 15)
        }
        .accessibilityHidden(true)
    }

    private func line(for cycle: WoodpeckerPlan.Cycle) -> String {
        LocalizationController.string(
            "%lld trouvés sur %lld en %@",
            cycle.solvedCount, cycle.order.count, WoodpeckerPlan.formatDuration(cycle.activeSeconds)
        )
    }
}
