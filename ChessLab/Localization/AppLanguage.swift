import Foundation
import SwiftUI

/// Langue de l'interface.
///
/// L'app parle six langues : français, anglais, espagnol, allemand, italien, portugais — ce dernier en
/// DEUX variantes, brésilienne (`pt`, l'ancêtre : l'app y a été écrite) et européenne (`pt-PT`, ajoutée
/// le 04/12/2026 par conversion du texte brésilien, voir `tools/i18n/pt_pt_build.py`). Par
/// défaut elle suit la langue du système (la première langue préférée qui est
/// l'une des six — variantes régionales comprises : fr-CH, es-MX, de-AT, pt-BR… —,
/// anglais sinon), mais un réglage permet de forcer l'une d'elles.
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    /// Suit la langue du système (le défaut).
    case system
    case french
    case english
    case spanish
    case german
    case italian
    /// Portugais du Brésil (`pt`) : le portugais d'origine de l'app.
    case portuguese
    /// Portugais du Portugal (`pt-PT`).
    case portuguesePortugal
    /// Arabe standard moderne (`ar`) : la première langue qui s'écrit de DROITE À GAUCHE (ajoutée le 06/12/2026).
    case arabic

    var id: String { rawValue }

    /// Les langues dans lesquelles l'app est traduite (codes ISO 639-1). Une
    /// seule liste : le choix système, les repli et les tests s'y réfèrent.
    static let supportedCodes: [String] = ["fr", "en", "es", "de", "it", "pt", "pt-PT", "ar"]

    /// Les pays où le portugais s'écrit à l'européenne (Portugal, et les pays lusophones d'Afrique, d'Asie et Macao).
    static let europeanPortugueseRegions: Set<String> = ["PT", "AO", "MZ", "CV", "GW", "ST", "TL", "MO", "GQ"]

    /// Le code de LANGUE seul (`pt-PT` → `pt`) : ce qui décide de la notation des coups, de la voix, des noms d'ouvertures.
    static func baseCode(_ code: String) -> String { String(code.prefix(2)) }

    /// Libellé du réglage. `LocalizedStringKey` (et non `String(localized:)`)
    /// pour que le basculement instantané fonctionne : c'est SwiftUI qui
    /// résout la clé via le bundle détourné, là où `String(localized:)`
    /// suivrait la langue de l'OS. « Français »/« English » ne sont pas des
    /// clés du catalogue : ils restent tels quels — un nom de langue s'affiche
    /// dans sa propre langue, comme dans les Réglages d'iOS.
    var settingsLabel: LocalizedStringKey {
        switch self {
        case .system: "Automatique"
        case .french: "Français"
        case .english: "English"
        case .spanish: "Español"
        case .german: "Deutsch"
        case .italian: "Italiano"
        case .portuguese: "Português (Brasil)"
        case .portuguesePortugal: "Português (Portugal)"
        case .arabic: "العربية"
        }
    }

    /// Les langues qui s'écrivent de droite à gauche : l'interface entière se retourne (le plateau, lui, JAMAIS).
    static let rightToLeftCodes: Set<String> = ["ar"]

    /// Vrai si la langue (code ou variante régionale) s'écrit de droite à gauche.
    static func isRightToLeft(_ code: String) -> Bool { rightToLeftCodes.contains(baseCode(code)) }

    /// Code de langue effectif à appliquer, une fois « système » résolu.
    var resolvedCode: String {
        switch self {
        case .french: "fr"
        case .english: "en"
        case .spanish: "es"
        case .german: "de"
        case .italian: "it"
        case .portuguese: "pt"
        case .portuguesePortugal: "pt-PT"
        case .arabic: "ar"
        case .system: Self.systemPreferredCode()
        }
    }

    /// La première langue préférée du système que l'app parle (`fr`, `en`,
    /// `es`, `de`, `it`, `pt` ou `pt-PT`, variantes régionales comprises), anglais sinon.
    ///
    /// On regarde le CODE DE LANGUE (`languageCode`), pas la région : « fr-CA »
    /// (français canadien) doit donner du français, quand bien même le pays
    /// est le Canada. C'est exactement le piège que la consigne signale.
    static func systemPreferredCode() -> String {
        preferredCode(among: Locale.preferredLanguages)
    }

    /// Cœur testable de ``systemPreferredCode()`` : une liste d'identifiants
    /// de locale dans l'ordre de préférence → l'un des codes pris en charge.
    static func preferredCode(among identifiers: [String]) -> String {
        for identifier in identifiers {
            let locale = Locale(identifier: identifier)
            if let language = locale.language.languageCode?.identifier,
               supportedCodes.contains(language) {
                // Le portugais se coupe en deux : européen au Portugal et dans les pays lusophones d'Afrique, brésilien sinon.
                if language == "pt", let region = locale.region?.identifier, europeanPortugueseRegions.contains(region) {
                    return "pt-PT"
                }
                return language
            }
        }
        // Aucune des langues de l'app dans les préférences : anglais par
        // défaut (langue de repli de l'app).
        return "en"
    }
}
