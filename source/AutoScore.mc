import Toybox.Lang;

// LineCall auto scoring (0.6.0). Pure logic, no device APIs: unit tested in
// test/AutoScoreTests.mc; PhoneLink.mc feeds it and applies the result.
//
// LineCall awards a point to an END of the court, never to a player: NEAR is
// the phone's end (the camera stands behind that baseline), FAR the other.
// It sends one only when it is sure (a double fault, a rally ball out, a ball
// into the net, a clear double bounce); everything else stays a tap on the watch.
//   on a call:          p "NEAR" | "FAR" (the end that won), r "DF" | "OUT",
//                       e the server's end on a serve call (no p needed)
//   t "point" message:  p, r "DB" | "NET", n, w
//
// The watch knows which end its wearer is on: set once in the match menu
// ("LineCall scoring": camera end / far end, as you stand now). The score
// counts the changes of ends (TennisMatch.endFlips), so it follows them.
// A serve call's server end is checked against the score's server: if they
// disagree, nothing is scored until they agree again ("check your end").
//
// Never twice for one point: an award seen before (same n and w) is dropped;
// an award within WINDOW_MS of a manual tap is dropped (you already scored
// it); a tap within WINDOW_MS after an award either does nothing (same
// player) or moves that point to the other player.
module Auto {
    const OFF = 0;
    const NEAR = 1;
    const FAR = 2;

    const R_DF = 1;
    const R_OUT = 2;
    const R_DB = 3;
    const R_NET = 4;

    const WINDOW_MS = 6000;
    const STALE_S = 10;      // an award older than this (sent while the watch was away) is not scored
    const SHOW_MS = 3000;    // an award on screen

    // onAward results; >= 0 is the player to give the point to.
    const NO_AWARD = -1;     // a call that only says who served
    const SKIP_OFF = -2;
    const SKIP_DUP = -3;
    const SKIP_MANUAL = -4;  // you scored this point yourself just before
    const SKIP_RECENT = -5;  // another award just before
    const SKIP_ENDS = -6;    // the phone's ends disagree with the score
    const SKIP_STALE = -7;
    const SKIP_NO_MATCH = -8;// no match on the score screen (setup, paused, over)

    // onManual results
    const TAP_SCORE = 0;
    const TAP_SKIP = 1;      // the award already gave it to this player
    const TAP_SWAP = 2;      // the award went to the other player: move it

    function other(e as Number) as Number {
        return e == NEAR ? FAR : NEAR;
    }

    function endOf(v as Object?) as Number {
        if (v instanceof String) {
            if (v.equals("NEAR")) {
                return NEAR;
            } else if (v.equals("FAR")) {
                return FAR;
            }
        }
        return 0;
    }

    function reasonOf(v as Object?) as Number {
        if (v instanceof String) {
            if (v.equals("DF")) {
                return R_DF;
            } else if (v.equals("OUT")) {
                return R_OUT;
            } else if (v.equals("DB")) {
                return R_DB;
            } else if (v.equals("NET")) {
                return R_NET;
            }
        }
        return 0;
    }

    // A phone message -> [winning end (0: none), reason, seq, phoneEpochS,
    // server end (0: unknown), 1 for a "point" message], or null when it
    // carries nothing for auto scoring.
    function parse(data as Object?) as Array<Number>? {
        if (data == null || !(data instanceof Dictionary)) {
            return null;
        }
        var d = data as Dictionary;
        var t = (d.get("t") as Object?);
        if (t == null || !(t instanceof String)) {
            return null;
        }
        var isPoint = t.equals("point");
        if (!isPoint && !t.equals("call")) {
            return null;
        }
        var p = endOf((d.get("p") as Object?));
        var r = reasonOf((d.get("r") as Object?));
        if (p == 0 || r == 0) {
            p = 0;
            r = 0;
        }
        var e = endOf((d.get("e") as Object?));
        if (p == 0 && (isPoint || e == 0)) {
            return null;
        }
        return [p, r, Call.num((d.get("n") as Object?), -1), Call.num((d.get("w") as Object?), 0), e, isPoint ? 1 : 0];
    }

    function isStale(phoneS as Number, nowS as Number) as Boolean {
        return phoneS > 0 && nowS - phoneS > STALE_S;
    }

    function reasonWord(r as Number) as String {
        if (r == R_DF) {
            return "double fault";
        } else if (r == R_OUT) {
            return "out";
        } else if (r == R_NET) {
            return "net";
        }
        return "double bounce";
    }

    function endLabel(e as Number) as String {
        if (e == NEAR) {
            return "I'm at camera end";
        } else if (e == FAR) {
            return "I'm at far end";
        }
        return "Off";
    }
}

class AutoScorer {
    // OFF, or the wearer's end at the start of the match (before any change of ends).
    var base as Number = Auto.OFF;
    var doubt as Boolean = false;

