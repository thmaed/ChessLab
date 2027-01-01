package com.chesslab.help

import java.text.Normalizer

/**
 * La recherche de l'Aide (31/12/2026). Pendant de `HelpSearch.swift` (iOS), mêmes règles et mêmes cas de test.
 *
 * On filtre sur ce que l'utilisateur LIT — le texte déjà traduit. Sans égard à la casse ni aux accents
 * (« reglages » trouve « Réglages ») : on cherche au clavier du téléphone, où l'accent se saute. Plusieurs mots :
 * TOUS doivent s'y trouver, dans n'importe quel ordre et n'importe lequel des textes de la rubrique.
 */
object HelpSearch {

    /** Les mots de la saisie, espaces de tête et de queue ignorés. */
    fun words(query: String): List<String> {
        val words = mutableListOf<String>()
        val current = StringBuilder()
        for (c in query) {
            if (c.isWhitespace()) {
                if (current.isNotEmpty()) { words += current.toString(); current.clear() }
            } else current.append(c)
        }
        if (current.isNotEmpty()) words += current.toString()
        return words
    }

    /** Une saisie vide (ou faite d'espaces) ne filtre rien. */
    fun isActive(query: String): Boolean = words(query).isNotEmpty()

    /** Vrai si CHAQUE mot de la saisie se trouve dans au moins un des textes. Saisie vide : tout correspond. */
    fun matches(query: String, texts: List<String>): Boolean {
        val folded = texts.map { fold(it).text }
        return words(query).all { word ->
            val needle = fold(word).text
            folded.any { it.contains(needle) }
        }
    }

    /**
     * Un extrait autour du mot trouvé : il dit POURQUOI une rubrique répond à la recherche quand ni son titre ni
     * son résumé ne portent le mot. Il ne sort pas de la LIGNE du mot — sans quoi un intertitre en capitales se
     * collerait au milieu de la phrase — et ne coupe pas un mot. `null` si aucun mot ne s'y trouve.
     *
     * Une phrase vaut mieux qu'un intertitre : on prend la première occurrence HORS intertitre. Si le mot n'est que
     * dans un intertitre (« EINSTELLUNGEN », vu sur le Galaxy le 31/12/2026 : l'extrait se réduisait à ce mot en
     * capitales), on le fait suivre du début de la ligne qu'il coiffe.
     */
    fun excerpt(query: String, text: String, radius: Int = 44): String? {
        val folded = fold(text)
        for (word in words(query)) {
            val needle = fold(word).text
            if (needle.isEmpty()) continue
            var at = folded.text.indexOf(needle)
            var inHeading: IntRange? = null
            while (at >= 0) {
                val found = folded.origin[at]..folded.origin[at + needle.length - 1]
                val line = lineBounds(found, text)
                if (!isHeading(text.substring(line.first, line.last + 1))) return cut(text, found, line, radius)
                if (inHeading == null) inHeading = found
                at = folded.text.indexOf(needle, at + needle.length)
            }
            val found = inHeading ?: continue
            val line = lineBounds(found, text)
            val heading = text.substring(line.first, line.last + 1).trim()
            val rest = text.substring(line.last + 1).trimStart('\n', '\r')
            val next = rest.lineSequence().firstOrNull().orEmpty().trim()
            return if (next.isEmpty()) heading else heading + " · " + head(next, 2 * radius)
        }
        return null
    }

    /** La ligne qui porte l'occurrence : indices du premier et du dernier caractère (vide : `first > last`). */
    private fun lineBounds(found: IntRange, text: String): IntRange {
        val start = text.lastIndexOf('\n', found.first - 1) + 1
        val end = text.indexOf('\n', found.last + 1).let { if (it < 0) text.length else it }
        return start until end
    }

    /**
     * Un intertitre de l'Aide : une ligne courte tout en capitales (même règle que [HelpText]). Une écriture sans
     * capitales (l'arabe) n'en a pas : la ligne doit CHANGER quand on la met en minuscules.
     */
    private fun isHeading(line: String): Boolean {
        val trimmed = line.trim()
        return trimmed.isNotEmpty() && trimmed.length <= 60 && trimmed == trimmed.uppercase() && trimmed != trimmed.lowercase()
    }

    private fun cut(text: String, found: IntRange, line: IntRange, radius: Int): String {
        val lineStart = line.first
        val lineEnd = line.last + 1
        val foundEnd = found.last + 1
        var start = maxOf(lineStart, found.first - radius)
        var end = minOf(lineEnd, foundEnd + radius)
        // Ne pas couper un mot : on avance le début (et on recule la fin) jusqu'à une espace.
        if (start > lineStart) while (start < found.first && !text[start].isWhitespace()) start++
        if (end < lineEnd) while (end > foundEnd && !text[end - 1].isWhitespace()) end--
        val core = text.substring(start, end).trim()
        return (if (start > lineStart) "… " else "") + core + (if (end < lineEnd) " …" else "")
    }

    /** Le début d'une ligne, coupé à une espace s'il dépasse `max` caractères. */
    private fun head(line: String, max: Int): String {
        if (line.length <= max) return line
        var cutAt = max
        while (cutAt > 0 && !line[cutAt - 1].isWhitespace()) cutAt--
        val kept = line.substring(0, cutAt).trim()
        return (kept.ifEmpty { line.take(max) }) + " …"
    }

    /** Un texte plié (ni casse, ni accents) et, pour chacun de ses caractères, l'indice du caractère d'origine. */
    private class Folded(val text: String, val origin: IntArray)

    private fun fold(source: String): Folded {
        val text = StringBuilder(source.length)
        val origin = ArrayList<Int>(source.length)
        for (i in source.indices) {
            // Caractère par caractère, pour garder la correspondance des indices : « é » → « e » + accent, qu'on jette.
            for (c in Normalizer.normalize(source[i].toString(), Normalizer.Form.NFKD)) {
                if (Character.getType(c) == Character.NON_SPACING_MARK.toInt()) continue
                for (lower in c.toString().lowercase()) { text.append(lower); origin.add(i) }
            }
        }
        return Folded(text.toString(), origin.toIntArray())
    }
}
