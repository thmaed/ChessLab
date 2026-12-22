package com.chesslab.transfer

import com.chesslab.training.Fsrs
import com.chesslab.training.FsrsRating
import com.chesslab.training.OpeningReviewLog
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * La fusion entre appareils.
 *
 * Ce fichier ne vérifie pas des valeurs : il vérifie les trois PROPRIÉTÉS sur
 * lesquelles tout repose — déterminisme, idempotence, commutativité. Si elles
 * tiennent, deux appareils ne peuvent pas diverger ; si l'une cède, ils le
 * feront un jour, en silence, sur la donnée la plus douloureuse à perdre.
 */
class TransferMergeTest {

    private val t0 = 1_700_000_000_000L
    private val jour = Fsrs.DAY_MS

    private fun local(uid: String, fen: String, rating: Int, at: Long) =
        OpeningReviewLog(uid, fen, rating, at, 0.0, 1.0, 1.0)

    private fun incoming(uid: String, fen: String, rating: Int, at: Long) =
        TransferFile.LogEntry(uid, fen, rating, at, 0.0, 1.0, 1.0)

    private val e4 = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -"
    private val e5 = "rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq -"

    // MARK: Union du journal

    @Test fun `les deux journaux se réunissent`() {
        val merged = TransferMerge.mergeLogs(
            listOf(local("a", e4, 3, t0)),
            listOf(incoming("b", e5, 2, t0 + jour)),
        )
        assertEquals(listOf("a", "b"), merged.map { it.uid })
    }

    @Test fun `une entrée déjà connue n'est pas ajoutée deux fois`() {
        val merged = TransferMerge.mergeLogs(
            listOf(local("a", e4, 3, t0)),
            listOf(incoming("a", e4, 3, t0), incoming("b", e5, 3, t0 + jour)),
        )
        assertEquals(2, merged.size)
    }

    @Test fun `le journal fusionné est trié par date, pas par provenance`() {
        val merged = TransferMerge.mergeLogs(
            listOf(local("tard", e4, 3, t0 + 10 * jour)),
            listOf(incoming("tôt", e4, 3, t0)),
        )
        assertEquals(listOf("tôt", "tard"), merged.map { it.uid })
    }

    // MARK: Les trois propriétés

    @Test fun `la fusion est IDEMPOTENTE — réimporter ne change rien`() {
        val mine = listOf(local("a", e4, 3, t0), local("b", e5, 1, t0 + jour))
        val file = mine.map { incoming(it.uid, it.fenKey, it.ratingRaw, it.reviewedAt) }

        val once = TransferMerge.mergeLogs(mine, file)
        val twice = TransferMerge.mergeLogs(once, file)
        assertEquals(once.map { it.uid }, twice.map { it.uid })
        assertEquals(TransferMerge.replay(once).keys, TransferMerge.replay(twice).keys)
    }

    @Test fun `la fusion est COMMUTATIVE — A puis B vaut B puis A`() {
        val a = listOf(local("a1", e4, 3, t0), local("a2", e4, 2, t0 + 3 * jour))
        val b = listOf(local("b1", e4, 1, t0 + jour), local("b2", e5, 4, t0 + 2 * jour))
        fun asFile(l: List<OpeningReviewLog>) =
            l.map { incoming(it.uid, it.fenKey, it.ratingRaw, it.reviewedAt) }

        val ab = TransferMerge.replay(TransferMerge.mergeLogs(a, asFile(b)))
        val ba = TransferMerge.replay(TransferMerge.mergeLogs(b, asFile(a)))

        assertEquals(ab.keys, ba.keys)
        for (key in ab.keys) {
            val x = ab.getValue(key)
            val y = ba.getValue(key)
            assertEquals("stabilité de $key", x.stability, y.stability, 1e-9)
            assertEquals("difficulté de $key", x.difficulty, y.difficulty, 1e-9)
            assertEquals("répétitions de $key", x.reps, y.reps)
            assertEquals("échéance de $key", x.dueAt, y.dueAt)
        }
    }

    @Test fun `le rejeu est DÉTERMINISTE — l'ordre d'arrivée ne compte pas`() {
        val entries = listOf(
            local("1", e4, 3, t0),
            local("2", e4, 1, t0 + 2 * jour),
            local("3", e4, 4, t0 + 9 * jour),
        )
        val straight = TransferMerge.replay(entries).getValue(e4)
        val shuffled = TransferMerge.replay(entries.reversed()).getValue(e4)
        assertEquals(straight.stability, shuffled.stability, 1e-9)
        assertEquals(straight.reps, shuffled.reps)
    }

