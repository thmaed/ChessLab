import ChessKit
import Foundation
import Testing
@testable import ChessLab

/// L'espagnol, l'allemand et l'italien (2.3), puis le portugais (04/12/2026, en deux variantes : brésilien `pt` et
/// européen `pt-PT`) : le choix de la langue, la notation des pièces, le repli des textes de cours, les noms d'ouvertures.
struct MoreLanguagesSupportTests {

    // MARK: La langue du système

    @Test("La première langue préférée que l'app parle l'emporte", arguments: [
        (["es-MX", "en-US"], "es"),
        (["de-CH", "fr-CH"], "de"),
        (["de-AT"], "de"),
        (["fr-CA", "es-ES"], "fr"),
        (["en-GB", "de-DE"], "en"),
        (["ja-JP", "de-DE", "en-US"], "de"),   // une langue inconnue est sautée
        (["it-CH", "de-CH"], "it"),
        (["pt-BR", "en-US"], "pt"),
        (["pt-PT"], "pt-PT"),
        (["pt"], "pt"),                        // portugais sans région : brésilien (la variante d'origine)
        (["pt-AO", "en-US"], "pt-PT"),         // les pays lusophones d'Afrique écrivent à l'européenne
        (["en-GB", "pt-PT", "pt-BR"], "en"),
        (["ru-RU", "pt-BR"], "pt"),            // le russe n'est pas parlé : on saute
        (["ja-JP", "ko-KR"], "en"),            // aucune connue : anglais
        ([], "en"),
    ] as [([String], String)])
    func systemLanguageIsTheFirstSupportedPreference(preferences: [String], expected: String) {
        #expect(AppLanguage.preferredCode(among: preferences) == expected)
    }

    @Test func everyLanguageHasACodeAndALabel() {
        let codes = AppLanguage.allCases.filter { $0 != .system }.map(\.resolvedCode)
        #expect(Set(codes) == Set(AppLanguage.supportedCodes))
        #expect(codes.count == 8)   // sept langues, le portugais en deux variantes, plus l'arabe
        #expect(AppLanguage.portuguesePortugal.resolvedCode == "pt-PT")
        #expect(AppLanguage.arabic.resolvedCode == "ar")
    }

    // MARK: L'arabe (06/12/2026) : droite à gauche, chiffres occidentaux, lettres latines

    @Test("Les variantes régionales de l'arabe donnent « ar »", arguments: [
        (["ar"], "ar"), (["ar-SA", "en-US"], "ar"), (["ar-EG"], "ar"), (["ar-MA", "fr-FR"], "ar"), (["fr-FR", "ar-SA"], "fr"),
    ] as [([String], String)])
    func arabicRegionsResolveToArabic(preferences: [String], expected: String) {
        #expect(AppLanguage.preferredCode(among: preferences) == expected)
    }

