package com.chesslab.puzzles

import androidx.room.ColumnInfo
import androidx.room.Dao
import androidx.room.Entity
import androidx.room.Insert
import androidx.room.PrimaryKey
import androidx.room.Query

/**
 * Un puzzle tiré d'UNE DE VOS PARTIES : la position d'avant une faute, et le
 * coup qu'il fallait jouer. Pendant du `Puzzle` iOS de source `ownGames`.
 *
 * Ce sont les puzzles qui valent le plus : la position est déjà arrivée sur
 * votre échiquier, et l'erreur est la vôtre. La bibliothèque Lichess, elle,
 * propose des positions d'inconnus.
 */
@Entity(tableName = "own_puzzles")
data class OwnPuzzle(
    @PrimaryKey val uid: String,
    val fen: String,
    /** Le coup réellement joué, en SAN : ce qu'il ne fallait pas faire. */
    val playedSan: String,
    /** La solution, en LAN, séparée par des espaces. */
    val solution: String,
    val theme: String,
    val rating: Int,
    val createdAt: Long,
    /** Le PGN de la partie d'où il sort, pour pouvoir y retourner. */
    val sourcePgn: String,
    /**
     * Marqué d'une étoile, pour le travailler à part (« Tous mes puzzles », 18/12/2026, demande de Mohammed).
     * Pendant de `Puzzle.isStarred`. Voyage avec le puzzle dans le `.clab` (`TransferFile.ownPuzzles`), où l'étoile
     * se réunit : marqué sur l'un des deux appareils, il l'est après l'import.
     */
    @ColumnInfo(defaultValue = "0") val starred: Boolean = false,
    /**
     * Quand l'étoile a été posée ou retirée pour la dernière fois (22/12/2026) ; 0 = jamais touchée depuis que ce
     * champ existe. C'est lui qui laisse le `.clab` porter un RETRAIT d'étoile : à l'import, la date la plus récente
     * l'emporte (`TransferMerge.mergeOwnPuzzles`), comme `SyncedOwnPuzzle.updatedAt` côté iOS.
     */
    @ColumnInfo(defaultValue = "0") val starredAt: Long = 0,
) {
    /** Vers la forme que l'écran de résolution sait déjà jouer. */
    fun toPuzzle(): Puzzle = Puzzle(
        id = uid,
        fen = fen,
        solution = solution.split(" ").filter { it.isNotEmpty() },
        theme = theme,
        rating = rating,
        // Calculée sur la FEN, comme iOS le fait à la création : sans phase,
        // un filtre de phase excluait TOUS les puzzles maison.
        phase = GamePhase.classify(fen).raw,
        sourcePgn = sourcePgn.ifBlank { null },
        isOwnGame = true,
    )
}

/**
 * La trace d'un puzzle SUPPRIMÉ (22/12/2026) : sa position et la date. Sans elle, importer un `.clab` qui contient
 * encore le puzzle le faisait revenir. La trace voyage dans le fichier et s'applique là où le puzzle date d'AVANT
 * la suppression ; un puzzle recréé depuis (réanalyse de la partie) est plus récent qu'elle, donc gardé. Pendant de
 * `SyncedOwnPuzzle.removed` côté iOS.
 */
@Entity(tableName = "own_puzzle_removals")
data class OwnPuzzleRemoval(
    @PrimaryKey val fen: String,
    val removedAt: Long,
)

@Dao
interface OwnPuzzleDao {
    @Query("SELECT * FROM own_puzzles ORDER BY createdAt DESC")
    suspend fun all(): List<OwnPuzzle>

    @Query("SELECT COUNT(*) FROM own_puzzles")
    suspend fun count(): Int

    /** La même position ne donne qu'un puzzle : deux revues d'une partie ne doivent pas la doubler. */
    @Query("SELECT COUNT(*) FROM own_puzzles WHERE fen = :fen")
    suspend fun countFor(fen: String): Int

    @Insert
    suspend fun insert(puzzle: OwnPuzzle)

    @Query("DELETE FROM own_puzzles")
    suspend fun clear()

    /** [at] date le geste : c'est elle qui départage deux appareils à l'import d'un `.clab`. */
    @Query("UPDATE own_puzzles SET starred = :starred, starredAt = :at WHERE uid = :uid")
    suspend fun setStarred(uid: String, starred: Boolean, at: Long)

    @Query("SELECT * FROM own_puzzle_removals")
    suspend fun removals(): List<OwnPuzzleRemoval>

    @Insert(onConflict = androidx.room.OnConflictStrategy.REPLACE)
    suspend fun putRemovals(removals: List<OwnPuzzleRemoval>)

    @Query("DELETE FROM own_puzzle_removals")
    suspend fun clearRemovals()

    @Query("DELETE FROM own_puzzles WHERE uid IN (:uids)")
    suspend fun deleteAll(uids: List<String>)
}
