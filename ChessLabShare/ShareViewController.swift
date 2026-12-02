import UIKit
import UniformTypeIdentifiers

/// L'extension « Partager › ChessLab » : reçoit UNE image (Photos, Fichiers,
/// Safari…) et la dépose dans ``SharedImageInbox``, ou UNE partie (texte PGN, fichier .pgn : Lichess,
/// Chess.com…) qu'elle dépose dans ``SharedPGNInbox``. L'app ouvre ensuite le scanner, ou l'analyse, à son
/// prochain réveil.
///
/// Pendant iOS du filtre `ACTION_SEND` d'Android (`SharedImage`). Une extension
/// de partage ne peut pas lancer l'app qui la contient : l'écran dit donc
/// d'ouvrir ChessLab, là où Android y passe tout seul — limite de la
/// plateforme, consignée dans `android/PARITE.md`.
///
/// L'extension ne lit pas l'image : elle copie le fichier tel quel. Pas de
/// décodage ici — une extension vit sous une limite de mémoire serrée, et le
/// travail se fait dans l'app.
final class ShareViewController: UIViewController {
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.07, green: 0.09, blue: 0.10, alpha: 1)
        buildInterface()
        Task { await receive() }
    }

    // MARK: Réception

    /// Ce qui a été déposé : détermine le message affiché.
    private enum Deposit { case image, game, nothing }

    private func receive() async {
        if let provider = imageProvider() {
            let deposited = await withCheckedContinuation { continuation in
                // Le fichier fourni n'existe que le temps de ce rappel : on le copie ici.
                provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) { url, _ in
                    guard let url else { return continuation.resume(returning: false) }
                    continuation.resume(returning: (try? SharedImageInbox.deposit(contentsOf: url)) != nil)
                }
            }
            return finish(deposited ? .image : .nothing)
        }
        for provider in textProviders() {
            if let text = await text(from: provider), SharedPGNInbox.looksLikePGN(text), SharedPGNInbox.deposit(text) {
                return finish(.game)
            }
        }
        finish(.nothing)
    }

    private func attachments() -> [NSItemProvider] {
        let items = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        return items.flatMap { $0.attachments ?? [] }
    }

    private func imageProvider() -> NSItemProvider? {
        attachments().first { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }
    }

    /// Du texte, ou un fichier (« .pgn » n'a pas de type système : il arrive en données).
    private func textProviders() -> [NSItemProvider] {
        attachments().filter {
            $0.hasItemConformingToTypeIdentifier(UTType.plainText.identifier)
                || $0.hasItemConformingToTypeIdentifier(UTType.text.identifier)
                || $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
                || $0.hasItemConformingToTypeIdentifier(UTType.data.identifier)
        }
    }

    private func text(from provider: NSItemProvider) async -> String? {
        for type in [UTType.plainText, .text, .fileURL, .data] where provider.hasItemConformingToTypeIdentifier(type.identifier) {
            let loaded: String? = await withCheckedContinuation { continuation in
                provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
                    switch item {
                    case let text as String:
                        continuation.resume(returning: text)
                    case let url as URL where url.isFileURL:
                        let data = try? Data(contentsOf: url)
                        continuation.resume(returning: data.flatMap { String(data: $0, encoding: .utf8) })
                    case let data as Data:
                        continuation.resume(returning: String(data: data, encoding: .utf8))
                    default:
                        continuation.resume(returning: nil)
                    }
                }
            }
            if let loaded, !loaded.isEmpty { return loaded }
        }
        return nil
    }

    private func finish(_ deposit: Deposit) {
        let sent = deposit != .nothing
        DispatchQueue.main.async { [self] in
            iconView.image = UIImage(systemName: sent ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            iconView.tintColor = sent ? UIColor(red: 0.30, green: 0.80, blue: 0.62, alpha: 1) : .systemOrange
            switch deposit {
            case .image:
                titleLabel.text = String(localized: "Image envoyée à ChessLab")
                detailLabel.text = String(localized: "Ouvrez ChessLab : la position s'y lira.")
            case .game:
                titleLabel.text = String(localized: "Partie envoyée à ChessLab")
                detailLabel.text = String(localized: "Ouvrez ChessLab : la partie s'y analysera.")
            case .nothing:
                titleLabel.text = String(localized: "Impossible d'envoyer ce partage")
                detailLabel.text = String(localized: "Partagez une image, ou une partie au format PGN, puis réessayez.")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + (sent ? 1.6 : 2.4)) { [self] in
                extensionContext?.completeRequest(returningItems: nil)
            }
        }
    }

    // MARK: Interface

    private func buildInterface() {
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 54)
        iconView.image = UIImage(systemName: "square.and.arrow.down.fill")
        iconView.tintColor = UIColor(white: 1, alpha: 0.5)
        iconView.contentMode = .scaleAspectFit

        titleLabel.font = .preferredFont(forTextStyle: .title3)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textColor = .white
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        detailLabel.font = .preferredFont(forTextStyle: .subheadline)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textColor = UIColor(white: 1, alpha: 0.65)
        detailLabel.textAlignment = .center
        detailLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [iconView, titleLabel, detailLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: view.layoutMarginsGuide.trailingAnchor),
        ])
    }
}
