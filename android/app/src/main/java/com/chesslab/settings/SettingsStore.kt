package com.chesslab.settings

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

/** Les préférences de l'app. Pendant réduit d'`AppSettings.swift`. */
data class AppSettings(
    val boardThemeId: String = "classic",
    val pieceSetId: String = "classic",
    /** Temps de réflexion du moteur, en millisecondes, pour une partie. */
    val autoFlipTwoPlayer: Boolean = true,
    /**
     * Essais accordés par puzzle. UN SEUL par défaut, comme sur iOS : trois
     * invitent à tenter un coup « pour voir », l'inverse de ce qu'un puzzle
     * entraîne.
     */
    val puzzleAttempts: Int = 1,
    /**
     * Le thème du puzzle (« Mat », « Fourchette »…) s'affiche-t-il au-dessus du plateau ?
     * Déduit par l'app, il est un indice pour qui veut trouver l'idée seul (retour de
     * Ron, 08/11/2026). Pendant de `AppSettings.showPuzzleTheme` (iOS).
     */
    val showPuzzleTheme: Boolean = true,
    /**
     * Le lecteur d'ouvertures est-il en mode « deviner » ? Flèches, coups du répertoire, maîtres et moteur y
     * sont masqués : on joue le coup attendu sur le plateau (retour de Ron, 24/11/2026). Pendant de
     * `AppSettings.openingGuessMode` (iOS).
     */
    val openingGuessMode: Boolean = false,
    val soundsEnabled: Boolean = true,
    /** Le plateau vibre-t-il ? Coup, prise, échec, fin, coup refusé. */
    val hapticsEnabled: Boolean = true,
    /**
     * La langue de la NOTATION des coups : « Cf3 » ou « Nf3 ».
     *
     * Française par défaut, comme iOS. Elle ne touche JAMAIS le PGN stocké ou
     * exporté — le standard est en lettres anglaises, et un PGN français ne
     * serait lu par personne.
     */
    val pieceNotation: PieceNotation = PieceNotation.french,
    /**
     * « Automatique » (défaut) : [pieceNotation] suit la langue de l'application. Faux = un choix
     * explicite, mémorisé. Pendant de `pieceNotationChoice == nil` côté iOS.
     */
    val pieceNotationAuto: Boolean = true,
    /** Les flèches du moteur en analyse — le réglage SURVIT à la fermeture. */
    val analysisArrowMode: String = "best",
    /**
     * Le nom sous lequel l'utilisateur joue : plaque de joueur, bibliothèque,
     * balises `[White]`/`[Black]` des PGN exportés. Vide = « Vous » dans la
     * langue active — voir [com.chesslab.library.PlayerName].
     *
     * Ajouté côté iOS le 28/09/2026 sur le retour d'un testeur qui cherchait
     * comment signer ses parties ; porté ici par la règle des deux apps.
     */
    val playerName: String = "",
    /** Plafond des positions d'ouverture de la séance du jour : 2, 5 ou 8. Pendant du réglage d'iOS. */
    val dailyOpeningsCap: Int = 5,
)

/** La langue dans laquelle un coup s'écrit. Pendant de `PieceNotation`. */
enum class PieceNotation {
    french, english, spanish, german, italian, portuguese;

    companion object {
        /**
         * La notation que l'usage de la langue appelle (pendant de
         * `PieceNotation.defaultFor(languageCode:)` côté iOS) : espagnole en
         * espagnol, allemande en allemand, italienne en italien, portugaise en portugais, anglaise en anglais, française
         * sinon. C'est ce que donne le mode « Automatique » des Réglages.
         */
        fun defaultFor(languageCode: String): PieceNotation = when (languageCode) {
            // L'arabe s'écrit avec les lettres latines (K Q R B N), comme sur Lichess et Chess.com.
            "en", "ar" -> english
            "es" -> spanish
            "de" -> german
            "it" -> italian
            "pt" -> portuguese
            else -> french
        }
    }
}

private val Context.dataStore by preferencesDataStore("settings")

/**
 * Les réglages, lus une fois et tenus en mémoire.
 *
 * Un `StateFlow` plutôt qu'un `Flow` brut : l'interface lit une valeur
 * immédiate, sans état « pas encore chargé » à traiter dans chaque écran.
 */
object SettingsStore {

    private val keyBoardTheme = stringPreferencesKey("boardThemeId")
    private val keyPieceSet = stringPreferencesKey("pieceSetId")
    private val keyAutoFlip = booleanPreferencesKey("autoFlipTwoPlayer")
    private val keyAttempts = intPreferencesKey("puzzleAttempts")
    private val keyShowPuzzleTheme = booleanPreferencesKey("showPuzzleTheme")
    private val keyOpeningGuessMode = booleanPreferencesKey("openingGuessMode")
    private val keySounds = booleanPreferencesKey("soundsEnabled")
    private val keyHaptics = booleanPreferencesKey("hapticsEnabled")
    private val keyNotation = stringPreferencesKey("pieceNotation")
    private val keyArrowMode = stringPreferencesKey("analysisArrowMode")
    private val keyPlayerName = stringPreferencesKey("playerName")
    private val keyDailyOpeningsCap = intPreferencesKey("dailyOpeningsCap")

    /** Les plafonds proposés pour les ouvertures de la séance du jour. */
    val DAILY_OPENINGS_CHOICES = listOf(2, 5, 8)

    /** Longueur maximale retenue pour le nom du joueur, comme sur iOS. */
    const val PLAYER_NAME_MAX_LENGTH = 40

