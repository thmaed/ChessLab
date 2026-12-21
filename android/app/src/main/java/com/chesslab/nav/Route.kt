package com.chesslab.nav

import android.content.Context
import androidx.annotation.StringRes
import com.chesslab.R

/**
 * Les destinations de l'app. Pendant réduit de `HomeView.Route`.
 *
 * Pas de bibliothèque de navigation : une pile explicite suffit, et elle rend
 * le comportement du bouton « retour » lisible d'un coup d'œil.
 *
 * Le titre est une RESSOURCE, sauf pour les écrans qui en portent un venu des
 * données — un nom de cours, une variante — auquel cas [dynamicTitle] prime.
 */
sealed class Route(@StringRes val titleRes: Int, val dynamicTitle: String? = null) {

    open fun title(context: Context): String = dynamicTitle ?: context.getString(titleRes)

    /**
     * Vrai quand l'écran porte DÉJÀ son grand titre : la barre n'en montre
     * alors qu'une flèche de retour. Deux fois le même mot, l'un sous
     * l'autre, ne dit rien de plus.
     */
    open val hasOwnTitle: Boolean get() = false

    /**
     * Vrai pour les écrans de MENU : leur titre s'affiche en GRAND, à gauche,
     * sous la barre, et se réduit dans la barre quand on fait défiler — comme les
     * grands titres d'iOS (`navigationBarTitleDisplayMode(.large)`). Les écrans de
     * jeu, d'édition et de détail gardent le titre en ligne.
     */
    open val hasLargeTitle: Boolean get() = false

    data object Home : Route(R.string.route_home)
    /**
     * La CONFIGURATION d'une partie, comme sur iOS : on choisit couleur,
     * adversaire, niveau et cadence AVANT de voir un plateau.
     */
    data class NewGame(
        /** La position venue d'un autre écran, ou rapportée par l'éditeur. */
        val startFen: String? = null,
    ) : Route(if (startFen == null) R.string.route_new_game else R.string.route_continue_game) {
        // Titre EN LIGNE depuis la refonte du 18/11/2026, comme iOS (`.inline`) : le grand titre prenait la place
        // d'une rangée de réglages.
        override val hasLargeTitle get() = false
    }

    /**
     * La partie elle-même. [settings] vient de l'écran de configuration ;
     * [resume] reprend celle qui a été interrompue.
     */
    data class PlayVsEngine(
        val settings: com.chesslab.play.PlayGameSettings? = null,
        val resume: Boolean = false,
        /** La position d'où partir, quand on arrive par « Changer de mode ». */
        val startFen: String? = null,
    ) : Route(R.string.route_play)

    /**
     * La CONFIGURATION d'une partie à deux : noms, présentation du plateau,
     * cadence. Comme pour le mode « contre l'ordinateur », on décide avant de
     * voir un plateau.
     */
    data class TwoPlayerSetup(
        /**
         * La position venue d'un autre écran. Arriver avec une position ne
         * saute plus les réglages : on passe par le même écran, dont le titre
         * dit alors qu'on CONTINUE une partie — comme sur iOS.
         */
        val startFen: String? = null,
    ) : Route(if (startFen == null) R.string.route_two_players else R.string.route_continue_game) {
        override val hasLargeTitle get() = true
    }

    /**
     * La partie à deux elle-même. [startFen] la fait commencer à la position
     * qu'un autre mode vient d'envoyer ; [resume] reprend l'interrompue.
     */
    data class TwoPlayer(
        val settings: com.chesslab.twoplayer.TwoPlayerSettings? = null,
        val startFen: String? = null,
        val resume: Boolean = false,
    ) : Route(R.string.route_two_players)
    /**
     * Revoir une partie de VARIANTE, aux règles de la variante. L'analyse
     * ordinaire juge aux règles orthodoxes : sur une Horde ou un Roi de la
     * colline, son chiffre serait faux, ce qui est pire que pas de chiffre.
     */
    data class VariantAnalysis(
        val variantId: String,
        val startFen: String?,
        val uciLog: List<String>,
        /**
         * Les POSITIONS, quand les coups ne suffisent pas à les reproduire :
         * le canard du Duck Chess et le tour double du Coup Volé ne figurent
         * dans aucun coup. Vide : la partie se rejoue au moteur.
         */
        val fenLog: List<String> = emptyList(),
        /**
         * Les coups EN NOTATION, quand la partie les a écrits en la jouant :
         * le Duck Chess et le Coup Volé ne se rejouent pas au moteur, et leur
         * notation ne peut donc pas se reconstruire après coup. Vide : la
         * revue l'écrit elle-même, demi-coup par demi-coup.
         */
        val sanLog: List<String> = emptyList(),
        /** Le nom de la variante, pour le titre « Analyse — Horde ». */
        val variantName: String = "",
        /**
         * Le score au format PGN (« 1-0 »…), pour que l'export de la revue le
         * porte comme celui d'iOS ; `null` si la partie n'est pas finie.
         */
        val result: String? = null,
    ) : Route(R.string.route_analysis) {
        override fun title(context: Context): String =
            if (variantName.isEmpty()) context.getString(titleRes)
            else context.getString(R.string.route_variant_analysis, variantName)
    }