    // MARK: Ce que le rejeu corrige

    @Test fun `une révision intercalée change l'état, et c'est le but`() {
        // L'appareil A ne connaissait que sa révision ; B en avait une AVANT.
        // Rejouer avec les deux donne un état différent de celui que A avait
        // calculé seul — c'est exactement la raison pour laquelle on ne
        // transporte pas l'état.
        val seul = TransferMerge.replay(listOf(local("a", e4, 3, t0 + 5 * jour))).getValue(e4)
        val ensemble = TransferMerge.replay(
            listOf(local("b", e4, 3, t0), local("a", e4, 3, t0 + 5 * jour))
        ).getValue(e4)
        assertEquals(1, seul.reps)
        assertEquals(2, ensemble.reps)
        assertTrue("la position est mieux ancrée après deux révisions",
            ensemble.stability > seul.stability)
    }

    @Test fun `une position jamais révisée n'apparaît pas`() {
        assertTrue(TransferMerge.replay(emptyList()).isEmpty())
    }

    @Test fun `l'état rejoué porte la première rencontre et la dernière révision`() {
        val state = TransferMerge.replay(
            listOf(local("a", e4, 3, t0), local("b", e4, 3, t0 + 4 * jour))
        ).getValue(e4)
        assertEquals(t0, state.firstSeenAt)
        assertEquals(t0 + 4 * jour, state.lastReviewedAt)
        assertNotNull(state.dueAt)
    }

    // MARK: Parties et compteurs

    @Test fun `seules les parties inconnues sont retenues`() {
        val mine = setOf("g1")
        val file = listOf(
            TransferFile.GameEntry("g1", t0, "Vous", "Lena", "1-0", "engine", null, 40, "…"),
            TransferFile.GameEntry("g2", t0 - jour, "Vous", "Nils", "0-1", "engine", null, 30, "…"),
        )
        val kept = TransferMerge.mergeGames(mine, file)
        assertEquals(listOf("g2"), kept.map { it.uid })
    }

    @Test fun `les compteurs prennent le maximum, jamais la somme`() {
        // Additionner compterait deux fois ce qui a été résolu avant l'échange.
        assertEquals(12, TransferMerge.mergeCounters(12, 9))
        assertEquals(12, TransferMerge.mergeCounters(9, 12))
    }

    // MARK: Le format

    @Test fun `un fichier écrit puis relu rend exactement la même chose`() {
        val file = TransferFile(
            exportedAt = t0, device = "Pixel 7",
            reviewLog = listOf(TransferFile.LogEntry("a", e4, 3, t0, 0.5, 1.0, 3.17)),
            games = listOf(TransferFile.GameEntry("g", t0, "Vous", "Lena", "1-0", "engine", null, 40, "1. e4 e5")),
            puzzlesAttempted = 12, puzzlesSolved = 9,
            repertoires = listOf(
                TransferFile.RepertoireEntry("user-1", "Ma Scandinave", "{\"id\":\"user-1\"}")
            ),
            guessAttempts = listOf(
                TransferFile.GuessAttemptEntry("ga", "cc45526d7f378f3b", 14, 18, t0),
                TransferFile.GuessAttemptEntry("gb", "0123456789abcdef", 5, 6, t0, 1, 1, "mBwI"),
            ),
        )
        val back = TransferFile.decode(TransferFile.encode(file)).getOrThrow()
        assertEquals(file, back)
    }

    /** « Devinez le coup » (28/11/2026) : les essais inconnus s'ajoutent, les connus ne doublent pas. */
    @Test fun `seuls les essais de devinez le coup inconnus sont retenus`() {
        val incoming = listOf(
            TransferFile.GuessAttemptEntry("a", "k", 3, 6, t0),
            TransferFile.GuessAttemptEntry("b", "k", 6, 6, t0),
            TransferFile.GuessAttemptEntry("b", "k", 6, 6, t0),
            TransferFile.GuessAttemptEntry("c", "k", 0, 0, t0),
        )
        assertEquals(listOf("b"), TransferMerge.mergeGuessAttempts(setOf("a"), incoming).map { it.uid })
    }

