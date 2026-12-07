import Toybox.Lang;

// Pure tennis scoring engine. No device APIs: everything here is unit tested
// (test/TennisMatchTests.mc) and drives the UI and the FIT recording.
//
// Player indexes: Tennis.ME = 0 (the watch wearer), Tennis.OPP = 1.
module Tennis {
    const ME = 0;
    const OPP = 1;

    // Match formats
    const FMT_BO3 = 0;        // best of 3 sets
    const FMT_BO5 = 1;        // best of 5 sets
    const FMT_UNLIMITED = 2;  // sets until you stop
    const FMT_TB7 = 3;        // one tiebreak, first to 7, win by 2
    const FMT_TB10 = 4;       // one match tiebreak, first to 10, win by 2
    const FMT_COUNT = 5;

    // Deuce rules (what happens at 40-40)
    const DEUCE_AD = 0;       // advantage: win by two points
    const DEUCE_GOLDEN = 1;   // golden point / no-ad: next point wins
    const DEUCE_STAR = 2;     // star point: two advantage cycles, the third deuce is a deciding point
    const DEUCE_COUNT = 3;

    // Deciding set (best of 3 / 5 only)
    const FINAL_FULL = 0;     // full set, 7-point tiebreak at 6-6
    const FINAL_SUPER_TB = 1; // 10-point match tiebreak instead of the deciding set

    // How a completed set was decided (history entry index 4)
    const KIND_SET = 0;       // on games (6-4, 7-5)
    const KIND_SET_TB = 1;    // 7-point tiebreak at 6-6 (7-6)
    const KIND_MATCH_TB = 2;  // a tiebreak that is the whole set (super tiebreak, TB7/TB10 match)

    // Event bits returned by point()
    const EV_GAME = 1;
    const EV_SET = 2;
    const EV_MATCH = 4;
    const EV_CHANGE_ENDS = 8;
    const EV_TB_START = 16;

    const SIDE_DEUCE = 0;     // serve from the right half of the server's baseline
    const SIDE_AD = 1;        // serve from the left half

    // Screen columns of the court diagram. The watch always shows the court
    // from my end: me at the bottom, them at the top (the same halves I tap).
    const COL_LEFT = 0;
    const COL_RIGHT = 1;

    // Screen column the server stands in behind their baseline. Deuce is the
    // server's own right: screen-right for me at the bottom, screen-left for
    // them at the top (they face me). The ad side is the other one.
    function serveColumn(server as Number, side as Number) as Number {
        var right = side == SIDE_DEUCE;
        if (server == OPP) {
            right = !right;
        }
        return right ? COL_RIGHT : COL_LEFT;
    }

    // Screen column of the service box the serve must land in (the diagonal
    // one, in the receiver's half).
    function targetColumn(server as Number, side as Number) as Number {
        return 1 - serveColumn(server, side);
    }

    const MAX_UNDO = 50;

    // History entry layout: [gamesMe, gamesOpp, tbMe, tbOpp, kind,
    //                        servedMe, servedWonMe, servedOpp, servedWonOpp]
    const H_TB_ME = 2;
    const H_TB_OPP = 3;
    const H_KIND = 4;
    const H_SP_ME = 5;
    const H_SW_ME = 6;
    const H_SP_OPP = 7;
    const H_SW_OPP = 8;
}

class TennisMatch {
    // Configuration (fixed for the match)
    var format as Number;
    var deuceRule as Number;
    var finalMode as Number;
    var firstServer as Number;

    // State (everything below is restored by undo)
    var pts as Array<Number> = [0, 0];          // points in the current game or tiebreak
    var games as Array<Number> = [0, 0];        // games in the current set
    var sets as Array<Number> = [0, 0];         // sets won
    var history as Array<Array<Number> > = [] as Array<Array<Number> >; // completed sets
    var inTb as Boolean = false;
    var tbTarget as Number = 7;
    var tbKind as Number = Tennis.KIND_SET_TB;
    var tbStarter as Number = 0;                // served the first point of the tiebreak
    var server as Number = 0;                   // serves the next point
    var gameServer as Number = 0;               // serves the current game (outside tiebreaks)
    var over as Boolean = false;
    var winner as Number = -1;
    var srvPlayed as Array<Number> = [0, 0];    // match: points served by each player
    var srvWon as Array<Number> = [0, 0];       // match: of those, won by the server
    var setSrvPlayed as Array<Number> = [0, 0]; // current set
    var setSrvWon as Array<Number> = [0, 0];
    var lastEvents as Number = 0;
    var pointCount as Number = 0;
    // Changes of ends so far (EV_CHANGE_ENDS): odd = each player is at the
    // other end from where they started. LineCall auto scoring uses it.
    var endFlips as Number = 0;

