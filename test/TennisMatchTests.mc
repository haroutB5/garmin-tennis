import Toybox.Lang;
import Toybox.Test;

// Unit tests for the scoring engine. Run with ./test.sh (builds with
// --unit-test and runs `monkeydo <prg> venu3 -t` in the simulator).

(:test)
module T {
    const A = 0; // Tennis.ME
    const B = 1; // Tennis.OPP

    function m(fmt as Number, deuce as Number, fin as Number, first as Number) as TennisMatch {
        return new TennisMatch(fmt, deuce, fin, first);
    }

    function pointsFor(x as TennisMatch, w as Number, n as Number) as Number {
        var ev = 0;
        for (var i = 0; i < n; i++) {
            ev = x.point(w);
        }
        return ev;
    }

    // Play a game won to love by w.
    function game(x as TennisMatch, w as Number) as Number {
        return pointsFor(x, w, 4);
    }

    // Alternate games A, B, A, B... n times each (from the start of a set).
    function alternateGames(x as TennisMatch, n as Number) as Void {
        for (var i = 0; i < n; i++) {
            game(x, A);
            game(x, B);
        }
    }

    // Win a set 6-0 for w.
    function bagel(x as TennisMatch, w as Number) as Void {
        for (var i = 0; i < 6; i++) {
            game(x, w);
        }
    }

    // Alternate tiebreak points to n-n.
    function tbTo(x as TennisMatch, n as Number) as Void {
        for (var i = 0; i < n; i++) {
            x.point(A);
            x.point(B);
        }
    }

    function eq(logger as Logger, label as String, got as Object?, want as Object?) as Boolean {
        var ok = (got == null) ? (want == null) : got.equals(want);
        if (!ok) {
            logger.error(label + ": got " + got + ", want " + want);
        }
        return ok;
    }

    function arr(a as Array<Number>) as String {
        return a[0].toString() + "-" + a[1].toString();
    }
}

(:test)
function testLoveGameAndServerSwap(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    var ok = T.eq(logger, "first server", x.server, T.A);
    ok = T.eq(logger, "start label", x.pointLabel(T.A), "0") && ok;
    x.point(T.A);
    ok = T.eq(logger, "15", x.pointLabel(T.A), "15") && ok;
    x.point(T.A);
    ok = T.eq(logger, "30", x.pointLabel(T.A), "30") && ok;
    x.point(T.A);
    ok = T.eq(logger, "40", x.pointLabel(T.A), "40") && ok;
    var ev = x.point(T.A);
    ok = T.eq(logger, "game event", ev & Tennis.EV_GAME, Tennis.EV_GAME) && ok;
    ok = T.eq(logger, "games", T.arr(x.games), "1-0") && ok;
    ok = T.eq(logger, "points reset", T.arr(x.pts), "0-0") && ok;
    ok = T.eq(logger, "server swapped", x.server, T.B) && ok;
    ok = T.eq(logger, "change ends after game 1", ev & Tennis.EV_CHANGE_ENDS, Tennis.EV_CHANGE_ENDS) && ok;
    return ok;
}

(:test)
function testAdvantageDeuce(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.pointsFor(x, T.A, 3);
    T.pointsFor(x, T.B, 3);
    var ok = T.eq(logger, "deuce", x.isDeuce(), true);
    ok = T.eq(logger, "not deciding", x.isDecidingPoint(), false) && ok;
    x.point(T.A);
    ok = T.eq(logger, "AD me", x.pointLabel(T.A), "AD") && ok;
    ok = T.eq(logger, "40 them", x.pointLabel(T.B), "40") && ok;
    x.point(T.B);
    ok = T.eq(logger, "back to deuce", x.isDeuce(), true) && ok;
    ok = T.eq(logger, "deuce #2", x.deuceNumber(), 2) && ok;
    // Many deuces: still needs two in a row.
    for (var i = 0; i < 5; i++) {
        x.point(T.B);
        x.point(T.A);
    }
    ok = T.eq(logger, "deuce #7", x.deuceNumber(), 7) && ok;
    x.point(T.B);
    ok = T.eq(logger, "AD them", x.advantage(), T.B) && ok;
    var ev = x.point(T.B);
    ok = T.eq(logger, "game them", ev & Tennis.EV_GAME, Tennis.EV_GAME) && ok;
    ok = T.eq(logger, "games", T.arr(x.games), "0-1") && ok;
    return ok;
}

