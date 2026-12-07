import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// Simulator-only (tools/sim/inject.jungle): feeds PhoneLink the messages LineCall
// would send, on a fixed schedule counted from the first second of the score
// screen (ScoreView's 1 s tick calls simInjectTick). Pairs with
// tools/sim/scripts/scenario-calls.sh, which takes the screenshots.
(:inject)
var simT0 as Number? = null;
(:inject)
var simNext as Number = 0;

(:inject)
function simInjectStart() as Void {
}

(:inject)
function simMsg(c as String, s as Number, m as Number, n as Number, x as Number, ageS as Number) as Dictionary {
    return {"t" => "call", "c" => c, "s" => s, "m" => m, "n" => n, "w" => Time.now().value() - ageS, "x" => x};
}

(:inject)
function simInjectTick() as Void {
    var now = System.getTimer();
    if (simT0 == null) {
        simT0 = now;
    }
    var t = now - (simT0 as Number);
    // [due ms, what]
    var due = [3000, 10000, 17000, 24000, 31000, 38000, 45000] as Array<Number>;
    while (simNext < due.size() && t >= due[simNext]) {
        var i = simNext;
        simNext++;
        var l = phoneLink();
        if (i == 0) {
            var msg = simMsg("OUT", 0, 34, 1, 0, 0);
            l.handle(msg);
            l.handle(msg);   // delivered twice: shows once
        } else if (i == 1) {
            l.handle(simMsg("FAULT", 1, 12, 2, 0, 0));
        } else if (i == 2) {
            l.handle(simMsg("CLOSE", 0, 2, 3, 0, 0));
        } else if (i == 3) {
            l.handle(simMsg("DOUBLE_FAULT", 2, 21, 4, 0, 0));
        } else if (i == 4) {
            l.handle(simMsg("IN", 0, -15, 5, 0, 0));
        } else if (i == 5) {
            l.handle(simMsg("OUT", 0, 9, 6, 1, 0));
        } else {
            l.handle(simMsg("OUT", 0, 50, 7, 0, 120));        // queued 2 minutes ago: dropped
            l.handle({"t" => "ping"});                         // not a call: ignored
            l.handle("garbage");
            System.println("PhoneLink received " + l.received);
        }
    }
}
