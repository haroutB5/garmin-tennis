import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// Simulator-only (tools/sim/inject-auto.jungle): LineCall auto scoring (0.6.0).
// Feeds PhoneLink the awards LineCall would send, counted from the score
// screen's first tick. Pairs with tools/sim/scripts/scenario-autoscore.sh,
// which taps and takes the screenshots. Me at the camera end, me serving.
(:inject)
var simT0 as Number? = null;
(:inject)
var simNext as Number = 0;
(:inject)
var simFirst as Dictionary? = null;
(:inject)
var simDb as Dictionary? = null;

(:inject)
function simInjectStart() as Void {
}

(:inject)
function simCall(c as String, s as Number, n as Number, extra as Dictionary) as Dictionary {
    var d = {"t" => "call", "c" => c, "s" => s, "m" => 30, "n" => n, "w" => Time.now().value(), "x" => 0};
    var k = extra.keys();
    for (var i = 0; i < k.size(); i++) {
        d.put(k[i], extra.get(k[i]));
    }
    return d;
}

(:inject)
function simPoint(p as String, n as Number) as Dictionary {
    return {"t" => "point", "p" => p, "r" => "DB", "n" => n, "w" => Time.now().value()};
}

(:inject)
function simInjectTick() as Void {
    var now = System.getTimer();
    if (simT0 == null) {
        simT0 = now;
    }
    var t = now - (simT0 as Number);
    var due = [1000, 3000, 10000, 17000, 25000, 32000, 39000, 46000, 53000, 60000] as Array<Number>;
    while (simNext < due.size() && t >= due[simNext]) {
        var i = simNext;
        simNext++;
        var l = phoneLink();
        var c = getApp().controller;
        if (i == 0) {
            l.setAutoNow(Auto.NEAR, c != null ? c.match : null);          // I'm at the camera end
        } else if (i == 1) {
            simFirst = simCall("OUT", 0, 1, {"p" => "NEAR", "r" => "OUT"});
            l.handle(simFirst);                                             // point ME
        } else if (i == 2) {
            simDb = simPoint("FAR", 2);
            l.handle(simDb);                                                // double bounce: point THEM
        } else if (i == 3) {
            l.handle(simCall("OUT", 0, 3, {"p" => "FAR", "r" => "OUT"}));   // point THEM (then I tap ME: moved)
        } else if (i == 4) {
            l.handle(simCall("DOUBLE_FAULT", 2, 4, {"p" => "FAR", "r" => "DF", "e" => "NEAR"})); // I double-faulted
        } else if (i == 5) {
            l.handle(simCall("DOUBLE_FAULT", 2, 5, {"p" => "NEAR", "r" => "DF", "e" => "FAR"})); // ends disagree
        } else if (i == 6) {
            l.handle(simPoint("NEAR", 6));                                  // still in doubt: not scored
        } else if (i == 7) {
            l.handle(simCall("FAULT", 1, 7, {"e" => "NEAR"}));               // agrees again
        } else if (i == 8) {
            l.handle(simFirst);                                             // delivered again: the call shows, no point
            l.handle(simDb);                                                // and this one not at all
        } else {
            l.handle(simCall("OUT", 0, 9, {"p" => "FAR", "r" => "OUT"}));   // right after my own tap: not scored
            System.println("PhoneLink received " + l.received);
        }
    }
}
