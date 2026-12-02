package com.chesslab.analysis

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Test

/** Deux parties RÉELLES (réponses publiques de Lichess et de Chess.com, 02/12/2026), commentaires d'horloge compris. Pendant d'`OnlineRealFormatTests` (iOS). */
class OnlineRealFormatTest {
    private val lichessGame = """
[Event "Square Jungle 8 Arena"]
[Site "https://lichess.org/game/L07dBpjM"]
[Date "2026.11.25"]
[Round "-"]
[White "Budanov_Aleksandr"]
[Black "DrNykterstein"]
[Result "0-1"]
[GameId "L07dBpjM"]
[UTCDate "2026.11.25"]
[UTCTime "19:54:01"]
[WhiteElo "2300"]
[BlackElo "3195"]
[WhiteRatingDiff "+0"]
[BlackRatingDiff "+1"]
[BlackTitle "GM"]
[Variant "Standard"]
[TimeControl "180+0"]
[ECO "A00"]
[Opening "Polish Opening: King's Indian Variation"]
[Termination "Normal"]

1. b4 g6 2. Bb2 Nf6 3. e3 Bg7 4. Nf3 O-O 5. c4 d6 6. Be2 e5 7. d3 Re8 8. O-O a5 9. a3 axb4 10. axb4 Rxa1 11. Bxa1 Na6 12. Qb3 e4 13. dxe4 Nxe4 14. Bxg7 Kxg7 15. Nc3 Nxc3 16. Qxc3+ Qf6 17. Qa3 c5 18. bxc5 dxc5 19. Qa5 Bd7 20. h3 Bc6 21. Qb6 Re6 22. Qa5 Rd6 23. Rd1 Rxd1+ 24. Bxd1 Qb2 25. Qd2 Qa1 26. Kh2 Nb4 27. Qd6 Qf6 28. Qxc5 Nd3 29. Qd4 Nxf2 30. Qxf6+ Kxf6 31. Be2 Ne4 32. Nd4 Ke5 33. g4 Nc3 34. Bd3 Nd1 35. Nc2 Be4 36. Bxe4 Kxe4 37. Kg3 Nxe3 38. Na3 b6 39. Nb5 Nxc4 40. Nc7 Nd6 0-1
"""
    private val chessComGame = """
[Event "Live Chess"]
[Site "Chess.com"]
[Date "2026.11.30"]
[Round "-"]
[White "Hikaru"]
[Black "theloyalwolf"]
[Result "1-0"]
[CurrentPosition "4R3/p1r5/1p3kp1/3N1p1p/1P2p2P/6P1/P4PK1/8 b - - 3 44"]
[Timezone "UTC"]
[ECO "A15"]
[ECOUrl "https://www.chess.com/openings/English-Opening-Anglo-Indian-Kings-Indian-Defense...4.Bb2-O-O-5.e3-c5"]
[UTCDate "2026.11.30"]
[UTCTime "22:22:38"]
[WhiteElo "3438"]
[BlackElo "3115"]
[TimeControl "180"]
[Termination "Hikaru won by resignation"]
[StartTime "22:22:38"]
[EndDate "2026.11.30"]
[EndTime "22:26:50"]
[Link "https://www.chess.com/game/live/188409047816"]

1. e3 {[%clk 0:03:00]} 1... Nf6 {[%clk 0:03:00]} 2. c4 {[%clk 0:02:59.8]} 2... c5 {[%clk 0:02:58.4]} 3. Nf3 {[%clk 0:02:59.6]} 3... g6 {[%clk 0:02:57.6]} 4. b3 {[%clk 0:02:59]} 4... Bg7 {[%clk 0:02:57.2]} 5. Bb2 {[%clk 0:02:58.9]} 5... O-O {[%clk 0:02:56.9]} 6. g3 {[%clk 0:02:58.5]} 6... Nc6 {[%clk 0:02:56.1]} 7. Bg2 {[%clk 0:02:58.1]} 7... b6 {[%clk 0:02:53.7]} 8. O-O {[%clk 0:02:53.7]} 8... Bb7 {[%clk 0:02:52.8]} 9. Qe2 {[%clk 0:02:52.9]} 9... d5 {[%clk 0:02:50.9]} 10. cxd5 {[%clk 0:02:48.4]} 10... Nxd5 {[%clk 0:02:50.8]} 11. Bxg7 {[%clk 0:02:47.7]} 11... Kxg7 {[%clk 0:02:50.7]} 12. Rd1 {[%clk 0:02:46.8]} 12... Nf6 {[%clk 0:02:44.5]} 13. Nc3 {[%clk 0:02:42.5]} 13... Rc8 {[%clk 0:02:40.6]} 14. Rac1 {[%clk 0:02:34.3]} 14... Qd7 {[%clk 0:02:39.3]} 15. d4 {[%clk 0:02:29.1]} 15... cxd4 {[%clk 0:02:34.4]} 16. Nxd4 {[%clk 0:02:27]} 16... Nxd4 {[%clk 0:02:33.7]} 17. Rxd4 {[%clk 0:02:26.9]} 17... Qc7 {[%clk 0:02:32.4]} 18. e4 {[%clk 0:02:20.8]} 18... Qe5 {[%clk 0:02:23.3]} 19. Qd2 {[%clk 0:02:16.9]} 19... Qa5 {[%clk 0:02:09]} 20. b4 {[%clk 0:02:11.8]} 20... Qa3 {[%clk 0:02:06.1]} 21. e5 {[%clk 0:02:08.8]} 21... Bxg2 {[%clk 0:01:58.3]} 22. exf6+ {[%clk 0:02:07.7]} 22... exf6 {[%clk 0:01:58.2]} 23. Kxg2 {[%clk 0:02:07.1]} 23... Rc6 {[%clk 0:01:47.4]} 24. Ne2 {[%clk 0:02:05.8]} 24... Rxc1 {[%clk 0:01:39.9]} 25. Nxc1 {[%clk 0:02:05.7]} 25... Rc8 {[%clk 0:01:38.4]} 26. Nb3 {[%clk 0:02:02.6]} 26... Qa4 {[%clk 0:01:38]} 27. Qe2 {[%clk 0:01:58.7]} 27... Rc7 {[%clk 0:01:34]} 28. h4 {[%clk 0:01:56.5]} 28... h5 {[%clk 0:01:32.7]} 29. Re4 {[%clk 0:01:53.8]} 29... Qc6 {[%clk 0:01:28.2]} 30. Qf3 {[%clk 0:01:52.8]} 30... Qc2 {[%clk 0:01:26.9]} 31. Re2 {[%clk 0:01:51.2]} 31... Qb1 {[%clk 0:01:24.8]} 32. Qa8 {[%clk 0:01:47.4]} 32... Rd7 {[%clk 0:01:08.1]} 33. Re8 {[%clk 0:01:43.5]} 33... f5 {[%clk 0:01:07.7]} 34. Rg8+ {[%clk 0:01:41.3]} 34... Kf6 {[%clk 0:01:06.8]} 35. Qc6+ {[%clk 0:01:38.7]} 35... Ke7 {[%clk 0:01:05.2]} 36. Rg7 {[%clk 0:01:29]} 36... Qe4+ {[%clk 0:00:58.7]} 37. Qxe4+ {[%clk 0:01:27.8]} 37... fxe4 {[%clk 0:00:58.6]} 38. Rg8 {[%clk 0:01:25.5]} 38... Rc7 {[%clk 0:00:56.1]} 39. Ra8 {[%clk 0:01:21.4]} 39... Kf6 {[%clk 0:00:54.3]} 40. Nd2 {[%clk 0:01:16.1]} 40... Kf5 {[%clk 0:00:50.8]} 41. Nf1 {[%clk 0:01:14.8]} 41... Ke5 {[%clk 0:00:47]} 42. Ne3 {[%clk 0:01:14.1]} 42... f5 {[%clk 0:00:46.7]} 43. Re8+ {[%clk 0:01:12.1]} 43... Kf6 {[%clk 0:00:46.4]} 44. Nd5+ {[%clk 0:01:10.6]} 1-0
"""

    @Test fun `une partie Lichess réelle se lit`() {
        val games = OnlineGameParser.games(lichessGame, "DrNykterstein")
        assertEquals(1, games.size)
        assertEquals(OnlineSpeed.Blitz, games[0].speed)
        assertEquals(OnlineOutcome.Win, games[0].outcome)
        assertEquals("Budanov_Aleksandr", games[0].opponent)
        assertEquals("Polish Opening: King's Indian Variation", games[0].opening)
        assertNotNull(com.chesslab.library.GameSignature.of(PgnSanitizer.sanitize(games[0].pgn)))
    }

    @Test fun `une partie Chess_com réelle se lit`() {
        val games = OnlineGameParser.games(chessComGame + "\n\n\n" + chessComGame, "hikaru")
        assertEquals(2, games.size)
        assertEquals(OnlineSpeed.Blitz, games[0].speed)
        assertEquals("English Opening Anglo Indian Kings Indian Defense", games[0].opening)
        assertNotNull(games[0].dateMs)
        assertNotNull(com.chesslab.library.GameSignature.of(PgnSanitizer.sanitize(games[0].pgn)))
    }
}