    hidden var _undo as Array<Array> = [] as Array<Array>;

    function initialize(fmt as Number, deuce as Number, finalSet as Number, first as Number) {
        format = fmt;
        deuceRule = deuce;
        finalMode = finalSet;
        firstServer = first;
        server = first;
        gameServer = first;
        if (fmt == Tennis.FMT_TB7) {
            startTb(7, first, Tennis.KIND_MATCH_TB);
        } else if (fmt == Tennis.FMT_TB10) {
            startTb(10, first, Tennis.KIND_MATCH_TB);
        }
    }

    // ---- scoring -----------------------------------------------------------

    // Award the next point to player w. Returns Tennis.EV_* bits.
    function point(w as Number) as Number {
        if (over || (w != Tennis.ME && w != Tennis.OPP)) {
            return 0;
        }
        pushUndo();
        var s = server;
        srvPlayed[s] += 1;
        setSrvPlayed[s] += 1;
        if (w == s) {
            srvWon[s] += 1;
            setSrvWon[s] += 1;
        }
        pointCount += 1;
        var ev = inTb ? tbPoint(w) : gamePoint(w);
        if ((ev & Tennis.EV_CHANGE_ENDS) != 0) {
            endFlips += 1;
        }
        lastEvents = ev;
        return ev;
    }

    hidden function gamePoint(w as Number) as Number {
        var l = 1 - w;
        var decisive = isDecidingPoint();
        pts[w] += 1;
        if (pts[w] >= 4 && (pts[w] - pts[l] >= 2 || decisive)) {
            return winGame(w);
        }
        return 0;
    }

    hidden function winGame(w as Number) as Number {
        games[w] += 1;
        pts = [0, 0];
        var ev = Tennis.EV_GAME;
        gameServer = 1 - gameServer;
        server = gameServer;
        if (games[w] >= 6 && games[w] - games[1 - w] >= 2) {
            return ev | winSet(w, Tennis.KIND_SET);
        }
        if ((games[0] + games[1]) % 2 == 1) {
            ev |= Tennis.EV_CHANGE_ENDS;
        }
        if (games[0] == 6 && games[1] == 6) {
            // The player whose turn it is to serve starts the tiebreak.
            startTb(7, gameServer, Tennis.KIND_SET_TB);
            ev |= Tennis.EV_TB_START;
        }
        return ev;
    }

    hidden function tbPoint(w as Number) as Number {
        var l = 1 - w;
        pts[w] += 1;
        if (pts[w] >= tbTarget && pts[w] - pts[l] >= 2) {
            if (tbKind == Tennis.KIND_SET_TB) {
                games[w] += 1;
            }
            return Tennis.EV_GAME | winSet(w, tbKind);
        }
        var n = pts[0] + pts[1];
        server = tbServerForPoint(n);
        return (n % 6 == 0) ? Tennis.EV_CHANGE_ENDS : 0;
    }

    // Server of tiebreak point n (0-based): A, B, B, A, A, B, B, ...
    function tbServerForPoint(n as Number) as Number {
        return (((n + 1) / 2) % 2 == 0) ? tbStarter : 1 - tbStarter;
    }

    hidden function startTb(target as Number, starter as Number, kind as Number) as Void {
        inTb = true;
        tbTarget = target;
        tbKind = kind;
        tbStarter = starter;
        server = starter;
        pts = [0, 0];
    }