    @Test func onlyArabicIsRightToLeft() {
        #expect(AppLanguage.isRightToLeft("ar") && AppLanguage.isRightToLeft("ar-SA"))
        for code in ["fr", "en", "es", "de", "it", "pt", "pt-PT"] { #expect(!AppLanguage.isRightToLeft(code), "\(code)") }
    }

    @Test func arabicWritesMovesWithLatinLetters() {
        #expect(PieceNotation.defaultFor(languageCode: "ar") == .english)
        #expect(display("Nf3", .english) == "Nf3")
    }

    @Test func arabicUsesWesternDigitsAndTheGregorianCalendar() {
        let locale = Locale(identifier: "ar_u_nu_latn_ca_gregory")
        #expect(NumberFormatter.localizedString(from: 2026, number: .none) != "٢٠٢٦")
        #expect(locale.numberingSystem.identifier == "latn")
        #expect(locale.calendar.identifier == .gregorian)
    }


    // MARK: La notation des pièces

    private func display(_ san: String, _ notation: PieceNotation) -> String {
        SANFormatter.display(san, notation: notation)
    }

    @Test("Espagnol : R D T A C", arguments: [
        ("Kb1", "Rb1"), ("Qxd5+", "Dxd5+"), ("Ra1", "Ta1"), ("Bb5", "Ab5"), ("Nf3", "Cf3"),
        ("exd8=Q#", "exd8=D#"), ("a8=N", "a8=C"), ("O-O", "O-O"), ("e4", "e4"), ("bxc3", "bxc3"),
    ])
    func spanishLetters(english: String, spanish: String) {
        #expect(display(english, .spanish) == spanish)
    }

    @Test("Italien : R D T A C (comme l'espagnol)", arguments: [
        ("Kb1", "Rb1"), ("Qxd5+", "Dxd5+"), ("Ra1", "Ta1"), ("Bb5", "Ab5"), ("Nf3", "Cf3"),
        ("exd8=Q#", "exd8=D#"), ("a8=N", "a8=C"), ("O-O-O", "O-O-O"),
    ])
    func italianLetters(english: String, italian: String) {
        #expect(display(english, .italian) == italian)
    }

    @Test("Portugais : R D T B C (le fou reste B)", arguments: [
        ("Kb1", "Rb1"), ("Qxd5+", "Dxd5+"), ("Ra1", "Ta1"), ("Bb5", "Bb5"), ("Nf3", "Cf3"),
        ("exd8=Q#", "exd8=D#"), ("a8=N", "a8=C"), ("O-O-O", "O-O-O"), ("bxc3", "bxc3"),
    ])
    func portugueseLetters(english: String, portuguese: String) {
        #expect(display(english, .portuguese) == portuguese)
    }

    @Test("Allemand : K D T L S", arguments: [
        ("Kb1", "Kb1"), ("Qxd5+", "Dxd5+"), ("Ra1", "Ta1"), ("Bb5", "Lb5"), ("Nf3", "Sf3"),
        ("exd8=Q#", "exd8=D#"), ("a8=N", "a8=S"), ("O-O-O", "O-O-O"), ("bxc3", "bxc3"),
    ])
    func germanLetters(english: String, german: String) {
        #expect(display(english, .german) == german)
    }

    /// Une seule passe : un roi allemand reste un K, une tour devient un T, et
    /// rien n'est converti deux fois.
    @Test func aWholeMoveListIsConvertedInOnePass() {
        let line = ["Nf3", "Nc6", "Bb5", "a6", "Bxc6", "dxc6", "O-O", "Qd6", "Re1", "Kd8"]
        #expect(SANFormatter.display(line, notation: .german)
                == ["Sf3", "Sc6", "Lb5", "a6", "Lxc6", "dxc6", "O-O", "Dd6", "Te1", "Kd8"])
        #expect(SANFormatter.display(line, notation: .spanish)
                == ["Cf3", "Cc6", "Ab5", "a6", "Axc6", "dxc6", "O-O", "Dd6", "Te1", "Rd8"])
    }

    @Test func theDefaultNotationFollowsTheLanguage() {
        #expect(PieceNotation.defaultFor(languageCode: "es") == .spanish)
        #expect(PieceNotation.defaultFor(languageCode: "de") == .german)
        #expect(PieceNotation.defaultFor(languageCode: "it") == .italian)
        #expect(PieceNotation.defaultFor(languageCode: "pt") == .portuguese)
        #expect(PieceNotation.defaultFor(languageCode: "pt-PT") == .portuguese)   // même notation, R D T B C
        #expect(PieceNotation.defaultFor(languageCode: "fr") == .french)
        #expect(PieceNotation.defaultFor(languageCode: "en") == .english)
        #expect(PieceNotation.defaultFor(languageCode: "xx") == .french)   // repli
    }

    // MARK: Les textes de cours

    @Test func aCourseTextResolvesInEveryLanguage() {
        let text = LocalizedText(fr: "Bonjour", en: "Hello", es: "Hola", de: "Hallo", it: "Ciao", pt: "Olá")
        #expect(text.resolved("it") == "Ciao")
        #expect(text.resolved("pt") == "Olá")
        #expect(text.resolved("fr") == "Bonjour")
        #expect(text.resolved("en") == "Hello")
        #expect(text.resolved("es") == "Hola")
        #expect(text.resolved("de") == "Hallo")
    }

    /// Le portugais du Portugal ne vit que là où il DIFFÈRE du brésilien : `pt-PT` retombe sur `pt`, jamais sur l'anglais.
    @Test func europeanPortugueseFallsBackToBrazilian() {
        let both = LocalizedText(fr: "Bonjour", en: "Hello", pt: "Salve o arquivo", ptPT: "Guarde o ficheiro")
        #expect(both.resolved("pt-PT") == "Guarde o ficheiro")
        #expect(both.resolved("pt") == "Salve o arquivo")
        let same = LocalizedText(fr: "Bonjour", en: "Hello", pt: "Olá")
        #expect(same.resolved("pt-PT") == "Olá")
        #expect(LocalizedText(fr: "Bonjour", en: "Hello").resolved("pt-PT") == "Hello")
        // un texte écrit en pt-PT vaut aussi pour le brésilien tant que celui-ci est vide
        let typed = LocalizedText().setting("Olá", for: "pt-PT")
        #expect(typed.ptPT == "Olá" && typed.pt == "Olá")
        let kept = LocalizedText(pt: "Oi").setting("Olá", for: "pt-PT")
        #expect(kept.pt == "Oi" && kept.ptPT == "Olá")
        let decoded = try? JSONDecoder().decode(LocalizedText.self, from: Data(#"{"fr":"a","en":"b","pt":"c","pt-PT":"d"}"#.utf8))
        #expect(decoded?.ptPT == "d" && decoded?.pt == "c")
    }

    /// Un cours encore sans traduction espagnole s'affiche en anglais, pas en blanc.
    @Test func aMissingTranslationFallsBackToEnglishThenFrench() {
        let withoutSpanish = LocalizedText(fr: "Bonjour", en: "Hello")
        #expect(withoutSpanish.resolved("es") == "Hello")
        #expect(withoutSpanish.resolved("de") == "Hello")
        let frenchOnly = LocalizedText(fr: "Bonjour")
        #expect(frenchOnly.resolved("de") == "Bonjour")
        #expect(LocalizedText().resolved("es") == nil)
    }

    @Test func aPlainStringAppliesToEveryLanguage() throws {
        let decoded = try JSONDecoder().decode(LocalizedText.self, from: Data("\"1.e4\"".utf8))
        for code in AppLanguage.supportedCodes { #expect(decoded.resolved(code) == "1.e4") }
    }

    @Test func settingOneLanguageLeavesTheOthersIntact() {
        let text = LocalizedText(fr: "a", en: "b", es: "c", de: "d")
        let italian = text.setting("I", for: "it")
        #expect(italian.it == "I" && italian.de == "d")
        let edited = text.setting("D", for: "de")
        #expect(edited.de == "D" && edited.es == "c" && edited.en == "b" && edited.fr == "a")
        let cleared = text.setting(nil, for: "es")
        #expect(cleared.es == nil && cleared.de == "d")
    }

    // MARK: Les cours livrés

    /// Chaque texte localisé d'un cours livré existe dans les SIX langues, et
    /// les coups cités y sont les mêmes (la notation locale a été appliquée à la
    /// main, pas devinée : on vérifie que les cases citées sont identiques).
    @Test func everyBundledCourseTextExistsInSixLanguages() throws {
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("ChessLab/Resources/openings")
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        #expect(files.count >= 137)

        let square = try NSRegularExpression(pattern: "(?<![A-Za-z0-9])[a-h][1-8](?![A-Za-z0-9])")
        func squares(_ s: String) -> [String] {
            let range = NSRange(s.startIndex..., in: s)
            return square.matches(in: s, range: range)
                .map { String(s[Range($0.range, in: s)!]) }.sorted()
        }
        var checked = 0
        func walk(_ any: Any, in file: String) {
            if let dict = any as? [String: Any] {
                if let fr = dict["fr"] as? String, let en = dict["en"] as? String {
                    checked += 1
                    let es = dict["es"] as? String ?? ""
                    let de = dict["de"] as? String ?? ""
                    let it = dict["it"] as? String ?? ""
                    let pt = dict["pt"] as? String ?? ""
                    #expect(!es.isEmpty && !de.isEmpty && !it.isEmpty && !pt.isEmpty, "\(file) : \(en.prefix(50))")
                    _ = fr
                    #expect(squares(es) == squares(en), "\(file) es : \(en.prefix(50))")
                    #expect(squares(de) == squares(en), "\(file) de : \(en.prefix(50))")
                    #expect(squares(it) == squares(en), "\(file) it : \(en.prefix(50))")
                    #expect(squares(pt) == squares(en), "\(file) pt : \(en.prefix(50))")
                    if let ptPT = dict["pt-PT"] as? String {   // la variante européenne, quand elle diffère
                        #expect(!ptPT.isEmpty && ptPT != pt, "\(file) pt-PT : \(en.prefix(50))")
                        #expect(squares(ptPT) == squares(en), "\(file) pt-PT : \(en.prefix(50))")
                    }
                    return
                }
                for value in dict.values { walk(value, in: file) }
            } else if let array = any as? [Any] {
                for value in array { walk(value, in: file) }
            }
        }
        for file in files {
            let data = try Data(contentsOf: file)
            walk(try JSONSerialization.jsonObject(with: data), in: file.lastPathComponent)
        }
        #expect(checked > 2000)
    }

    // MARK: Le portugais du Portugal (catalogue)

    private func catalogStrings(_ relativePath: String) throws -> [String: [String: Any]] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(relativePath)
        let root = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        return (root?["strings"] as? [String: [String: Any]]) ?? [:]
    }

    private func values(_ localization: [String: Any]?) -> [String] {
        guard let localization else { return [] }
        if let unit = localization["stringUnit"] as? [String: Any], let value = unit["value"] as? String { return [value] }
        let plural = (localization["variations"] as? [String: Any])?["plural"] as? [String: [String: Any]] ?? [:]
        return plural.values.compactMap { ($0["stringUnit"] as? [String: Any])?["value"] as? String }
    }

    /// Chaque texte qui a un portugais a AUSSI un `pt-PT` : le catalogue compilé n'a donc pas de trou (un `pt-PT.lproj`
    /// incomplet renverrait la clé française), et ce qui est dit des emplacements (%lld, %@) reste vrai.
    @Test(arguments: ["ChessLab/Localizable.xcstrings", "ChessLab/Resources/InfoPlist.xcstrings", "ChessLabShare/Localizable.xcstrings"])
    func everyPortugueseStringHasAnEuropeanVariant(path: String) throws {
        let strings = try catalogStrings(path)
        var checked = 0
        let placeholder = try NSRegularExpression(pattern: "%[0-9$]*(?:ll|l)?[@dsf]")
        func placeholders(_ s: String) -> [String] {
            placeholder.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { String(s[Range($0.range, in: s)!]) }.sorted()
        }
        for (key, entry) in strings {
            let localizations = entry["localizations"] as? [String: [String: Any]] ?? [:]
            guard let pt = localizations["pt"] else { continue }
            let ptValues = values(pt).sorted()
            let ptPTValues = values(localizations["pt-PT"]).sorted()
            #expect(ptPTValues.count == ptValues.count, "\(path) : pas de pt-PT pour « \(key.prefix(50)) »")
            #expect(placeholders(ptValues.joined(separator: " ")) == placeholders(ptPTValues.joined(separator: " ")),
                    "\(path) : emplacements de « \(key.prefix(50)) »")
            checked += 1
        }
        #expect(checked > 0)
    }

    // MARK: L'arabe (catalogue)

    /// Chaque texte arabe garde les MÊMES emplacements (%lld, %@) que sa source française, et le catalogue en couvre au moins
    /// 95 % (le reste : symboles, formats purs et vieilles variantes d'aide, identiques ou inutilisées).
    @Test(arguments: ["ChessLab/Localizable.xcstrings", "ChessLab/Resources/InfoPlist.xcstrings", "ChessLabShare/Localizable.xcstrings"])
    func everyArabicStringKeepsItsPlaceholders(path: String) throws {
        let strings = try catalogStrings(path)
        let placeholder = try NSRegularExpression(pattern: "%[0-9$]*(?:ll|l)?[@dsf]")
        func placeholders(_ s: String) -> [String] {
            placeholder.matches(in: s, range: NSRange(s.startIndex..., in: s)).map { String(s[Range($0.range, in: s)!]) }
                .map { $0.replacingOccurrences(of: #"\d\$"#, with: "", options: .regularExpression) }.sorted()
        }
        var translatable = 0, withArabic = 0
        for (key, entry) in strings {
            if (entry["shouldTranslate"] as? Bool) == false { continue }
            translatable += 1
            let localizations = entry["localizations"] as? [String: [String: Any]] ?? [:]
            guard let ar = localizations["ar"] else { continue }
            withArabic += 1
            let arValue = values(ar).joined(separator: " ")
            let source = values(localizations["fr"]).first ?? key
            #expect(!arValue.isEmpty, "\(path) : arabe vide pour « \(key.prefix(50)) »")
            #expect(placeholders(arValue) == placeholders(values(localizations["fr"]).joined(separator: " ").isEmpty ? key : source),
                    "\(path) : emplacements de « \(key.prefix(50)) »")
        }
        #expect(Double(withArabic) >= Double(translatable) * 0.95, "\(path) : \(withArabic)/\(translatable)")
    }

    /// Des mots que seul le portugais du Brésil emploie ne doivent plus traîner dans le texte du Portugal (le correctif à la
    /// main, `tools/i18n/work/pt-PT-overrides.json`, ou la conversion, `tools/i18n/ptbr_to_ptpt.py`, les rattrape).
    @Test func europeanPortugueseHasNoBrazilianWords() throws {
        let banned = try NSRegularExpression(
            pattern: "\\b(usuário|usuários|arquivo|arquivos|aparelho|aparelhos|celular|compartilhar|compartilhe|excluir|salvar|tela|telas|porcentagem|seção|seções|escanear|cronômetro|câmera)\\b",
            options: [.caseInsensitive])
        var offenders: [String] = []
        for (key, entry) in try catalogStrings("ChessLab/Localizable.xcstrings") {
            let localizations = entry["localizations"] as? [String: [String: Any]] ?? [:]
            for value in values(localizations["pt-PT"]) where banned.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) != nil {
                offenders.append("\(key.prefix(40)) → \(value.prefix(60))")
            }
        }
        #expect(offenders.isEmpty, "\(offenders.prefix(5))")
    }

    // MARK: Les noms par défaut des joueurs

    /// Un réglage de partie à deux enregistré dans une langue se relit dans une autre : « Blancas »,
    /// « Weiß », « Bianco »… redeviennent le nom des Blancs de la langue active.
    @MainActor
    @Test func defaultPlayerNamesFollowTheActiveLanguage() {
        for word in ["Blancs", "White", "Blancas", "Weiß", "Bianco", "Brancas"] {
            #expect(PlayerName.display(word) == PlayerName.white, "\(word)")
        }
        for word in ["Noirs", "Black", "Negras", "Schwarz", "Nero", "Pretas"] {
            #expect(PlayerName.display(word) == PlayerName.black, "\(word)")
        }
        #expect(PlayerName.display("Magnus") == "Magnus")
    }

    // MARK: Les noms d'ouvertures (ECO)

    @Test func everyEcoOpeningHasSpanishAndGermanNames() {
        for entry in EcoOpeningLoader.standard {
            #expect(entry.nameEs?.isEmpty == false, "\(entry.eco) es")
            #expect(entry.nameDe?.isEmpty == false, "\(entry.eco) de")
            #expect(entry.nameIt?.isEmpty == false, "\(entry.eco) it")
            #expect(entry.namePt?.isEmpty == false, "\(entry.eco) pt")
        }
    }

    @Test func ecoNamesFollowTheLanguageWithFallback() {
        let opening = EcoOpening(
            eco: "B20", name: "Défense sicilienne", moves: [],
            nameEn: "Sicilian Defence", nameEs: "Defensa Siciliana", nameDe: "Sizilianische Verteidigung",
            nameIt: "Difesa Siciliana", namePt: "Defesa Siciliana")
        #expect(opening.displayName("fr") == "Défense sicilienne")
        #expect(opening.displayName("en") == "Sicilian Defence")
        #expect(opening.displayName("es") == "Defensa Siciliana")
        #expect(opening.displayName("de") == "Sizilianische Verteidigung")
        #expect(opening.displayName("it") == "Difesa Siciliana")
        #expect(opening.displayName("pt") == "Defesa Siciliana")
        #expect(opening.displayName("pt-PT") == "Defesa Siciliana")
        let bare = EcoOpening(eco: "", name: "Ouverture X", moves: [], nameEn: "X Opening")
        #expect(bare.displayName("es") == "X Opening")
        #expect(bare.displayName("de") == "X Opening")
        #expect(bare.displayName("it") == "X Opening")
        #expect(bare.displayName("pt") == "X Opening")
    }

    // MARK: Notation « Automatique »

    @Test("Auto : rien de stocké, ou « auto », suit la langue ; un nom stocké est un choix explicite", arguments: [
        (nil as String?, "es", PieceNotation.spanish),
        ("auto", "de", .german),
        (nil, "it", .italian),
        (nil, "pt", .portuguese),
        (nil, "pt-PT", .portuguese),
        (nil, "en", .english),
        (nil, "fr", .french),
        ("english", "es", .english),      // choix explicite : la langue ne compte plus
        ("french", "de", .french),
        ("german", "fr", .german),
        ("n'importe quoi", "it", .italian),   // valeur illisible : retombe sur l'automatique
    ])
    func autoFollowsTheLanguageUnlessExplicit(stored: String?, language: String, expected: PieceNotation) {
        #expect(PieceNotation.resolve(stored: stored, languageCode: language) == expected)
    }

    @MainActor
    @Test func theNotationChoiceIsRememberedAndAutoComesBack() {
        let settings = AppSettings.shared
        let previousChoice = settings.pieceNotationChoice
        defer { settings.pieceNotationChoice = previousChoice }
        settings.pieceNotationChoice = .german
        #expect(settings.pieceNotation == .german)
        #expect(UserDefaults.standard.string(forKey: "settings.pieceNotation") == "german")
        settings.pieceNotationChoice = nil
        #expect(UserDefaults.standard.string(forKey: "settings.pieceNotation") == AppSettings.automaticNotationStorageValue)
        #expect(settings.pieceNotation == PieceNotation.defaultFor(languageCode: settings.appLanguage.resolvedCode))
    }
}

