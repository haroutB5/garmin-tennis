import Toybox.Lang;
import Toybox.Test;

// LineCall auto scoring (source/AutoScore.mc): the messages, which player an
// end means as the players change ends, and never scoring a point twice.

(:test)
module AT {
    const NOW_S = 1700000000;

    // An award as Auto.parse gives it: [end, reason, seq, phoneS, serverEnd, isPoint].
    function aw(end as Number, reason as Number, n as Number) as Array<Number> {
        return [end, reason, n, NOW_S, 0, 0] as Array<Number>;
    }

    function match(first as Number) as TennisMatch {
        return new TennisMatch(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, first);
    }

    function game(m as TennisMatch, w as Number) as Void {
        for (var i = 0; i < 4; i++) {
            m.point(w);
        }
    }
}

(:test)
function autoParsesAwardsAndServerEnds(logger as Logger) as Boolean {
    var a = Auto.parse({"t" => "call", "c" => "OUT", "s" => 0, "m" => 30, "n" => 7, "w" => 1700000000, "x" => 0, "p" => "NEAR", "r" => "OUT"}) as Array<Number>;
    Test.assertEqual(a[0], Auto.NEAR);
    Test.assertEqual(a[1], Auto.R_OUT);
    Test.assertEqual(a[2], 7);
    Test.assertEqual(a[3], 1700000000);
    Test.assertEqual(a[4], 0);
    Test.assertEqual(a[5], 0);
    var p = Auto.parse({"t" => "point", "p" => "FAR", "r" => "DB", "n" => 8, "w" => 1700000001}) as Array<Number>;
    Test.assertEqual(p[0], Auto.FAR);
    Test.assertEqual(p[1], Auto.R_DB);
    Test.assertEqual(p[5], 1);
    var pn = Auto.parse({"t" => "point", "p" => "NEAR", "r" => "NET", "n" => 9, "w" => 1700000002}) as Array<Number>;
    Test.assertEqual(pn[0], Auto.NEAR);
    Test.assertEqual(pn[1], Auto.R_NET);
    Test.assertEqual(pn[5], 1);
    Test.assert(Auto.reasonWord(Auto.R_NET).equals("net"));
    // A serve call with only the server's end.
    var e = Auto.parse({"t" => "call", "c" => "FAULT", "s" => 1, "e" => "FAR"}) as Array<Number>;
    Test.assertEqual(e[0], 0);
    Test.assertEqual(e[4], Auto.FAR);
    // Nothing for auto scoring: a plain call (0.5.0 format), junk, a half award.
    Test.assert(Auto.parse({"t" => "call", "c" => "OUT", "n" => 1}) == null);
    Test.assert(Auto.parse({"t" => "point", "p" => "UP", "r" => "DB"}) == null);
    Test.assert(Auto.parse({"t" => "point", "p" => "FAR"}) == null);
    Test.assert(Auto.parse({"t" => "ping", "p" => "FAR", "r" => "DB"}) == null);
    Test.assert(Auto.parse("point") == null);
    Test.assert(Auto.parse(null) == null);
    // The 0.5.0 call parser ignores the point message and the new keys.
    Test.assert(Call.parse({"t" => "point", "p" => "FAR", "r" => "DB"}) == null);
    var c = Call.parse({"t" => "call", "c" => "OUT", "m" => 30, "p" => "NEAR", "r" => "OUT", "e" => "FAR"}) as Array<Number>;
    Test.assertEqual(c[0], Call.OUT);
    return true;
}

(:test)
function autoEndFlipsFollowTheChangeOfEnds(logger as Logger) as Boolean {
    var m = AT.match(Tennis.ME);
    Test.assertEqual(m.endFlips, 0);
    AT.game(m, Tennis.ME);         // 1-0: change ends
    Test.assertEqual(m.endFlips, 1);
    AT.game(m, Tennis.OPP);        // 1-1: no change
    Test.assertEqual(m.endFlips, 1);
    AT.game(m, Tennis.ME);         // 2-1: change
    Test.assertEqual(m.endFlips, 2);
    m.undo();                      // back to 40-0 in the fourth... third game
    Test.assertEqual(m.endFlips, 1);
    return true;
}

(:test)
function autoAwardsTheRightPlayerAtEitherEnd(logger as Logger) as Boolean {
    var m = AT.match(Tennis.ME);
    var s = new AutoScorer(Auto.NEAR);          // I start at the camera end
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 1), 0, AT.NOW_S, m), Tennis.ME);
    Test.assertEqual(s.onAward(AT.aw(Auto.FAR, Auto.R_OUT, 2), 10000, AT.NOW_S, m), Tennis.OPP);
    // After the first game we change ends: the camera end is theirs now.
    AT.game(m, Tennis.ME);
    Test.assertEqual(s.myEnd(m), Auto.FAR);
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 3), 20000, AT.NOW_S, m), Tennis.OPP);
    Test.assertEqual(s.onAward(AT.aw(Auto.FAR, Auto.R_DB, 4), 30000, AT.NOW_S, m), Tennis.ME);
    Test.assertEqual(s.onAward(AT.aw(Auto.FAR, Auto.R_NET, 14), 38000, AT.NOW_S, m), Tennis.ME);
    // Set mid-match ("I'm at the camera end now") is kept as the end at the start.
    s.setNow(Auto.NEAR, m);
    Test.assertEqual(s.base, Auto.FAR);
    Test.assertEqual(s.myEnd(m), Auto.NEAR);
    s.setNow(Auto.OFF, m);
    Test.assert(!s.isOn());
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 5), 40000, AT.NOW_S, m), Auto.SKIP_OFF);
    return true;
}