    hidden function winSet(w as Number, kind as Number) as Number {
        var entry = [games[0], games[1], -1, -1, kind,
                     setSrvPlayed[0], setSrvWon[0], setSrvPlayed[1], setSrvWon[1]] as Array<Number>;
        var setGames = games[0] + games[1];
        if (kind != Tennis.KIND_SET) {
            entry[Tennis.H_TB_ME] = pts[0];
            entry[Tennis.H_TB_OPP] = pts[1];
        }
        if (kind == Tennis.KIND_MATCH_TB) {
            // A match tiebreak counts as one game, won 1-0.
            entry[0] = (w == Tennis.ME) ? 1 : 0;
            entry[1] = (w == Tennis.OPP) ? 1 : 0;
            setGames = 1;
        }
        history.add(entry);
        sets[w] += 1;

        // Who serves first next: after a tiebreak, the player who received first in it.
        if (kind != Tennis.KIND_SET) {
            gameServer = 1 - tbStarter;
        }
        server = gameServer;
        inTb = false;
        pts = [0, 0];
        games = [0, 0];
        setSrvPlayed = [0, 0];
        setSrvWon = [0, 0];

        var ev = Tennis.EV_SET;
        if (matchDecided()) {
            over = true;
            winner = w;
            return ev | Tennis.EV_MATCH;
        }
        if (setGames % 2 == 1) {
            ev |= Tennis.EV_CHANGE_ENDS;
        }
        if (nextSetIsSuperTb()) {
            startTb(10, gameServer, Tennis.KIND_MATCH_TB);
            ev |= Tennis.EV_TB_START;
        }
        return ev;
    }

    function setsToWin() as Number {
        if (format == Tennis.FMT_BO3) {
            return 2;
        } else if (format == Tennis.FMT_BO5) {
            return 3;
        } else if (format == Tennis.FMT_UNLIMITED) {
            return 0;
        }
        return 1;
    }

    hidden function matchDecided() as Boolean {
        var need = setsToWin();
        return need > 0 && (sets[0] >= need || sets[1] >= need);
    }

    hidden function nextSetIsSuperTb() as Boolean {
        if (finalMode != Tennis.FINAL_SUPER_TB) {
            return false;
        }
        var need = setsToWin();
        if (need < 2) {
            return false;
        }
        return sets[0] == need - 1 && sets[1] == need - 1;
    }

    // ---- undo --------------------------------------------------------------

    hidden function pushUndo() as Void {
        var h = [] as Array<Array<Number> >;
        for (var i = 0; i < history.size(); i++) {
            h.add(history[i]); // entries are never mutated once added
        }
        var snap = [pts[0], pts[1], games[0], games[1], sets[0], sets[1],
                    inTb ? 1 : 0, tbTarget, tbKind, tbStarter, server, gameServer,
                    over ? 1 : 0, winner,
                    srvPlayed[0], srvPlayed[1], srvWon[0], srvWon[1],
                    setSrvPlayed[0], setSrvPlayed[1], setSrvWon[0], setSrvWon[1],
                    lastEvents, pointCount, h, endFlips] as Array;
        _undo.add(snap);
        if (_undo.size() > Tennis.MAX_UNDO) {
            _undo = _undo.slice(1, null);
        }
    }

    function canUndo() as Boolean {
        return _undo.size() > 0;
    }

    function undoDepth() as Number {
        return _undo.size();
    }

    // Revert the last point. Returns false when there is nothing to undo.
    function undo() as Boolean {
        var n = _undo.size();
        if (n == 0) {
            return false;
        }
        var s = _undo[n - 1];
        _undo = _undo.slice(0, n - 1);
        pts = [s[0] as Number, s[1] as Number];
        games = [s[2] as Number, s[3] as Number];
        sets = [s[4] as Number, s[5] as Number];
        inTb = (s[6] as Number) == 1;
        tbTarget = s[7] as Number;
        tbKind = s[8] as Number;
        tbStarter = s[9] as Number;
        server = s[10] as Number;
        gameServer = s[11] as Number;
        over = (s[12] as Number) == 1;
        winner = s[13] as Number;
        srvPlayed = [s[14] as Number, s[15] as Number];
        srvWon = [s[16] as Number, s[17] as Number];
        setSrvPlayed = [s[18] as Number, s[19] as Number];
        setSrvWon = [s[20] as Number, s[21] as Number];
        lastEvents = s[22] as Number;
        pointCount = s[23] as Number;
        history = s[24] as Array<Array<Number> >;
        endFlips = s[25] as Number;
        return true;
    }