(:test)
function testGoldenPoint(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_GOLDEN, Tennis.FINAL_FULL, T.A);
    T.pointsFor(x, T.A, 3);
    T.pointsFor(x, T.B, 3);
    var ok = T.eq(logger, "deciding at first deuce", x.isDecidingPoint(), true);
    var ev = x.point(T.B);
    ok = T.eq(logger, "golden point wins game", ev & Tennis.EV_GAME, Tennis.EV_GAME) && ok;
    ok = T.eq(logger, "games", T.arr(x.games), "0-1") && ok;
    return ok;
}

(:test)
function testStarPoint(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_STAR, Tennis.FINAL_FULL, T.A);
    T.pointsFor(x, T.A, 3);
    T.pointsFor(x, T.B, 3);
    // Deuce 1: advantage play.
    var ok = T.eq(logger, "deuce1 not deciding", x.isDecidingPoint(), false);
    x.point(T.A);
    ok = T.eq(logger, "adv 1", x.advantage(), T.A) && ok;
    x.point(T.B);
    // Deuce 2: advantage play again.
    ok = T.eq(logger, "deuce #2", x.deuceNumber(), 2) && ok;
    ok = T.eq(logger, "deuce2 not deciding", x.isDecidingPoint(), false) && ok;
    x.point(T.B);
    ok = T.eq(logger, "adv 2", x.advantage(), T.B) && ok;
    x.point(T.A);
    // Deuce 3: star point, the next point wins.
    ok = T.eq(logger, "deuce #3", x.deuceNumber(), 3) && ok;
    ok = T.eq(logger, "star point", x.isDecidingPoint(), true) && ok;
    var ev = x.point(T.A);
    ok = T.eq(logger, "star point wins game", ev & Tennis.EV_GAME, Tennis.EV_GAME) && ok;
    ok = T.eq(logger, "games", T.arr(x.games), "1-0") && ok;

    // Converting an advantage before the star point still wins normally.
    var y = T.m(Tennis.FMT_BO3, Tennis.DEUCE_STAR, Tennis.FINAL_FULL, T.A);
    T.pointsFor(y, T.A, 3);
    T.pointsFor(y, T.B, 3);
    y.point(T.A);
    y.point(T.B);
    y.point(T.B);
    ev = y.point(T.B);
    ok = T.eq(logger, "2nd advantage converted", ev & Tennis.EV_GAME, Tennis.EV_GAME) && ok;
    ok = T.eq(logger, "games y", T.arr(y.games), "0-1") && ok;
    return ok;
}

(:test)
function testSetWithoutTiebreak(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.alternateGames(x, 5);                  // 5-5
    T.game(x, T.A);                          // 6-5: not yet
    var ok = T.eq(logger, "6-5 continues", x.sets[0], 0);
    ok = T.eq(logger, "no tb at 6-5", x.inTb, false) && ok;
    var ev = T.game(x, T.A);                 // 7-5
    ok = T.eq(logger, "set event", ev & Tennis.EV_SET, Tennis.EV_SET) && ok;
    ok = T.eq(logger, "sets", T.arr(x.sets), "1-0") && ok;
    ok = T.eq(logger, "score", x.scoreString(), "7-5") && ok;
    ok = T.eq(logger, "set 2", x.setNumber(), 2) && ok;
    // 12 games: A served game 1, so A serves game 13 (first of set 2).
    ok = T.eq(logger, "server continues alternating", x.server, T.A) && ok;
    // 6-4 set: 10 games, even: no change of ends at the set break.
    var y = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.alternateGames(y, 4);
    T.game(y, T.A);
    ev = T.game(y, T.A);
    ok = T.eq(logger, "6-4", y.scoreString(), "6-4") && ok;
    ok = T.eq(logger, "no change after 10 games", ev & Tennis.EV_CHANGE_ENDS, 0) && ok;
    return ok;
}