    /**
     * Les répertoires personnels voyagent, et l'identité vient du fichier de
     * cours lui-même : un répertoire déjà là n'est JAMAIS écrasé — il a pu
     * être modifié depuis l'export, et l'import fusionne, il ne remplace pas.
     */
    @Test fun `seuls les repertoires inconnus sont retenus`() {
        val incoming = listOf(
            TransferFile.RepertoireEntry("user-2", "Zoukertort", "{}"),
            TransferFile.RepertoireEntry("user-1", "Ma Scandinave", "{}"),
            TransferFile.RepertoireEntry("user-1", "Doublon", "{}"),
        )
        val kept = TransferMerge.mergeRepertoires(setOf("user-2"), incoming)
        assertEquals(listOf("user-1"), kept.map { it.id })
        // Rien de neuf : la fusion est idempotente.
        assertEquals(emptyList<String>(), TransferMerge.mergeRepertoires(setOf("user-1", "user-2"), incoming).map { it.id })
    }

    /** Un fichier d'une version antérieure n'a pas de répertoires — et c'est bien. */
    @Test fun `un fichier sans repertoires se lit sans en inventer`() {
        val old = TransferFile(exportedAt = t0, device = "x", reviewLog = emptyList(), games = emptyList(), puzzlesAttempted = 0, puzzlesSolved = 0)
        assertEquals(emptyList<TransferFile.RepertoireEntry>(), TransferFile.decode(TransferFile.encode(old)).getOrThrow().repertoires)
    }

    @Test fun `un fichier étranger est refusé sans lever`() {
        val failure = TransferFile.decode("{\"hello\":1}").exceptionOrNull()
        assertTrue(failure is TransferFile.DecodeError)
        assertEquals(TransferFile.Companion.Failure.NotOurs,
            (failure as TransferFile.DecodeError).failure)
    }

    @Test fun `du texte qui n'est pas du JSON est refusé sans lever`() {
        assertTrue(TransferFile.decode("ceci n'est pas un fichier").isFailure)
    }

    @Test fun `un fichier d'une version future est refusé, et le dit`() {
        val text = TransferFile.encode(
            TransferFile(t0, "x", emptyList(), emptyList(), 0, 0)
        ).replace("\"version\":1", "\"version\":99")
        val failure = TransferFile.decode(text).exceptionOrNull() as TransferFile.DecodeError
        assertEquals(TransferFile.Companion.Failure.TooNew(99), failure.failure)
    }

    @Test fun `une entrée sans identifiant est ignorée plutôt que de tout perdre`() {
        val text = """{"format":"chesslab-transfer","version":1,"reviewLog":[
            {"fen":"$e4","rating":3,"at":$t0},
            {"uid":"bon","fen":"$e4","rating":3,"at":$t0}]}"""
        val file = TransferFile.decode(text).getOrThrow()
        assertEquals(listOf("bon"), file.reviewLog.map { it.uid })
    }

    // MARK: Puzzles et Woodpecker (24/10/2026)

    private fun progress(id: String, updatedAt: Long, failures: Int = 0) = TransferFile.PuzzleProgressEntry(
        externalId = id, successCount = 1, failureCount = failures, easinessFactor = 2.5,
        intervalDays = 1, repetitions = 0, dueAt = updatedAt + 86_400_000, updatedAt = updatedAt,
        theme = "fork", rating = 1500,
    )

    @Test fun `l'issue d'un puzzle voyage dans le fichier, et son absence se lit null`() {
        val file = TransferFile(
            exportedAt = 1, device = "Galaxy", reviewLog = emptyList(), games = emptyList(),
            puzzlesAttempted = 0, puzzlesSolved = 0,
            puzzleProgress = listOf(progress("partiel", 1_000).copy(lastOutcome = 1), progress("ancien", 2_000)),
            woodpecker = emptyList(),
        )
        val back = TransferFile.decode(TransferFile.encode(file)).getOrThrow()
        assertEquals(1, back.puzzleProgress.first { it.externalId == "partiel" }.lastOutcome)
        assertEquals(null, back.puzzleProgress.first { it.externalId == "ancien" }.lastOutcome)
    }

