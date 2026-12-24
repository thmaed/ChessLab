package com.chesslab.puzzles

import android.content.res.AssetManager
import android.util.JsonReader
import kotlin.random.Random
import androidx.annotation.StringRes
import com.chesslab.R

/** Un puzzle de la bibliothèque Lichess embarquée. */
data class Puzzle(
    val id: String,
    val fen: String,
    val solution: List<String>,
    val theme: String,
    val rating: Int,
    val phase: String?,
    /**
     * Le PGN de la partie D'OÙ vient le puzzle, pour les puzzles maison :
     * revoir la faute dans son contexte vaut mieux que la revoir seule.
     * `null` pour les 106 094 puzzles de Lichess, qui n'ont pas de partie.
     */
    val sourcePgn: String? = null,
    /**
     * Le coup de PRÉPARATION d'un puzzle importé, en LAN : le coup adverse déjà
     * joué dans [fen] avant que le puzzle ne commence (convention Lichess). Sert
     * à le MONTRER sur le plateau — « qu'est-ce qui a changé ? ». `null` pour
     * tous les autres puzzles.
     */
    val setup: String? = null,
    /** Un puzzle tiré de VOS parties : seuls ceux-là ont une jauge de maîtrise (voir [PuzzleMastery]). */
    val isOwnGame: Boolean = false,
) {
    /** Le thème en toutes lettres. Repris de `PuzzleTheme.label`. */
    @get:StringRes
    val themeLabel: Int
        get() = when (theme) {
            "checkmate" -> R.string.theme_mate
            "hangingPiece" -> R.string.theme_hanging
            "fork" -> R.string.theme_fork
            "pin" -> R.string.theme_pin
            "skewer" -> R.string.theme_skewer
            "discoveredAttack" -> R.string.theme_discovered
            "sacrifice" -> R.string.theme_sacrifice
            else -> R.string.theme_tactic
        }
}

/**
 * Lit la bibliothèque de puzzles.
 *
 * **Pourquoi en flux et non d'un bloc.** L'app iOS décode les 106 094 entrées
 * en mémoire d'un coup ; sur un téléphone d'entrée de gamme, ce serait des
 * dizaines de mégaoctets d'objets pour n'en montrer que quelques-uns. On lit
 * donc le fichier en flux et on n'en retient qu'un échantillon, par
 * échantillonnage « de réservoir » : une seule passe, mémoire constante, et un
 * tirage réellement uniforme sur tout le corpus.
 */
object PuzzleRepository {

    private const val ASSET = "lichess_puzzles.json"

    fun sample(
        assets: AssetManager,
        count: Int,
        ratings: IntRange = 0..4000,
        /** `null` = tous les thèmes. */
        theme: String? = null,
        /** `null` = toutes les phases. */
        phase: String? = null,
        /** Des puzzles déjà filtrés à verser au même tirage (vos puzzles maison). */
        extra: List<Puzzle> = emptyList(),
        /**
         * Identifiants à ÉCARTER : ceux dont l'échéance n'est pas venue, ceux déjà servis dans la séance. iOS ne tire
         * que des puzzles dus (`PuzzleSessionDrawer.predicate`, `(dueDate ?? distantPast) <= now`).
         */
        skip: Set<String> = emptySet(),
        /**
         * Identifiants déjà JOUÉS au moins une fois : ils ne viennent qu'après ceux qu'on n'a jamais joués, comme
         * iOS (`drawNext` : « jamais ouverts d'abord »). Écart mineur : iOS marque un puzzle à sa première
         * PRÉSENTATION (`firstOpenedAt`), Android à sa première RÉPONSE (une ligne de progression).
         */
        answered: Set<String> = emptySet(),
        random: Random = Random.Default,
    ): List<Puzzle> {
        // Deux réservoirs, une seule passe : les jamais joués, et les déjà joués (dus) qui ne servent qu'à compléter.
        val fresh = Reservoir(count, random)
        val replayed = Reservoir(if (answered.isEmpty()) 0 else count, random)
        fun offer(puzzle: Puzzle) {
            if (puzzle.id in skip) return
            if (puzzle.id in answered) replayed.offer(puzzle) else fresh.offer(puzzle)
        }

        assets.open(ASSET).reader().use { stream ->
            JsonReader(stream).use { json ->
                json.beginArray()
                while (json.hasNext()) {
                    val puzzle = readPuzzle(json) ?: continue
                    if (puzzle.rating !in ratings) continue
                    if (theme != null && puzzle.theme != theme) continue
                    if (phase != null && puzzle.phase != phase) continue

                    offer(puzzle)
                }
                json.endArray()
            }
        }
        // Les puzzles maison entrent au MÊME tirage que la bibliothèque, et
        // non en tête : « Toutes » tire uniformément dans l'ensemble, comme
        // iOS — un choix explicite « Mes parties » existe pour les retrouver.
        extra.forEach(::offer)
        // Dans le DÉSORDRE (23/12/2026) : iOS tire au hasard à chaque puzzle ; Android rendait le lot trié par cote
        // croissante. Un réservoir garde l'ordre du fichier pour ses premières entrées : on le bat.
        val first = fresh.items.shuffled(random)
        return first + replayed.items.shuffled(random).take(count - first.size)
    }