    hidden var _seen as Array<Number> = [] as Array<Number>;   // n, w, n, w, ...
    hidden var _manualMs as Number? = null;
    hidden var _autoMs as Number? = null;
    hidden var _autoPc as Number = -1;
    hidden var _autoWho as Number = -1;

    function initialize(b as Number) {
        base = (b == Auto.NEAR || b == Auto.FAR) ? b : Auto.OFF;
    }

    function isOn() as Boolean {
        return base != Auto.OFF;
    }

    // A new match: same setting, nothing remembered from the last one.
    function newMatch() as Void {
        doubt = false;
        _manualMs = null;
        _autoMs = null;
        _autoPc = -1;
        _autoWho = -1;
    }

    // My end now (OFF when auto scoring is off).
    function myEnd(m as TennisMatch) as Number {
        if (base == Auto.OFF) {
            return Auto.OFF;
        }
        return (m.endFlips % 2 == 0) ? base : Auto.other(base);
    }

    // "I'm at this end now" (or OFF): stored as the end at the start of the match.
    function setNow(e as Number, m as TennisMatch?) as Void {
        doubt = false;
        if (e != Auto.NEAR && e != Auto.FAR) {
            base = Auto.OFF;
            return;
        }
        var flips = m != null ? m.endFlips : 0;
        base = (flips % 2 == 0) ? e : Auto.other(e);
    }

    function playerFor(winEnd as Number, m as TennisMatch) as Number {
        return winEnd == myEnd(m) ? Tennis.ME : Tennis.OPP;
    }

    // A serve call said the server is at serverEnd: does the score agree?
    function checkServer(serverEnd as Number, m as TennisMatch) as Void {
        if (base == Auto.OFF || (serverEnd != Auto.NEAR && serverEnd != Auto.FAR)) {
            return;
        }
        var mine = myEnd(m);
        var expected = (m.server == Tennis.ME) ? mine : Auto.other(mine);
        doubt = expected != serverEnd;
    }

    hidden function seen(n as Number, w as Number) as Boolean {
        if (n < 0) {
            return false;
        }
        for (var i = 0; i + 1 < _seen.size(); i += 2) {
            if (_seen[i] == n && _seen[i + 1] == w) {
                return true;
            }
        }
        _seen.add(n);
        _seen.add(w);
        if (_seen.size() > 16) {
            _seen = _seen.slice(2, null);
        }
        return false;
    }

    // An award (Auto.parse) at nowMs (System.getTimer) and nowS (epoch s) for
    // match m (null: no match on the score screen). Returns the player to
    // score, or an Auto.SKIP_* / NO_AWARD code. The caller scores the point
    // and then calls applied().
    function onAward(a as Array<Number>, nowMs as Number, nowS as Number, m as TennisMatch?) as Number {
        if (base == Auto.OFF) {
            return a[0] == 0 ? Auto.NO_AWARD : Auto.SKIP_OFF;
        }
        if (a[0] != 0 && seen(a[2], a[3])) {
            return Auto.SKIP_DUP;
        }
        if (m == null || m.over) {
            return a[0] == 0 ? Auto.NO_AWARD : Auto.SKIP_NO_MATCH;
        }
        if (a[4] != 0) {
            checkServer(a[4], m);
        }
        if (a[0] == 0) {
            return Auto.NO_AWARD;
        }
        var who = playerFor(a[0], m);
        // A double fault is always the receiver's point.
        if (a[1] == Auto.R_DF && who != 1 - m.server) {
            doubt = true;
        }
        if (doubt) {
            return Auto.SKIP_ENDS;
        }
        if (Auto.isStale(a[3], nowS)) {
            return Auto.SKIP_STALE;
        }
        var t = _manualMs;
        if (t != null && nowMs - t >= 0 && nowMs - t < Auto.WINDOW_MS) {
            return Auto.SKIP_MANUAL;
        }
        t = _autoMs;
        if (t != null && nowMs - t >= 0 && nowMs - t < Auto.WINDOW_MS) {
            return Auto.SKIP_RECENT;
        }
        return who;
    }

    // The award's point was scored for who; m is the match after it.
    function applied(who as Number, nowMs as Number, m as TennisMatch) as Void {
        _autoMs = nowMs;
        _autoPc = m.pointCount;
        _autoWho = who;
    }

    // A scoring tap for who at nowMs, before it is scored.
    function onManual(who as Number, nowMs as Number, m as TennisMatch) as Number {
        var r = Auto.TAP_SCORE;
        var t = _autoMs;
        if (t != null && nowMs - t >= 0 && nowMs - t < Auto.WINDOW_MS && m.pointCount == _autoPc) {
            r = (who == _autoWho) ? Auto.TAP_SKIP : Auto.TAP_SWAP;
        }
        if (r != Auto.TAP_SKIP) {
            _manualMs = nowMs;
            _autoMs = null;
        }
        return r;
    }
}