    /**
     * Rend un nom utilisable TEL QUEL dans une balise PGN : sans guillemet (qui
     * fermerait la balise), sans crochet, sans saut de ligne, borné.
     *
     * Les espaces, eux, ne se coupent qu'à la LECTURE ([com.chesslab.library.PlayerName.you]) :
     * les rogner ici avalerait l'espace d'un prénom composé pendant la frappe.
     * Même règle que `AppSettings.sanitizedPlayerName` côté iOS.
     */
    fun sanitizedPlayerName(raw: String): String =
        raw.replace(Regex("[\\r\\n\\t]"), " ")
            .replace(Regex("[\"\\[\\]]"), "")
            .take(PLAYER_NAME_MAX_LENGTH)

    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private val _state = MutableStateFlow(AppSettings())
    val state: StateFlow<AppSettings> = _state

    /**
     * La langue de l'INTERFACE, donnée par l'activité à chaque création (donc après un changement de langue, qui la
     * recrée). La notation « Automatique » la suit — même règle qu'iOS (« et la suit encore quand on change de
     * langue ») : jusqu'au 18/11/2026, elle restait celle de l'ancienne langue jusqu'au relancement, l'état n'étant
     * recalculé qu'au changement d'un réglage.
     */
    @Volatile private var uiLanguage: String? = null

    /**
     * La notation que donne « Automatique » pour la langue affichée — qu'« Automatique » soit choisi ou non : la
     * tuile des Réglages en montre l'exemple même quand une autre notation est en vigueur.
     */
    fun automaticNotation(): PieceNotation =
        PieceNotation.defaultFor(uiLanguage ?: java.util.Locale.getDefault().language)

    /** Appelée par l'activité à sa création : recalcule la notation « Automatique » pour la langue affichée. */
    fun followLanguage(languageCode: String) {
        uiLanguage = languageCode
        _state.update { if (it.pieceNotationAuto) it.copy(pieceNotation = automaticNotation()) else it }
    }

    fun start(context: Context) {
        val store = context.applicationContext.dataStore
        scope.launch {
            store.data.map { prefs ->
                AppSettings(
                    boardThemeId = prefs[keyBoardTheme] ?: "classic",
                    pieceSetId = prefs[keyPieceSet] ?: "classic",
                    autoFlipTwoPlayer = prefs[keyAutoFlip] ?: true,
                    puzzleAttempts = prefs[keyAttempts] ?: 1,
                    showPuzzleTheme = prefs[keyShowPuzzleTheme] ?: true,
                    openingGuessMode = prefs[keyOpeningGuessMode] ?: false,
                    soundsEnabled = prefs[keySounds] ?: true,
                    hapticsEnabled = prefs[keyHaptics] ?: true,
                    // Rien de stocké, ou « auto » : la notation suit la langue de l'app ; un nom de
                    // notation stocké est un choix explicite.
                    pieceNotation = PieceNotation.entries.firstOrNull { it.name == prefs[keyNotation] }
                        ?: automaticNotation(),
                    pieceNotationAuto = PieceNotation.entries.none { it.name == prefs[keyNotation] },
                    analysisArrowMode = prefs[keyArrowMode] ?: "best",
                    playerName = sanitizedPlayerName(prefs[keyPlayerName] ?: ""),
                    dailyOpeningsCap = (prefs[keyDailyOpeningsCap] ?: 5).takeIf { it in DAILY_OPENINGS_CHOICES } ?: 5,
                )
            }.collect { _state.value = it }
        }
    }

    private fun update(context: Context, block: (androidx.datastore.preferences.core.MutablePreferences) -> Unit) {
        val store = context.applicationContext.dataStore
        scope.launch { store.edit(block) }
    }

    fun setBoardTheme(context: Context, id: String) = update(context) { it[keyBoardTheme] = id }
    fun setPieceSet(context: Context, id: String) = update(context) { it[keyPieceSet] = id }
    fun setAutoFlip(context: Context, on: Boolean) = update(context) { it[keyAutoFlip] = on }
    fun setPuzzleAttempts(context: Context, n: Int) = update(context) { it[keyAttempts] = n }
    fun setShowPuzzleTheme(context: Context, on: Boolean) = update(context) { it[keyShowPuzzleTheme] = on }
    fun setOpeningGuessMode(context: Context, on: Boolean) = update(context) { it[keyOpeningGuessMode] = on }
    fun setDailyOpeningsCap(context: Context, n: Int) = update(context) { it[keyDailyOpeningsCap] = n }
    fun setSounds(context: Context, on: Boolean) = update(context) { it[keySounds] = on }
    fun setHaptics(context: Context, on: Boolean) = update(context) { it[keyHaptics] = on }
    /** `null` = « Automatique » (suit la langue de l'app). */
    fun setPieceNotation(context: Context, notation: PieceNotation?) =
        update(context) { it[keyNotation] = notation?.name ?: "auto" }
    fun setArrowMode(context: Context, mode: String) = update(context) { it[keyArrowMode] = mode }

    /**
     * Pose le nom, nettoyé. L'état en mémoire suit TOUT DE SUITE, sans
     * attendre le tour du magasin : un champ de saisie lié à un état qui
     * revient en différé perdrait des frappes.
     */
    fun setPlayerName(context: Context, name: String) {
        val cleaned = sanitizedPlayerName(name)
        _state.value = _state.value.copy(playerName = cleaned)
        update(context) { it[keyPlayerName] = cleaned }
    }
}
