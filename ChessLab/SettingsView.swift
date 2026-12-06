import SwiftData
import SwiftUI

/// Écran de réglages transversaux : thème de plateau **global et
/// persistant** (auparavant redéfini localement dans chaque écran de jeu),
/// sons et haptiques. Voir instructions.md §G8.
struct SettingsView: View {
    /// Ouvre l'aide (description des modules).
    var onOpenHelp: () -> Void = {}
    /// Ouvre les licences des composants tiers.
    var onOpenLicenses: () -> Void = {}
    /// Ouvre l'écran « Sources » des ouvertures.
    var onOpenSources: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Bindable private var settings = AppSettings.shared
    /// Lie le toggle à la MÊME clé UserDefaults que ``CloudSyncSettingsStore``
    /// (`cloudKitSyncEnabled`), que ``ChessLabApp`` relit au lancement pour
    /// construire le `ModelContainer` en `.automatic` (iCloud) ou `.none`.
    @AppStorage("cloudKitSyncEnabled") private var cloudSyncEnabled = false
    /// Les VRAIS échanges avec iCloud (voir ``CloudSyncMonitor``).
    private let monitor = CloudSyncMonitor.shared
    /// « Vos appareils » (voir ``CloudDeviceRegistry``), relu à l'apparition et à chaque changement.
    @State private var syncDevices: [CloudDeviceRecord] = []
    #if DEBUG
    /// La mesure « coups à la voix » (19/11/2026), versions de développement seulement.
    @State private var showVoiceLab = false
    #endif

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                languageSection
                playerNameSection
                boardThemeSection
                pieceSetSection
                notationSection
                puzzleSection
                feedbackSection
                syncSection
                helpSection
                licensesSection
                #if DEBUG
                voiceLabSection
                #endif
                versionFooter
            }
            .padding(20)
            .frame(maxWidth: Theme.readableWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .appBackground()
        .navigationTitle("Réglages")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// Langue de l'interface. « Système » suit la langue de l'appareil
    /// (français si l'OS est en français, y compris suisse ou canadien ;
    /// anglais sinon).
    private var languageSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Langue", icon: "globe", tint: Theme.info)
            // Des pastilles qui se replient, plutôt que six rangées : le choix tient en deux lignes
            // (2.3 : cinq langues + « système »).
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(AppLanguage.allCases) { language in
                    ChipButton(
                        label: language.settingsLabel,
                        systemImage: language == .system ? "globe" : nil,
                        isSelected: settings.appLanguage == language
                    ) {
                        settings.appLanguage = language
                    }
                    .accessibilityIdentifier("language_\(language.rawValue)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
    }

    /// Le nom sous lequel on joue. Vide = « Vous », le défaut.
    ///
    /// Un testeur anglophone a cherché en vain comment s'y substituer un nom
    /// (27/09/2026) : on ne joue pas contre son ordinateur sous son état civil,
    /// mais un PGN partagé au club signé « You » ne vaut pas grand-chose.
    private var playerNameSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Votre nom", icon: "person.fill", tint: Theme.accent)
            VStack(alignment: .leading, spacing: 8) {
                TextField(
                    "Vous", text: $settings.playerName,
                    prompt: Text("Vous").foregroundStyle(Theme.textTertiary)
                )
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .foregroundStyle(Theme.textPrimary)
                .padding(10)
                .background(Theme.surfaceElevated, in: Theme.controlShape)
                .overlay(Theme.controlShape.strokeBorder(Theme.stroke, lineWidth: 1))
                .accessibilityIdentifier("playerNameField")
                Text("Il s'affiche sur votre plaque de joueur, dans la bibliothèque et dans les balises PGN des parties exportées. Laissez vide pour « Vous ».")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
    }

    /// Chaque thème est prévisualisé avec les pièces RÉELLES du jeu courant, sur
    /// ses propres couleurs de cases : on voit le couple plateau + pièces, pas
    /// juste une pastille de couleur.
    private var boardThemeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Thème du plateau", icon: "checkerboard.rectangle", tint: Theme.gold)
            // Des VIGNETTES côte à côte (2.3) au lieu d'une liste : quatre lignes pleine largeur repoussaient
            // la notation et la synchronisation loin sous le pli. La grille adaptative donne 2 colonnes sur
            // iPhone, toutes les vignettes sur une rangée sur iPad, Mac et l'écran intérieur du Duo.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 10)], spacing: 10) {
                ForEach(BoardTheme.all, id: \.id) { theme in
                    Button { settings.boardThemeID = theme.id } label: {
                        selectableTile(
                            preview: piecePreview(theme: theme, setPrefix: settings.pieceSet.assetPrefix,
                                                  samples: ["wK", "bQ", "wN", "bK"]),
                            label: theme.label,
                            isSelected: settings.boardThemeID == theme.id
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("boardTheme_\(theme.id)")
                }
            }
            .cardStyle()
        }
    }

    /// Chaque jeu de pièces est prévisualisé avec ses pièces réelles, posées
    /// sur le thème de plateau COURANT — trois styles curés (classique,
    /// moderne, contrasté), tous sous licence libre (voir Licences).
    private var pieceSetSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Jeu de pièces", icon: "crown.fill", tint: Theme.rose)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 10)], spacing: 10) {
                ForEach(PieceSet.all, id: \.id) { set in
                    Button { settings.pieceSetID = set.id } label: {
                        selectableTile(
                            preview: piecePreview(theme: settings.boardTheme, setPrefix: set.assetPrefix,
                                                  samples: ["wK", "bQ", "wN"]),
                            label: set.label,
                            isSelected: settings.pieceSetID == set.id
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("pieceSet_\(set.id)")
                }
            }
            .cardStyle()
        }
    }

    /// Vignette commune aux deux sélecteurs : aperçu, libellé dessous, contour et coche quand elle est choisie.
    private func selectableTile(preview: some View, label: String, isSelected: Bool) -> some View {
        VStack(spacing: 6) {
            preview
            HStack(spacing: 4) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.accent)
                }
                Text(LocalizedStringKey(label))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(isSelected ? Theme.accent.opacity(0.12) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(isSelected ? Theme.accent.opacity(0.6) : Theme.stroke, lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Bandeau d'aperçu : quelques pièces réelles (`<prefix>_wK`…) posées sur
    /// des cases alternées aux couleurs du thème. Charge directement les assets
    /// (pas de `Piece` à construire) et sert plateau ET jeu de pièces.
    private func piecePreview(theme: BoardTheme, setPrefix: String, samples: [String]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(samples.enumerated()), id: \.offset) { i, name in
                ZStack {
                    Rectangle().fill(i.isMultiple(of: 2) ? theme.lightSquare : theme.darkSquare)
                    Image("\(setPrefix)_\(name)")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(3)
                        .shadow(color: .black.opacity(0.3), radius: 1, x: 0, y: 0.5)
                }
                .frame(width: 30, height: 30)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.stroke, lineWidth: 1))
    }

    private var feedbackSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Sons et vibrations", icon: "speaker.wave.2.fill", tint: Theme.violet)
            VStack(spacing: 4) {
                Toggle("Sons du plateau", isOn: $settings.soundsEnabled)
                Divider().overlay(Theme.stroke)
                Toggle("Retour haptique", isOn: $settings.hapticsEnabled)
            }
            .tint(Theme.accent)
            .foregroundStyle(Theme.textPrimary)
            .cardStyle()
        }
    }

    /// Synchronisation iCloud (optionnelle, désactivée par défaut).
    ///
    /// Refonte du 16/11/2026 (un utilisateur, deux appareils, chacun dans son état sans que rien ne le
    /// montre) : UN état en clair (``CloudSyncState``), les gestes quand il y a quelque chose à faire, et
    /// « Vos appareils » pour vérifier d'un coup d'œil que l'autre est relié.
    ///
    /// L'interrupteur (`cloudKitSyncEnabled`) commande À CHAUD les réglages et la partie en cours
    /// (``KeyValueSyncSwitch``) ; le conteneur SwiftData, lui, est choisi au lancement — d'où la « dernière
    /// étape » de relancement, une seule fois. Utilise l'iCloud PRIVÉ de l'utilisateur (aucun serveur
    /// ChessLab, aucun compte à créer) ; l'app reste entièrement fonctionnelle hors ligne.
    private var syncSection: some View {
        let observed = monitor.state(enabled: cloudSyncEnabled)
        let canSyncNow = showsManualSync(observed)
        // Pendant un appui sur « Synchroniser maintenant », c'est la ligne d'état qui le dit — UNE fois. Le
        // bouton répétait « Synchronisation en cours… » sous la liste des appareils, au-dessous du même texte
        // en haut (retour de l'utilisateur, 17/11/2026).
        let state = monitor.isManualSyncRunning && canSyncNow ? CloudSyncState.syncing : observed
        let registry = CloudDeviceRegistry.live
        return VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Synchronisation", icon: "icloud.fill", tint: Theme.info)
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Synchroniser via iCloud", isOn: $cloudSyncEnabled)
                    .tint(Theme.accent)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityIdentifier("syncToggle")
                Text("Vos parties, votre progression d'entraînement et la partie en cours suivent tous vos appareils via votre iCloud privé. Désactivée par défaut ; l'app fonctionne entièrement sans iCloud.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider().overlay(Theme.stroke)
                // L'état et son geste sur la même ligne, le résultat et les détails juste dessous : tout ce qui
                // parle de la synchronisation est au même endroit, la liste des appareils ferme la carte.
                HStack(alignment: .center, spacing: 8) {
                    CloudSyncStatusRow(state: state)
                    if canSyncNow, !monitor.isManualSyncRunning { manualSyncButton }
                }
                if canSyncNow {
                    manualSyncResult
                    syncDetails
                }

                if state == .startsAfterRestart { CloudRestartSteps() }

                if !cloudSyncEnabled, let other = syncDevices.first(where: { $0.id != registry.identity.id }) {
                    // Synchro éteinte ici, allumée ailleurs : le dire, c'est la moitié de l'explication.
                    Text("Votre \(other.displayName) synchronise déjà ChessLab. Activez l'interrupteur pour le rejoindre.")
                        .font(.caption)
                        .foregroundStyle(Theme.info)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if cloudSyncEnabled, !syncDevices.isEmpty {
                    Divider().overlay(Theme.stroke)
                    CloudDevicesList(devices: syncDevices, ownID: registry.identity.id, appVersion: registry.appVersion) { name in
                        CloudDeviceName.custom = name
                        // Tout de suite dans la fiche : les autres appareils le verront au prochain échange.
                        CloudDeviceRegistry.live.checkIn(force: true)
                        refreshSyncDevices()
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
        // Les réglages et les parties en cours suivent l'interrupteur tout de suite ; la base SwiftData,
        // elle, est remplacée sans quitter l'app (écran de passage, puis retour ici — voir StoreHost). Si
        // quelque chose la retient, elle reste telle quelle et la carte dit « fermez et rouvrez ».
        .onChange(of: cloudSyncEnabled) { _, _ in
            monitor.clearManualResult()
            KeyValueSyncSwitch.apply()
            refreshSyncDevices()
            // Tâche NON structurée : elle survit à cet écran, que l'échange démonte.
            Task { await StoreHost.shared.followSyncSwitch() }
        }
        .onReceive(NotificationCenter.default.publisher(for: CloudDevices.didChange)) { _ in refreshSyncDevices() }
        .task {
            refreshSyncDevices()
            await monitor.refreshAccount()
        }
    }

    private func refreshSyncDevices() {
        syncDevices = CloudDeviceRegistry.live.devices()
    }

    /// Le bouton n'a de sens que quand CloudKit tourne et qu'un compte est là.
    private func showsManualSync(_ state: CloudSyncState) -> Bool {
        switch state {
        case .syncing, .upToDate, .paused: true
        default: false
        }
    }

    /// Pour l'assistance : les deux sens, séparément. Replié par défaut — l'état du dessus suffit.
    private var syncDetails: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 2) {
                if monitor.lastSendAt == nil, monitor.lastReceiveAt == nil {
                    Text("Aucun échange avec iCloud pour l'instant")
                } else {
                    if let sent = monitor.lastSendAt {
                        Text("Dernier envoi vers iCloud : \(Text(sent, format: .relative(presentation: .named)))")
                    }
                    if let received = monitor.lastReceiveAt {
                        Text("Dernière réception depuis iCloud : \(Text(received, format: .relative(presentation: .named)))")
                    }
                }
            }
            .font(.caption2)
            .foregroundStyle(Theme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        } label: {
            Text("Détails").font(.caption).foregroundStyle(Theme.textSecondary)
        }
        .tint(Theme.textSecondary)
    }

    /// Le geste, en icône au bout de la ligne d'état (le mot « Synchroniser » est déjà dans l'interrupteur
    /// au-dessus). Masqué pendant l'appui : la ligne d'état montre alors la roue.
    private var manualSyncButton: some View {
        Button {
            Task {
                await monitor.syncNow(context: modelContext)
                refreshSyncDevices()
                Haptics.move()
            }
        } label: {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(Text("Synchroniser maintenant"))
        .help(Text("Synchroniser maintenant"))
        .accessibilityIdentifier("syncNowButton")
    }

    /// Ce que le bouton a VU — sans promettre ce qu'iOS décide.
    @ViewBuilder private var manualSyncResult: some View {
        switch monitor.manualResult {
        case .exchanged:
            Text("Échange réussi avec iCloud.").font(.caption2).foregroundStyle(Theme.accent)
        case .nothingSeen:
            Text("Rien de nouveau : tout est à jour, ou iCloud choisira lui-même le moment.")
                .font(.caption2).foregroundStyle(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        case .restartNeeded:
            Text("Réglages et partie en cours à jour. Le reste attend que vous fermiez et rouvriez ChessLab.")
                .font(.caption2).foregroundStyle(Theme.warning)
                .fixedSize(horizontal: false, vertical: true)
        case let .failed(message):
            Text(verbatim: message).font(.caption2).foregroundStyle(Theme.warning)
                .fixedSize(horizontal: false, vertical: true)
        case nil:
            EmptyView()
        }
    }

    /// Le numéro de version, là où on le cherche (retour d'un utilisateur,
    /// 28/10/2026 : il n'apparaissait que dans le titre des nouveautés de l'Aide).
    /// Lu dans le BUNDLE, comme ``HelpView`` : un numéro écrit en dur périme.
    private var versionFooter: some View {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return Text("Version \(version) (\(build))")
            .font(.footnote.monospacedDigit())
            .foregroundStyle(Theme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
            .textSelection(.enabled)
            .accessibilityIdentifier("settingsVersion")
    }

    /// Notation des pièces (Lot 3.A). Française par défaut, comme l'exige le
    /// prompt ; l'app affichait jusqu'ici les lettres anglaises partout.
    private var notationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Notation des coups", icon: "textformat", tint: Theme.teal)
            VStack(alignment: .leading, spacing: 8) {
                // Quatre notations (2.3) : « Französisch » ne tient plus sur
                // une ligne à quatre de front — la rangée se replie.
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    // « Automatique » d'abord, et par défaut : la notation suit la langue de l'app.
                    ChipButton(
                        label: LocalizedStringKey("Automatique"), systemImage: nil,
                        isSelected: settings.pieceNotationChoice == nil
                    ) {
                        settings.pieceNotationChoice = nil
                    }
                    .accessibilityIdentifier("notation_auto")
                    ForEach(PieceNotation.allCases) { notation in
                        ChipButton(
                            label: LocalizedStringKey(notation.label), systemImage: nil,
                            isSelected: settings.pieceNotationChoice == notation
                        ) {
                            settings.pieceNotationChoice = notation
                        }
                        .accessibilityIdentifier("notation_\(notation.rawValue)")
                    }
                }
                Text(settings.pieceNotation.example)
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                // Le PGN reste en lettres anglaises, et il faut le dire : un
                // export qui ne suit pas l'affichage a l'air d'un bug tant
                // qu'on n'a pas expliqué que c'est le standard.
                Text("Le PGN exporté reste en notation anglaise — c'est le standard, lisible par tous les autres logiciels.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
    }

    /// Essais par puzzle. Un seul par défaut : trois essais poussaient à
    /// « tenter un coup pour voir », alors qu'un puzzle s'entraîne en calculant
    /// la variante jusqu'au bout avant de poser la pièce.
    private var puzzleSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Puzzles", icon: "puzzlepiece.fill", tint: Theme.violet)
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(AppSettings.puzzleAttemptChoices, id: \.self) { count in
                        ChipButton(
                            label: count == 1 ? "1 essai" : "3 essais", systemImage: nil,
                            isSelected: settings.puzzleAttempts == count
                        ) {
                            settings.puzzleAttempts = count
                        }
                        .accessibilityIdentifier("puzzle_attempts_\(count)")
                    }
                }
                Text("Avec un seul essai, on calcule la variante jusqu'au bout avant de jouer — c'est tout l'intérêt de l'exercice. Trois essais laissent chercher en tâtonnant.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                Divider().overlay(Theme.stroke)
                Toggle("Afficher le thème du puzzle", isOn: $settings.showPuzzleTheme)
                    .tint(Theme.accent)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityIdentifier("puzzle_show_theme")
                Text("Mat, fourchette, clouage… Masquez-le pour chercher l'idée sans indice.")
                    .font(.caption)
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
        }
    }

    /// Aide : description succincte de chaque module.
    private var helpSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Aide", icon: "questionmark.circle.fill", tint: Theme.accent)
            Button(action: onOpenHelp) {
                HStack(spacing: 12) {
                    IconBadge(systemImage: "questionmark.circle.fill", tint: Theme.accent, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Comment ça marche")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Theme.textPrimary)
                        Text("Ce que fait chaque mode.")
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                    Spacer()
                    Image(systemName: "chevron.forward")
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("openHelp")
            .cardStyle()
        }
    }

    /// Licences des composants tiers (Stockfish GPLv3, cburnett CC BY-SA…) et sources des données
    /// d'ouvertures. Ces dernières avaient leur propre section « Ouvertures », qui ne faisait que répéter ce
    /// que l'onglet montre (retour du 16/11/2026) : le crédit, lui, reste — ici, avec les licences.
    private var licensesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("À propos", icon: "info.circle.fill", tint: Theme.textSecondary)
            VStack(spacing: 0) {
                aboutRow(systemImage: "doc.text.magnifyingglass", title: "Licences",
                         subtitle: "Stockfish, ChessKit, pièces, puzzles.", action: onOpenLicenses)
                    .accessibilityIdentifier("openLicenses")
                if OpeningsGraphFeature.hasBundledCourses {
                    Divider().overlay(Theme.stroke).padding(.vertical, 8)
                    aboutRow(systemImage: "text.book.closed", title: "Sources des données",
                             subtitle: "D'où viennent les ouvertures.", action: onOpenSources)
                        .accessibilityIdentifier("openSources")
                }
            }
            .cardStyle()
        }
    }

    #if DEBUG
    private var voiceLabSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Développement", icon: "hammer.fill", tint: Theme.warning)
            aboutRow(systemImage: "mic", title: "Mesure de la dictée",
                     subtitle: "Coups dits à la voix, reconnus sur l'appareil.") { showVoiceLab = true }
                .cardStyle()
                .fullScreenCover(isPresented: $showVoiceLab) { VoiceDictationLabView() }
        }
    }
    #endif

    private func aboutRow(systemImage: String, title: LocalizedStringKey, subtitle: LocalizedStringKey,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                IconBadge(systemImage: systemImage, tint: Theme.textSecondary, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer()
                Image(systemName: "chevron.forward")
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// L'en-tête d'une section : une pastille teintée à son icône, puis son nom en petites capitales (03/12/2026) — le même
    /// langage que ``SettingsSection`` ; la colonne de pastilles aide à retrouver une section en défilant.
    private func sectionTitle(_ text: LocalizedStringKey, icon: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            IconBadge(systemImage: icon, tint: tint, size: 26)
            Text(text)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
                .textCase(.uppercase)
                .tracking(0.5)
        }
        .accessibilityAddTraits(.isHeader)
    }
}
