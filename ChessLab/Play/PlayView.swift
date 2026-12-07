import ChessKit
import StoreKit
import SwiftData
import SwiftUI

/// Écran de jeu contre Stockfish, avec layouts adaptatifs iPhone/iPad.
struct PlayView: View {
    @Bindable var viewModel: PlayViewModel
    @Environment(\.modelContext) private var modelContext
    let onExit: () -> Void
    let onAnalyze: (String) -> Void
    /// Ouvre l'analyse sur la position AFFICHÉE (FEN) — sans attendre la fin
    /// de partie, contrairement à `onAnalyze` qui porte le PGN complet.
    var onAnalyzePosition: (String) -> Void = { _ in }
    /// Ouvre le Laboratoire pré-rempli avec la position affichée : deux
    /// moteurs y rejouent la position en série.
    var onOpenLab: (String) -> Void = { _ in }
    /// Bascule vers Deux joueurs EN REPRENANT la position affichée (cette
    /// partie contre le moteur reste dans la pile, comme pour le Laboratoire
    /// ci-dessus).
    var onOpenTwoPlayer: (String) -> Void = { _ in }

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var appSettings = AppSettings.shared
    private var boardTheme: BoardTheme { appSettings.boardTheme }
    @State private var showPanelSheet = false
    /// Le dernier « Coup impossible » déjà effacé.
    @State private var dismissedBlindNoticeID = 0
    /// Coups à la voix (19/11/2026) : le micro, ouvert le temps de la partie si le réglage est allumé.
    @State private var voiceListener: VoiceMoveListener?
    /// L'écran reste allumé tant que le micro écoute (21/11/2026, retour de l'utilisateur) : un coup dit est un coup
    /// comme un autre, et on ne touche plus l'écran pour jouer — la veille couperait l'écoute au milieu de la partie.
    @State private var voiceIdleGuard = IdleTimerGuard()
    @State private var dismissedVoiceNoticeID = 0
    @State private var copiedMessage: String?
    @State private var showResignConfirmation = false
    @State private var showDrawConfirmation = false
    /// La partie a continué sur un autre appareil pendant que cet échiquier était ouvert (synchro iCloud).
    @State private var remoteAdvance: RemoteAdvance?
    @Environment(\.remoteGameTakeOver) private var remoteGameTakeOver

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                // L'orientation, et non la classe de taille, décide de la
                // disposition : c'est la HAUTEUR disponible qui dit si un
                // plateau pleine largeur tient à l'écran. En Split View ou en
                // Stage Manager, une fenêtre étroite repasse en classe
                // compacte, donc sur la disposition iPhone — et c'est bien.
                GeometryReader { geo in
                    if geo.size.width > geo.size.height {
                        iPadWideLayout(size: geo.size)
                    } else {
                        iPadTallLayout(size: geo.size)
                    }
                }
            } else {
                iPhoneLayout
            }
        }
        .appBackground()
        // La feuille des coups sert aux DEUX dispositions : l'iPhone y range
        // toujours la liste, et l'iPad y renvoie quand la colonne est trop
        // courte pour la porter — voir ``movesListFitsBelowBoard(in:)``.
        // Posée ici, et non dans la seule disposition iPhone, sinon le bouton
        // « Coups joués » de l'iPad n'ouvrait rien.
        .sheet(isPresented: $showPanelSheet) {
            NavigationStack {
                ScrollView {
                    MoveListView(
                        moves: viewModel.sanMoveList,
                        currentPly: viewModel.displayedPly,
                        onSelectMove: {
                            viewModel.review(toPly: $0 + 1)
                            showPanelSheet = false
                        }
                    )
                }
                .background(Theme.background)
                .navigationTitle("Coups")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(Theme.background, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fermer") { showPanelSheet = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .preferredColorScheme(.dark)
        }
        .navigationTitle("Jouer")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            // Pas de sélecteur de thème ici (retiré le 24/08) : changer
            // l'apparence du plateau est un réglage, pas un geste de partie.
            // Il vit dans Réglages › Thème du plateau, où il s'applique à
            // TOUS les écrans d'un coup — ce que ce menu ne laissait pas
            // deviner, alors que c'est exactement ce qu'il faisait.
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                exportMenu
                QuickSwitchMenu(
                    onOpenTwoPlayer: { onOpenTwoPlayer(viewModel.displayedFEN) },
                    onAnalyze: { onAnalyzePosition(viewModel.displayedFEN) },
                    onOpenLab: { onOpenLab(viewModel.displayedFEN) }
                )
            }
        }
        .alert(
            "Copié",
            isPresented: Binding(
                get: { copiedMessage != nil },
                set: { if !$0 { copiedMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { copiedMessage = nil }
        } message: {
            Text(copiedMessage ?? "")
        }
        .overlay(alignment: .top) { engineUnavailableBanner }
        // Dans la zone sûre, SOUS la barre de navigation : en superposition, il couvrait le titre et les
        // boutons. Le plateau se resserre le temps qu'il est là.
        .safeAreaInset(edge: .top, spacing: 8) { remoteAdvanceBanner }
        // Un autre appareil a joué dans CETTE partie : le dire, sans rien imposer.
        .onReceive(NotificationCenter.default.publisher(for: AutosaveCloud.didChangeRemotely)) { _ in
            checkRemoteAdvance()
        }
        // Un coup joué ici l'emporte : le bandeau n'a plus lieu d'être.
        .onChange(of: viewModel.moveLog.count) { _, _ in remoteAdvance = nil }
        .overlay { promotionOverlay }
        .overlay { gameOverOverlay }
        .background(moveCountMarker)
        .modifier(GameDialogs(
            viewModel: viewModel,
            showResignConfirmation: $showResignConfirmation,
            showDrawConfirmation: $showDrawConfirmation
        ))
        // Le couple appear/disappear, et pas seulement `disappear` : le view
        // model survit désormais à la reconstruction de la vue (bascule
        // d'ossature), il faut donc lui rendre son moteur au retour.
        .onAppear {
            viewModel.handleViewAppear()
            startVoiceIfNeeded()
        }
        .onDisappear {
            viewModel.handleViewDisappear()
            stopVoice()
        }
        // Le micro n'écoute qu'à mon tour : il suit le trait, et les coups légaux changent à chaque coup.
        .onChange(of: viewModel.isVoiceTurn) { _, _ in syncVoiceTurn() }
        .onChange(of: viewModel.moveLog.count) { _, _ in syncVoiceTurn() }
        .onChange(of: viewModel.outcome) { _, outcome in if outcome != nil { stopVoice() } }
        // L'interrupteur « Micro » : coupé, le micro est rendu au système ; rallumé, il reprend.
        .onChange(of: viewModel.voiceMicOn) { _, on in if on { startVoiceIfNeeded() } else { stopVoice() } }
        // Une victoire contre l'ordinateur : le bon moment, le cas échéant, pour
        // demander un avis (voir ``ReviewPrompt``).
        .onChange(of: viewModel.outcome) { previous, outcome in
            guard previous == nil, let outcome, outcome.winner == viewModel.userColor else { return }
            ReviewPrompt.celebrate(with: requestReview)
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .background, .inactive:
                viewModel.handleAppBackgrounded()
                if newPhase == .background { stopVoice() }
            case .active:
                viewModel.handleAppForegrounded()
                startVoiceIfNeeded()
            @unknown default:
                break
            }
        }
    }

    // MARK: Layouts

    private var iPhoneLayout: some View {
        VStack(spacing: 6) {
            // Bandeau thermique dans le FLUX et non en superposition : il ne
            // recouvre ainsi jamais la 8e rangée, et n'occupe aucune place
            // tant que l'appareil est froid.
            ThermalBadge()
            // Lignes joueurs COLLÉES au plateau (haut = adversaire, bas =
            // vous) : identité + pièces prises + avantage + pendule sur une
            // seule ligne chacune, sans marge qui les détacherait du plateau.
            topClock
            blindBar
            voiceBar
            // Plateau de BORD À BORD : il annule la marge horizontale du
            // conteneur pour lui seul. C'est le seul élément dont la taille
            // est utile — chaque point gagné en largeur est un point sur les
            // 64 cases — alors que les lignes joueurs et la barre de
            // transport restent des cartes, qui ont besoin de leur marge.
            board
                .padding(.horizontal, -12)
            bottomClock

            // Tout ce qui suit est à HAUTEUR FIXE et toujours présent : le
            // plateau ne rétrécit donc plus quand on joue (avant, la barre de
            // transport n'apparaissait qu'au 1er coup et poussait tout).
            if viewModel.settings.showEvalBar && !viewModel.isBlindfold {
                EvalBarView(evalCp: viewModel.currentEvalCp, evalMate: viewModel.currentEvalMate)
            }
            if viewModel.outcome == nil {
                controlBar(showMoveList: true)
            } else {
                gameOverPanel
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .animation(Theme.spring, value: viewModel.outcome != nil)
    }

    /// iPad en hauteur (portrait) : **colonne unique, plateau pleine
    /// largeur**, tout le reste au-dessus et en dessous.
    ///
    /// Aucun calcul de côté ici, contrairement au paysage : le plateau garde
    /// son ratio et se contente de la place laissée par les éléments à
    /// hauteur fixe. Sur un iPad en portrait, cette place, c'est toute la
    /// largeur — et il reste de quoi dérouler la liste des coups en dessous,
    /// sans feuille ni panneau.
    ///
    /// **Sauf quand la colonne est courte.** Une fenêtre redimensionnée
    /// (partage d'écran, fenêtrage d'iPadOS 26) donne une colonne presque
    /// carrée : le plateau y prend la largeur, et il ne reste plus assez de
    /// hauteur pour les pendules, les commandes ET la liste des coups. La
    /// liste gagnait alors sa place contre l'échiquier — mesuré sur iPad
    /// Pro 11" en fenêtre partagée (29/09/2026) : plateau de 358 pt dans une
    /// colonne de 544. Sous le seuil, la liste passe dans la feuille, comme
    /// sur iPhone, et le plateau reprend la largeur.
    private func iPadTallLayout(size: CGSize) -> some View {
        VStack(spacing: 10) {
            ThermalBadge()
            topClock
            blindBar
            voiceBar
            board
                // BORD À BORD : annule la marge horizontale du conteneur pour
                // le seul plateau (même principe qu'en iPhone), qui touche
                // alors les deux bords de l'écran — chaque point de largeur est
                // un point sur les 64 cases.
                .padding(.horizontal, -20)
                // Le plateau se sert en PREMIER, la liste prend ce qui reste.
                // Sans cette priorité, deux vues gourmandes en hauteur (le
                // plateau et le défilement des coups) se partagent l'espace à
                // parts égales : l'échiquier tombait à la moitié de la largeur
                // disponible, la liste s'octroyait le bas de l'écran, vide.
                .layoutPriority(1)
            bottomClock

            if viewModel.settings.showEvalBar && !viewModel.isBlindfold {
                EvalBarView(evalCp: viewModel.currentEvalCp, evalMate: viewModel.currentEvalMate)
            }
            if viewModel.outcome == nil {
                controlBar(showMoveList: !Self.movesListFitsBelowBoard(in: size))
            } else {
                gameOverPanel
            }

            if Self.movesListFitsBelowBoard(in: size) {
                // La liste prend ce qui reste, mais jamais moins que de quoi
                // lire quelques coups : un plateau VRAIMENT pleine largeur ne
                // laissait qu'un filet de 60 pt, où l'on ne voyait que le
                // titre. Ce minimum est ce qui rend le plateau « quasi »
                // pleine largeur (~84 %) plutôt que strictement pleine
                // largeur — et c'est le bon compromis : l'échiquier reste
                // énorme, la liste reste lisible.
                ScrollView {
                    movesSection
                }
                .frame(minHeight: 150, maxHeight: .infinity)
            } else {
                // Rien ne doit étirer la colonne à la place de la liste : le
                // plateau est CARRÉ et ne peut pas absorber la hauteur qu'elle
                // laisse.
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .animation(Theme.spring, value: viewModel.outcome != nil)
    }

    /// Reste-t-il, sous un plateau pleine largeur, de quoi loger la liste des
    /// coups en plus des pendules, de la barre d'évaluation et des commandes ?
    ///
    /// Le plateau est carré : posé sur toute la largeur, il en consomme autant
    /// en hauteur. Ce qui reste — `hauteur − largeur` — doit suffire au reste.
    /// Il en faut environ 250 pt pour les pendules et les commandes, et autant
    /// pour que la liste mérite sa place. En dessous de ces 330 pt, elle ne se
    /// paierait qu'en cases d'échiquier.
    ///
    /// Le seuil laisse INCHANGÉ tout iPad en plein écran : la colonne y est
    /// bien plus haute que large (540 pt de marge sur un 13 pouces en
    /// portrait, 576 sur un mini). Il ne mord que sur les fenêtres réduites.
    static func movesListFitsBelowBoard(in size: CGSize) -> Bool {
        size.height - size.width >= 330
    }

    /// iPad en largeur (paysage) : deux colonnes. Un plateau pleine largeur
    /// n'y tiendrait pas verticalement — on lui donne donc toute la HAUTEUR
    /// disponible, et la colonne de droite occupe ce qui reste.
    ///
    /// Le plateau reste **borné** plutôt que posé dans un `ScrollView` :
    /// autrement il dépasse l'écran et pousse pendules et contrôles sous le
    /// pli (finding #6, déjà corrigé une fois).
    private func iPadWideLayout(size: CGSize) -> some View {
        let clocksBeside = Self.clocksBesideBoard(in: size)
        return HStack(alignment: .center, spacing: 0) {
            // Colonne plateau, BORD À BORD : elle touche les bords haut, bas et
            // gauche de l'écran ; seules les fines lignes joueurs le bordent.
            // C'est le seul élément dont chaque point de taille compte (64
            // cases), d'où la marge réduite au strict minimum, contrairement à
            // la colonne de droite qui reste un panneau confortablement margé.
            VStack(spacing: 6) {
                ThermalBadge()
                if !clocksBeside { topClock }
                board
                    // Le plateau se sert en premier et prend toute la hauteur
                    // laissée par les pendules.
                    .layoutPriority(1)
                if !clocksBeside { bottomClock }
            }
            // Carré, donc borné à la hauteur : au-delà il déborderait
            // verticalement. Et borné par ce que le panneau lui laisse, pour
            // que les deux ne se disputent pas la largeur à parts égales —
            // c'est ce partage qui rabotait l'échiquier dans une fenêtre
            // réduite.
            .frame(
                maxWidth: max(0, min(size.height, size.width - Self.panelWidth(in: size))),
                maxHeight: .infinity
            )
            .padding(.vertical, 6)

            // Colonne droite : barre d'éval (sortie de la colonne plateau pour
            // lui rendre sa hauteur), actions, transport et liste des coups.
            //
            // Bornée en largeur : sans cap, une fenêtre Mac large éparpillait
            // ses commandes d'un bord à l'autre — transport à gauche de la
            // colonne, abandon collé au bord droit de l'écran, « Coups joués »
            // flottant entre les deux. Le poste de jeu reste un bloc compact,
            // quelle que soit la fenêtre.
            VStack(spacing: 12) {
                // Plaques à côté du plateau (voir ``clocksBesideBoard(in:)``) :
                // l'adversaire en haut, soi en bas, comme sur l'échiquier.
                if clocksBeside { topClock }
                blindBar
                voiceBar
                ScrollView {
                    VStack(spacing: 16) {
                        if viewModel.settings.showEvalBar && !viewModel.isBlindfold {
                            EvalBarView(evalCp: viewModel.currentEvalCp, evalMate: viewModel.currentEvalMate)
                        }
                        if viewModel.outcome == nil {
                            controlBar(showMoveList: false)
                        } else {
                            gameOverPanel
                        }
                        movesSection
                    }
                    .frame(maxWidth: .infinity)
                    .padding(clocksBeside ? .horizontal : .all, 20)
                }
                if clocksBeside { bottomClock }
            }
            .padding(.vertical, clocksBeside ? 12 : 0)
            .padding(.horizontal, clocksBeside ? 12 : 0)
            .frame(width: Self.panelWidth(in: size))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Ce que les deux plaques joueurs (et leurs espacements) prennent à la
    /// hauteur de la colonne plateau.
    static let clocksHeight: CGFloat = 88

    /// Les plaques joueurs passent dans la colonne de droite quand c'est la
    /// HAUTEUR qui borne le plateau : elles lui prenaient ~88 pt pour rien,
    /// alors que la colonne avait de la largeur à revendre. Sur l'iPhone Duo
    /// ouvert, barre latérale repliée (13/10/2026) : plateau de ~463 pt avec
    /// les plaques dessus/dessous, ~527 pt avec les plaques à côté. Quand
    /// c'est la largeur qui borne — l'iPad en paysage, barre latérale ouverte
    /// —, rien ne change : déplacer les plaques n'y gagnerait rien.
    static func clocksBesideBoard(in size: CGSize) -> Bool {
        size.height - clocksHeight < size.width - panelWidth(in: size)
    }

    /// Largeur de la colonne de droite, en paysage.
    ///
    /// Le principe : **le plateau prend son carré, le panneau prend ce qui
    /// reste.** L'ancienne écriture laissait les deux colonnes se disputer la
    /// largeur à parts égales (plateau « jusqu'à la hauteur », panneau
    /// « jusqu'à 420 »), et dans une fenêtre réduite le panneau en emportait
    /// 43 % — mesuré sur iPad Pro 11" le 29/09/2026 : plateau 454 pt, panneau
    /// 376, pour une fenêtre de 866.
    ///
    /// Deux bornes, et chacune a sa raison :
    /// - **340 pt au moins**, soit la largeur utile de la barre de commandes
    ///   sur un iPhone : en dessous, transport, indice, nulle et abandon ne
    ///   tiennent plus sur leur ligne ;
    /// - **420 pt au plus** : sans plafond, une grande fenêtre Mac éparpillait
    ///   les commandes d'un bord à l'autre de la colonne.
    static func panelWidth(in size: CGSize) -> CGFloat {
        // Jamais plus large que la fenêtre elle-même : une largeur négative
        // pour la colonne plateau ferait râler la mise en page.
        min(size.width, min(420, max(340, size.width - size.height)))
    }

    /// Liste des coups affichée en continu : l'iPad a la place, la feuille de
    /// l'iPhone n'a donc pas lieu d'être.
    ///
    /// Sans défilement propre : chaque disposition l'enveloppe à sa façon (le
    /// portrait lui donne la hauteur restante, le paysage la met dans le
    /// défilement de sa colonne). Deux `ScrollView` imbriqués ne défileraient
    /// ni l'un ni l'autre correctement.
    private var movesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Coups joués")
                .font(.headline)
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            MoveListView(
                moves: viewModel.sanMoveList,
                currentPly: viewModel.displayedPly,
                onSelectMove: { viewModel.review(toPly: $0 + 1) }
            )
        }
    }

    // MARK: Sous-vues

    /// Export de la partie en cours — et PASSERELLES vers les autres modes.
    ///
    /// Un MENU et non un bouton unique : « exporter sa position » recouvre
    /// deux besoins distincts et l'app ne peut pas deviner lequel — la FEN
    /// pour reprendre CETTE position ailleurs (analyse, forum, autre app), le
    /// PGN pour garder la partie entière. Les deux sont copiables d'un geste,
    /// et partageables si l'on veut sortir de l'app.
    ///
    /// La section « Continuer ailleurs » évite le détour copier → accueil →
    /// mode → coller : la position part DIRECTEMENT vers l'analyse ou le
    /// Laboratoire, et la partie reste en dessous dans la pile — le retour
    /// la retrouve telle quelle.
    ///
    /// Ce qui est exporté est la position AFFICHÉE : si le joueur revoit un
    /// coup antérieur, c'est celle-là qu'il a sous les yeux, et donc celle
    /// qu'il croit exporter.
    @ViewBuilder
    private var exportMenu: some View {
        // Les passerelles vers les autres modes ne sont PLUS ici : elles ont
        // rejoint ``QuickSwitchMenu``, comme sur les six autres écrans. Un
        // menu annoncé « Exporter » ne parle plus que d'export.
        Menu {
            Button {
                UIPasteboard.general.string = viewModel.displayedFEN
                copiedMessage = LocalizationController.string("Position (FEN) copiée dans le presse-papiers.")
            } label: {
                Label("Copier la position (FEN)", systemImage: "square.grid.3x3")
            }
            Button {
                UIPasteboard.general.string = viewModel.exportedPGN
                copiedMessage = LocalizationController.string("Partie (PGN) copiée dans le presse-papiers.")
            } label: {
                Label("Copier la partie (PGN)", systemImage: "doc.on.doc")
            }
            .disabled(!viewModel.hasGameToExport)
            Divider()
            ShareLink(item: viewModel.displayedFEN) {
                Label("Partager la position", systemImage: "square.and.arrow.up")
            }
            if viewModel.hasGameToExport {
                ShareLink(item: viewModel.exportedPGN) {
                    Label("Partager la partie", systemImage: "square.and.arrow.up.on.square")
                }
            }
        } label: {
            Image(systemName: "square.and.arrow.up")
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityLabel("Exporter")
        .accessibilityIdentifier("exportGame")
    }

    private var board: some View {
        ChessBoardView(
            board: viewModel.displayedBoard,
            orientation: viewModel.userColor,
            theme: boardTheme,
            selectedSquare: viewModel.selectedSquare,
            // À l'aveugle, jamais de points de coups légaux : ceux d'une tour s'arrêtent devant une pièce cachée.
            legalTargetSquares: viewModel.boardMask == .none ? viewModel.legalTargetSquares : [],
            lastMove: viewModel.displayedLastMove,
            hintMoves: viewModel.isReviewing ? [] : viewModel.hintMoves,
            interactionEnabled: viewModel.outcome == nil && !viewModel.isReviewing,
            showCoordinates: true,
            draggableColor: viewModel.boardMask == .none || viewModel.settings.blindfold.canDrag(user: viewModel.userColor)
                ? viewModel.userColor : nil,
            onTapSquare: { viewModel.selectSquare($0) },
            onDropPiece: { viewModel.attemptUserMove(from: $0, to: $1) },
            pieceMask: viewModel.boardMask
        )
        .overlay(alignment: .top) {
            VStack(spacing: 6) {
                blindNoticeView
                voiceNoticeView
            }
        }
        .animation(.easeInOut(duration: 0.25), value: viewModel.boardMask)
    }

    // MARK: À l'aveugle (17/11/2026)

    /// Au-dessus du plateau : le dernier coup de l'adversaire EN GROS (c'est lui qui permet de suivre la
    /// partie), et « Coup d'œil » — on le maintient, chaque appui compte.
    @ViewBuilder
    private var blindBar: some View {
        if viewModel.isBlindfold, viewModel.outcome == nil {
            HStack(spacing: 12) {
                Group {
                    if let san = viewModel.lastOpponentMoveSAN {
                        Text(verbatim: "\(viewModel.opponentDisplayName) : \(SANFormatter.display(san))")
                    } else if viewModel.board.position.sideToMove == viewModel.userColor {
                        Text("À vous de jouer")
                    } else {
                        Text("\(viewModel.opponentDisplayName) réfléchit…")
                    }
                }
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("blindLastMove")
                Spacer(minLength: 4)
                peekButton
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    /// Maintenir pour voir : impossible d'oublier de refermer (décision du 17/11/2026).
    private var peekButton: some View {
        HStack(spacing: 6) {
            Image(systemName: viewModel.isPeeking ? "eye.fill" : "eye")
            Text("Coup d'œil")
            if viewModel.peekCount > 0 {
                Text(verbatim: "\(viewModel.peekCount)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Theme.teal.opacity(0.25), in: Capsule())
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(viewModel.isPeeking ? Theme.background : Theme.teal)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(viewModel.isPeeking ? Theme.teal : Theme.teal.opacity(0.12), in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.teal.opacity(0.4), lineWidth: 1))
        .contentShape(Capsule())
        .onLongPressGesture(minimumDuration: 0, maximumDistance: 60, pressing: { pressing in
            if pressing { viewModel.beginPeek() } else { viewModel.endPeek() }
        }, perform: {})
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Coup d'œil"))
        .accessibilityValue(Text("\(viewModel.peekCount)"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("blindPeek")
    }

    // MARK: Coups à la voix (19/11/2026)

    private func startVoiceIfNeeded() {
        guard viewModel.settings.voiceMoves, viewModel.voiceMicOn, viewModel.outcome == nil, voiceListener == nil else {
            return
        }
        let listener = VoiceMoveListener()
        listener.onTranscripts = { transcripts in viewModel.handleVoice(transcripts) }
        listener.isDecisive = { transcripts in viewModel.voiceIsDecisive(transcripts) }
        voiceListener = listener
        voiceIdleGuard.enable()
        Task {
            await listener.start()
            syncVoiceTurn()
        }
    }

    private func stopVoice() {
        voiceListener?.stop()
        voiceListener = nil
        voiceIdleGuard.disable()
    }

    private func syncVoiceTurn() {
        guard let voiceListener else { return }
        let mine = viewModel.isVoiceTurn
        voiceListener.setTurn(isMine: mine, hints: mine ? viewModel.voiceHints : [])
    }

    /// Le micro a un PROBLÈME à dire (non autorisé, indisponible, dictée coupée) : seul cas où il prend une rangée
    /// au-dessus du plateau. Sinon tout tient dans la pastille de ma ligne (``voicePill``) — sur l'écran replié de
    /// l'iPhone Duo, la rangée prenait sa hauteur au plateau, qui rapetissait (20/11/2026).
    private var voiceHasProblem: Bool {
        guard viewModel.voiceMicOn else { return false }
        let status = voiceListener?.status ?? .starting
        return status == .denied || status == .unavailable || status == .dictationOff
    }

    /// Sur MA ligne, sous le plateau : ce que fait le micro, d'un symbole (et « Dites votre coup » quand il écoute) ;
    /// la toucher coupe ou rallume le micro (une conversation à table, envie de jouer au doigt) — le plateau joue
    /// dans tous les cas.
    private var voicePill: some View {
        let micOn = viewModel.voiceMicOn
        let status = voiceListener?.status ?? .starting
        let tint = micOn ? voiceTint(status) : Theme.textSecondary
        let listening = micOn && status == .listening
        return Button {
            viewModel.setVoiceMic(!micOn)
        } label: {
            ViewThatFits(in: .horizontal) {
                pillLabel(micOn: micOn, status: status, showsText: listening)
                pillLabel(micOn: micOn, status: status, showsText: false)
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(listening ? Theme.accent.opacity(0.15) : Theme.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(listening ? Theme.accent.opacity(0.45) : Theme.stroke, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Micro"))
        .accessibilityValue(Text(LocalizedStringKey(micOn ? voiceStatusKey(status) : "Micro coupé : jouez sur le plateau")))
        .accessibilityAddTraits(.isToggle)
        .accessibilityIdentifier("voiceMic")
    }

    private func pillLabel(micOn: Bool, status: VoiceMoveListener.Status, showsText: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: micOn ? voiceSymbol(status) : "mic.slash")
                .symbolEffect(.pulse, isActive: micOn && status == .listening)
            if showsText {
                Text("Dites votre coup")
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }

    /// Au-dessus du plateau, SEULEMENT quand le micro a un problème à dire (voir ``voiceHasProblem``) : le message
    /// en entier, et l'interrupteur (le recouper puis le rallumer revérifie, une fois la dictée activée).
    @ViewBuilder
    private var voiceBar: some View {
        if viewModel.settings.voiceMoves, viewModel.outcome == nil, voiceHasProblem {
            let micOn = viewModel.voiceMicOn
            let status = voiceListener?.status ?? .starting
            HStack(spacing: 10) {
                Image(systemName: micOn ? voiceSymbol(status) : "mic.slash")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(micOn ? voiceTint(status) : Theme.textSecondary)
                    .symbolEffect(.pulse, isActive: micOn && status == .listening)
                    .frame(width: 24)
                Text(LocalizedStringKey(micOn ? voiceStatusKey(status) : "Micro coupé : jouez sur le plateau"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("voiceStatus")
                Spacer(minLength: 4)
                // Dictée coupée : l'interrupteur RESTE (le recouper puis le rallumer revérifie, une fois la dictée
                // activée dans les Réglages).
                if !micOn || (status != .denied && status != .unavailable) {
                    Toggle(isOn: Binding(get: { viewModel.voiceMicOn }, set: { viewModel.setVoiceMic($0) })) {
                        Text("Micro")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .fixedSize()
                    .tint(Theme.accent)
                    .accessibilityIdentifier("voiceMic")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Theme.surfaceElevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("voiceBar")
        }
    }

    private func voiceSymbol(_ status: VoiceMoveListener.Status) -> String {
        switch status {
        case .listening: "mic.fill"
        case .recognizing: "waveform"
        case .paused: "mic.slash"
        case .denied, .unavailable, .dictationOff: "mic.slash.fill"
        case .starting, .waiting: "mic"
        }
    }

    private func voiceTint(_ status: VoiceMoveListener.Status) -> Color {
        switch status {
        case .listening, .recognizing: Theme.accent
        case .denied, .unavailable, .dictationOff: Theme.warning
        default: Theme.textSecondary
        }
    }

    private func voiceStatusKey(_ status: VoiceMoveListener.Status) -> String {
        switch status {
        case .starting: "Préparation du micro…"
        case .listening: "Dites votre coup"
        case .recognizing: "Je vous ai entendu…"
        case .waiting: "Le micro attend votre tour"
        case .paused: "Écoute en pause"
        case .denied: "Micro ou reconnaissance vocale non autorisés (voir Réglages)"
        case .unavailable: "Dictée des coups indisponible sur cet appareil dans cette langue"
        case .dictationOff: "Dictée désactivée : Réglages › Général › Clavier"
        }
    }

    /// Le coup joué à la voix (retour À L'ÉCRAN, décision du 19/11/2026), ou ce qui n'a pas marché.
    @ViewBuilder
    private var voiceNoticeView: some View {
        if let notice = viewModel.voiceNotice, notice.id != dismissedVoiceNoticeID {
            Label {
                Text(verbatim: notice.text)
            } icon: {
                Image(systemName: notice.isError ? "exclamationmark.bubble" : "mic.fill")
            }
            .font(notice.isError ? .subheadline.weight(.semibold) : .title3.weight(.bold))
            .foregroundStyle(notice.isError ? .white : Theme.background)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(notice.isError ? Theme.danger.opacity(0.92) : Theme.accent.opacity(0.95), in: Capsule())
            .padding(.top, 10)
            .transition(.opacity)
            .accessibilityIdentifier("voiceNotice")
            .task(id: notice.id) {
                try? await Task.sleep(for: .milliseconds(notice.isError ? 2200 : 2500))
                withAnimation { dismissedVoiceNoticeID = notice.id }
            }
        }
    }

    /// « Coup impossible », un instant, en haut du plateau.
    @ViewBuilder
    private var blindNoticeView: some View {
        if let notice = viewModel.blindNotice, notice.id != dismissedBlindNoticeID {
            Text(notice.text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Theme.danger.opacity(0.9), in: Capsule())
                .padding(.top, 10)
                .transition(.opacity)
                .accessibilityIdentifier("blindNotice")
                .task(id: notice.id) {
                    try? await Task.sleep(for: .milliseconds(1400))
                    withAnimation { dismissedBlindNoticeID = notice.id }
                }
        }
    }

    private var topClock: some View {
        let opponent = viewModel.userColor.opposite
        let captured = viewModel.capturedMaterial
        return PlayerRowView(
            // Localisé au point d'usage : la clé « Ordinateur » → « Computer »
            // existait au catalogue mais la plaque collait le littéral
            // français (même famille que Blancs/Noirs, revue du 19/08 —
            // repéré sur la première vidéo App Store anglaise).
            name: viewModel.opponentDisplayName,
            color: opponent,
            isActive: viewModel.outcome == nil && viewModel.board.position.sideToMove == opponent,
            captured: captured.captures(by: opponent),
            advantage: captured.advantage(for: opponent),
            remaining: viewModel.clock?.displayRemaining(for: opponent),
            isThinking: viewModel.isEngineThinking
        )
    }

    private var bottomClock: some View {
        let me = viewModel.userColor
        let captured = viewModel.capturedMaterial
        return PlayerRowView(
            name: PlayerName.you,
            color: me,
            isActive: viewModel.outcome == nil && viewModel.board.position.sideToMove == me,
            captured: captured.captures(by: me),
            advantage: captured.advantage(for: me),
            remaining: viewModel.clock?.displayRemaining(for: me),
            // Un problème à dire : la barre au-dessus du plateau a son propre interrupteur, pas de pastille en double.
            accessory: viewModel.settings.voiceMoves && viewModel.outcome == nil && !voiceHasProblem
                ? AnyView(voicePill) : nil
        )
    }

    /// Rangée de contrôle UNIQUE, sur une seule ligne : à gauche la navigation
    /// (précédent / suivant) et, en consultation, « Reprendre ici » ; à droite
    /// les actions (indice, nulle, abandon).
    ///
    /// L'ancienne barre de transport — sauts début/fin **et** curseur — a été
    /// retirée : deux chevrons suffisent à parcourir la partie coup par coup, et
    /// « Coups joués » (iPhone) reste le moyen de sauter directement à un coup.
    private func controlBar(showMoveList: Bool) -> some View {
        PlayControlBar(
            hasMoves: viewModel.totalPlies > 0,
            displayedPly: viewModel.displayedPly,
            totalPlies: viewModel.totalPlies,
            canGoBack: viewModel.canReviewPrevious,
            canGoForward: viewModel.canReviewNext,
            isReviewing: viewModel.isReviewing,
            canResumeFromReview: viewModel.canResumeFromReview,
            undoableResumeCount: viewModel.resumeUndo?.discardedCount,
            showMoveList: showMoveList,
            hintsWanted: viewModel.hintsWanted,
            hintsEnabled: viewModel.settings.hintsEnabled && !viewModel.isBlindfold,
            showsHint: !viewModel.isBlindfold,
            isFinished: viewModel.outcome != nil,
            isEngineThinking: viewModel.isEngineThinking,
            onPrevious: { viewModel.reviewPrevious() },
            onNext: { viewModel.reviewNext() },
            // Reprise SANS confirmation : l'action est immédiate et
            // l'annulation prend la place du bouton — voir
            // ``PlayViewModel/ResumeUndo``.
            onResumeHere: { viewModel.resumeFromReview() },
            onUndoResume: { viewModel.cancelResumeFromReview() },
            onToggleHint: { viewModel.toggleHint() },
            onShowMoveList: { showPanelSheet = true },
            onOfferDraw: { showDrawConfirmation = true },
            onResign: { showResignConfirmation = true },
            onAnalyzeHere: { onAnalyzePosition(viewModel.displayedFEN) },
            resumeBlockedByClock: viewModel.settings.timeControl.hasClock
        )
    }

    /// La partie a continué sur un autre appareil : voir ``RemoteAdvanceBanner``.
    @ViewBuilder
    private var remoteAdvanceBanner: some View {
        if let remoteAdvance, let remoteGameTakeOver {
            RemoteAdvanceBanner(advance: remoteAdvance, onCatchUp: {
                self.remoteAdvance = nil
                remoteGameTakeOver.play()
            }, onDismiss: {
                withAnimation { self.remoteAdvance = nil }
            })
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    private func checkRemoteAdvance() {
        guard viewModel.outcome == nil,
              let remote = SyncedAutosave.play.remoteGameFromElsewhere(),
              remote.record.gameID == viewModel.gameID,
              remote.record.moveLANs != viewModel.moveLog.map(\.lan) else { return }
        withAnimation {
            remoteAdvance = RemoteAdvance(origin: remote.origin.map { DeviceModelName.display($0) },
                                          moveCount: remote.record.moveLANs.count)
        }
    }

    /// Sans ce signalement, un échec de démarrage de Stockfish donnait un
    /// écran d'apparence normale où le moteur ne jouait jamais : partie
    /// figée sans le moindre message — voir
    /// ``PlayViewModel/isEngineUnavailable``.
    @ViewBuilder
    private var engineUnavailableBanner: some View {
        if viewModel.isEngineUnavailable {
            EngineUnavailableBanner(
                message: "L'ordinateur n'a pas démarré : il ne jouera pas.",
                isRetrying: viewModel.isRetryingEngine
            ) {
                viewModel.retryEngine()
            }
            .padding(.horizontal, 12)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var promotionOverlay: some View {
        if let pending = viewModel.pendingPromotion {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                // Taper en dehors du sélecteur annule la promotion (le coup
                // n'est pas joué, la pièce revient) — standard des apps d'échecs.
                .onTapGesture { viewModel.cancelPromotion() }
                .overlay {
                    PromotionPickerView(color: pending.move.piece.color) { kind in
                        viewModel.completePromotion(to: kind)
                    }
                }
        }
    }

    /// À la fin de partie, seuls les confettis passent en superposition (si
    /// victoire) : le bilan et les actions s'affichent SOUS le plateau
    /// (``gameOverPanel``), qui reste visible et rejouable via la barre de
    /// transport — même principe que Puzzles/Répertoires.
    @ViewBuilder
    private var gameOverOverlay: some View {
        if let outcome = viewModel.outcome, outcome.winner == viewModel.userColor {
            CelebrationView()
        }
    }

    /// Bilan compact affiché sous le plateau en fin de partie : résultat +
    /// raison, sortie de répertoire éventuelle, et les actions (Accueil,
    /// Analyser). Le bouton « Revanche » a été retiré le 06/09/2026 : il ne
    /// relançait pas la partie, et l'écran Nouvelle partie est à un tap.
    @ViewBuilder
    private var gameOverPanel: some View {
        if let outcome = viewModel.outcome {
            let didWin = outcome.winner == viewModel.userColor
            let isDraw = outcome.winner == nil
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: didWin ? "trophy.fill" : (isDraw ? "hand.raised.fill" : "flag.checkered"))
                        .font(.title2)
                        .foregroundStyle(didWin ? Theme.warning : Theme.textSecondary)
                        .glow(Theme.warning, radius: 8, isActive: didWin)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(outcome.summary(userColor: viewModel.userColor))
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                        if viewModel.isBlindfold {
                            Text(viewModel.blindSummaryLine)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.teal)
                                .accessibilityIdentifier("blindSummary")
                        }
                        if let line = viewModel.opponentSummaryLine {
                            Text(line)
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }

                if viewModel.sanMoveList.count >= 3 {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Matériel au fil de la partie")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.textTertiary)
                        EvalCurveView(points: viewModel.materialCurvePoints, currentPly: nil, onSelect: { _ in }, height: 48)
                            .allowsHitTesting(false)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Matériel au fil de la partie"))
                    .accessibilityIdentifier("gameOverMaterialCurve")
                }

                HStack(spacing: 10) {
                    panelButton("Accueil", icon: "house.fill") { onExit() }
                    // Le PGN D'EXPORT et non `game.pgn` brut : ChessKit n'émet
                    // pas les tags [SetUp]/[FEN] pour une position de départ
                    // personnalisée, et l'analyse rechargerait alors les coups
                    // DEPUIS la position standard — analyse vide au lieu de la
                    // partie (tout le flux « Jouer à partir d'ici » était
                    // concerné). Il porte aussi les joueurs et le résultat, que
                    // l'en-tête d'analyse affiche.
                    panelButton("Analyser", icon: "chart.xyaxis.line") { onAnalyze(viewModel.exportedPGN) }
                }
                // Une phrase permanente plutôt qu'une infobulle : c'est le moment où l'on a une partie à
                // analyser, et on ne sait pas qu'« Analyser » fabrique aussi des puzzles de ses erreurs.
                Label("Analyser = revoir vos coups, essayer d'autres lignes et créer des puzzles avec vos erreurs.", systemImage: "puzzlepiece.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.violet)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.violet.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.violet.opacity(0.3), lineWidth: 1))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("analyzeHintPuzzles")
            }
            .cardStyle()
            .overlay(Theme.cardShape.strokeBorder(Theme.strokeStrong, lineWidth: 1))
            .transition(.move(edge: .bottom).combined(with: .opacity))

        }
    }

    private func panelButton(_ title: LocalizedStringKey, icon: String, filled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                Text(title).font(.caption2.weight(.semibold))
            }
            .foregroundStyle(filled ? Theme.background : Theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background {
                if filled {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.accentGradient)
                } else {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(filled ? Color.clear : Theme.stroke, lineWidth: 1))
            .glow(Theme.accent, radius: 8, isActive: filled)
        }
        .buttonStyle(.pressable)
    }

    /// Marqueur invisible exposant le nombre de coups joués pour les
    /// tests UI, indépendamment du layout iPhone/iPad. Extrait en
    /// propriété calculée séparée : inline dans `body`, cette expression
    /// faisait dépasser le budget du vérificateur de types au compilateur
    /// ("unable to type-check ... in reasonable time").
    private var moveCountMarker: some View {
        let count = viewModel.sanMoveList.count
        return Color.clear
            .accessibilityIdentifier("moveCount")
            .accessibilityValue("\(count)")
    }
}

// MARK: - Sous-vues auxiliaires

/// Ligne d'un joueur : pastille de couleur + nom + pièces capturées, et à
/// droite la pendule (si cadence). Surlignée quand c'est son trait. Toujours
/// affichée (même sans pendule) — donne aussi l'identité des joueurs et le
/// différentiel de matériel.
private struct PlayerRowView: View {
    let name: String
    let color: Piece.Color
    let isActive: Bool
    let captured: [Piece.Kind]
    let advantage: Int
    let remaining: TimeInterval?
    /// Vrai pour la ligne du moteur pendant qu'il calcule : affiche un petit
    /// indicateur à la place du badge « réfléchit » séparé (qui prenait de la
    /// hauteur au-dessus du plateau et le faisait rétrécir).
    var isThinking: Bool = false
    /// À droite, avant la pendule : la pastille du micro sur MA ligne (coups à la voix, 20/11/2026).
    var accessory: AnyView?

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color == .white ? Color.white : Color.black)
                .overlay(Circle().strokeBorder(Theme.stroke, lineWidth: 1))
                .frame(width: 9, height: 9)
            Text(name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
            if isThinking {
                ProgressView()
                    .tint(Theme.warning)
                    .scaleEffect(0.6)
                    .frame(width: 14, height: 14)
                    .transition(.opacity)
            }
            CapturedTrayView(kinds: captured, glyphColor: color.opposite, advantage: advantage)
            Spacer(minLength: 0)
            if let accessory { accessory }
            if let remaining {
                Text(formatted(remaining))
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .foregroundStyle(isActive ? Theme.textPrimary : Theme.textTertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(isActive ? Theme.surfaceElevated : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isActive ? Theme.accent.opacity(0.40) : Color.clear, lineWidth: 1)
        )
        .glow(Theme.accent, radius: 6, isActive: isActive)
        .animation(Theme.spring, value: isActive)
        .animation(Theme.gentle, value: isThinking)
    }

    private func formatted(_ remaining: TimeInterval) -> String {
        let clamped = max(0, remaining)
        // Dixièmes sous 10 s (zeitnot / bullet), MM:SS au-delà.
        if clamped < 10 {
            return String(format: "%.1f", clamped)
        }
        let totalSeconds = Int(clamped.rounded())
        return String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}

private struct MoveListView: View {
    let moves: [String]
    /// Demi-coup actuellement consulté (pour surligner le coup courant) ;
    /// chaque coup est tapable pour y naviguer en lecture seule.
    var currentPly: Int = -1
    var onSelectMove: (Int) -> Void = { _ in }

    private var pairs: [(number: Int, white: String?, whiteIndex: Int, black: String?, blackIndex: Int)] {
        stride(from: 0, to: moves.count, by: 2).map { i in
            (number: i / 2 + 1, white: moves[i], whiteIndex: i, black: i + 1 < moves.count ? moves[i + 1] : nil, blackIndex: i + 1)
        }
    }

    var body: some View { content.gameTimeline() }

    @ViewBuilder private var content: some View {
        if moves.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "list.bullet.rectangle")
                    .font(.title2)
                    .foregroundStyle(Theme.textTertiary)
                Text("Aucun coup joué")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(pairs, id: \.number) { pair in
                    HStack(spacing: 8) {
                        Text("\(pair.number)")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Theme.textTertiary)
                            .frame(width: 26, alignment: .trailing)
                        moveCell(pair.white, index: pair.whiteIndex)
                        moveCell(pair.black, index: pair.blackIndex)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(pair.number.isMultiple(of: 2) ? Theme.surface.opacity(0.35) : Color.clear)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.stroke, lineWidth: 1))
            .padding(.horizontal, 2)
        }
    }

    /// Chaque coup est tapable pour naviguer (consultation) ; le coup
    /// correspondant au demi-coup consulté est surligné d'une pastille accent.
    @ViewBuilder
    private func moveCell(_ san: String?, index: Int) -> some View {
        if let san {
            let isCurrent = index + 1 == currentPly
            Button {
                onSelectMove(index)
            } label: {
                // Traduction ICI, au dernier moment : `moves` reste la liste
                // de SAN anglais, celle qui sert au PGN et aux comparaisons.
                Text(SANFormatter.display(san))
                    .font(.callout.weight(isCurrent ? .bold : .medium))
                    .foregroundStyle(isCurrent ? Theme.background : Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        isCurrent ? Theme.accentGradient : LinearGradient(colors: [.clear, .clear], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
        } else {
            Color.clear.frame(maxWidth: .infinity)
        }
    }
}

/// Alertes et dialogues de la partie, extraits du corps de ``PlayView``
/// pour éviter que la chaîne de modificateurs ne dépasse le budget du
/// vérificateur de types (piège récurrent sur ce fichier — voir PROGRESS).
private struct GameDialogs: ViewModifier {
    @Bindable var viewModel: PlayViewModel
    @Binding var showResignConfirmation: Bool
    @Binding var showDrawConfirmation: Bool

    private var blunderBinding: Binding<Bool> {
        Binding(
            get: { viewModel.pendingBlunderWarning != nil },
            set: { if !$0 { viewModel.dismissBlunderWarning() } }
        )
    }

    func body(content: Content) -> some View {
        content
            .alert(
                "Coup risqué",
                isPresented: blunderBinding,
                presenting: viewModel.pendingBlunderWarning
            ) { _ in
                Button("Ignorer", role: .cancel) { viewModel.dismissBlunderWarning() }
                Button("Reprendre le coup", role: .destructive) { viewModel.takebackAfterBlunderWarning() }
            } message: { pending in
                Text(pending.message)
            }
            .alert("Le moteur propose nulle", isPresented: $viewModel.pendingDrawOffer) {
                Button("Refuser", role: .cancel) { viewModel.declineDrawOffer() }
                Button("Accepter") { viewModel.acceptDrawOffer() }
            }
            .alert("Nulle refusée", isPresented: $viewModel.drawOfferDeclinedByEngine) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Le moteur préfère continuer la partie.")
            }
            .confirmationDialog(
                "Abandonner la partie ?",
                isPresented: $showResignConfirmation,
                titleVisibility: .visible
            ) {
                Button("Abandonner", role: .destructive) { viewModel.userResigns() }
                Button("Annuler", role: .cancel) {}
            }
            .confirmationDialog(
                "Proposer nulle au moteur ?",
                isPresented: $showDrawConfirmation,
                titleVisibility: .visible
            ) {
                Button("Proposer nulle") { viewModel.offerDrawToEngine() }
                Button("Annuler", role: .cancel) {}
            }
    }
}