    /** Le CHOIX de la source : scanner, bibliothèque, dernière partie, coller. */
    data object Analysis : Route(R.string.route_analysis) {
        override val hasLargeTitle get() = true
    }

    /**
     * La BIBLIOTHÈQUE des parties : rechercher, filtrer, étiqueter, supprimer,
     * importer. Un écran à part, et non une liste coincée sous l'analyse :
     * c'est un classeur, pas un raccourci vers la dernière partie.
     */
    data object AnalysisLibrary : Route(R.string.analysis_library) {
        override val hasLargeTitle get() = true
    }

    /** Un dossier de la bibliothèque (02/12/2026) : un site, un compte, l'ordinateur, tout. */
    data class LibraryFolder(val scope: com.chesslab.library.LibraryScope) : Route(R.string.analysis_library) {
        override val hasLargeTitle get() = true
        override fun title(context: Context): String = when (val s = scope) {
            com.chesslab.library.LibraryScope.All -> context.getString(R.string.analysis_library)
            is com.chesslab.library.LibraryScope.Mode -> context.getString(if (s.mode == "engine") R.string.route_play else R.string.route_two_players)
            com.chesslab.library.LibraryScope.Files -> context.getString(R.string.lib_files)
            else -> s.title
        }
    }

    /** Importer SES parties de Lichess ou de Chess.com (02/12/2026) : le seul écran qui parle au réseau. */
    data object OnlineImport : Route(R.string.online_title)

    /** « Mes erreurs » (02/12/2026) : l'état des puzzles tirés de vos parties. */
    data object MyMistakes : Route(R.string.mistakes_title)

    /** « Tous mes puzzles » (18/12/2026) : la liste des puzzles tirés de vos parties, à trier, marquer, supprimer. */
    data object OwnPuzzles : Route(R.string.own_puzzles_title)

    /**
     * L'analyse elle-même. [fen] vient du scanner ou de l'éditeur, [pgn]
     * d'une partie rangée ; les deux nuls ouvrent sur le champ de saisie.
     */
    /** [findMissedMates] : ouverte depuis « Mats manqués » en fin de partie. */
    data class AnalysisBoard(val fen: String? = null, val pgn: String? = null, val findMissedMates: Boolean = false) :
        Route(R.string.route_analysis)
    /** [theme] : une série ciblée sur un thème — l'entrée depuis la progression. */
    /**
     * Le CHOIX de la séance : niveau, phase, type. Comme sur iOS, on décide ce
     * qu'on travaille avant de résoudre — sans quoi le puzzle courant change
     * sous les doigts à chaque réglage.
     */
    data object PuzzleQueue : Route(R.string.route_puzzles) {
        override val hasLargeTitle get() = true
    }

