package com.chesslab.transfer

import com.chesslab.training.Fsrs
import com.chesslab.training.FsrsCard
import com.chesslab.training.FsrsRating
import com.chesslab.training.OpeningProgress
import com.chesslab.training.OpeningReviewLog

/**
 * La fusion de deux appareils. Logique PURE : aucune base, aucun fichier,
 * aucune horloge — donc vérifiable sur la JVM en quelques millisecondes.
 *
 * ## Pourquoi il n'y a rien à arbitrer
 *
 * On ne fusionne PAS des états, on réunit des ÉVÉNEMENTS. Le journal des
 * révisions est append-only et chaque entrée porte un identifiant tiré au
 * sort : deux journaux se réunissent par simple union, sans qu'aucune ligne
 * n'en contredise une autre. L'état FSRS, lui, n'est pas transporté — il est
 * RECALCULÉ en rejouant le journal fusionné dans l'ordre des dates réelles.
 *
 * Il en découle trois propriétés, et ce sont elles qui font tenir l'ensemble :
 *
 * - **Déterministe** : le résultat ne dépend pas de l'ordre d'arrivée des
 *   fichiers, seulement de la chronologie des révisions.
 * - **Idempotent** : réimporter deux fois le même fichier ne change rien.
 * - **Commutatif** : A puis B donne le même état que B puis A.
 *
 * C'est la stratégie d'`OpeningProgressSync.swift`, dont le transport iCloud
 * n'était qu'un tuyau parmi d'autres.
 */
object TransferMerge {

    /** Ce qu'un import a réellement changé, pour le dire à l'utilisateur. */
    data class Summary(
        val newReviews: Int,
        val newGames: Int,
        val positionsAffected: Int,
        val newRepertoires: Int = 0,
        /** Puzzles dont la progression a été reprise de l'autre appareil. */
        val puzzlesUpdated: Int = 0,
        val woodpeckerUpdated: Int = 0,
        /** Essais de « Devinez le coup » ajoutés. */
        val newGuessAttempts: Int = 0,
        /** Jours d'entraînement repris de l'autre appareil (2.8). */
        val newTrainingDays: Int = 0,
        /** Puzzles de vos parties ajoutés, effacés, ou dont l'étoile a été reprise (18 et 22/12/2026). */
        val ownPuzzlesUpdated: Int = 0,
    ) {
        val isEmpty: Boolean
            get() = newReviews == 0 && newGames == 0 && newRepertoires == 0 &&
                puzzlesUpdated == 0 && woodpeckerUpdated == 0 && newGuessAttempts == 0 && newTrainingDays == 0 &&
                ownPuzzlesUpdated == 0
    }

    /**
     * Réunit deux journaux. Les doublons disparaissent, le tri se fait par
     * date — c'est l'ordre dans lequel FSRS devra les rejouer.
     */
    fun mergeLogs(
        local: List<OpeningReviewLog>,
        incoming: List<TransferFile.LogEntry>,
    ): List<OpeningReviewLog> {
        val known = local.mapTo(HashSet()) { it.uid }
        val merged = ArrayList(local)
        for (entry in incoming) {
            if (!known.add(entry.uid)) continue
            merged += OpeningReviewLog(
                uid = entry.uid,
                fenKey = entry.fenKey,
                ratingRaw = entry.rating,
                reviewedAt = entry.reviewedAt,
                elapsedDays = entry.elapsedDays,
                scheduledDays = entry.scheduledDays,
                stabilityAfter = entry.stabilityAfter,
            )
        }
        return merged.sortedBy { it.reviewedAt }
    }

    /**
     * Reconstruit l'état de chaque position en rejouant son journal.
     *
     * `elapsedDays` et `stabilityAfter` du journal ne sont PAS réutilisés :
     * ils décrivent ce qu'un appareil avait calculé avec sa vision partielle
     * de l'histoire. Après fusion, l'histoire a changé — une révision d'un
     * autre appareil peut s'être intercalée — et seul un rejeu complet donne
     * l'état juste.
     */
    fun replay(log: List<OpeningReviewLog>, fsrs: Fsrs = Fsrs()): Map<String, OpeningProgress> {
        val out = HashMap<String, OpeningProgress>()
        for (entry in log.sortedBy { it.reviewedAt }) {
            val existing = out[entry.fenKey]
            val card = existing?.card ?: FsrsCard.new
            val outcome = fsrs.review(card, FsrsRating.of(entry.ratingRaw), entry.reviewedAt)
            out[entry.fenKey] = (existing ?: OpeningProgress(fenKey = entry.fenKey)).applying(outcome)
        }
        return out
    }

