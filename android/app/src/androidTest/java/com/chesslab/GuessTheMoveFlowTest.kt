package com.chesslab

import androidx.compose.ui.test.assertIsDisplayed
import com.chesslab.guess.GuessExplorerPrefs
import androidx.test.platform.app.InstrumentationRegistry
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.hasTestTag
import android.content.Context
import com.chesslab.guess.MASTER_ADVANCE_MS
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.runner.RunWith

/**
 * « Devinez le coup » de bout en bout, sur l'appareil — pendant de `GuessTheMoveUITests` (iOS). La partie
 * immortelle, côté Blancs, à partir du coup 22 : 22.Qf6+ deviné (le coup du maître), 23.Be7# demandé (coup
 * montré), puis le bilan — un juste, un faux. Stockfish tourne pour de vrai (calcul en coulisse).
 */
@RunWith(AndroidJUnit4::class)
class GuessTheMoveFlowTest {

    private val compose = createAndroidComposeRule<MainActivity>()

    @get:Rule val rules: RuleChain = RuleChain.outerRule(LanguageRule()).around(compose)

    private fun present(tag: String) = compose.onAllNodesWithTag(tag).fetchSemanticsNodes().isNotEmpty()
    private fun awaitTag(tag: String, timeoutMs: Long = 60_000) = compose.waitUntil(timeoutMs) { present(tag) }

    /** Le curseur du coup de départ (03/12/2026, il remplace « − » et « + ») : au coup demandé. */
    private fun setStartMove(move: Int) {
        compose.onNodeWithTag("coup-curseur").performSemanticsAction(SemanticsActions.SetProgress) { it(move.toFloat()) }
    }

    private val prefs get() = InstrumentationRegistry.getInstrumentation().targetContext
        .getSharedPreferences(GuessExplorerPrefs.FILE, Context.MODE_PRIVATE)

    /** Ce que l'explorateur retient : l'onglet ouvert et « Masquer les jouées » (pendant de `-guessShowPlayed`, iOS). */
    private fun explorerPrefs(hidePlayed: Boolean, tab: String = "famous") {
        prefs.edit().putBoolean(GuessExplorerPrefs.HIDE_PLAYED, hidePlayed).putString(GuessExplorerPrefs.TAB, tab).commit()
    }

    private fun openExplorer() {
        compose.onNodeWithTag("mode-guessTheMove").performScrollTo().performClick()
        awaitTag("deviner-explorateur")
        awaitTag("onglet-famous", 10_000)
    }

