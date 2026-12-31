import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Simulator-only (tools/sim/inject-near.jungle): balls near a line (0.8.0). Feeds PhoneLink what
// LineCall sends, counted from the score screen's first tick (its 1 s tick and the replay's own
// ticks call simInjectTick), then opens fixed moments for the screenshots. Pairs with
// tools/sim/scripts/scenario-near.sh. The balls themselves are in NearData.mc (tools/sim/near-data.py).
//
// The steps: [ms, what, ball, piece or phase, seconds or picture]
//   0 a ball   1 a piece of its pictures   2 "there are no pictures"   3 a fixed moment   4 the list
(:inject)
var simT0 as Number? = null;
(:inject)
var simAt as Number = 0;
(:inject)
var simList as Array<Array> = [] as Array<Array>;

(:inject)
function simInjectStart() as Void {
    CC.forgetAll();
    NB.forgetAll();
}

(:inject)
function simSteps() as Array<Array> {
    var s = [] as Array<Array>;
    // The first ball as it comes in a match: the words at once, the picture at the touch while the
    // button is looked at, the rest while the replay is open.
    var n = nearPieces(0).size();
    s.add([3000, 0, 0, 0, 0.0]);
    for (var j = 0; j < n; j++) {
        s.add([j < 2 ? 5000 + 1000 * j : 16000 + 900 * j, 1, 0, j, 0.0]);
    }
    // Then fixed moments of every ball, one every 1.5 s.
    var t = 45000;
    var at = [[NV.DRAWN, 0.9], [NV.DRAWN, 1.6], [NV.DRAWN, 2.5], [NV.DRAWN, 9.0], [NV.PASS, -2.0], [NV.STILL, 0.9], [NV.STILL, 5.0]] as Array<Array>;
    for (var i = 0; i < NEAR_BALLS; i++) {
        if (i > 0) {
            s.add([t, 0, i, 0, 0.0]);
            var m = nearPieces(i).size();
            for (var j = 0; j < m; j++) {
                s.add([t, 1, i, j, 0.0]);
            }
            if (m == 0) {
                s.add([t, 2, i, 0, 0.0]);
            }
        }
        for (var k = 0; k < at.size(); k++) {
            s.add([t + 2500 + 1500 * k, 3, i, at[k][0], at[k][1]]);
        }
        t += 2500 + 1500 * at.size();
    }
    s.add([t, 4, 0, 0, 0.0]);
    return s;
}

(:inject)
function simInjectTick() as Void {
    var now = System.getTimer();
    if (simT0 == null) {
        simT0 = now;
        simList = simSteps();
    }
    // One step a tick: each has a callback to itself, as a message has.
    if (simAt >= simList.size() || now - (simT0 as Number) < (simList[simAt][0] as Number)) {
        return;
    }
    var e = simList[simAt];
    simAt++;
    var i = e[2] as Number;
    var j = e[3] as Number;
    var l = phoneLink();
    var clock = Time.now().value();
    var d = nearBall(i);
    if (e[1] == 0) {
        d.put("w", clock);
        var r = d.get("r") as Array<Number>;
        r[16] = clock - 3;
        l.handle(d);
    } else if (e[1] == 1) {
        var p = nearPieces(i)[j] as Array;
        l.handle({"t" => "np", "b" => d.get("b"), "c" => p[2], "i" => p[0], "j" => p[1], "d" => p[3], "n" => 100 + j, "w" => clock});
    } else if (e[1] == 2) {
        l.handle({"t" => "np", "b" => d.get("b"), "c" => 0, "n" => 100, "w" => clock});
    } else if (e[1] == 3) {
        l.openNear(NB.byId(d.get("b") as Number) as NearBall);
        var v = l.replay;
        if (v instanceof NearView) {
            (v as NearView).fix(j, e[4] as Float);
        }
        var st = System.getSystemStats();
        System.println("SHOT " + i + " " + j + " " + e[4] + " t=" + now + " mem " + st.usedMemory + " of " + st.totalMemory);
    } else {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        openCloseCalls();
        System.println("LIST t=" + now);
    }
}
