import SwiftUI

/// Écran de configuration d'une partie "deux humains sur le même appareil".
struct TwoPlayerSetupView: View {
    let onStart: (TwoPlayerGameSettings) -> Void
    /// Reprendre la partie à deux laissée en cours — fournie par l'accueil.
    private let onResume: (TwoPlayerGameAutosave) -> Void
    /// Position de départ imposée — reprise depuis un autre mode (lecteur
    /// d'ouverture/finale, partie contre le moteur) via le sélecteur rapide.
    /// `nil` : partie neuve, position standard, comme avant.
    private let initialFEN: String?
    private let navigationTitleKey: LocalizedStringKey

    @State private var whiteName: String
    @State private var blackName: String
    @State private var rotationMode: TwoPlayerGameSettings.RotationMode
    @State private var timeLimit: TimeLimitSelection
    /// La partie en cours, relue à l'ouverture de l'écran : « Commencer » l'EFFACERAIT, l'écran le dit
    /// d'abord (il ne le faisait pas, même sur un seul appareil — relevé le 16/11/2026, comme sur Android).
    @State private var resumable: TwoPlayerGameAutosave?
    @State private var resumableOrigin: String?
    @State private var confirmReplace = false

    init(initialFEN: String? = nil,
         onResume: @escaping (TwoPlayerGameAutosave) -> Void = { _ in },
         onStart: @escaping (TwoPlayerGameSettings) -> Void) {
        self.onStart = onStart
        self.onResume = onResume
        self.initialFEN = initialFEN
        self.navigationTitleKey = initialFEN == nil ? "Deux joueurs" : "Continuer la partie"
        // Pas de réglages sauvegardés (tout premier lancement) : le défaut du
        // modèle est câblé en français ("Blancs"/"Noirs") — on le traduit
        // dans la langue active plutôt que de le montrer tel quel à un
        // utilisateur anglophone. Un nom déjà sauvegardé, lui, reste
        // intouché : c'est ce que la personne a réellement tapé (ou choisi
        // de garder) une fois.
        let stored = TwoPlayerSettingsStore.load()
        let saved = stored ?? .default

        _whiteName = State(initialValue: stored == nil
            ? PlayerName.white : PlayerName.display(saved.whiteName, fallback: PlayerName.white))
        _blackName = State(initialValue: stored == nil
            ? PlayerName.black : PlayerName.display(saved.blackName, fallback: PlayerName.black))
        _rotationMode = State(initialValue: saved.rotationMode)
        _timeLimit = State(initialValue: TimeLimitSelection(
            savedID: saved.timeControlID, customMinutes: saved.customMinutes,
            customIncrement: saved.customIncrementSeconds, memoryKey: "twoPlayer"))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Face à face (03/12/2026) : deux panneaux, un par camp, le nom en grand ; un médaillon sur la jointure inverse les couleurs.
                playersDuel

                SettingsSection(title: "Orientation du plateau", systemImage: "rectangle.portrait.rotate", tint: Theme.info) {
                    // Trois tuiles (icône + nom) au lieu de trois rangées : la phrase qui explique le choix est celle de la tuile
                    // allumée, elle change avec lui. Chaque option dit toujours ce qu'elle fait.
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            ForEach(Self.orientations, id: \.mode) { option in
                                orientationTile(option)
                            }
                        }
                        Text(Self.orientations.first { $0.mode == rotationMode }?.caption ?? "")
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .id(rotationMode)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }

                TimeLimitSection(selection: $timeLimit, tint: Theme.warning)
            }
            .padding(20)
            .padding(.bottom, 20)
        }
        .appBackground()
        .navigationTitle(navigationTitleKey)
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .primaryActionBar("Commencer", tint: Theme.info) { start() }
        .onAppear {
            resumable = AutosaveStore.loadTwoPlayer()
            resumableOrigin = resumable == nil ? nil
                : SyncedAutosave.twoPlayer.origin().map { DeviceModelName.display($0) }
        }
        .replaceGameAlert(isPresented: $confirmReplace, moveCount: resumable?.moveLANs.count ?? 0,
                          origin: resumableOrigin, onResume: {
            if let resumable { onResume(resumable) }
        }, onReplace: { launch() })
    }

    // MARK: Joueurs en face-à-face

    private var playersDuel: some View {
        HStack(alignment: .top, spacing: 12) {
            playerPanel(isWhite: true, label: "Blancs", name: $whiteName)
            playerPanel(isWhite: false, label: "Noirs", name: $blackName)
        }
        .overlay(alignment: .top) {
            Button {
                withAnimation(.snappy) { swap(&whiteName, &blackName) }
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.background)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.tintGradient(Theme.info)))
                    .overlay(Circle().strokeBorder(Theme.background, lineWidth: 3))
                    .glow(Theme.info, radius: 8)
                    .tapTargetInset(horizontal: 2, vertical: 2)
            }
            .buttonStyle(.pressable)
            .tapTargetOutset(horizontal: 2, vertical: 2)
            .sensoryFeedback(.selection, trigger: whiteName)
            .offset(y: 82)
            .accessibilityLabel(Text("Inverser les couleurs"))
            .accessibilityIdentifier("swapColors")
        }
    }

    private func playerPanel(isWhite: Bool, label: LocalizedStringKey, name: Binding<String>) -> some View {
        VStack(spacing: 10) {
            Circle()
                .fill(isWhite ? Color.white : Color.black)
                .frame(width: 44, height: 44)
                .overlay(Circle().strokeBorder(isWhite ? Color.black.opacity(0.15) : Color.white.opacity(0.6), lineWidth: 1.5))
                .shadow(color: (isWhite ? Color.white : Color.black).opacity(0.35), radius: 8, y: 3)
            Text(label)
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.textTertiary)
                .textCase(.uppercase)
            TextField(label, text: name, prompt: Text(label).foregroundStyle(Theme.textTertiary))
                .labelsHidden()
                .multilineTextAlignment(.center)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.stroke).frame(height: 1) }
        }
        .padding(.horizontal, 14).padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(
                    colors: isWhite ? [Color.white.opacity(0.18), Color.white.opacity(0.04)] : [Color.black.opacity(0.45), Color.black.opacity(0.12)],
                    startPoint: .top, endPoint: .bottom))
        }
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Color.white.opacity(isWhite ? 0.28 : 0.14), lineWidth: 1))
    }

    // MARK: Orientation en tuiles

    private struct OrientationOption {
        let mode: TwoPlayerGameSettings.RotationMode
        let title: LocalizedStringKey
        let caption: LocalizedStringKey
        let icon: String
    }

    private static let orientations: [OrientationOption] = [
        .init(mode: .faceToFace, title: "Face à face",
              caption: "Le plateau pivote vers le joueur au trait — on se passe l'appareil.", icon: "arrow.triangle.2.circlepath"),
        .init(mode: .fixed, title: "Côte à côte",
              caption: "Le plateau ne bouge pas — vous regardez du même côté.", icon: "person.2.fill"),
        .init(mode: .tabletop, title: "Autour d'une table",
              caption: "Appareil posé à plat : nom, pendule et boutons d'en face sont retournés.", icon: "table.furniture"),
    ]

    private func orientationTile(_ option: OrientationOption) -> some View {
        let isOn = rotationMode == option.mode
        return Button {
            withAnimation(.snappy) { rotationMode = option.mode }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: option.icon).font(.title3.weight(.bold))
                Text(option.title)
                    .font(.caption.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2).minimumScaleFactor(0.8)
            }
            .foregroundStyle(isOn ? Theme.background : Theme.textSecondary)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 84)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isOn ? AnyShapeStyle(Theme.tintGradient(Theme.violet)) : AnyShapeStyle(Theme.surfaceElevated))
            }
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(isOn ? Color.clear : Theme.stroke, lineWidth: 1))
            .glow(Theme.violet, radius: 9, isActive: isOn)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.pressable)
        .sensoryFeedback(.selection, trigger: isOn)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }

    private var effectiveTimeControl: TimeControl { timeLimit.effective }
    private var customMinutes: Int { timeLimit.customMinutes }
    private var customIncrement: Int { timeLimit.customIncrement }

    /// Garde-fou : une partie en cours serait effacée par la nouvelle.
    private func start() {
        if resumable != nil {
            confirmReplace = true
        } else {
            launch()
        }
    }

    private func launch() {
        let settings = TwoPlayerGameSettings(
            whiteName: whiteName.trimmingCharacters(in: .whitespaces).isEmpty ? LocalizationController.string("Blancs") : whiteName,
            blackName: blackName.trimmingCharacters(in: .whitespaces).isEmpty ? LocalizationController.string("Noirs") : blackName,
            rotationMode: rotationMode,
            timeControlID: effectiveTimeControl.id,
            customMinutes: customMinutes,
            customIncrementSeconds: customIncrement,
            startFEN: initialFEN
        )
        timeLimit.remember(memoryKey: "twoPlayer")
        TwoPlayerSettingsStore.save(settings)
        onStart(settings)
    }
}