(:test)
function testSetTiebreakAt66(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.B);
    T.alternateGames(x, 5);                  // 5-5
    T.game(x, T.A);
    var ev = T.game(x, T.B);                 // 6-6
    var ok = T.eq(logger, "tb start", ev & Tennis.EV_TB_START, Tennis.EV_TB_START);
    ok = T.eq(logger, "in tb", x.inTb, true) && ok;
    ok = T.eq(logger, "target 7", x.tbTarget, 7) && ok;
    // B served game 1, so B serves game 13: B starts the tiebreak.
    ok = T.eq(logger, "tb starter", x.tbStarter, T.B) && ok;
    ok = T.eq(logger, "tb label", x.pointLabel(T.A), "0") && ok;
    T.tbTo(x, 6);                            // 6-6 in the tiebreak
    x.point(T.A);                            // 7-6: continues
    ok = T.eq(logger, "7-6 continues", x.inTb, true) && ok;
    x.point(T.B);
    x.point(T.A);
    ev = x.point(T.A);                       // 9-7
    ok = T.eq(logger, "set won", ev & Tennis.EV_SET, Tennis.EV_SET) && ok;
    ok = T.eq(logger, "score", x.scoreString(), "7-6(7)") && ok;
    ok = T.eq(logger, "tb over", x.inTb, false) && ok;
    // A received first in the tiebreak, so A serves first in set 2.
    ok = T.eq(logger, "next set server", x.server, T.A) && ok;
    ok = T.eq(logger, "change ends after 13 games", ev & Tennis.EV_CHANGE_ENDS, Tennis.EV_CHANGE_ENDS) && ok;
    return ok;
}

(:test)
function testTiebreakServeRotationAndSides(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_TB10, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    // Expected server per point: A, B, B, A, A, B, B, A, A
    var want = [0, 1, 1, 0, 0, 1, 1, 0, 0];
    // Sides alternate deuce, ad, deuce, ad...
    var ok = true;
    for (var i = 0; i < want.size(); i++) {
        ok = T.eq(logger, "server pt " + i, x.server, want[i]) && ok;
        ok = T.eq(logger, "side pt " + i, x.serveSide(), i % 2) && ok;
        x.point(i % 3 == 0 ? T.A : T.B);
    }
    return ok;
}

(:test)
function testTiebreakChangeEndsEverySix(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_TB10, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    var ok = true;
    for (var i = 1; i <= 13; i++) {
        var ev = x.point(i % 2 == 0 ? T.A : T.B);
        var want = (i % 6 == 0) ? Tennis.EV_CHANGE_ENDS : 0;
        ok = T.eq(logger, "change at point " + i, ev & Tennis.EV_CHANGE_ENDS, want) && ok;
    }
    return ok;
}

(:test)
function testStandaloneTiebreakTo7(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_TB7, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    var ok = T.eq(logger, "starts in tb", x.inTb, true);
    ok = T.eq(logger, "super tb kind", x.isSuperTb(), true) && ok;
    T.tbTo(x, 6);                            // 6-6
    x.point(T.A);                            // 7-6
    ok = T.eq(logger, "7-6 continues", x.over, false) && ok;
    ok = T.eq(logger, "7-6 label", x.pointLabel(T.A), "7") && ok;
    var ev = x.point(T.A);                   // 8-6
    ok = T.eq(logger, "8-6 wins", x.over, true) && ok;
    ok = T.eq(logger, "match event", ev & Tennis.EV_MATCH, Tennis.EV_MATCH) && ok;
    ok = T.eq(logger, "winner", x.winner, T.A) && ok;
    ok = T.eq(logger, "score", x.scoreString(), "[8-6]") && ok;
    ok = T.eq(logger, "no more points", x.point(T.B), 0) && ok;

    var y = T.m(Tennis.FMT_TB7, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.B);
    T.pointsFor(y, T.B, 6);
    T.pointsFor(y, T.A, 5);
    ok = T.eq(logger, "6-5 continues", y.over, false) && ok;
    y.point(T.B);
    ok = T.eq(logger, "7-5 wins", y.over, true) && ok;
    ok = T.eq(logger, "winner y", y.winner, T.B) && ok;
    ok = T.eq(logger, "score y", y.scoreString(), "[5-7]") && ok;
    return ok;
}