    @Test fun `les jours d'entraînement voyagent dans le fichier, et un ancien fichier n'en a pas`() {
        val file = TransferFile(
            exportedAt = 1, device = "Galaxy", reviewLog = emptyList(), games = emptyList(),
            puzzlesAttempted = 0, puzzlesSolved = 0,
            trainingDays = listOf("2026-12-08", "2026-12-09", "2026-12-10"),
        )
        val text = TransferFile.encode(file)
        assertEquals(listOf("2026-12-08", "2026-12-09", "2026-12-10"), TransferFile.decode(text).getOrThrow().trainingDays)
        // Un fichier écrit avant la 2.8 : pas de champ, pas d'erreur.
        val old = org.json.JSONObject(text).apply { remove("trainingDays") }.toString()
        assertEquals(emptyList<String>(), TransferFile.decode(old).getOrThrow().trainingDays)
    }

    @Test fun `les jours de deux appareils se réunissent, sans les clés illisibles`() {
        val merged = com.chesslab.dailysession.TrainingDays.merged(
            setOf("2026-12-09", "2026-12-10"), listOf("2026-12-08", "2026-12-09", "n'importe quoi", ""),
        )
        assertEquals(setOf("2026-12-08", "2026-12-09", "2026-12-10"), merged)
        // La série se relit sur la réunion : trois jours de suite, la médaille de bronze.
        val history = com.chesslab.dailysession.MedalHistory.compute(
            merged, java.time.LocalDate.of(2026, 12, 10).atTime(12, 0).atZone(java.time.ZoneId.of("Europe/Zurich")).toInstant().toEpochMilli(),
            java.time.ZoneId.of("Europe/Zurich"),
        )
        assertEquals(1, history.entry(com.chesslab.dailysession.StreakMedal.bronze).count)
    }

    @Test fun `la progression d'un puzzle la plus récente l'emporte`() {
        val local = mapOf("a" to 100L, "b" to 300L)
        val incoming = listOf(progress("a", 200), progress("b", 200), progress("c", 50))
        val written = TransferMerge.mergePuzzleProgress(local, incoming).map { it.externalId }.toSet()
        assertEquals(setOf("a", "c"), written)
    }

    @Test fun `réimporter la même progression ne change rien`() {
        val incoming = listOf(progress("a", 200))
        assertTrue(TransferMerge.mergePuzzleProgress(mapOf("a" to 200L), incoming).isEmpty())
    }

    @Test fun `un programme Woodpecker plus récemment joué l'emporte`() {
        fun program(id: String, at: Long) = TransferFile.WoodpeckerEntry(id, 0, at, "10 puzzles", "{}", false)
        val written = TransferMerge.mergeWoodpecker(
            mapOf("p" to 500L), listOf(program("p", 400), program("q", 10), program("q", 20)),
        )
        assertEquals(listOf("q" to 20L), written.map { it.id to it.updatedAt })
    }

    @Test fun `progression et programmes survivent à l'écriture puis la relecture`() {
        val file = TransferFile(
            exportedAt = 1, device = "Galaxy", reviewLog = emptyList(), games = emptyList(),
            puzzlesAttempted = 3, puzzlesSolved = 2,
            puzzleProgress = listOf(progress("abc12", 1_000, failures = 1), progress("maison", 2_000).copy(dueAt = null)),
            woodpecker = listOf(TransferFile.WoodpeckerEntry("w1", 5, 6, "25 puzzles · Fourchette", "{\"items\":[]}", true)),
        )
        val back = TransferFile.decode(TransferFile.encode(file)).getOrThrow()
        assertEquals(file.puzzleProgress, back.puzzleProgress)
        assertEquals(file.woodpecker, back.woodpecker)
    }

    @Test fun `un fichier d'avant le 24 octobre se lit sans progression ni programme`() {
        val old = """{"format":"chesslab-transfer","version":1,"reviewLog":[],"games":[]}"""
        val file = TransferFile.decode(old).getOrThrow()
        assertTrue(file.puzzleProgress.isEmpty())
        assertTrue(file.woodpecker.isEmpty())
    }

    // MARK: les puzzles de vos parties (18/12/2026)

    private val mat = "7k/6pp/8/8/8/8/8/RR4K1 w - - 0 1"
    private val autre = "6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1"

    private fun ownLocal(uid: String, fen: String, starred: Boolean = false, at: Long = t0, starredAt: Long = 0) =
        com.chesslab.puzzles.OwnPuzzle(uid, fen, "Ra2", "a1a8", "mate", 0, at, "", starred, starredAt)

    private fun ownIncoming(uid: String, fen: String, starred: Boolean = false, at: Long = t0, starredAt: Long = 0) =
        TransferFile.OwnPuzzleEntry(uid, fen, "Ra2", "a1a8", "mate", 0, at, "", starred, starredAt)

