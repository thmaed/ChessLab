package com.chesslab.settings

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory

/**
 * Le portugais en DEUX variantes : brésilien (`values-pt`, l'ancêtre) et européen (`values-pt-rPT`, ajouté le 04/12/2026
 * par `tools/i18n/pt_pt_build.py`). Android retombe sur `values-pt` pour tout ce que `values-pt-rPT` ne redit pas, donc ce
 * dernier ne doit contenir que ce qui DIFFÈRE — et ne rien casser : mêmes noms, mêmes emplacements (%1$s, %d).
 * Pendant de `MoreLanguagesSupportTests` (iOS).
 */
class PortugueseVariantsTest {

    private val res = File("src/main/res").also { require(it.isDirectory) { "ressources introuvables : ${it.absolutePath}" } }

    private fun read(dir: String): Map<String, List<String>> {
        val doc = DocumentBuilderFactory.newInstance().newDocumentBuilder().parse(File(res, "$dir/strings_app.xml"))
        val out = LinkedHashMap<String, List<String>>()
        val nodes = doc.documentElement.childNodes
        for (i in 0 until nodes.length) {
            val n = nodes.item(i)
            when (n.nodeName) {
                "string" -> out[n.attributes.getNamedItem("name").nodeValue] = listOf(n.textContent)
                "plurals" -> {
                    val items = n.childNodes
                    out[n.attributes.getNamedItem("name").nodeValue] =
                        (0 until items.length).map { items.item(it) }.filter { it.nodeName == "item" }.map { it.textContent }
                }
            }
        }
        return out
    }

    private fun placeholders(texts: List<String>): List<String> =
        Regex("%\\d*\\$?[-+#0]*\\d*(?:\\.\\d+)?[sdf]|%%").findAll(texts.joinToString(" ")).map { it.value }.sorted().toList()

    @Test fun `le portugais du Portugal ne redit que des textes du portugais`() {
        val br = read("values-pt")
        val pt = read("values-pt-rPT")
        assertTrue("values-pt-rPT est vide", pt.isNotEmpty())
        val unknown = pt.keys.filter { it !in br }
        assertTrue("textes pt-PT sans pendant dans values-pt : $unknown", unknown.isEmpty())
    }

    @Test fun `chaque texte du Portugal garde les emplacements et ne repete pas le bresilien`() {
        val br = read("values-pt")
        val pt = read("values-pt-rPT")
        for ((name, texts) in pt) {
            assertEquals("emplacements de $name", placeholders(br.getValue(name)), placeholders(texts))
            assertTrue("$name : un pluriel doit avoir ses formes", texts.isNotEmpty() && texts.none { it.isBlank() })
            assertFalse("$name est identique au brésilien : inutile dans values-pt-rPT", texts == br.getValue(name))
        }
    }

    @Test fun `plus de mots du Bresil dans le texte du Portugal`() {
        val banned = Regex("\\b(usuário|usuários|arquivo|arquivos|aparelho|aparelhos|celular|compartilhar|compartilhe|excluir|salvar|tela|telas|porcentagem|seção|seções|escanear|cronômetro|câmera)\\b", RegexOption.IGNORE_CASE)
        val offenders = read("values-pt-rPT").filter { (_, texts) -> texts.any { banned.containsMatchIn(it) } }.keys
        assertTrue("mots brésiliens dans values-pt-rPT : $offenders", offenders.isEmpty())
    }

    @Test fun `la liste des langues du systeme propose les deux portugais`() {
        val config = File(res, "xml/locales_config.xml").readText()
        assertTrue(config.contains("pt-BR") && config.contains("pt-PT"))
        assertFalse("l'ancien « pt » seul doit avoir disparu", Regex("android:name=\"pt\"").containsMatchIn(config))
        assertEquals("pt-PT", AppLanguage.portuguesePortugal.tag)
        assertEquals("pt", AppLanguage.portuguese.tag)
    }

    @Test fun `le choix de langue a un libelle pour chaque portugais dans chaque langue`() {
        for (dir in listOf("values", "values-fr", "values-es", "values-de", "values-it", "values-pt")) {
            val strings = read(dir)
            assertEquals("$dir pt", listOf("Português (Brasil)"), strings["settings_language_pt"])
            assertEquals("$dir pt-PT", listOf("Português (Portugal)"), strings["settings_language_pt_pt"])
        }
    }

    @Test fun `les cours ont leur variante europeenne la ou elle differe`() {
        val dir = File("../ChessLab/Resources/openings").takeIf { it.isDirectory } ?: File("../../ChessLab/Resources/openings")
        require(dir.isDirectory) { "cours introuvables : ${dir.absolutePath}" }
        var variants = 0
        fun squares(s: String) = Regex("(?<![A-Za-z0-9])[a-h][1-8](?![A-Za-z0-9])").findAll(s).map { it.value }.sorted().toList()
        fun walk(o: Any?, file: String) {
            when (o) {
                is JSONObject -> {
                    if (o.has("pt-PT")) {
                        variants++
                        assertTrue("$file : pt-PT identique à pt", o.getString("pt-PT") != o.getString("pt"))
                        assertEquals("$file : cases citées", squares(o.getString("en")), squares(o.getString("pt-PT")))
                    }
                    o.keys().forEach { walk(o.opt(it), file) }
                }
                is org.json.JSONArray -> (0 until o.length()).forEach { walk(o.opt(it), file) }
            }
        }
        dir.listFiles { f -> f.extension == "json" }!!.forEach { f ->
            val text = f.readText()
            walk(if (text.trimStart().startsWith("[")) org.json.JSONArray(text) else JSONObject(text), f.name)
        }
        assertTrue("aucune variante pt-PT dans les cours", variants > 100)
    }
}
