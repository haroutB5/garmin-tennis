import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Simulator-only (tools/sim/inject-cc.jungle): close call replays (0.7.0).
// Feeds PhoneLink what LineCall sends, counted from the score screen's first
// tick (ScoreView's 1 s tick and the replay's own tick call simInjectTick),
// then opens replays at fixed moments for the screenshots. Pairs with
// tools/sim/scripts/scenario-closecall.sh. The records are LineCall's own
// (as the phone sends them): every verdict, near and far.
(:inject)
var simT0 as Number? = null;
(:inject)
var simNext as Number = 0;

(:inject)
function simInjectStart() as Void {
    CC.forgetAll();
}

(:inject)
function simCC(r as Array<Number>, n as Number) as Dictionary {
    return {"t" => "cc", "r" => r, "n" => n, "w" => Time.now().value()};
}

(:inject)
function simRec(i as Number) as Array<Number> {
    return [
        [1, 0, 0, 0, 0, -1000, 17000, -118850, 165, 610, -240, 70, 1100, 7254, 335, 0, 1765400123],      // 0 IN near baseline
        [1, 2, 2, 2, 0, -1000, 20450, -64000, 0, 1235, 350, 100, 1100, 9000, 335, 0, 1765400123],        // 1 FAULT near service line
        [1, 1, 0, 1, 0, 1000, -12000, 118850, 275, 1385, 600, 160, 1100, 6000, 335, 0, 1765400123],      // 2 OUT far baseline
        [1, 0, 1, 1, 1000, 0, 41150, 75000, -330, 336, -400, 100, 1100, 12687, 335, 0, 1765400123],      // 3 IN far sideline
        [1, 4, 1, 0, -1000, 0, -41150, -80000, 0, 945, 60, 200, 1100, 9000, 335, 0, 1765400123],         // 4 CLOSE near sideline
        [1, 4, 0, 1, 0, 1000, 8000, 118850, 0, 2785, 1900, 4000, 1100, 9000, 335, 0, 1765400123]         // 5 CLOSE far baseline
    ][i] as Array<Number>;
}

(:inject)
function simInjectTick() as Void {
    var now = System.getTimer();
    if (simT0 == null) {
        simT0 = now;
    }
    var t = now - (simT0 as Number);
    // Frozen replays from 30 s, one every 2 s: [record, moment (s)].
    var frozen = [[1, 0.3], [0, 2.4], [0, 4.6], [0, 9.0], [1, 4.6], [1, 9.0], [2, 0.3], [2, 4.6], [2, 9.0],
                  [3, 4.6], [3, 9.0], [4, 4.6], [4, 9.0], [5, 4.6], [5, 9.0]] as Array<Array<Number or Float>>;
    var due = [3000, 16000, 20000] as Array<Number>;
    for (var i = 0; i < frozen.size(); i++) {
        due.add(30000 + 2000 * i);
    }
    due.add(30000 + 2000 * frozen.size());
    while (simNext < due.size() && t >= due[simNext]) {
        var i = simNext;
        simNext++;
        var st = System.getSystemStats();
        System.println("mem used " + st.usedMemory + " of " + st.totalMemory + " at " + i);
        var l = phoneLink();
        if (i == 0) {
            // A first-serve FAULT, then its close call record (as LineCall: the record a moment later).
            l.handle({"t" => "call", "c" => "FAULT", "s" => 1, "m" => 4, "n" => 1, "w" => Time.now().value(), "x" => 0});
            l.handle(simCC(simRec(1), 2));
            l.handle(simCC(simRec(1), 2));     // delivered twice: kept and prompted once
        } else if (i == 1) {
            l.handle(simCC(simRec(0), 3));     // a close IN with no call (IN calls off): prompt alone
        } else if (i == 2) {
            l.handle(simCC(simRec(5), 4));     // too close to call, far baseline
        } else if (i < due.size() - 1) {
            var f = frozen[i - 3];
            l.openReplay(simRec(f[0] as Number), (f[1] as Number or Float).toFloat());
        } else {
            // The list: the three records received, plus the rest for a full list.
            l.handle(simCC(simRec(2), 5));
            l.handle(simCC(simRec(3), 6));
            if (l.replay != null) {
                WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            }
            l.promptBack();
            openCloseCalls();
            System.println("PhoneLink received " + l.received);
        }
    }
}