    private fun removal(fen: String, at: Long) = TransferFile.OwnPuzzleRemovalEntry(fen, at)

    @Test fun unPuzzleQuiManqueEstAjouteAvecSonEtoile() {
        val merge = TransferMerge.mergeOwnPuzzles(emptyList(), listOf(ownIncoming("a", mat, starred = true)))
        assertEquals(listOf("a"), merge.added.map { it.uid })
        assertTrue(merge.added.single().starred)
        assertTrue(merge.stars.isEmpty())
    }

    @Test fun unePositionDejaLaNestPasDoubleeMaisSonEtoilePasse() {
        val merge = TransferMerge.mergeOwnPuzzles(
            listOf(ownLocal("ici", mat)),
            listOf(ownIncoming("ailleurs", mat, starred = true), ownIncoming("ici", mat)),
        )
        assertTrue(merge.added.isEmpty())
        assertEquals(listOf(TransferMerge.OwnPuzzleMerge.Star("ici", true, 0)), merge.stars)
    }

    /** Deux états SANS date (fichier ou puzzle d'avant le 22/12/2026) : l'étoile se réunit, son absence ne dit rien. */
    @Test fun sansDateRetirerLEtoileAilleursNeLEnlevePasIci() {
        val merge = TransferMerge.mergeOwnPuzzles(listOf(ownLocal("ici", mat, starred = true)), listOf(ownIncoming("ici", mat)))
        assertTrue(merge.added.isEmpty() && merge.stars.isEmpty())
    }

    @Test fun unRetraitDEtoilePlusRecentLEmporte() {
        val merge = TransferMerge.mergeOwnPuzzles(
            listOf(ownLocal("ici", mat, starred = true, starredAt = t0 + 10)),
            listOf(ownIncoming("ailleurs", mat, starred = false, starredAt = t0 + 20)),
        )
        assertEquals(listOf(TransferMerge.OwnPuzzleMerge.Star("ici", false, t0 + 20)), merge.stars)
    }

    /** Une étoile posée avant ce champ (sans date) cède devant un retrait daté. */
    @Test fun unRetraitDateLEmporteSurUneEtoileSansDate() {
        val merge = TransferMerge.mergeOwnPuzzles(
            listOf(ownLocal("ici", mat, starred = true)),
            listOf(ownIncoming("ici", mat, starred = false, starredAt = t0 + 20)),
        )
        assertEquals(listOf(TransferMerge.OwnPuzzleMerge.Star("ici", false, t0 + 20)), merge.stars)
    }

    @Test fun unGesteLocalPlusRecentReste() {
        val local = listOf(ownLocal("ici", mat, starred = false, starredAt = t0 + 30))
        val dated = TransferMerge.mergeOwnPuzzles(local, listOf(ownIncoming("ici", mat, starred = true, starredAt = t0 + 20)))
        assertTrue(dated.stars.isEmpty())
        // Un vieux fichier, sans date, ne remet pas l'étoile qu'on a retirée ici.
        val undated = TransferMerge.mergeOwnPuzzles(local, listOf(ownIncoming("ici", mat, starred = true)))
        assertTrue(undated.stars.isEmpty())
    }

    @Test fun deuxCopiesRecuesDUnePositionNeDonnentQuUnPuzzle() {
        val merge = TransferMerge.mergeOwnPuzzles(
            emptyList(),
            listOf(ownIncoming("b", mat, at = t0 + 1), ownIncoming("a", mat, starred = true, at = t0), ownIncoming("c", autre)),
        )
        assertEquals(listOf("a", "c"), merge.added.map { it.uid }.sorted())
        assertTrue(merge.added.first { it.fen == mat }.starred)
    }

    @Test fun reimporterNeChangeRien() {
        val local = listOf(ownLocal("a", mat, starred = true, starredAt = t0 + 5), ownLocal("c", autre))
        val merge = TransferMerge.mergeOwnPuzzles(
            local,
            listOf(ownIncoming("a", mat, starred = true, starredAt = t0 + 5), ownIncoming("c", autre)),
            mapOf("x" to t0), listOf(removal("x", t0)),
        )
        assertEquals(0, merge.changes)
        assertTrue(merge.removals.isEmpty())
    }

    // MARK: la suppression voyage (22/12/2026)