    /** Échantillonnage « de réservoir » : une passe, mémoire constante, tirage uniforme. */
    private class Reservoir(private val capacity: Int, private val random: Random) {
        val items = ArrayList<Puzzle>(capacity)
        private var seen = 0
        fun offer(puzzle: Puzzle) {
            if (capacity == 0) return
            seen++
            if (items.size < capacity) {
                items += puzzle
            } else {
                val slot = random.nextInt(seen)
                if (slot < capacity) items[slot] = puzzle
            }
        }
    }

    /**
     * Combien de puzzles de la bibliothèque correspondent — le compte qu'affiche
     * « Série sur mesure » avant de lancer (28/10/2026), pendant de
     * `PuzzleSessionDrawer.count` (iOS, qui compte en base).
     *
     * Relire 23 Mo à chaque puce touchée serait trop lent : la première demande
     * construit un INDEX compact — cote, thème et phase tassés dans un entier par
     * puzzle, un demi-mégaoctet pour 130 000 — et les suivantes y comptent.
     */
    fun count(assets: AssetManager, ratings: IntRange, theme: String?, phase: String?): Int {
        val packed = index ?: buildIndex(assets).also { index = it }
        val themeCode = theme?.let { THEMES.indexOf(it) }
        val phaseCode = phase?.let { PHASES.indexOf(it) }
        var n = 0
        for (entry in packed) {
            val rating = entry ushr 8
            if (rating !in ratings) continue
            if (themeCode != null && (entry ushr 3) and 0x1F != themeCode) continue
            if (phaseCode != null && entry and 0x7 != phaseCode) continue
            n++
        }
        return n
    }

    @Volatile private var index: IntArray? = null
    private val THEMES = listOf("checkmate", "hangingPiece", "fork", "pin", "skewer", "discoveredAttack", "sacrifice", "tactic")
    private val PHASES = listOf("opening", "middlegame", "endgame")

    private fun buildIndex(assets: AssetManager): IntArray {
        val out = ArrayList<Int>(140_000)
        assets.open(ASSET).reader().use { stream ->
            JsonReader(stream).use { json ->
                json.beginArray()
                while (json.hasNext()) {
                    val puzzle = readPuzzle(json) ?: continue
                    val theme = THEMES.indexOf(puzzle.theme).let { if (it < 0) THEMES.lastIndex else it }
                    val phase = PHASES.indexOf(puzzle.phase).let { if (it < 0) 7 else it }
                    out += (puzzle.rating shl 8) or (theme shl 3) or phase
                }
                json.endArray()
            }
        }
        return out.toIntArray()
    }

    /** Les puzzles de la bibliothèque dont l'identifiant est demandé, en une passe. */
    fun byIds(assets: AssetManager, ids: Set<String>): List<Puzzle> {
        if (ids.isEmpty()) return emptyList()
        val found = ArrayList<Puzzle>(ids.size)
        assets.open(ASSET).reader().use { stream ->
            JsonReader(stream).use { json ->
                json.beginArray()
                while (json.hasNext()) {
                    val puzzle = readPuzzle(json) ?: continue
                    if (puzzle.id in ids) found += puzzle
                }
                json.endArray()
            }
        }
        return found
    }

    /** Une entrée de la bibliothèque, pour qui la lit lui-même en flux (`PuzzleRushPool`). */
    internal fun read(json: JsonReader): Puzzle? = readPuzzle(json)

    private fun readPuzzle(json: JsonReader): Puzzle? {
        var id = ""; var fen = ""; var theme = ""; var rating = 0
        var phase: String? = null
        val solution = mutableListOf<String>()

        json.beginObject()
        while (json.hasNext()) {
            when (json.nextName()) {
                "id" -> id = json.nextString()
                "fen" -> fen = json.nextString()
                "theme" -> theme = json.nextString()
                "rating" -> rating = json.nextInt()
                "phase" -> phase = json.nextString()
                "solutionLANs" -> {
                    json.beginArray()
                    while (json.hasNext()) solution += json.nextString()
                    json.endArray()
                }
                else -> json.skipValue()
            }
        }
        json.endObject()

        if (fen.isEmpty() || solution.isEmpty()) return null
        return Puzzle(id, fen, solution, theme, rating, phase)
    }
}
