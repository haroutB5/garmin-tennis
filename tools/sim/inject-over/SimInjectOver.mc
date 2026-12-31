import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Simulator-only (tools/sim/inject-over.jungle): play goes on while a replay is open (0.8.0). LineCall's calls and
// points come over it, hide by a tap or BACK, and close one that nobody has touched for a while. Counted from the
// score screen's first tick; tools/sim/scripts/scenario-over.sh taps and takes the screenshots. The ball is the
// first one of tools/sim/inject-near/NearData.mc. Me at the camera end, me serving.
(:inject)
var simT0 as Number? = null;
(:inject)
var simAt as Number = 0;

(:inject)
function simInjectStart() as Void {
    CC.forgetAll();
    NB.forgetAll();
}

(:inject)
function simCall(c as String, n as Number, to as String?) as Dictionary {
    var d = {"t" => "call", "c" => c, "s" => 0, "m" => 30, "n" => n, "w" => Time.now().value(), "x" => 0};
    if (to != null) {
        d.put("p", to);
        d.put("r", "OUT");
    }
    return d;
}

(:inject)
function simPoint(to as String, n as Number) as Dictionary {
    return {"t" => "point", "p" => to, "r" => "DB", "n" => n, "w" => Time.now().value()};
}

(:inject)
function simSay(what as String) as Void {
    var c = getApp().controller;
    var p = c != null ? c.match.pts : [-1, -1] as Array<Number>;
    var l = phoneLink();
    System.println("OVER " + what + ": points " + p[0] + "-" + p[1] + ", replay " + (l.replay != null) + ", score screen " + (l.scoreView != null)
        + ", call " + l.active() + ", t=" + (System.getTimer() - (simT0 as Number)));
}

(:inject)
function simInjectTick() as Void {
    var now = System.getTimer();
    if (simT0 == null) {
        simT0 = now;
    }
    var due = [1000, 3000, 3500, 4000, 4500, 5000, 5500,   // the end I am at, the ball and its pictures
        9500, 14000, 18000,                                // over the open replay: a point by a call, an IN, a point
        20000, 40500, 41500,                               // nobody touches it any more: the next point closes it
        46000, 69000, 70000,                               // the same from the list
        74000, 76000, 80000] as Array<Number>;             // a close call's replay
    if (simAt >= due.size() || now - (simT0 as Number) < due[simAt]) {
        return;
    }
    var i = simAt;
    simAt++;
    var l = phoneLink();
    var c = getApp().controller;
    var clock = Time.now().value();
    var d = nearBall(0);
    var parts = nearPieces(0);
    if (i == 0) {
        l.setAutoNow(Auto.NEAR, c != null ? c.match : null);
    } else if (i == 1) {
        d.put("w", clock);
        var r = d.get("r") as Array<Number>;
        r[16] = clock - 3;
        l.handle(d);
    } else if (i < 7) {
        // Five messages, the rest of them with the last.
        for (var j = i - 2; j < (i == 6 ? parts.size() : i - 1); j++) {
            var p = parts[j] as Array;
            l.handle({"t" => "np", "b" => d.get("b"), "c" => p[2], "i" => p[0], "j" => p[1], "d" => p[3], "n" => 100 + j, "w" => clock});
        }
    } else if (i == 7) {
        l.handle(simCall("OUT", 1, "NEAR"));
        simSay("a call with a point");
    } else if (i == 8) {
        l.handle(simCall("IN", 2, null));
        simSay("a call");
    } else if (i == 9) {
        l.handle(simPoint("FAR", 3));
        simSay("a point");
    } else if (i == 10) {
        simSay("hidden by BACK");
    } else if (i == 11) {
        l.handle(simPoint("NEAR", 4));
        // A BACK that was meant for the replay, just as it closes: nothing is taken back.
        var sv = l.under;
        if (c != null && sv != null) {
            new ScoreDelegate(c, sv).onBack();
        }
        simSay("a point after 20 s alone, and a BACK at once");
    } else if (i == 12) {
        simSay("the score screen again");
    } else if (i == 13) {
        openCloseCalls();
        simSay("the list");
    } else if (i == 14) {
        l.handle(simPoint("FAR", 5));
        simSay("a point 20 s after one was opened from the list");
    } else if (i == 15) {
        simSay("the score screen again");
    } else if (i == 16) {
        // Another ball (no "near a line" of it), so that the close call has the old replay.
        var q = (d.get("r") as Array<Number>).slice(0, null) as Array<Number>;
        q[6] -= 9000;
        q[16] = clock - 900;
        l.openReplay(q, null);
    } else if (i == 17) {
        l.handle(simCall("FAULT", 6, null));
        simSay("a call over a close call's replay");
    } else {
        simSay("the end, received " + l.received);
    }
}
