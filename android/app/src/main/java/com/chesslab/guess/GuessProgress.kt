package com.chesslab.guess

import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import chesskit.Piece
import com.chesslab.analysis.MoveQuality
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Une partie de « Coup de maître » INTERROMPUE, à reprendre (01/12/2026). Pendant de `GuessProgress.swift` : la
 * partie, les réglages et les réponses déjà données suffisent — le verdict de chaque coup est DANS la réponse, rien
 * n'est recalculé. La position se retrouve en rejouant les coups du maître jusqu'au premier coup à deviner après la
 * dernière réponse. Propre à l'appareil : hors du fichier `.clab` (décision du 01/12/2026, comme iOS hors iCloud).
 *
 * [nextMoveNumber], [points] et [maxPoints] servent à l'écran de choix, sans relire la partie ; `nextMoveNumber`
 * nul : tout est deviné, la reprise mène au bilan.
 */
data class GuessProgress(
    val key: String,
    val pgn: String,
    val settings: GuessTheMove.Settings,
    val answers: List<GuessTheMove.Answer>,
    val savedAt: Long,
    val nextMoveNumber: Int?,
    val points: Int,
    val maxPoints: Int,
) {
    companion object {
        fun answerToJson(a: GuessTheMove.Answer): JSONObject = JSONObject()
            .put("ply", a.plyIndex).put("move", a.moveNumber).put("white", a.mover == Piece.Color.white)
            .put("master", a.masterSan).put("user", a.userSan ?: JSONObject.NULL)
            .put("verdict", a.verdict.name).put("quality", a.masterQuality?.name ?: JSONObject.NULL)
            .put("top", JSONArray().apply { a.engineTop.forEach { put(JSONArray().put(it.san).put(it.eval)) } })
            .put("why", a.explanation ?: JSONObject.NULL)

        /** `null` si le verdict ne se lit plus (version future) : la sauvegarde entière est alors ignorée. */
        fun answerFromJson(o: JSONObject): GuessTheMove.Answer? {
            val verdict = runCatching { GuessTheMove.Verdict.valueOf(o.getString("verdict")) }.getOrNull() ?: return null
            val top = o.optJSONArray("top") ?: JSONArray()
            return GuessTheMove.Answer(
                plyIndex = o.getInt("ply"), moveNumber = o.getInt("move"),
                mover = if (o.getBoolean("white")) Piece.Color.white else Piece.Color.black,
                masterSan = o.getString("master"), userSan = o.optStringOrNull("user"), verdict = verdict,
                masterQuality = o.optStringOrNull("quality")?.let { q -> MoveQuality.entries.firstOrNull { it.name == q } },
                engineTop = (0 until top.length()).mapNotNull { i ->
                    top.optJSONArray(i)?.takeIf { it.length() == 2 }?.let { GuessTheMove.EngineMove(it.getString(0), it.getString(1)) }
                },
                explanation = o.optStringOrNull("why"),
            )
        }

        fun toJson(p: GuessProgress): JSONObject = JSONObject()
            .put("key", p.key).put("pgn", p.pgn)
            .put("settings", JSONObject().put("side", p.settings.side.name).put("startMove", p.settings.startMove)
                .put("keyMomentsOnly", p.settings.keyMomentsOnly))
            .put("answers", JSONArray().apply { p.answers.forEach { put(answerToJson(it)) } })
            .put("savedAt", p.savedAt).put("nextMoveNumber", p.nextMoveNumber ?: JSONObject.NULL)
            .put("points", p.points).put("maxPoints", p.maxPoints)

        fun fromJson(o: JSONObject): GuessProgress? = runCatching {
            val s = o.getJSONObject("settings")
            val settings = GuessTheMove.Settings(
                runCatching { GuessTheMove.Side.valueOf(s.getString("side")) }.getOrDefault(GuessTheMove.Side.both),
                s.optInt("startMove", GuessTheMove.DEFAULT_START_MOVE), s.optBoolean("keyMomentsOnly", false),
            )
            val array = o.getJSONArray("answers")
            val answers = (0 until array.length()).map { answerFromJson(array.getJSONObject(it)) }
            if (answers.any { it == null }) return@runCatching null
            GuessProgress(
                o.getString("key"), o.getString("pgn"), settings, answers.filterNotNull(), o.getLong("savedAt"),
                if (o.isNull("nextMoveNumber")) null else o.getInt("nextMoveNumber"), o.getInt("points"), o.getInt("maxPoints"),
            )
        }.getOrNull()

        private fun JSONObject.optStringOrNull(name: String): String? = if (isNull(name)) null else optString(name)
    }
}

/**
 * Les parties interrompues, les plus récentes d'abord, [CAPACITY] au plus — dans `guess_progress.json`. Pendant de
 * `GuessProgressStore` (iOS). [file] nul : en mémoire seulement (tests).
 */
class GuessProgressStore(private val file: File?) {
    var entries: List<GuessProgress> by mutableStateOf(load())
        private set

    fun progress(key: String): GuessProgress? = entries.firstOrNull { it.key == key }

    fun save(progress: GuessProgress) {
        entries = (listOf(progress) + entries.filter { it.key != progress.key }).take(CAPACITY)
        persist()
    }

    fun remove(key: String) {
        if (entries.none { it.key == key }) return
        entries = entries.filter { it.key != key }
        persist()
    }

    /** Abandonne toutes les parties en cours d'un coup (02/12/2026). */
    fun removeAll() {
        if (entries.isEmpty()) return
        entries = emptyList()
        persist()
    }

    private fun load(): List<GuessProgress> = runCatching {
        val f = file ?: return@runCatching emptyList()
        if (!f.exists()) return@runCatching emptyList()
        val array = JSONArray(f.readText())
        (0 until array.length()).mapNotNull { GuessProgress.fromJson(array.getJSONObject(it)) }
    }.getOrDefault(emptyList())

    private fun persist() {
        val f = file ?: return
        val array = JSONArray().apply { entries.forEach { put(GuessProgress.toJson(it)) } }
        runCatching { f.writeText(array.toString()) }
    }

    companion object {
        /** Au-delà, la plus ancienne est oubliée. */
        const val CAPACITY = 10
        const val FILE_NAME = "guess_progress.json"

        @Volatile private var shared: GuessProgressStore? = null

        fun get(context: Context): GuessProgressStore =
            shared ?: synchronized(this) {
                shared ?: GuessProgressStore(File(context.applicationContext.filesDir, FILE_NAME)).also { shared = it }
            }
    }
}