(:test)
function autoDoubleFaultGoesToTheReceiverOrNowhere(logger as Logger) as Boolean {
    var m = AT.match(Tennis.OPP);               // they serve from the far end, I receive at the camera end
    var s = new AutoScorer(Auto.NEAR);
    var df = [Auto.NEAR, Auto.R_DF, 1, AT.NOW_S, Auto.FAR, 0] as Array<Number>;
    Test.assertEqual(s.onAward(df, 0, AT.NOW_S, m), Tennis.ME);
    // The phone says the server is at the camera end, the score says they serve from the far end: no point until it agrees.
    var wrong = [Auto.FAR, Auto.R_DF, 2, AT.NOW_S, Auto.NEAR, 0] as Array<Number>;
    Test.assertEqual(s.onAward(wrong, 10000, AT.NOW_S, m), Auto.SKIP_ENDS);
    Test.assert(s.doubt);
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 3), 20000, AT.NOW_S, m), Auto.SKIP_ENDS);
    // A serve call that agrees clears it.
    Test.assertEqual(s.onAward([0, 0, 4, AT.NOW_S, Auto.FAR, 0] as Array<Number>, 30000, AT.NOW_S, m), Auto.NO_AWARD);
    Test.assert(!s.doubt);
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 5), 40000, AT.NOW_S, m), Tennis.ME);
    // A double fault given to the server is wrong whatever the ends say.
    Test.assertEqual(s.onAward(AT.aw(Auto.FAR, Auto.R_DF, 6), 50000, AT.NOW_S, m), Auto.SKIP_ENDS);
    return true;
}

(:test)
function autoNeverCountsAPointTwice(logger as Logger) as Boolean {
    var m = AT.match(Tennis.ME);
    var s = new AutoScorer(Auto.NEAR);
    // The same message twice (a retried send): once.
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 1), 0, AT.NOW_S, m), Tennis.ME);
    m.point(Tennis.ME);
    s.applied(Tennis.ME, 0, m);
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 1), 100, AT.NOW_S, m), Auto.SKIP_DUP);
    // Another award within the window: not scored.
    Test.assertEqual(s.onAward(AT.aw(Auto.FAR, Auto.R_DB, 2), 2000, AT.NOW_S, m), Auto.SKIP_RECENT);
    // I tap ME too, 1.5 s after the award: nothing more.
    Test.assertEqual(s.onManual(Tennis.ME, 1500, m), Auto.TAP_SKIP);
    // I tap THEM instead: the point moves (the caller undoes the award and scores THEM).
    Test.assertEqual(s.onManual(Tennis.OPP, 1600, m), Auto.TAP_SWAP);
    m.undo();
    m.point(Tennis.OPP);
    // That tap was mine: an award arriving now is the same point.
    Test.assertEqual(s.onAward(AT.aw(Auto.FAR, Auto.R_OUT, 3), 3000, AT.NOW_S, m), Auto.SKIP_MANUAL);
    // Long after: the next point scores.
    Test.assertEqual(s.onAward(AT.aw(Auto.FAR, Auto.R_OUT, 4), 30000, AT.NOW_S, m), Tennis.OPP);
    m.point(Tennis.OPP);
    s.applied(Tennis.OPP, 30000, m);
    // BACK undid the award, then I tap the other player: an ordinary point.
    m.undo();
    Test.assertEqual(s.onManual(Tennis.ME, 31000, m), Auto.TAP_SCORE);
    // A tap after the window is an ordinary point too.
    m.point(Tennis.ME);
    s.applied(Tennis.ME, 50000, m);
    Test.assertEqual(s.onManual(Tennis.ME, 57000, m), Auto.TAP_SCORE);
    return true;
}

(:test)
function autoSkipsStaleAwardsAndClosedMatches(logger as Logger) as Boolean {
    var m = AT.match(Tennis.ME);
    var s = new AutoScorer(Auto.NEAR);
    var old = [Auto.NEAR, Auto.R_OUT, 1, AT.NOW_S - 30, 0, 0] as Array<Number>;
    Test.assertEqual(s.onAward(old, 0, AT.NOW_S, m), Auto.SKIP_STALE);
    Test.assertEqual(s.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 2), 0, AT.NOW_S, null), Auto.SKIP_NO_MATCH);
    // Off by default.
    var off = new AutoScorer(Auto.OFF);
    Test.assertEqual(off.onAward(AT.aw(Auto.NEAR, Auto.R_OUT, 3), 0, AT.NOW_S, m), Auto.SKIP_OFF);
    Test.assertEqual(off.onManual(Tennis.ME, 0, m), Auto.TAP_SCORE);
    return true;
}