    // ---- queries for the UI ------------------------------------------------

    function isDeuce() as Boolean {
        return !inTb && pts[0] == pts[1] && pts[0] >= 3;
    }

    // 1 at the first 40-40, 2 at the second, ...; 0 when not at deuce.
    function deuceNumber() as Number {
        return isDeuce() ? pts[0] - 2 : 0;
    }

    // True when the next point decides the game (golden point, or star point at the third deuce).
    function isDecidingPoint() as Boolean {
        if (!isDeuce()) {
            return false;
        }
        if (deuceRule == Tennis.DEUCE_GOLDEN) {
            return true;
        }
        return deuceRule == Tennis.DEUCE_STAR && deuceNumber() >= 3;
    }

    // Player holding advantage, or -1.
    function advantage() as Number {
        if (inTb || pts[0] < 3 || pts[1] < 3 || pts[0] == pts[1]) {
            return -1;
        }
        return pts[0] > pts[1] ? Tennis.ME : Tennis.OPP;
    }

    // "0", "15", "30", "40", "AD" (or tiebreak points).
    function pointLabel(p as Number) as String {
        if (inTb) {
            return pts[p].toString();
        }
        var a = advantage();
        if (a >= 0) {
            return a == p ? "AD" : "40";
        }
        if (pts[p] >= 3) {
            return "40";
        }
        return ["0", "15", "30"][pts[p]] as String;
    }

    // Side the next point is served from: deuce (right) after an even number of points.
    function serveSide() as Number {
        return ((pts[0] + pts[1]) % 2 == 0) ? Tennis.SIDE_DEUCE : Tennis.SIDE_AD;
    }

    // Court diagram for the next point: [server, server's screen column,
    // target box column, 1 when the receiver picks the side (golden/star
    // point: then both columns are open and the two column values are -1)].
    function courtServe() as Array<Number> {
        if (isDecidingPoint()) {
            return [server, -1, -1, 1] as Array<Number>;
        }
        var side = serveSide();
        return [server, Tennis.serveColumn(server, side), Tennis.targetColumn(server, side), 0] as Array<Number>;
    }

    function setNumber() as Number {
        return history.size() + 1;
    }

    function isSuperTb() as Boolean {
        return inTb && tbKind == Tennis.KIND_MATCH_TB;
    }

    // Completed sets, my score first: "6-4 6-7(5) [10-8]".
    function scoreString() as String {
        var out = "";
        for (var i = 0; i < history.size(); i++) {
            var h = history[i];
            if (i > 0) {
                out += " ";
            }
            out += setString(h);
        }
        return out;
    }

    static function setString(h as Array<Number>) as String {
        var kind = h[Tennis.H_KIND];
        if (kind == Tennis.KIND_MATCH_TB) {
            return "[" + h[Tennis.H_TB_ME].toString() + "-" + h[Tennis.H_TB_OPP].toString() + "]";
        }
        var s = h[0].toString() + "-" + h[1].toString();
        if (kind == Tennis.KIND_SET_TB) {
            // Convention: show the loser's tiebreak points.
            var lo = h[Tennis.H_TB_ME] < h[Tennis.H_TB_OPP] ? h[Tennis.H_TB_ME] : h[Tennis.H_TB_OPP];
            s += "(" + lo.toString() + ")";
        }
        return s;
    }

    // Points I won on my serve / on the opponent's serve.
    function myServeWon() as Number {
        return srvWon[Tennis.ME];
    }

    function myServePlayed() as Number {
        return srvPlayed[Tennis.ME];
    }

    function myReturnWon() as Number {
        return srvPlayed[Tennis.OPP] - srvWon[Tennis.OPP];
    }

    function myReturnPlayed() as Number {
        return srvPlayed[Tennis.OPP];
    }
}
