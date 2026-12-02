package com.chesslab.guess

import com.chesslab.analysis.OnlineOutcome
import com.chesslab.analysis.OnlineSpeed
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Les filtres de « Vos parties » dans Coup de maître (02/12/2026). Pendant de `OwnGamesFilterTests` (iOS). */
class OwnGamesFilterTest {
    private fun info(white: String, black: String, result: String, tags: List<String>, tc: String = "300", eco: String = "B20", opening: String = "Sicilian Defense"): OwnGameInfo {
        val pgn = "[Event \"Live\"]\n[White \"$white\"]\n[Black \"$black\"]\n[Result \"$result\"]\n[TimeControl \"$tc\"]\n[ECO \"$eco\"]\n[Opening \"$opening\"]\n[Date \"2026.11.30\"]\n\n1. e4 c5 $result"
        return OwnGameInfo.of(white, black, result, tags, pgn)
    }

    private val games = listOf(
        info("madfly7", "A", "1-0", listOf("Chess.com", "@madfly7")),
        info("B", "madfly7", "1-0", listOf("Chess.com", "@madfly7"), tc = "60", eco = "D04", opening = "Queen's Pawn"),
        info("thierry", "Z", "1/2-1/2", listOf("Lichess", "@thierry"), tc = "900+10", eco = "C50", opening = "Italian Game"),
        info("Club", "Club2", "0-1", emptyList()),
    )

    @Test fun `l'info lit la source, le compte, le résultat, la cadence et la famille`() {
        val g = games
        assertEquals(OwnSource.ChessCom, g[0].source); assertEquals("madfly7", g[0].account); assertEquals(OnlineOutcome.Win, g[0].outcome)
        assertEquals(OnlineSpeed.Blitz, g[0].speed); assertEquals(MasterGameLibrary.EcoFamily.entries.first { it.letter == 'B' }, g[0].family)
        assertEquals("madfly7 perd avec les Noirs", OnlineOutcome.Loss, g[1].outcome)
        assertEquals(OnlineSpeed.Bullet, g[1].speed)
        assertEquals(OwnSource.Lichess, g[2].source); assertEquals(OnlineOutcome.Draw, g[2].outcome); assertEquals(OnlineSpeed.Rapid, g[2].speed)
        assertEquals(OwnSource.Other, g[3].source); assertEquals(null, g[3].account); assertEquals(null, g[3].outcome)
    }

    @Test fun `les filtres se combinent et le filtre vide garde tout`() {
        val d = MasterGameLibrary.EcoFamily.entries.first { it.letter == 'D' }
        assertEquals(4, games.count(OwnGamesFilter()::matches))
        assertEquals(2, games.count(OwnGamesFilter(source = OwnSource.ChessCom)::matches))
        assertEquals(2, games.count(OwnGamesFilter(account = "MADFLY7")::matches))
        assertEquals(1, games.count(OwnGamesFilter(source = OwnSource.ChessCom, outcome = OnlineOutcome.Win)::matches))
        assertEquals(1, games.count(OwnGamesFilter(speed = OnlineSpeed.Rapid)::matches))
        assertEquals(1, games.count(OwnGamesFilter(family = d)::matches))
        assertEquals("une partie sans compte n'a pas de résultat vu de soi", 1, games.count(OwnGamesFilter(outcome = OnlineOutcome.Loss)::matches))
    }

    @Test fun `la recherche lit les noms, l'ouverture et l'année`() {
        assertEquals(1, games.count(OwnGamesFilter(query = "italian")::matches))
        assertEquals(1, games.count(OwnGamesFilter(query = " Club2 ")::matches))
        assertEquals(4, games.count(OwnGamesFilter(query = "2026")::matches))
        assertTrue(games.none(OwnGamesFilter(query = "zzz")::matches))
    }

    @Test fun `les comptes se limitent au site choisi et se rangent par nombre`() {
        assertEquals(listOf("madfly7", "thierry"), OwnGamesFilter.accounts(games, null))
        assertEquals(listOf("thierry"), OwnGamesFilter.accounts(games, OwnSource.Lichess))
        assertTrue(OwnGamesFilter.accounts(games, OwnSource.Other).isEmpty())
    }
}