    /** Les parties : union par identifiant, la plus ancienne d'abord. */
    fun mergeGames(
        localUids: Set<String>,
        incoming: List<TransferFile.GameEntry>,
    ): List<TransferFile.GameEntry> =
        incoming.filter { it.uid !in localUids }
            .distinctBy { it.uid }
            .sortedBy { it.playedAt }

    /**
     * Les répertoires à écrire : ceux dont l'identité MANQUE ici.
     *
     * Un répertoire qui existe déjà des deux côtés n'est jamais écrasé — il a
     * pu être modifié ici depuis l'export, et l'import FUSIONNE, il ne
     * remplace pas. L'identité vient du fichier lui-même (`user-<uuid>`,
     * posée à la création), donc elle traverse les appareils : réimporter deux
     * fois le même fichier ne crée pas de doublon.
     */
    fun mergeRepertoires(
        localIds: Set<String>,
        incoming: List<TransferFile.RepertoireEntry>,
    ): List<TransferFile.RepertoireEntry> =
        incoming.filter { it.id !in localIds }
            .distinctBy { it.id }
            .sortedBy { it.name.lowercase() }

    /**
     * Les compteurs de puzzles : le MAXIMUM des deux.
     *
     * Ils ne montent jamais, donc le plus grand est le plus informé. Les
     * additionner compterait deux fois les puzzles résolus avant le premier
     * échange.
     */
    fun mergeCounters(local: Int, incoming: Int): Int = maxOf(local, incoming)

    /**
     * La progression d'un puzzle : la plus RÉCENTE l'emporte (`updatedAt`),
     * comme dans la synchro iCloud d'iOS (`PuzzleProgressSync`). Rend celles
     * à écrire ici ; une égalité garde la locale — réimporter ne change rien.
     */
    fun mergePuzzleProgress(
        local: Map<String, Long>,
        incoming: List<TransferFile.PuzzleProgressEntry>,
    ): List<TransferFile.PuzzleProgressEntry> =
        incoming.groupBy { it.externalId }
            .map { (_, entries) -> entries.maxBy { it.updatedAt } }
            .filter { entry -> local[entry.externalId]?.let { entry.updatedAt > it } ?: true }

    /**
     * Les puzzles de vos parties : ce que l'import doit écrire ici.
     *
     * - **Une position ne donne qu'un puzzle**, comme à l'analyse : un puzzle reçu dont la position existe déjà ici
     *   (sous son identifiant ou sous un autre) n'est pas ajouté.
     * - **L'étoile** (22/12/2026) : le geste le plus RÉCENT l'emporte ([com.chesslab.puzzles.OwnPuzzle.starredAt]),
     *   poser comme retirer — le pendant de `SyncedOwnPuzzle.updatedAt` côté iOS. Deux étoiles SANS date (fichier ou
     *   puzzle d'avant ce champ) se réunissent, comme avant : marqué sur l'un des deux, il l'est après l'import.
     * - **La suppression** (22/12/2026) : une trace (position, date) efface ici le puzzle créé AVANT elle, et refuse
     *   celui du fichier créé avant elle — un vieux fichier ne ramène plus un puzzle effacé. Un puzzle recréé APRÈS
     *   (réanalyse de la partie) est gardé. De deux traces d'une même position, la plus récente reste.
     */
    data class OwnPuzzleMerge(
        val added: List<TransferFile.OwnPuzzleEntry>,
        /** Étoiles à écrire ici : identifiant local, nouvel état, date du geste. */
        val stars: List<Star> = emptyList(),
        /** Puzzles locaux à effacer, avec leur progression. */
        val removedUids: List<String> = emptyList(),
        /** Puzzles du fichier REFUSÉS par une trace : leur progression, déjà importée, doit partir aussi. */
        val refusedUids: List<String> = emptyList(),
        /** Traces à écrire ici (nouvelles, ou plus récentes que les nôtres). */
        val removals: List<TransferFile.OwnPuzzleRemovalEntry> = emptyList(),
    ) {
        data class Star(val uid: String, val starred: Boolean, val at: Long)

        /** Ce que l'utilisateur verra changer : ajouts, étoiles qui basculent, puzzles effacés. */
        val changes: Int get() = added.size + stars.size + removedUids.size
    }

