package com.chesslab.transfer

import org.json.JSONArray
import org.json.JSONObject

/**
 * Le fichier de transfert : ce qu'un appareil emporte chez un autre.
 *
 * ## Ce qu'il contient, et ce qu'il ne contient PAS
 *
 * Le JOURNAL des révisions, les parties, les compteurs de puzzles et — depuis
 * le 24/10/2026 — la progression puzzle par puzzle et les programmes
 * Woodpecker. Rien d'autre — en particulier **pas l'état FSRS des positions** : il se
 * RECALCULE en rejouant le journal. C'est la stratégie d'`OpeningProgressSync`
 * côté iOS, et elle a deux mérites ici. Le fichier est deux fois plus léger,
 * et surtout il n'y a plus rien à arbitrer : deux journaux se réunissent, un
 * état FSRS se contredirait.
 *
 * Pas non plus la bibliothèque de puzzles ni les cours : ils sont EMBARQUÉS,
 * identiques sur chaque appareil. iOS l'a appris à ses dépens — dans un store
 * commun, la synchro poussait les cent mille puzzles vers iCloud.
 *
 * ## Le format
 *
 * Du JSON, compressé en gzip à l'écriture. Il porte son nom et sa version :
 * un fichier d'une version future est REFUSÉ avec un message clair plutôt
 * qu'à moitié lu.
 *
 * ```json
 * { "format": "chesslab-transfer", "version": 1, "exportedAt": 1757…,
 *   "device": "Pixel 7",
 *   "reviewLog": [ { "uid": "…", "fen": "…", "rating": 3, "at": 1757…,
 *                    "elapsedDays": 0.0, "scheduledDays": 1.0, "stabilityAfter": 3.17 } ],
 *   "games": [ { "uid": "…", "playedAt": …, "white": "…", "black": "…",
 *                "result": "1-0", "source": "engine", "variant": null,
 *                "moveCount": 42, "pgn": "…" } ],
 *   "puzzles": { "attempted": 12, "solved": 9 } }
 * ```
 *
 * Le transfert reste ENTRE APPAREILS ANDROID (décision du 12/09/2026) :
 * changer de téléphone, ou en tenir deux. Rien n'est prévu pour iOS, et la
 * version du format n'a donc qu'un seul écrivain à satisfaire.
 *
 * Les PUZZLES MAISON — ceux que l'analyse tire de vos fautes — y sont depuis
 * le 18/12/2026, avec leur étoile ([ownPuzzles]) : on peut désormais en
 * supprimer et en marquer (« Tous mes puzzles »), et ce tri ne se déduit plus
 * des parties. Depuis le 22/12/2026 la SUPPRESSION voyage aussi
 * ([ownPuzzleRemovals]), et l'étoile est datée : la retirer se transmet.
 * Pendant de la synchro iCloud de `SyncedOwnPuzzle` côté iOS.
 */