    private fun openImmortalSetup() {
        // L'immortelle, jouée par un test, reste dans la liste du suivant (les parties jouées sont masquées sinon).
        explorerPrefs(hidePlayed = false)
        openExplorer()
        compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("celebre-immortal"))
        compose.onNodeWithTag("celebre-immortal").performClick()
        awaitTag("deviner-commencer", 10_000)
    }

    /**
     * L'écran de choix (refonte iOS du 29/11, portée le 30/11/2026) : la carte « À jouer » et « Une autre », quatre
     * onglets RETENUS, le retour d'un maître vers l'explorateur, et « Masquer les jouées » retenue.
     */
    @Test fun lEcranDeChoixOngletsEtCarteAJouer() {
        explorerPrefs(hidePlayed = true)
        openExplorer()
        awaitTag("deviner-une", 10_000)
        compose.onNodeWithTag("deviner-une-autre").performClick()
        val suggestion = InstrumentationRegistry.getInstrumentation().targetContext.getString(R.string.guess_suggestion)
        compose.waitUntil(5_000) {
            compose.onAllNodesWithText(suggestion, ignoreCase = true, useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()
        }

        // Maîtres : un médaillon ouvre ses parties ; le retour ramène à l'explorateur, sur le même onglet.
        compose.onNodeWithTag("onglet-masters").performClick()
        compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("maitre-Capablanca"))
        compose.onNodeWithTag("maitre-Capablanca").performClick()
        awaitTag("deviner-joueur-choisi", 5_000)
        awaitTag("deviner-nombre", 5_000)
        org.junit.Assert.assertFalse("pas de filtre d'époque pour un maître", present("menu-epoque"))
        compose.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        awaitTag("onglet-masters", 5_000)
        org.junit.Assert.assertFalse("de retour à l'accueil du module", present("deviner-joueur-choisi"))

        // Toutes : les filtres ; Les vôtres ; l'onglet est retenu.
        compose.onNodeWithTag("onglet-all").performClick()
        awaitTag("menu-epoque", 5_000)
        compose.onNodeWithTag("onglet-yours").performClick()
        compose.waitForIdle()
        org.junit.Assert.assertEquals("yours", prefs.getString(GuessExplorerPrefs.TAB, null))

        // « Masquer les jouées » : d'un toucher, retenue.
        compose.onNodeWithTag("onglet-famous").performClick()
        compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("masquer-jouees"))
        compose.onNodeWithTag("masquer-jouees").performClick()
        compose.waitForIdle()
        org.junit.Assert.assertFalse(prefs.getBoolean(GuessExplorerPrefs.HIDE_PLAYED, true))
    }

    @Test fun devinerLeCoupDuMaitrePuisLeBilan() {
        openImmortalSetup()
        compose.onNodeWithTag("camp-white").performClick()
        // Le coup de départ est retenu d'une partie à l'autre : on le ramène à 1, puis on monte à 22.
        setStartMove(22)
        compose.onNodeWithTag("deviner-commencer").performClick()

        awaitTag("deviner-question", 20_000)
        // ‹ : on revoit le coup d'avant (consultation, le plateau ne prend pas de coup), › ramène à la partie.
        compose.onNodeWithTag("deviner-precedent").performClick()
        awaitTag("deviner-consultation", 5_000)
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        compose.waitForIdle()
        // `assert` de Kotlin n'est pas actif sur l'appareil : une vraie assertion JUnit.
        org.junit.Assert.assertFalse("un coup en consultation est ignoré", present("deviner-calcul") || present("deviner-verdict-master"))
        compose.onNodeWithTag("deviner-consultation").assertIsDisplayed()
        compose.onNodeWithTag("deviner-suivant").performClick()
        awaitTag("deviner-question", 5_000)
        // Le plateau ne bouge pas quand le panneau change de hauteur (pendant iOS, 30/11/2026).
        fun boardCorner() = compose.onNodeWithTag("case-a1").fetchSemanticsNode().boundsInRoot
        val corner = boardCorner()
        // 22.Qf6+ : la dame f3 va en f6.
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        awaitTag("deviner-verdict-master", 90_000)
        org.junit.Assert.assertEquals("le verdict ne déplace pas le plateau", corner, boardCorner())
        // Le score en direct : 3 points sur 3 après le premier coup.
        compose.onNodeWithTag("deviner-points").assertTextContains("3/3", substring = true)
        compose.onNodeWithTag("deviner-gain").assertTextContains("+3")
        // Le coup du maître : une roulette, pas de « Continuer » ; la partie avance seule (pendant iOS, 30/11/2026).
        org.junit.Assert.assertFalse("pas de « Continuer » après le coup du maître", present("deviner-continuer"))

        // 22…Nxf6 se joue tout seul, puis 23.Be7# : on demande la réponse. Le verdict d'avant reste affiché.
        awaitTag("deviner-montrer-coup", 20_000)
        org.junit.Assert.assertTrue("le verdict d'avant reste au-dessus de la question", present("deviner-verdict-master"))
        compose.onNodeWithTag("deviner-montrer-coup").performClick()
        awaitTag("deviner-verdict-revealed", 90_000)
        // Coup montré : la partie attend, sur les flèches, qu'on la relance.
        awaitTag("deviner-continuer", 5_000)
        org.junit.Assert.assertEquals("le verdict détaillé non plus", corner, boardCorner())
        Thread.sleep(MASTER_ADVANCE_MS + 400)
        org.junit.Assert.assertTrue("toujours en pause", present("deviner-continuer"))
        compose.onNodeWithTag("deviner-continuer").performClick()

        awaitTag("deviner-bilan", 20_000)
        compose.onNodeWithTag("bilan-justes").assertIsDisplayed()
        compose.waitUntil(5_000) {
            compose.onAllNodesWithTag("bilan-justes").fetchSemanticsNodes().isNotEmpty()
        }
        // Les points du bilan, puis le meilleur score sur la carte de la partie, dans l'explorateur.
        compose.onNodeWithTag("bilan-points").assertTextContains("3/6", substring = true)
        compose.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        awaitTag("deviner-explorateur", 10_000)
        // Le badge est DANS la carte cliquable : il n'existe que dans l'arbre non fusionné.
        compose.waitUntil(10_000) {
            compose.onAllNodesWithTag("meilleur-score", useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()
        }
    }

    /** Menu « Modes » (28/11/2026, pendant iOS) : la position part dans l'Analyse, puis le retour retrouve la
     *  partie au même coup, et Stockfish juge toujours. */
    /** La petite aide du score (29/11/2026, pendant de `testScoringHelpFromTheGame`) : « ? », puis l'Aide. */
    @Test fun laPetiteAideDuScoreEtToutelAideDuMode() {
        openImmortalSetup()
        compose.onNodeWithTag("deviner-commencer").performClick()
        awaitTag("deviner-question", 20_000)
        compose.onNodeWithTag("deviner-aide").performClick()
        awaitTag("deviner-bareme", 5_000)
        compose.onNodeWithTag("aide-rapide-plus").performClick()
        awaitTag("aide-guess", 5_000)
        org.junit.Assert.assertTrue("la rubrique est dépliée, avec le barème", present("deviner-bareme"))
        org.junit.Assert.assertFalse("ouverte depuis le module : sans la visite", present("revoir-visite"))
        compose.onNodeWithTag("aide-rapide-retour").performClick()
        awaitTag("aide-rapide", 5_000)
    }

    /** Dans l'Aide, la rubrique Coup de maître est repliée, et montre le barème une fois dépliée. */
    @Test fun laRubriqueDeLAideMontreLeBareme() {
        compose.onNodeWithTag("aide").performClick()
        awaitTag("aide-guess", 10_000)
        org.junit.Assert.assertFalse("repliée par défaut", present("deviner-bareme"))
        compose.onNodeWithTag("aide-guess").performScrollTo().performClick()
        awaitTag("deviner-bareme", 5_000)
    }

    @Test fun leMenuModesEmporteLaPositionEtLaPartieReprend() {
        openImmortalSetup()
        compose.onNodeWithTag("camp-white").performClick()
        setStartMove(22)
        compose.onNodeWithTag("deviner-commencer").performClick()
        awaitTag("deviner-question", 20_000)

        compose.onNodeWithTag("changer-de-mode").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("Analyser", ignoreCase = true).performClick()
        compose.waitUntil(20_000) { !present("deviner-question") && present("case-f3") }
        compose.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }

        awaitTag("deviner-question", 10_000)
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        awaitTag("deviner-verdict-master", 90_000)
    }

    /**
     * La reprise (01/12/2026, pendant de `testAnInterruptedGameResumesFromTheExplorer`) : un coup deviné, on quitte la
     * partie ; l'écran de choix la propose « En cours », sa feuille offre « Reprendre ». La reprise retrouve le score
     * et le coup suivant ; finie, la partie ne figure plus parmi les parties en cours.
     */
    @Test fun unePartieInterrompueSeReprendDepuisLEcranDeChoix() {
        val store = com.chesslab.guess.GuessProgressStore.get(InstrumentationRegistry.getInstrumentation().targetContext)
        compose.runOnIdle { store.entries.map { it.key }.forEach(store::remove) }
        openImmortalSetup()
        org.junit.Assert.assertFalse("rien à reprendre encore", present("deviner-reprendre"))
        compose.onNodeWithTag("camp-white").performClick()
        setStartMove(22)
        compose.onNodeWithTag("deviner-commencer").performClick()
        awaitTag("deviner-question", 20_000)
        compose.onNodeWithTag("case-f3").performClick()
        compose.onNodeWithTag("case-f6").performClick()
        awaitTag("deviner-verdict-master", 90_000)
        awaitTag("deviner-montrer-coup", 20_000)
        // On quitte en pleine partie.
        compose.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        awaitTag("deviner-explorateur", 10_000)

        compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("deviner-en-cours"))
        compose.onNodeWithTag("deviner-en-cours").assertIsDisplayed()
        // La feuille de réglages de la même partie propose aussi de la reprendre.
        compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("celebre-immortal"))
        compose.onNodeWithTag("celebre-immortal").performClick()
        awaitTag("deviner-reprendre", 10_000)
        compose.onNodeWithTag("deviner-reprendre").performClick()

        awaitTag("deviner-montrer-coup", 20_000)
        compose.onNodeWithTag("deviner-points").assertTextContains("3/3", substring = true)
        compose.onNodeWithTag("deviner-montrer-coup").performClick()
        awaitTag("deviner-continuer", 30_000)
        compose.onNodeWithTag("deviner-continuer").performClick()
        awaitTag("deviner-bilan", 20_000)
        compose.onNodeWithTag("bilan-points").assertTextContains("3/6", substring = true)
        compose.activityRule.scenario.onActivity { it.onBackPressedDispatcher.onBackPressed() }
        awaitTag("deviner-explorateur", 10_000)
        compose.waitForIdle()
        org.junit.Assert.assertFalse("finie : plus en cours", present("deviner-en-cours"))
        org.junit.Assert.assertTrue(store.entries.isEmpty())
    }

    /**
     * L'abandon (02/12/2026) : les parties en cours qui s'accumulent se suppriment une à une (la croix, avec confirmation) ou
     * toutes ensemble. Pendant de `testInProgressGamesCanBeAbandoned` (iOS).
     */
    @Test fun desPartiesEnCoursSAbandonnentUneAUneOuToutesEnsemble() {
        val store = com.chesslab.guess.GuessProgressStore.get(InstrumentationRegistry.getInstrumentation().targetContext)
        compose.runOnIdle { store.entries.map { it.key }.forEach(store::remove) }
        fun seed(key: String, white: String) = com.chesslab.guess.GuessProgress(
            key = key, pgn = "[White \"$white\"]\n[Black \"Rival\"]\n[Result \"1-0\"]\n\n1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 1-0",
            settings = com.chesslab.guess.GuessTheMove.Settings(), answers = emptyList(), savedAt = System.currentTimeMillis(),
            nextMoveNumber = 4, points = 0, maxPoints = 0,
        )
        compose.runOnIdle { listOf("test-a" to "Alpha", "test-b" to "Bravo", "test-c" to "Charlie").forEach { store.save(seed(it.first, it.second)) } }
        try {
            explorerPrefs(hidePlayed = false)
            openExplorer()
            compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("deviner-en-cours"))
            compose.waitUntil(10_000) { compose.onAllNodesWithTag("deviner-abandonner-croix").fetchSemanticsNodes().isNotEmpty() }
            // Une croix : un premier toucher l'arme (rouge plein), un second abandonne.
            compose.onAllNodesWithTag("deviner-abandonner-croix")[0].performClick()
            awaitTag("deviner-abandonner-confirmer", 5_000)
            compose.runOnIdle { org.junit.Assert.assertEquals(3, store.entries.size) }
            compose.onNodeWithTag("deviner-abandonner-confirmer").performClick()
            compose.waitUntil(10_000) { store.entries.size == 2 }
            // Tout abandonner : confirmation, puis plus rien.
            compose.onNodeWithTag("deviner-explorateur").performScrollToNode(hasTestTag("deviner-tout-abandonner"))
            compose.onNodeWithTag("deviner-tout-abandonner").performClick()
            awaitTag("deviner-abandon-tout-oui", 5_000)
            compose.onNodeWithTag("deviner-abandon-tout-oui").performClick()
            compose.waitUntil(10_000) { store.entries.isEmpty() }
        } finally {
            compose.runOnIdle { store.entries.map { it.key }.forEach(store::remove) }
        }
    }

    @Test fun lExplorateurFiltreParJoueur() {
        explorerPrefs(hidePlayed = false)
        openExplorer()
        compose.onNodeWithTag("deviner-recherche").performTextInput("Rubinstein")
        awaitTag("deviner-nombre", 10_000)
        // Ron étudie Rubinstein : ses parties sont là.
        check(compose.onAllNodesWithTag("deviner-nombre").fetchSemanticsNodes().isNotEmpty())
    }

    /**
     * Les statistiques détaillées (01/12/2026) : les chiffres en tête de l'écran de choix les ouvrent ; un essai au
     * détail connu remplit « Vos réponses » et les moments clés.
     */
    @Test fun lesStatistiquesDetailleesSOuvrentDepuisLEcranDeChoix() {
        val context = InstrumentationRegistry.getInstrumentation().targetContext
        kotlinx.coroutines.runBlocking {
            com.chesslab.library.LibraryDatabase.get(context).guessAttempts().insert(
                com.chesslab.guess.GuessAttempt("test-statistiques", "test-statistiques", 9, 12, System.currentTimeMillis(),
                    rightCount = 3, masterCount = 2, detail = "mBmMeSrU")
            )
        }
        explorerPrefs(hidePlayed = true)
        openExplorer()
        awaitTag("deviner-statistiques", 10_000)
        compose.onNodeWithTag("deviner-statistiques").performClick()
        awaitTag("deviner-stats-ecran", 10_000)
        awaitTag("deviner-stats-reponses", 10_000)
        compose.onNodeWithTag("deviner-stats-ecran").performScrollToNode(hasTestTag("deviner-stats-moments"))
        compose.onNodeWithTag("deviner-stats-moments").assertIsDisplayed()
        compose.onNodeWithTag("deviner-stats-ecran").performScrollToNode(hasTestTag("deviner-stats-collection"))
        compose.onNodeWithTag("deviner-stats-collection").assertIsDisplayed()
    }
}
