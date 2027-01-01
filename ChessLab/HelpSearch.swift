import Foundation

/// La recherche de l'Aide (31/12/2026) : une vingtaine de rubriques et ~3 000 mots ne se parcouraient qu'en
/// faisant défiler. On filtre sur ce que l'utilisateur LIT — le texte déjà traduit — et pas sur les clés.
///
/// Sans égard à la casse ni aux accents (« reglages » trouve « Réglages ») : on cherche au clavier du téléphone,
/// où l'accent se saute. Plusieurs mots : TOUS doivent s'y trouver, dans n'importe quel ordre et n'importe lequel
/// des textes de la rubrique (titre, résumé, corps).
///
/// Pendant Android : `help/HelpSearch.kt`.
enum HelpSearch {
    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]

    /// Les mots de la saisie, espaces de tête et de queue ignorés.
    static func words(_ query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Une saisie vide (ou faite d'espaces) ne filtre rien.
    static func isActive(_ query: String) -> Bool { !words(query).isEmpty }

    /// Vrai si CHAQUE mot de la saisie se trouve dans au moins un des textes. Saisie vide : tout correspond.
    static func matches(_ query: String, in texts: [String]) -> Bool {
        words(query).allSatisfy { word in texts.contains { $0.range(of: word, options: options) != nil } }
    }

    /// Un extrait autour du mot trouvé : il dit POURQUOI une rubrique répond à la recherche quand ni son titre ni
    /// son résumé ne portent le mot. Il ne sort pas de la LIGNE du mot — sans quoi un intertitre en capitales se
    /// collait au milieu de la phrase — et ne coupe pas un mot. `nil` si aucun mot ne s'y trouve.
    ///
    /// Une phrase vaut mieux qu'un intertitre : on prend la première occurrence HORS intertitre. Si le mot n'est
    /// que dans un intertitre (« EINSTELLUNGEN », vu sur le Galaxy le 31/12/2026 : l'extrait se réduisait à ce
    /// mot en capitales), on le fait suivre du début de la ligne qu'il coiffe.
    static func excerpt(_ query: String, in text: String, radius: Int = 44) -> String? {
        for word in words(query) {
            var from = text.startIndex
            var inHeading: Range<String.Index>?
            while let found = text.range(of: word, options: options, range: from..<text.endIndex) {
                let line = lineBounds(of: found, in: text)
                if !isHeading(text[line]) { return cut(text, around: found, in: line, radius: radius) }
                if inHeading == nil { inHeading = found }
                from = found.upperBound
            }
            guard let found = inHeading else { continue }
            let line = lineBounds(of: found, in: text)
            let heading = text[line].trimmingCharacters(in: .whitespaces)
            let rest = text[line.upperBound...].drop(while: \.isNewline)
            let next = rest[..<(rest.firstIndex(where: \.isNewline) ?? rest.endIndex)].trimmingCharacters(in: .whitespaces)
            return next.isEmpty ? heading : heading + " · " + head(of: next, max: 2 * radius)
        }
        return nil
    }

    /// La ligne qui porte l'occurrence.
    private static func lineBounds(of found: Range<String.Index>, in text: String) -> Range<String.Index> {
        let start = text[..<found.lowerBound].lastIndex(where: \.isNewline).map { text.index(after: $0) } ?? text.startIndex
        let end = text[found.upperBound...].firstIndex(where: \.isNewline) ?? text.endIndex
        return start..<end
    }

    /// Un intertitre de l'Aide : une ligne courte tout en capitales (même règle que ``HelpText``). Une écriture
    /// sans capitales (l'arabe) n'en a pas : la ligne doit CHANGER quand on la met en minuscules.
    private static func isHeading(_ line: Substring) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return !trimmed.isEmpty && trimmed.count <= 60 && trimmed == trimmed.uppercased() && trimmed != trimmed.lowercased()
    }

    private static func cut(_ text: String, around found: Range<String.Index>, in line: Range<String.Index>, radius: Int) -> String {
        var start = text.index(found.lowerBound, offsetBy: -radius, limitedBy: line.lowerBound) ?? line.lowerBound
        var end = text.index(found.upperBound, offsetBy: radius, limitedBy: line.upperBound) ?? line.upperBound
        // Ne pas couper un mot : on avance le début (et on recule la fin) jusqu'à une espace.
        if start > line.lowerBound {
            while start < found.lowerBound, !text[start].isWhitespace { start = text.index(after: start) }
        }
        if end < line.upperBound {
            while end > found.upperBound, !text[text.index(before: end)].isWhitespace { end = text.index(before: end) }
        }
        let core = text[start..<end].trimmingCharacters(in: .whitespaces)
        return (start > line.lowerBound ? "… " : "") + core + (end < line.upperBound ? " …" : "")
    }

    /// Le début d'une ligne, coupé à une espace s'il dépasse `max` caractères.
    private static func head(of line: String, max: Int) -> String {
        guard line.count > max else { return line }
        var cutAt = line.index(line.startIndex, offsetBy: max)
        while cutAt > line.startIndex, !line[line.index(before: cutAt)].isWhitespace { cutAt = line.index(before: cutAt) }
        let kept = line[..<cutAt].trimmingCharacters(in: .whitespaces)
        return (kept.isEmpty ? String(line.prefix(max)) : kept) + " …"
    }
}