    fun mergeOwnPuzzles(
        local: List<com.chesslab.puzzles.OwnPuzzle>,
        incoming: List<TransferFile.OwnPuzzleEntry>,
        localRemovals: Map<String, Long> = emptyMap(),
        incomingRemovals: List<TransferFile.OwnPuzzleRemovalEntry> = emptyList(),
    ): OwnPuzzleMerge {
        // Les traces des deux côtés, la plus récente par position.
        val removedAt = HashMap(localRemovals)
        val newRemovals = LinkedHashMap<String, Long>()
        for (r in incomingRemovals) {
            if (r.removedAt > (removedAt[r.fen] ?: Long.MIN_VALUE)) {
                removedAt[r.fen] = r.removedAt
                newRemovals[r.fen] = r.removedAt
            }
        }
        fun isRemoved(fen: String, createdAt: Long) = removedAt[fen]?.let { createdAt <= it } ?: false

        val removedUids = local.filter { isRemoved(it.fen, it.createdAt) }.map { it.uid }
        val gone = removedUids.toSet()
        val kept = local.filter { it.uid !in gone }
        val refusedUids = incoming.filter { isRemoved(it.fen, it.createdAt) }.map { it.uid }.distinct()
        val arriving = incoming.filter { !isRemoved(it.fen, it.createdAt) }

        // L'étoile reçue pour une position : le geste le plus récent ; sans aucune date, une étoile suffit.
        val starByFen = arriving.groupBy { it.fen }.mapValues { (_, copies) ->
            val latest = copies.maxBy { it.starredAt }
            if (latest.starredAt > 0) latest.starred to latest.starredAt else copies.any { it.starred } to 0L
        }

        val localByFen = kept.groupBy { it.fen }
        val knownUids = kept.mapTo(HashSet()) { it.uid }
        val seenFens = HashSet<String>()
        val added = ArrayList<TransferFile.OwnPuzzleEntry>()
        val stars = ArrayList<OwnPuzzleMerge.Star>()
        for (entry in arriving.sortedBy { it.createdAt }) {
            val (starred, at) = starByFen.getValue(entry.fen)
            val here = localByFen[entry.fen]
            if (here != null) {
                if (!seenFens.add(entry.fen)) continue
                for (mine in here) {
                    val theirsWins = if (at > 0 || mine.starredAt > 0) at > mine.starredAt else starred && !mine.starred
                    if (theirsWins && starred != mine.starred) stars += OwnPuzzleMerge.Star(mine.uid, starred, at)
                }
                continue
            }
            if (entry.uid in knownUids || !seenFens.add(entry.fen)) continue
            added += entry.copy(starred = starred, starredAt = at)
        }
        return OwnPuzzleMerge(
            added, stars, removedUids, refusedUids,
            newRemovals.map { (fen, at) -> TransferFile.OwnPuzzleRemovalEntry(fen, at) },
        )
    }

    /** Les programmes Woodpecker : même règle, le plus récemment joué l'emporte. */
    /** Les essais de « Devinez le coup » : ceux qui manquent, rien d'autre (jamais modifiés). */
    fun mergeGuessAttempts(
        local: Set<String>,
        incoming: List<TransferFile.GuessAttemptEntry>,
    ): List<TransferFile.GuessAttemptEntry> =
        incoming.distinctBy { it.uid }.filter { it.uid !in local && it.maxPoints > 0 }

    fun mergeWoodpecker(
        local: Map<String, Long>,
        incoming: List<TransferFile.WoodpeckerEntry>,
    ): List<TransferFile.WoodpeckerEntry> =
        incoming.groupBy { it.id }
            .map { (_, entries) -> entries.maxBy { it.updatedAt } }
            .filter { entry -> local[entry.id]?.let { entry.updatedAt > it } ?: true }
}