    @Test fun uneSuppressionRecueEffaceLePuzzlePlusAncien() {
        val merge = TransferMerge.mergeOwnPuzzles(
            listOf(ownLocal("ici", mat), ownLocal("reste", autre)), emptyList(),
            incomingRemovals = listOf(removal(mat, t0 + 5)),
        )
        assertEquals(listOf("ici"), merge.removedUids)
        assertEquals(listOf(removal(mat, t0 + 5)), merge.removals)
        assertEquals(1, merge.changes)
    }

    @Test fun unPuzzleRecreeApresLaSuppressionEstGarde() {
        val merge = TransferMerge.mergeOwnPuzzles(
            listOf(ownLocal("recree", mat, at = t0 + 10)), emptyList(),
            incomingRemovals = listOf(removal(mat, t0 + 5)),
        )
        assertTrue(merge.removedUids.isEmpty())
        // La trace est gardée quand même : elle protège d'un fichier encore plus ancien.
        assertEquals(listOf(removal(mat, t0 + 5)), merge.removals)
    }

    @Test fun unVieuxFichierNeRamenePasUnPuzzleEfface() {
        val merge = TransferMerge.mergeOwnPuzzles(
            emptyList(), listOf(ownIncoming("a", mat), ownIncoming("c", autre)),
            localRemovals = mapOf(mat to t0 + 5),
        )
        assertEquals(listOf("c"), merge.added.map { it.uid })
        assertEquals(listOf("a"), merge.refusedUids)
    }

    @Test fun unPuzzleDuFichierRecreeApresLaTraceEstAjoute() {
        val merge = TransferMerge.mergeOwnPuzzles(
            emptyList(), listOf(ownIncoming("a", mat, at = t0 + 9)),
            localRemovals = mapOf(mat to t0 + 5),
        )
        assertEquals(listOf("a"), merge.added.map { it.uid })
        assertTrue(merge.refusedUids.isEmpty())
    }

    @Test fun deDeuxTracesLaPlusRecenteReste() {
        val older = TransferMerge.mergeOwnPuzzles(emptyList(), emptyList(), mapOf(mat to t0 + 5), listOf(removal(mat, t0 + 2)))
        assertTrue(older.removals.isEmpty())
        val newer = TransferMerge.mergeOwnPuzzles(emptyList(), emptyList(), mapOf(mat to t0 + 5), listOf(removal(mat, t0 + 8)))
        assertEquals(listOf(removal(mat, t0 + 8)), newer.removals)
    }

    @Test fun lesPuzzlesDeVosPartiesFontLAllerRetour() {
        val file = TransferFile(
            exportedAt = t0, device = "test", reviewLog = emptyList(), games = emptyList(),
            puzzlesAttempted = 0, puzzlesSolved = 0,
            ownPuzzles = listOf(
                TransferFile.OwnPuzzleEntry("a", mat, "Ra2", "a1a8 h8g8", "mate", 0, t0, "[White \"Moi\"]\n\n1. e4 *", true, t0 + 3),
            ),
            ownPuzzleRemovals = listOf(removal(autre, t0 + 7)),
        )
        val back = TransferFile.decode(TransferFile.encode(file)).getOrThrow()
        assertEquals(file.ownPuzzles, back.ownPuzzles)
        assertEquals(file.ownPuzzleRemovals, back.ownPuzzleRemovals)
        val old = file.copy(ownPuzzles = emptyList(), ownPuzzleRemovals = emptyList())
        val oldBack = TransferFile.decode(TransferFile.encode(old)).getOrThrow()
        assertTrue(oldBack.ownPuzzles.isEmpty() && oldBack.ownPuzzleRemovals.isEmpty())
    }

    /** Un fichier du 18/12/2026 : puzzles sans date d'étoile, pas de traces. */
    @Test fun unFichierDAvantSeLitSansDateNiTrace() {
        val old = """{"format":"chesslab-transfer","version":1,"reviewLog":[],"games":[],"ownPuzzles":[{"uid":"a","fen":"$mat","played":"Ra2","solution":"a1a8","theme":"mate","rating":0,"createdAt":5,"pgn":"","starred":true}]}"""
        val file = TransferFile.decode(old).getOrThrow()
        assertEquals(0L, file.ownPuzzles.single().starredAt)
        assertTrue(file.ownPuzzles.single().starred)
        assertTrue(file.ownPuzzleRemovals.isEmpty())
    }
}