    data class Puzzles(
        val theme: String? = null,
        val filter: com.chesslab.puzzles.PuzzleFilter? = null,
    ) : Route(R.string.route_puzzles)
    /** Un programme Woodpecker, repris là où il en est. */
    data class Woodpecker(val id: String) : Route(R.string.route_puzzles)
    /**
     * « Contre la montre » (17/11/2026). [session] distingue chaque entrée : la précédente série (bilan
     * compris) est oubliée, mais un raté ouvert dans l'Analyse puis refermé retrouve son bilan.
     */
    data class PuzzleRush(val session: Long = System.currentTimeMillis()) : Route(R.string.rush_title)
    /**
     * Visualisation (18/11/2026) : voir l'échiquier dans sa tête, par marches. [session] : chaque entrée repart des
     * réglages, comme « Contre la montre ».
     */
    data class Visualization(val session: Long = System.currentTimeMillis()) : Route(R.string.route_visualization)
    /**
     * « Devinez le coup » (28/11/2026) : l'explorateur des parties de maîtres. [initialPgn] : la partie à ouvrir
     * d'emblée dans ses réglages (action de la bibliothèque d'Analyser). Pendant de `Route.guessTheMove`.
     */
    data class GuessTheMove(val initialPgn: String? = null) : Route(R.string.guess_title)
    /** Une partie à deviner. [session] : chaque départ est une partie neuve, « Rejouer » compris. */
    data class GuessGame(
        val pgn: String,
        val settings: com.chesslab.guess.GuessTheMove.Settings,
        val session: Long = System.currentTimeMillis(),
    ) : Route(R.string.guess_title)
    /** Les statistiques détaillées de « Coup de maître » (01/12/2026). Pendant de `Route.guessStats`. */
    data object GuessStats : Route(R.string.guess_stats_title)
    data object Openings : Route(R.string.route_openings) {
        override val hasOwnTitle get() = true
    }
    data object Endgames : Route(R.string.route_endgames) {
        override val hasOwnTitle get() = true
    }
    /** Le Laboratoire. [startFen] impose la position de départ de la série. */
    data class Laboratory(val startFen: String? = null) : Route(R.string.route_lab) {
        override val hasLargeTitle get() = true
    }
    /** Le hub porte « Variantes d'échecs » ; la tuile d'accueil, « Variantes ». */
    data object Variants : Route(R.string.variants_hub_title) {
        override val hasLargeTitle get() = true
    }
    data object Progression : Route(R.string.route_progress) {
        override val hasLargeTitle get() = true
    }
    /** 2.8 : les médailles gagnées, la prochaine, le record — depuis Progression et la séance du jour. */
    data object Medals : Route(R.string.medals_title)
    /** A5 : la séance du jour, ses étapes et la série de jours. */
    data object DailySession : Route(R.string.daily_title) {
        override val hasLargeTitle get() = true
    }
    data object Settings : Route(R.string.route_settings)
    data object Help : Route(R.string.route_help)
    /** Les licences des composants embarqués, depuis les réglages. */
    /** Les sources des données d'ouvertures — réglages › Ouvertures. */
    data object Sources : Route(R.string.sources_title)

    data object Licences : Route(R.string.licences_title)
    /**
     * [forSetup] : la position lue repart vers l'écran de réglage d'une partie.
     * [sharedImage] : l'image reçue par « Partager », lue dès l'ouverture.
     */
    data class Scanner(val forSetup: Boolean = false, val sharedImage: android.net.Uri? = null) : Route(R.string.route_scanner)
    data class PositionEditor(val forSetup: Boolean = false) : Route(R.string.route_editor)

    /**
     * Une séance d'entraînement. [courseId] n'est rempli que pour « une
     * ligne » ; sinon la séance est quotidienne ou ciblée sur les difficiles.
     * [path] : les coups UCI de la variante affichée par le lecteur (vide = principale).
     */
    data class Train(
        val kind: String, val courseId: String? = null, val label: String? = null,
        val path: List<String> = emptyList(),
    ) :
        Route(R.string.route_training, label)

    /**
     * L'entraînement LIBRE d'une finale : conclure la position contre la
     * meilleure défense, tout coup qui préserve le verdict étant accepté.
     */
    data class EndgameFree(val courseId: String, val name: String) :
        Route(R.string.endgame_free, name)

    /** L'ajout d'un répertoire personnel : PGN collé ou fichier. */
    data object OpeningImport : Route(R.string.import_title)

    /** L'éditeur d'arbre d'un répertoire personnel. */
    data class OpeningEditor(val id: String, val name: String) :
        Route(R.string.route_openings, name)

    /** Un cours ouvert : ouverture ou finale, même écran. */
    data class CourseReader(val id: String, val name: String) : Route(R.string.route_openings, name)

    /**
     * Le réglage d'une partie de variante : force, camp, cadence, aides — et
     * ce qui n'appartient qu'à un jeu (numéro Chess960, jetons du Coup Volé).
     */
    data class VariantSetup(val id: String, val name: String) : Route(R.string.route_variants, name)

    /** Le Duck Chess : ses règles vivent dans l'app, pas dans le moteur. */
    data class DuckGame(
        val settings: com.chesslab.variants.VariantSettings = com.chesslab.variants.VariantSettings(),
    ) : Route(R.string.variant_duck)

    /** Le Coup Volé : le tour double est tenu par l'app. */
    data class StolenMoveGame(
        val settings: com.chesslab.variants.VariantSettings = com.chesslab.variants.VariantSettings(),
    ) : Route(R.string.variant_stolen)

    /** Une variante en cours de partie. */
    data class VariantGame(
        val id: String,
        val name: String,
        /** La position Chess960 choisie ; `null` = tirage au sort. */
        val chess960Number: Int? = null,
        val twoPlayer: Boolean = false,
        /** Ce que l'écran de réglage a retenu. */
        val settings: com.chesslab.variants.VariantSettings = com.chesslab.variants.VariantSettings(),
    ) : Route(R.string.route_variants, name)
}
