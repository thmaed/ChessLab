package com.chesslab.guess

import android.content.Context
import com.chesslab.engine.EngineService

/**
 * Stockfish pour « Devinez le coup » : une recherche par question, éventuellement RESTREINTE à un coup
 * (`searchmoves`) — la valeur du coup du maître et celle du coup deviné, depuis la même position et au même
 * budget. Les scores sont du point de vue du JOUEUR AU TRAIT. Pendant de `GuessEngine.swift`.
 */
object GuessEngine {

    data class Line(val lan: String, val pv: List<String>, val cp: Int, val mate: Int?) {
        val winPercent: Double get() = GuessTheMove.winPercent(cp, mate)
    }

    /**
     * Budget d'une recherche, le MÊME sur tous les appareils et sans freinage thermique (29/11/2026, pendant iOS) :
     * un seul cœur et la mémoire vidée avant chaque recherche — le même coup reçoit le même verdict à chaque fois
     * (vérifié sur 214 coups, études moteur du 29/11). 600 000 nœuds : aussi juste que 900 000 face à une
     * référence profonde.
     */
    const val NODES = 600_000
    /** Filet de sécurité seulement : un plafond atteint rend le résultat non reproductible, il doit rester rare. */
    const val CAP_MS = 5_000

    /** Les [multipv] meilleures lignes (rang → ligne). Vide si le moteur n'a rien rendu. */
    suspend fun search(context: Context, fen: String, searchmoves: List<String>? = null, multipv: Int = 1): Map<Int, Line> {
        val lines = HashMap<Int, Line>()
        EngineService.use(context) { engine ->
            // Un seul cœur (plusieurs fils rendent Stockfish non déterministe) et la mémoire vidée ; les réglages
            // partagés reviennent après la recherche.
            engine.send("setoption name Threads value 1")
            engine.send("ucinewgame")
            engine.send("setoption name MultiPV value $multipv")
            engine.send("position fen $fen")
            val restrict = searchmoves?.takeIf { it.isNotEmpty() }?.let { " searchmoves ${it.joinToString(" ")}" } ?: ""
            engine.search("go nodes $NODES movetime $CAP_MS$restrict", timeoutMs = CAP_MS + 20_000L) { line ->
                parseInfo(line)?.let { (rank, parsed) -> lines[rank] = parsed }
            }
            // MultiPV revient à 1 : les autres écrans ne le règlent pas tous à chaque recherche.
            if (multipv != 1) engine.send("setoption name MultiPV value 1")
            engine.send("setoption name Threads value ${EngineService.threads}")
        }
        return lines
    }

    /** Une ligne `info` du moteur : son rang et sa ligne. Même lecture que l'analyse. */
    fun parseInfo(line: String): Pair<Int, Line>? {
        if (!line.startsWith("info ") || !line.contains(" score ")) return null
        val pv = line.substringAfter(" pv ", "").trim().split(" ").filter { it.isNotEmpty() }
        if (pv.isEmpty()) return null
        val rank = line.substringAfter(" multipv ", "").substringBefore(" ").toIntOrNull() ?: 1
        val mate = line.substringAfter(" score mate ", "").substringBefore(" ").toIntOrNull()
        val cpRaw = line.substringAfter(" score cp ", "").substringBefore(" ").toIntOrNull()
        if (mate == null && cpRaw == null) return null
        val cp = mate?.let { if (it > 0) 10_000 else -10_000 } ?: cpRaw!!
        return rank to Line(pv.first(), pv, cp, mate)
    }
}
