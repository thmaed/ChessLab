package com.chesslab.guess

import android.content.res.AssetManager

/**
 * Le précalcul Stockfish du recueil de « Coup de maître » (29/11/2026) : `master_engine.tsv`, produit sur le Mac par
 * `tools/master-games/precompute_engine.py` (profondeur 20, une recherche par position). Pour chaque position où un
 * coup est à deviner et chaque coup de maître qui y a été joué : les SIX meilleurs coups et leurs évaluations
 * (trois au départ, idée de Ron ; six depuis le 01/12/2026) et celle du coup du maître, tirées de la MÊME recherche. Le téléphone ne calcule plus que le coup du joueur — rien
 * s'il joue celui du maître ou le meilleur. Pendant de `MasterEngineTable.swift` : même fichier, même clé.
 */
object MasterEngineTable {
    data class Score(val cp: Int, val mate: Int?)

    data class Candidate(val lan: String, val score: Score)

    data class Entry(
        val masterLan: String,
        /**
         * Les meilleurs coups de Stockfish, du meilleur au sixième (moins s'il y a moins de coups légaux ; trois dans
         * la table du 29/11). Tous servent à juger le coup joué sans calcul ; l'écran n'en montre que trois.
         */
        val top: List<Candidate>,
        /** `null` : le maître a joué le meilleur coup. */
        val master: Score?,
    ) {
        val bestLan: String get() = top[0].lan
        val best: Score get() = top[0].score
        val second: Score? get() = top.getOrNull(1)?.score
        /** La valeur du coup du maître, dans la même recherche que celle des meilleurs. */
        val masterScore: Score get() = master ?: best
    }

    /**
     * La clé d'une position : FNV-1a 64 bits des trois premiers champs du FEN (pièces, trait, roques), en
     * hexadécimal. Sans la prise en passant, que python-chess et ChessKit n'écrivent pas de la même façon, et avec les
     * seuls roques possibles ([possibleCastling]).
     */
    fun key(fen: String): String {
        val fields = fen.split(" ").filter { it.isNotEmpty() }.take(3).toMutableList()
        if (fields.size == 3) fields[2] = possibleCastling(fields[2], fields[0])
        val text = fields.joinToString(" ")
        var hash = -0x340d631b7bdddcdbL // 0xcbf29ce484222325
        for (byte in text.toByteArray(Charsets.UTF_8)) {
            hash = hash xor (byte.toLong() and 0xff)
            hash *= 0x100000001b3L
        }
        return java.lang.Long.toUnsignedString(hash, 16).padStart(16, '0')
    }

    /**
     * Les droits de roque RÉELLEMENT possibles : roi et tour encore sur leurs cases de départ, comme python-chess les
     * écrit. ChessKit garde le droit d'une tour prise chez elle (« B3k2r/… w kq », la tour a8 prise par le fou) ; sans ce
     * nettoyage, ces positions manquaient la table (10 sur les 8 830 premières lignes, 29/11/2026). Pendant iOS.
     */
    fun possibleCastling(rights: String, placement: String): String {
        val ranks = placement.split("/").map { rank ->
            rank.flatMap { square -> if (square.isDigit()) List(square.digitToInt()) { '.' } else listOf(square) }
        }
        if (ranks.size != 8 || ranks[0].size != 8 || ranks[7].size != 8) return rights
        val white = ranks[7]
        val black = ranks[0]
        val kept = rights.filter { right ->
            when (right) {
                'K' -> white[4] == 'K' && white[7] == 'R'
                'Q' -> white[4] == 'K' && white[0] == 'R'
                'k' -> black[4] == 'k' && black[7] == 'r'
                'q' -> black[4] == 'k' && black[0] == 'r'
                else -> false
            }
        }
        return kept.ifEmpty { "-" }
    }

    @Volatile private var cached: Map<String, List<Entry>>? = null

    /** La table, lue une fois. Vide si le fichier manque. À appeler HORS du fil de l'interface la première fois. */
    fun entries(assets: AssetManager): Map<String, List<Entry>> = cached ?: synchronized(this) {
        cached ?: runCatching {
            parse(assets.open("master_engine.tsv").bufferedReader().use { it.readText() })
        }.getOrDefault(emptyMap()).also { cached = it }
    }

    fun parse(text: String): Map<String, List<Entry>> {
        val result = HashMap<String, MutableList<Entry>>()
        fun score(cp: String, mate: String): Score? = cp.toIntOrNull()?.let { Score(it, mate.toIntOrNull()) }
        for (line in text.split('\n')) {
            if (line.isEmpty()) continue
            val f = line.split('\t')
            // 2 + 3 × n + 2 colonnes : n = 3 (table du 29/11) ou 6 (depuis le 01/12/2026).
            if (f.size < 7 || (f.size - 4) % 3 != 0) continue
            val ranks = (f.size - 4) / 3
            val top = (0 until ranks).mapNotNull { rank ->
                val at = 2 + rank * 3
                if (f[at].isEmpty()) null else score(f[at + 1], f[at + 2])?.let { Candidate(f[at], it) }
            }
            if (top.isEmpty()) continue
            result.getOrPut(f[0]) { ArrayList(1) } += Entry(f[1], top, score(f[f.size - 2], f[f.size - 1]))
        }
        return result
    }

    /** L'entrée d'une position et du coup qu'y a joué le maître, si le recueil la contient. */
    fun entry(assets: AssetManager, fen: String, masterLan: String): Entry? =
        entries(assets)[key(fen)]?.firstOrNull { it.masterLan == masterLan }
}