(:test)
function testStandaloneTiebreakTo10(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_TB10, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.tbTo(x, 9);                            // 9-9
    var ok = T.eq(logger, "9-9", T.arr(x.pts), "9-9");
    x.point(T.A);                            // 10-9
    ok = T.eq(logger, "10-9 continues", x.over, false) && ok;
    x.point(T.B);                            // 10-10
    x.point(T.A);                            // 11-10
    ok = T.eq(logger, "11-10 continues", x.over, false) && ok;
    x.point(T.A);                            // 12-10
    ok = T.eq(logger, "12-10 wins", x.over, true) && ok;
    ok = T.eq(logger, "score", x.scoreString(), "[12-10]") && ok;

    var y = T.m(Tennis.FMT_TB10, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.tbTo(y, 9);
    y.point(T.A);
    y.point(T.A);                            // 11-9
    ok = T.eq(logger, "11-9 wins", y.over, true) && ok;
    ok = T.eq(logger, "score y", y.scoreString(), "[11-9]") && ok;

    var z = T.m(Tennis.FMT_TB10, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.pointsFor(z, T.A, 9);
    ok = T.eq(logger, "9-0 continues", z.over, false) && ok;
    z.point(T.A);
    ok = T.eq(logger, "10-0 wins", z.over, true) && ok;
    return ok;
}

(:test)
function testSuperTiebreakDecider(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_GOLDEN, Tennis.FINAL_SUPER_TB, T.A);
    T.bagel(x, T.A);                         // 6-0
    var ev = 0;
    for (var i = 0; i < 6; i++) {
        ev = T.game(x, T.B);                 // 0-6
    }
    var ok = T.eq(logger, "tb start", ev & Tennis.EV_TB_START, Tennis.EV_TB_START);
    ok = T.eq(logger, "super tb", x.isSuperTb(), true) && ok;
    ok = T.eq(logger, "target 10", x.tbTarget, 10) && ok;
    // 12 games in total, A served game 1: A serves next, so starts the super tiebreak.
    ok = T.eq(logger, "starter", x.tbStarter, T.A) && ok;
    T.tbTo(x, 8);
    x.point(T.B);
    ev = x.point(T.B);                       // 8-10
    ok = T.eq(logger, "match over", x.over, true) && ok;
    ok = T.eq(logger, "winner", x.winner, T.B) && ok;
    ok = T.eq(logger, "score", x.scoreString(), "6-0 0-6 [8-10]") && ok;
    ok = T.eq(logger, "sets", T.arr(x.sets), "1-2") && ok;
    return ok;
}

(:test)
function testFullDecidingSetAndBestOf5(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.bagel(x, T.A);
    T.bagel(x, T.B);
    var ok = T.eq(logger, "third set is normal", x.inTb, false);
    T.bagel(x, T.A);
    ok = T.eq(logger, "bo3 over", x.over, true) && ok;
    ok = T.eq(logger, "bo3 winner", x.winner, T.A) && ok;

    var y = T.m(Tennis.FMT_BO5, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.bagel(y, T.A);
    T.bagel(y, T.A);
    ok = T.eq(logger, "bo5 not over at 2-0", y.over, false) && ok;
    T.bagel(y, T.B);
    T.bagel(y, T.B);
    T.bagel(y, T.B);
    ok = T.eq(logger, "bo5 over at 2-3", y.over, true) && ok;
    ok = T.eq(logger, "bo5 winner", y.winner, T.B) && ok;

    var z = T.m(Tennis.FMT_BO5, Tennis.DEUCE_AD, Tennis.FINAL_SUPER_TB, T.A);
    T.bagel(z, T.A);
    T.bagel(z, T.B);
    ok = T.eq(logger, "bo5 no super tb at 1-1", z.inTb, false) && ok;
    T.bagel(z, T.A);
    T.bagel(z, T.B);
    ok = T.eq(logger, "bo5 super tb at 2-2", z.isSuperTb(), true) && ok;
    return ok;
}

(:test)
function testUnlimitedSets(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_UNLIMITED, Tennis.DEUCE_AD, Tennis.FINAL_SUPER_TB, T.A);
    for (var i = 0; i < 4; i++) {
        T.bagel(x, T.A);
    }
    var ok = T.eq(logger, "never over", x.over, false);
    ok = T.eq(logger, "sets", T.arr(x.sets), "4-0") && ok;
    ok = T.eq(logger, "no super tb", x.inTb, false) && ok;
    return ok;
}

(:test)
function testUndo(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    var ok = T.eq(logger, "nothing to undo", x.undo(), false);
    T.pointsFor(x, T.A, 2);
    x.point(T.B);
    ok = T.eq(logger, "undo", x.undo(), true) && ok;
    ok = T.eq(logger, "points after undo", T.arr(x.pts), "2-0") && ok;
    // Undo across a game boundary restores server and points.
    T.pointsFor(x, T.A, 2);
    ok = T.eq(logger, "game won", T.arr(x.games), "1-0") && ok;
    x.undo();
    ok = T.eq(logger, "game undone", T.arr(x.games), "0-0") && ok;
    ok = T.eq(logger, "points 40-0", T.arr(x.pts), "3-0") && ok;
    ok = T.eq(logger, "server restored", x.server, T.A) && ok;
    ok = T.eq(logger, "served count", x.srvPlayed[T.A], 3) && ok;

    // Undo the match-winning point of a tiebreak-to-10, then finish differently.
    var y = T.m(Tennis.FMT_TB10, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.tbTo(y, 9);
    y.point(T.A);
    y.point(T.A);
    ok = T.eq(logger, "over", y.over, true) && ok;
    y.undo();
    ok = T.eq(logger, "not over after undo", y.over, false) && ok;
    ok = T.eq(logger, "10-9", T.arr(y.pts), "10-9") && ok;
    ok = T.eq(logger, "history cleared", y.history.size(), 0) && ok;
    y.point(T.B);
    ok = T.eq(logger, "10-10", T.arr(y.pts), "10-10") && ok;

    // Undo across a set boundary.
    var z = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.bagel(z, T.B);
    ok = T.eq(logger, "set recorded", z.scoreString(), "0-6") && ok;
    z.undo();
    ok = T.eq(logger, "set undone", z.scoreString(), "") && ok;
    ok = T.eq(logger, "games 0-5", T.arr(z.games), "0-5") && ok;
    ok = T.eq(logger, "sets 0-0", T.arr(z.sets), "0-0") && ok;

    // Undo depth is capped.
    var w = T.m(Tennis.FMT_UNLIMITED, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.pointsFor(w, T.A, Tennis.MAX_UNDO + 10);
    ok = T.eq(logger, "undo cap", w.undoDepth(), Tennis.MAX_UNDO) && ok;
    return ok;
}

(:test)
function testChangeEndsInSet(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    var ok = true;
    for (var g = 1; g <= 5; g++) {
        var ev = T.game(x, g % 2 == 0 ? T.A : T.B);
        var want = (g % 2 == 1) ? Tennis.EV_CHANGE_ENDS : 0;
        ok = T.eq(logger, "after game " + g, ev & Tennis.EV_CHANGE_ENDS, want) && ok;
    }
    return ok;
}

(:test)
function testServeReturnStats(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    // Game 1, A serving: A wins 4, B wins 2.
    x.point(T.A); x.point(T.B); x.point(T.A); x.point(T.B); x.point(T.A); x.point(T.A);
    // Game 2, B serving: A wins 1, B wins 4.
    x.point(T.A); T.pointsFor(x, T.B, 4);
    var ok = T.eq(logger, "my serve played", x.myServePlayed(), 6);
    ok = T.eq(logger, "my serve won", x.myServeWon(), 4) && ok;
    ok = T.eq(logger, "my return played", x.myReturnPlayed(), 5) && ok;
    ok = T.eq(logger, "my return won", x.myReturnWon(), 1) && ok;
    return ok;
}

(:test)
function testSetHistoryStats(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.bagel(x, T.A); // A serves games 1,3,5 (12 pts, all won); B serves 2,4,6 (12 pts, all lost)
    var h = x.history[0];
    var ok = T.eq(logger, "served me", h[Tennis.H_SP_ME], 12);
    ok = T.eq(logger, "served won me", h[Tennis.H_SW_ME], 12) && ok;
    ok = T.eq(logger, "served opp", h[Tennis.H_SP_OPP], 12) && ok;
    ok = T.eq(logger, "served won opp", h[Tennis.H_SW_OPP], 0) && ok;
    ok = T.eq(logger, "set stats reset", x.setSrvPlayed[0] + x.setSrvPlayed[1], 0) && ok;
    return ok;
}

// The serve indicator reads server, serveSide() and isDecidingPoint(): check
// them when the opponent serves first (picked on the "Who serves first?" screen).
(:test)
function testOpponentServesFirstIndicator(logger as Logger) as Boolean {
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_GOLDEN, Tennis.FINAL_FULL, T.B);
    var ok = x.server == T.B && x.firstServer == T.B && x.serveSide() == Tennis.SIDE_DEUCE;
    x.point(T.A);
    ok = ok && x.server == T.B && x.serveSide() == Tennis.SIDE_AD;
    T.pointsFor(x, T.A, 3);                 // A breaks to love: 1-0 A
    ok = ok && x.games[T.A] == 1 && x.server == T.A && x.serveSide() == Tennis.SIDE_DEUCE;
    T.pointsFor(x, T.A, 3);
    T.pointsFor(x, T.B, 3);                 // 40-40, golden point
    ok = ok && x.isDecidingPoint() && x.serveSide() == Tennis.SIDE_DEUCE && x.server == T.A;
    if (!ok) {
        logger.error("server/side for an opponent-first match");
    }
    return ok;
}

// ---- court diagram: where the server stands and which box is the target ----

// Compare courtServe() with [server, server column, target column, picks].
function courtIs(logger as Logger, label as String, x as TennisMatch, want as Array<Number>) as Boolean {
    var got = x.courtServe();
    var ok = got.size() == 4;
    for (var i = 0; ok && i < 4; i++) {
        ok = got[i] == want[i];
    }
    if (!ok) {
        logger.error(label + ": got " + got.toString() + ", want " + want.toString());
    }
    return ok;
}

(:test)
function testServeColumnsPure(logger as Logger) as Boolean {
    var L = Tennis.COL_LEFT;
    var R = Tennis.COL_RIGHT;
    // Me at the bottom: deuce = my right = screen right. Them at the top,
    // facing me: their right is screen left.
    var ok = T.eq(logger, "me deuce", Tennis.serveColumn(T.A, Tennis.SIDE_DEUCE), R);
    ok = T.eq(logger, "me ad", Tennis.serveColumn(T.A, Tennis.SIDE_AD), L) && ok;
    ok = T.eq(logger, "them deuce", Tennis.serveColumn(T.B, Tennis.SIDE_DEUCE), L) && ok;
    ok = T.eq(logger, "them ad", Tennis.serveColumn(T.B, Tennis.SIDE_AD), R) && ok;
    // The target box is always diagonal (other column).
    ok = T.eq(logger, "me deuce target", Tennis.targetColumn(T.A, Tennis.SIDE_DEUCE), L) && ok;
    ok = T.eq(logger, "me ad target", Tennis.targetColumn(T.A, Tennis.SIDE_AD), R) && ok;
    ok = T.eq(logger, "them deuce target", Tennis.targetColumn(T.B, Tennis.SIDE_DEUCE), R) && ok;
    ok = T.eq(logger, "them ad target", Tennis.targetColumn(T.B, Tennis.SIDE_AD), L) && ok;
    return ok;
}

// Game points with me serving first, through deuce and advantage, then the
// opponent's service game.
(:test)
function testCourtGameMeFirst(logger as Logger) as Boolean {
    var L = Tennis.COL_LEFT;
    var R = Tennis.COL_RIGHT;
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    var ok = courtIs(logger, "0-0", x, [T.A, R, L, 0] as Array<Number>);
    x.point(T.A);
    ok = courtIs(logger, "15-0", x, [T.A, L, R, 0] as Array<Number>) && ok;
    x.point(T.B);
    ok = courtIs(logger, "15-15", x, [T.A, R, L, 0] as Array<Number>) && ok;
    x.point(T.A); x.point(T.B);
    x.point(T.A); x.point(T.B);
    ok = courtIs(logger, "deuce", x, [T.A, R, L, 0] as Array<Number>) && ok;
    x.point(T.A);
    ok = courtIs(logger, "ad me", x, [T.A, L, R, 0] as Array<Number>) && ok;
    x.point(T.A);                                    // game me: 1-0, them to serve
    ok = courtIs(logger, "them 0-0", x, [T.B, L, R, 0] as Array<Number>) && ok;
    x.point(T.A);
    ok = courtIs(logger, "them 0-15", x, [T.B, R, L, 0] as Array<Number>) && ok;
    return ok;
}

// Opponent serving first; golden point and the third deuce of a star-point
// game hand the side to the receiver.
(:test)
function testCourtDecidingPoints(logger as Logger) as Boolean {
    var L = Tennis.COL_LEFT;
    var R = Tennis.COL_RIGHT;
    var x = T.m(Tennis.FMT_BO3, Tennis.DEUCE_GOLDEN, Tennis.FINAL_FULL, T.B);
    var ok = courtIs(logger, "them first 0-0", x, [T.B, L, R, 0] as Array<Number>);
    T.pointsFor(x, T.A, 3);
    T.pointsFor(x, T.B, 3);
    ok = courtIs(logger, "golden point", x, [T.B, -1, -1, 1] as Array<Number>) && ok;

    var s = T.m(Tennis.FMT_BO3, Tennis.DEUCE_STAR, Tennis.FINAL_FULL, T.A);
    T.pointsFor(s, T.A, 3);
    T.pointsFor(s, T.B, 3);                          // deuce 1: advantage rules
    ok = courtIs(logger, "star deuce 1", s, [T.A, R, L, 0] as Array<Number>) && ok;
    s.point(T.A); s.point(T.B);                      // deuce 2
    ok = courtIs(logger, "star deuce 2", s, [T.A, R, L, 0] as Array<Number>) && ok;
    s.point(T.B); s.point(T.A);                      // deuce 3: star point
    ok = courtIs(logger, "star point", s, [T.A, -1, -1, 1] as Array<Number>) && ok;
    return ok;
}

// Tiebreak: server 1 then 2-2, side by points played, for both first servers.
// No receiver's pick at 3-3 in a tiebreak.
(:test)
function testCourtTiebreakRotation(logger as Logger) as Boolean {
    var L = Tennis.COL_LEFT;
    var R = Tennis.COL_RIGHT;
    // Me first: A(deuce) B(ad) B(deuce) A(ad) A(deuce) B(ad) B(deuce) A(ad)
    var x = T.m(Tennis.FMT_TB7, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    var wantA = [[T.A, R, L], [T.B, R, L], [T.B, L, R], [T.A, L, R],
                 [T.A, R, L], [T.B, R, L], [T.B, L, R], [T.A, L, R]];
    var ok = true;
    for (var i = 0; i < wantA.size(); i++) {
        var w = wantA[i] as Array<Number>;
        ok = courtIs(logger, "tb me-first pt " + i, x, [w[0], w[1], w[2], 0] as Array<Number>) && ok;
        x.point(i % 2 == 0 ? T.A : T.B);
    }
    // Them first: B(deuce) A(ad) A(deuce) B(ad) B(deuce) A(ad)
    var y = T.m(Tennis.FMT_TB10, Tennis.DEUCE_GOLDEN, Tennis.FINAL_FULL, T.B);
    var wantB = [[T.B, L, R], [T.A, L, R], [T.A, R, L], [T.B, R, L], [T.B, L, R], [T.A, L, R]];
    for (var i = 0; i < wantB.size(); i++) {
        var w = wantB[i] as Array<Number>;
        ok = courtIs(logger, "tb them-first pt " + i, y, [w[0], w[1], w[2], 0] as Array<Number>) && ok;
        y.point(i % 2 == 0 ? T.A : T.B);
    }
    // 3-3 in a tiebreak with the golden-point rule: still a normal serve.
    ok = T.eq(logger, "tb 3-3 no pick", y.courtServe()[3], 0) && ok;
    // Set tiebreak at 6-6 (me served game 1, so I start it): deuce side.
    var z = T.m(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    T.alternateGames(z, 6);
    ok = T.eq(logger, "6-6 in tiebreak", z.inTb, true) && ok;
    ok = courtIs(logger, "set tb pt 0", z, [T.A, R, L, 0] as Array<Number>) && ok;
    return ok;
}

(:test)
function testAllScoresEdgeCases(logger as Logger) as Boolean {
    // Unfinished standalone TB7 includes live tiebreak score.
    var c1 = new MatchController(Tennis.FMT_TB7, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    c1.point(T.A); c1.point(T.A); c1.point(T.B);
    var ok = T.eq(logger, "unfinished tb7", c1.allScores(), "[2-1]*");

    // Unfinished super tiebreak in Bo3 includes completed sets + live super TB.
    var c2 = new MatchController(Tennis.FMT_BO3, Tennis.DEUCE_AD, Tennis.FINAL_SUPER_TB, T.A);
    T.bagel(c2.match, T.A);
    T.bagel(c2.match, T.B);
    c2.point(T.A); c2.point(T.B); c2.point(T.B);
    ok = T.eq(logger, "unfinished super tb", c2.allScores(), "6-0 0-6 [1-2]*") && ok;

    // Next match with 0 games played does not leave a trailing " | ".
    var c3 = new MatchController(Tennis.FMT_TB7, Tennis.DEUCE_AD, Tennis.FINAL_FULL, T.A);
    for (var i = 0; i < 7; i++) {
        c3.point(T.A);
    }
    ok = T.eq(logger, "match 1 done", c3.allScores(), "[7-0]") && ok;
    c3.nextMatch(T.B);
    ok = T.eq(logger, "match 2 empty no trailing pipe", c3.allScores(), "[7-0]") && ok;
    c3.point(T.B); c3.point(T.A);
    ok = T.eq(logger, "match 2 live tb", c3.allScores(), "[7-0] | [1-1]*") && ok;
    return ok;
}

(:test)
function testPrefsBoundsClamping(logger as Logger) as Boolean {
    Prefs.put(Prefs.K_FORMAT, 99);
    Prefs.put(Prefs.K_DEUCE, -5);
    Prefs.put(Prefs.K_FINAL, 7);
    var ok = T.eq(logger, "format clamped", Prefs.format(), Tennis.FMT_BO3);
    ok = T.eq(logger, "deuce clamped", Prefs.deuce(), Tennis.DEUCE_AD) && ok;
    ok = T.eq(logger, "final clamped", Prefs.finalSet(), Tennis.FINAL_FULL) && ok;
    // Restore valid defaults
    Prefs.put(Prefs.K_FORMAT, Tennis.FMT_BO3);
    Prefs.put(Prefs.K_DEUCE, Tennis.DEUCE_AD);
    Prefs.put(Prefs.K_FINAL, Tennis.FINAL_FULL);
    return ok;
}