data class TransferFile(
    val exportedAt: Long,
    val device: String,
    val reviewLog: List<LogEntry>,
    val games: List<GameEntry>,
    val puzzlesAttempted: Int,
    val puzzlesSolved: Int,
    /**
     * Les répertoires PERSONNELS, tels qu'ils sont sur le disque. Le fichier
     * de cours EST le répertoire : on l'emporte tel quel plutôt que d'inventer
     * un second format, et il se relit par le même analyseur que l'import.
     */
    val repertoires: List<RepertoireEntry> = emptyList(),
    /**
     * La progression PUZZLE PAR PUZZLE (répétition espacée, ratés). Sans elle,
     * la série « Ratés » repartait vide sur le nouvel appareil. Pendant de la
     * synchro iCloud de `PuzzleProgress` côté iOS (24/10/2026).
     */
    val puzzleProgress: List<PuzzleProgressEntry> = emptyList(),
    /** Les programmes Woodpecker, plan compris — iOS les synchronise par iCloud. */
    val woodpecker: List<WoodpeckerEntry> = emptyList(),
    /** La cote de puzzle personnelle (B3) ; la plus informée l'emporte à l'import. */
    val puzzleRating: com.chesslab.puzzles.PuzzleRating? = null,
    /** Les essais de « Devinez le coup » (28/11/2026) — iOS les synchronise par iCloud. */
    val guessAttempts: List<GuessAttemptEntry> = emptyList(),
    /**
     * Les jours d'entraînement (« 2026-12-10 ») : la série, le record et les MÉDAILLES s'y lisent (2.8). iOS ne les
     * synchronise pas encore. Champ ajouté sans changer la version : un ancien fichier n'en a pas, une ancienne app l'ignore.
     */
    val trainingDays: List<String> = emptyList(),
    /**
     * Les puzzles tirés de vos parties, étoile comprise (18/12/2026). Leur progression voyage déjà dans
     * [puzzleProgress], rangée sous le même identifiant. Champ ajouté sans changer la version.
     */
    val ownPuzzles: List<OwnPuzzleEntry> = emptyList(),
    /**
     * Les puzzles de vos parties SUPPRIMÉS (22/12/2026) : position et date. Champ ajouté sans changer la version ;
     * un fichier d'avant n'en a pas, et rien n'est alors supprimé à l'import.
     */
    val ownPuzzleRemovals: List<OwnPuzzleRemovalEntry> = emptyList(),
) {
    data class OwnPuzzleRemovalEntry(val fen: String, val removedAt: Long)

    data class OwnPuzzleEntry(
        val uid: String,
        val fen: String,
        val playedSan: String,
        val solution: String,
        val theme: String,
        val rating: Int,
        val createdAt: Long,
        val sourcePgn: String,
        val starred: Boolean,
        /** Date du dernier geste sur l'étoile (22/12/2026) ; 0 dans un fichier d'avant, ou si elle n'a jamais bougé. */
        val starredAt: Long = 0,
    )

    data class GuessAttemptEntry(
        val uid: String,
        val gameKey: String,
        val points: Int,
        val maxPoints: Int,
        val playedAt: Long,
        /** 29/11/2026 ; 0 dans un fichier plus ancien. */
        val rightCount: Int = 0,
        val masterCount: Int = 0,
        /** 01/12/2026 ([com.chesslab.guess.GuessDetail]) ; vide dans un fichier plus ancien. */
        val detail: String = "",
    )

    data class PuzzleProgressEntry(
        val externalId: String,
        val successCount: Int,
        val failureCount: Int,
        val easinessFactor: Double,
        val intervalDays: Int,
        val repetitions: Int,
        val dueAt: Long?,
        val updatedAt: Long,
        val theme: String,
        val rating: Int,
        /** Issue de la dernière tentative ; `null` pour un fichier d'avant le 28/10/2026. */
        val lastOutcome: Int? = null,
    )

    data class WoodpeckerEntry(
        val id: String,
        val createdAt: Long,
        val updatedAt: Long,
        val criteria: String,
        val planJson: String,
        val archived: Boolean,
    )

    data class LogEntry(
        val uid: String,
        val fenKey: String,
        val rating: Int,
        val reviewedAt: Long,
        val elapsedDays: Double,
        val scheduledDays: Double,
        val stabilityAfter: Double,
    )

    /** Un répertoire personnel : son identité, son nom, et son fichier. */
    data class RepertoireEntry(
        val id: String,
        val name: String,
        val json: String,
    )

    data class GameEntry(
        val uid: String,
        val playedAt: Long,
        val white: String,
        val black: String,
        val result: String,
        val source: String,
        val variant: String?,
        val moveCount: Int,
        val pgn: String,
        /** Depuis le schéma v7 : ce que la progression ventile. Absents d'un fichier plus ancien. */
        val opponentId: String? = null,
        val engineElo: Int? = null,
        val engineColor: String? = null,
    )

    companion object {
        const val FORMAT = "chesslab-transfer"
        const val VERSION = 1

        /** Ce qui peut mal tourner à la lecture, dit une fois pour toutes. */
        sealed class Failure {
            /** Le fichier n'est pas du JSON, ou pas le nôtre. */
            data object NotOurs : Failure()
            /** Écrit par une version PLUS RÉCENTE de l'app. */
            data class TooNew(val version: Int) : Failure()
        }

        fun encode(file: TransferFile): String {
            val root = JSONObject()
            root.put("format", FORMAT)
            root.put("version", VERSION)
            root.put("exportedAt", file.exportedAt)
            root.put("device", file.device)

            val log = JSONArray()
            for (e in file.reviewLog) {
                log.put(
                    JSONObject()
                        .put("uid", e.uid).put("fen", e.fenKey).put("rating", e.rating)
                        .put("at", e.reviewedAt).put("elapsedDays", e.elapsedDays)
                        .put("scheduledDays", e.scheduledDays).put("stabilityAfter", e.stabilityAfter)
                )
            }
            root.put("reviewLog", log)

            val games = JSONArray()
            for (g in file.games) {
                games.put(
                    JSONObject()
                        .put("uid", g.uid).put("playedAt", g.playedAt)
                        .put("white", g.white).put("black", g.black).put("result", g.result)
                        .put("source", g.source).put("variant", g.variant ?: JSONObject.NULL)
                        .put("moveCount", g.moveCount).put("pgn", g.pgn)
                        .put("opponentId", g.opponentId ?: JSONObject.NULL)
                        .put("engineElo", g.engineElo ?: JSONObject.NULL)
                        .put("engineColor", g.engineColor ?: JSONObject.NULL)
                )
            }
            root.put("games", games)

            val repertoires = JSONArray()
            for (r in file.repertoires) {
                repertoires.put(JSONObject().put("id", r.id).put("name", r.name).put("course", r.json))
            }
            root.put("repertoires", repertoires)

            root.put("puzzles", JSONObject()
                .put("attempted", file.puzzlesAttempted).put("solved", file.puzzlesSolved))

            val progress = JSONArray()
            for (p in file.puzzleProgress) {
                progress.put(
                    JSONObject()
                        .put("id", p.externalId).put("success", p.successCount).put("failure", p.failureCount)
                        .put("easiness", p.easinessFactor).put("interval", p.intervalDays)
                        .put("repetitions", p.repetitions).put("dueAt", p.dueAt ?: JSONObject.NULL)
                        .put("updatedAt", p.updatedAt).put("theme", p.theme).put("rating", p.rating)
                        .put("outcome", p.lastOutcome ?: JSONObject.NULL)
                )
            }
            root.put("puzzleProgress", progress)

            val woodpecker = JSONArray()
            for (w in file.woodpecker) {
                woodpecker.put(
                    JSONObject()
                        .put("id", w.id).put("createdAt", w.createdAt).put("updatedAt", w.updatedAt)
                        .put("criteria", w.criteria).put("plan", w.planJson).put("archived", w.archived)
                )
            }
            root.put("woodpecker", woodpecker)
            val guess = JSONArray()
            for (g in file.guessAttempts) {
                guess.put(
                    JSONObject().put("uid", g.uid).put("gameKey", g.gameKey).put("points", g.points)
                        .put("maxPoints", g.maxPoints).put("playedAt", g.playedAt)
                        .put("rightCount", g.rightCount).put("masterCount", g.masterCount)
                        .put("detail", g.detail)
                )
            }
            root.put("guessAttempts", guess)
            root.put("trainingDays", JSONArray(file.trainingDays))
            val own = JSONArray()
            for (o in file.ownPuzzles) {
                own.put(
                    JSONObject().put("uid", o.uid).put("fen", o.fen).put("played", o.playedSan)
                        .put("solution", o.solution).put("theme", o.theme).put("rating", o.rating)
                        .put("createdAt", o.createdAt).put("pgn", o.sourcePgn).put("starred", o.starred)
                        .put("starredAt", o.starredAt)
                )
            }
            root.put("ownPuzzles", own)
            val removals = JSONArray()
            for (r in file.ownPuzzleRemovals) removals.put(JSONObject().put("fen", r.fen).put("at", r.removedAt))
            root.put("ownPuzzleRemovals", removals)
            file.puzzleRating?.let {
                root.put("puzzleRating", JSONObject()
                    .put("rating", it.rating).put("deviation", it.deviation).put("count", it.count))
            }
            return root.toString()
        }

        /**
         * Lit un fichier. Rend la [Failure] plutôt que de lever : un fichier
         * choisi par erreur dans le sélecteur est un cas ORDINAIRE, pas une
         * anomalie.
         */
        fun decode(text: String): Result<TransferFile> {
            val root = runCatching { JSONObject(text) }.getOrNull()
                ?: return Result.failure(DecodeError(Failure.NotOurs))
            if (root.optString("format") != FORMAT) {
                return Result.failure(DecodeError(Failure.NotOurs))
            }
            val version = root.optInt("version", 0)
            if (version > VERSION) return Result.failure(DecodeError(Failure.TooNew(version)))

            val log = ArrayList<LogEntry>()
            root.optJSONArray("reviewLog")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val uid = o.optString("uid")
                    val fen = o.optString("fen")
                    if (uid.isEmpty() || fen.isEmpty()) continue
                    log += LogEntry(
                        uid, fen, o.optInt("rating", 3), o.optLong("at"),
                        o.optDouble("elapsedDays", 0.0), o.optDouble("scheduledDays", 0.0),
                        o.optDouble("stabilityAfter", 0.0),
                    )
                }
            }

            val games = ArrayList<GameEntry>()
            root.optJSONArray("games")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val uid = o.optString("uid")
                    if (uid.isEmpty()) continue
                    games += GameEntry(
                        uid, o.optLong("playedAt"), o.optString("white"), o.optString("black"),
                        o.optString("result", "*"), o.optString("source", "engine"),
                        o.optString("variant").ifEmpty { null }.takeIf { !o.isNull("variant") },
                        o.optInt("moveCount"), o.optString("pgn"),
                        opponentId = o.optString("opponentId").ifEmpty { null }.takeIf { !o.isNull("opponentId") },
                        engineElo = if (o.isNull("engineElo")) null else o.optInt("engineElo"),
                        engineColor = o.optString("engineColor").ifEmpty { null }.takeIf { !o.isNull("engineColor") },
                    )
                }
            }

            val repertoires = ArrayList<RepertoireEntry>()
            root.optJSONArray("repertoires")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val id = o.optString("id")
                    val json = o.optString("course")
                    if (id.isEmpty() || json.isEmpty()) continue
                    repertoires += RepertoireEntry(id, o.optString("name"), json)
                }
            }

            // Absents d'un fichier d'avant le 24/10/2026 : listes vides.
            val progress = ArrayList<PuzzleProgressEntry>()
            root.optJSONArray("puzzleProgress")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val id = o.optString("id")
                    if (id.isEmpty()) continue
                    progress += PuzzleProgressEntry(
                        externalId = id,
                        successCount = o.optInt("success"), failureCount = o.optInt("failure"),
                        easinessFactor = o.optDouble("easiness", 2.5), intervalDays = o.optInt("interval"),
                        repetitions = o.optInt("repetitions"),
                        dueAt = if (o.isNull("dueAt") || !o.has("dueAt")) null else o.optLong("dueAt"),
                        updatedAt = o.optLong("updatedAt"), theme = o.optString("theme", "tactic"),
                        rating = o.optInt("rating"),
                        // Absent d'un fichier d'avant le 28/10/2026 : `null`.
                        lastOutcome = if (o.isNull("outcome") || !o.has("outcome")) null else o.optInt("outcome"),
                    )
                }
            }

            val woodpecker = ArrayList<WoodpeckerEntry>()
            root.optJSONArray("woodpecker")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val id = o.optString("id")
                    val plan = o.optString("plan")
                    if (id.isEmpty() || plan.isEmpty()) continue
                    woodpecker += WoodpeckerEntry(
                        id, o.optLong("createdAt"), o.optLong("updatedAt"), o.optString("criteria"),
                        plan, o.optBoolean("archived"),
                    )
                }
            }

            val guessAttempts = ArrayList<GuessAttemptEntry>()
            root.optJSONArray("guessAttempts")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val uid = o.optString("uid")
                    val key = o.optString("gameKey")
                    if (uid.isEmpty() || key.isEmpty()) continue
                    guessAttempts += GuessAttemptEntry(
                        uid, key, o.optInt("points"), o.optInt("maxPoints"), o.optLong("playedAt"),
                        o.optInt("rightCount"), o.optInt("masterCount"), o.optString("detail"),
                    )
                }
            }

            val trainingDays = ArrayList<String>()
            root.optJSONArray("trainingDays")?.let { array ->
                for (i in 0 until array.length()) array.optString(i).takeIf { it.isNotEmpty() }?.let { trainingDays += it }
            }

            // Absents d'un fichier d'avant le 18/12/2026 : liste vide.
            val ownPuzzles = ArrayList<OwnPuzzleEntry>()
            root.optJSONArray("ownPuzzles")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val uid = o.optString("uid")
                    val fen = o.optString("fen")
                    val solution = o.optString("solution")
                    if (uid.isEmpty() || fen.isEmpty() || solution.isEmpty()) continue
                    ownPuzzles += OwnPuzzleEntry(
                        uid, fen, o.optString("played"), solution, o.optString("theme", "tactic"),
                        o.optInt("rating"), o.optLong("createdAt"), o.optString("pgn"), o.optBoolean("starred"),
                        o.optLong("starredAt"),
                    )
                }
            }
            // Absentes d'un fichier d'avant le 22/12/2026 : liste vide.
            val ownPuzzleRemovals = ArrayList<OwnPuzzleRemovalEntry>()
            root.optJSONArray("ownPuzzleRemovals")?.let { array ->
                for (i in 0 until array.length()) {
                    val o = array.getJSONObject(i)
                    val fen = o.optString("fen")
                    if (fen.isNotEmpty()) ownPuzzleRemovals += OwnPuzzleRemovalEntry(fen, o.optLong("at"))
                }
            }

            val rating = root.optJSONObject("puzzleRating")?.let {
                com.chesslab.puzzles.PuzzleRating(
                    it.optDouble("rating", 1500.0), it.optDouble("deviation", 350.0), it.optInt("count"),
                )
            }

            val puzzles = root.optJSONObject("puzzles")
            return Result.success(
                TransferFile(
                    exportedAt = root.optLong("exportedAt"),
                    device = root.optString("device"),
                    reviewLog = log,
                    games = games,
                    puzzlesAttempted = puzzles?.optInt("attempted") ?: 0,
                    puzzlesSolved = puzzles?.optInt("solved") ?: 0,
                    repertoires = repertoires,
                    puzzleProgress = progress,
                    woodpecker = woodpecker,
                    puzzleRating = rating,
                    guessAttempts = guessAttempts,
                    trainingDays = trainingDays,
                    ownPuzzles = ownPuzzles,
                    ownPuzzleRemovals = ownPuzzleRemovals,
                )
            )
        }
    }

    /** Porte la cause pour que l'appelant sache quoi dire à l'utilisateur. */
    class DecodeError(val failure: Failure) : Exception(failure.toString())
}
