package com.chesslab.transfer

import android.content.Context
import android.net.Uri
import android.os.Build
import com.chesslab.library.GameRecord
import com.chesslab.library.LibraryDatabase
import com.chesslab.settings.StatsStore
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.zip.GZIPInputStream
import java.util.zip.GZIPOutputStream

/**
 * L'export et l'import d'un fichier de transfert.
 *
 * Le seul endroit qui touche à la fois la base, le disque et le format ; tout
 * ce qui DÉCIDE vit dans [TransferMerge] et se teste sans rien de tout cela.
 *
 * Le fichier est gzippé : il est presque entièrement fait de clés FEN
 * répétées, qui se compriment d'un facteur trois.
 */
object TransferService {

    /** Le nom proposé au sélecteur de fichier. */
    fun suggestedName(): String {
        val date = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.ROOT)
            .format(java.util.Date())
        return "chesslab-$date.clab"
    }

    /** Ramasse tout ce qui voyage. */
    suspend fun collect(context: Context): TransferFile = withContext(Dispatchers.IO) {
        val db = LibraryDatabase.get(context)
        val stats = StatsStore.snapshot(context)
        TransferFile(
            exportedAt = System.currentTimeMillis(),
            device = "${Build.MANUFACTURER} ${Build.MODEL}".trim(),
            reviewLog = db.training().allLogs().map {
                TransferFile.LogEntry(
                    it.uid, it.fenKey, it.ratingRaw, it.reviewedAt,
                    it.elapsedDays, it.scheduledDays, it.stabilityAfter,
                )
            },
            games = db.games().allOnce().map {
                TransferFile.GameEntry(
                    it.uid, it.playedAt, it.white, it.black, it.result,
                    it.source, it.variant, it.moveCount, it.pgn,
                    opponentId = it.opponentId, engineElo = it.engineElo, engineColor = it.engineColor,
                )
            },
            puzzlesAttempted = stats.attempted,
            puzzlesSolved = stats.solved,
            repertoires = com.chesslab.courses.UserOpeningStore.catalog().mapNotNull { entry ->
                com.chesslab.courses.UserOpeningStore.exportJson(entry.id)?.let {
                    TransferFile.RepertoireEntry(entry.id, entry.name, it)
                }
            },
            puzzleProgress = db.puzzleProgress().all().map {
                TransferFile.PuzzleProgressEntry(
                    it.externalId, it.successCount, it.failureCount, it.easinessFactor,
                    it.intervalDays, it.repetitions, it.dueAt, it.updatedAt, it.theme, it.rating, it.lastOutcome,
                )
            },
            puzzleRating = StatsStore.puzzleRating(context).takeIf { it.count > 0 },
            woodpecker = db.woodpecker().all().map {
                TransferFile.WoodpeckerEntry(it.id, it.createdAt, it.updatedAt, it.criteria, it.planJson, it.archived)
            },
            guessAttempts = db.guessAttempts().all().map {
                TransferFile.GuessAttemptEntry(it.uid, it.gameKey, it.points, it.maxPoints, it.playedAt, it.rightCount, it.masterCount, it.detail)
            },
            trainingDays = com.chesslab.dailysession.TrainingDays.all(context).sorted(),
            ownPuzzles = db.ownPuzzles().all().map {
                TransferFile.OwnPuzzleEntry(
                    it.uid, it.fen, it.playedSan, it.solution, it.theme, it.rating, it.createdAt, it.sourcePgn, it.starred,
                    it.starredAt,
                )
            },
            ownPuzzleRemovals = db.ownPuzzles().removals().map { TransferFile.OwnPuzzleRemovalEntry(it.fen, it.removedAt) },
        )
    }

    suspend fun export(context: Context, target: Uri): Result<Int> = withContext(Dispatchers.IO) {
        runCatching {
            val file = collect(context)
            context.contentResolver.openOutputStream(target)?.use { out ->
                GZIPOutputStream(out).use { it.write(TransferFile.encode(file).toByteArray()) }
            } ?: error("flux de sortie indisponible")
            file.reviewLog.size
        }
    }

    /**
     * Lit un fichier et le FUSIONNE — jamais ne remplace.
     *
     * L'état FSRS de chaque position touchée est réécrit d'après le journal
     * fusionné : c'est le rejeu qui fait foi, pas ce que l'un ou l'autre
     * appareil avait calculé de son côté.
     */
    suspend fun import(context: Context, source: Uri): Result<TransferMerge.Summary> =
        withContext(Dispatchers.IO) {
            runCatching {
                val text = context.contentResolver.openInputStream(source)?.use { raw ->
                    // Gzippé par nous, mais un fichier recopié à la main peut
                    // arriver en clair : on accepte les deux.
                    val bytes = raw.readBytes()
                    if (bytes.size > 2 && bytes[0] == 0x1f.toByte() && bytes[1] == 0x8b.toByte()) {
                        GZIPInputStream(bytes.inputStream()).use { it.readBytes() }.decodeToString()
                    } else {
                        bytes.decodeToString()
                    }
                } ?: error("fichier illisible")

                val incoming = TransferFile.decode(text).getOrThrow()
                val db = LibraryDatabase.get(context)
                val training = db.training()

                val localLog = training.allLogs()
                val merged = TransferMerge.mergeLogs(localLog, incoming.reviewLog)
                val added = merged.size - localLog.size

                if (added > 0) {
                    training.logAll(merged.filter { entry -> localLog.none { it.uid == entry.uid } })
                    // Seules les positions TOUCHÉES sont réécrites : rejouer
                    // tout le journal pour en réécrire l'intégralité coûterait
                    // cher et ne changerait rien aux autres.
                    val touched = incoming.reviewLog.mapTo(HashSet()) { it.fenKey }
                    val replayed = TransferMerge.replay(merged).filterKeys { it in touched }
                    training.putAll(replayed.values.toList())
                }

                val localGames = db.games().allOnce()
                val fresh = TransferMerge.mergeGames(localGames.mapTo(HashSet()) { it.uid }, incoming.games)
                if (fresh.isNotEmpty()) {
                    db.games().insertAll(
                        fresh.map {
                            GameRecord(
                                playedAt = it.playedAt, uid = it.uid, white = it.white,
                                black = it.black, result = it.result, source = it.source,
                                variant = it.variant, moveCount = it.moveCount, pgn = it.pgn,
                                opponentId = it.opponentId, engineElo = it.engineElo, engineColor = it.engineColor,
                            )
                        }
                    )
                }

                StatsStore.raiseTo(context, incoming.puzzlesAttempted, incoming.puzzlesSolved)

                // Les répertoires personnels. Un fichier illisible ou refusé
                // par le validateur est IGNORÉ, jamais fatal : le reste de
                // l'import a déjà été appliqué, et un répertoire abîmé ne doit
                // pas emporter les parties et les révisions avec lui.
                val store = com.chesslab.courses.UserOpeningStore
                val known = store.catalog().mapTo(HashSet()) { it.id }
                var repertoires = 0
                for (entry in TransferMerge.mergeRepertoires(known, incoming.repertoires)) {
                    if (!com.chesslab.courses.UserOpeningStore.isUserCourse(entry.id)) continue
                    val course = runCatching { com.chesslab.courses.CourseRepository.parse(entry.json) }
                        .getOrNull() ?: continue
                    if (course.id != entry.id) continue
                    if (runCatching { store.save(course) }.isSuccess) repertoires++
                }

                // Progression des puzzles et programmes Woodpecker : la mise à
                // jour la plus récente l'emporte, comme la synchro iCloud d'iOS.
                val progressDao = db.puzzleProgress()
                val localProgress = progressDao.all().associate { it.externalId to it.updatedAt }
                val progress = TransferMerge.mergePuzzleProgress(localProgress, incoming.puzzleProgress)
                for (p in progress) {
                    progressDao.put(
                        com.chesslab.puzzles.PuzzleProgress(
                            externalId = p.externalId, successCount = p.successCount,
                            failureCount = p.failureCount, easinessFactor = p.easinessFactor,
                            intervalDays = p.intervalDays, repetitions = p.repetitions,
                            dueAt = p.dueAt, updatedAt = p.updatedAt, theme = p.theme, rating = p.rating,
                            lastOutcome = p.lastOutcome,
                        )
                    )
                }
                val woodpeckerDao = db.woodpecker()
                val localPrograms = woodpeckerDao.all().associate { it.id to it.updatedAt }
                val programs = TransferMerge.mergeWoodpecker(localPrograms, incoming.woodpecker)
                for (w in programs) {
                    woodpeckerDao.put(
                        com.chesslab.puzzles.WoodpeckerProgram(
                            w.id, w.createdAt, w.updatedAt, w.criteria, w.planJson, w.archived,
                        )
                    )
                }

                val guessDao = db.guessAttempts()
                val guessAdded = TransferMerge.mergeGuessAttempts(guessDao.all().mapTo(HashSet()) { it.uid }, incoming.guessAttempts)
                for (g in guessAdded) {
                    guessDao.insert(com.chesslab.guess.GuessAttempt(g.uid, g.gameKey, g.points, g.maxPoints, g.playedAt, g.rightCount, g.masterCount, g.detail))
                }

                incoming.puzzleRating?.let { StatsStore.adoptRating(context, it) }

                // Les jours d'entraînement : la RÉUNION des deux appareils (2.8) — les médailles s'y lisent.
                val daysAdded = com.chesslab.dailysession.TrainingDays.merge(context, incoming.trainingDays)

                // Les puzzles de vos parties (18/12/2026) : les positions qui manquent, les étoiles, et depuis le
                // 22/12/2026 les suppressions. La progression d'un puzzle effacé ou refusé part avec lui : importée
                // plus haut, elle le laisserait compté comme dû et dans les statistiques.
                val ownDao = db.ownPuzzles()
                val own = TransferMerge.mergeOwnPuzzles(
                    ownDao.all(), incoming.ownPuzzles,
                    ownDao.removals().associate { it.fen to it.removedAt }, incoming.ownPuzzleRemovals,
                )
                ownDao.putRemovals(own.removals.map { com.chesslab.puzzles.OwnPuzzleRemoval(it.fen, it.removedAt) })
                if (own.removedUids.isNotEmpty()) ownDao.deleteAll(own.removedUids)
                (own.removedUids + own.refusedUids).takeIf { it.isNotEmpty() }?.let { db.puzzleProgress().deleteAll(it) }
                for (o in own.added) {
                    ownDao.insert(
                        com.chesslab.puzzles.OwnPuzzle(
                            uid = o.uid, fen = o.fen, playedSan = o.playedSan, solution = o.solution, theme = o.theme,
                            rating = o.rating, createdAt = o.createdAt, sourcePgn = o.sourcePgn, starred = o.starred,
                            starredAt = o.starredAt,
                        )
                    )
                }
                for (star in own.stars) ownDao.setStarred(star.uid, star.starred, star.at)

                TransferMerge.Summary(
                    newReviews = added,
                    newGames = fresh.size,
                    positionsAffected = incoming.reviewLog.mapTo(HashSet()) { it.fenKey }.size,
                    newRepertoires = repertoires,
                    puzzlesUpdated = progress.size,
                    woodpeckerUpdated = programs.size,
                    newGuessAttempts = guessAdded.size,
                    newTrainingDays = daysAdded,
                    ownPuzzlesUpdated = own.changes,
                )
            }
        }
}
