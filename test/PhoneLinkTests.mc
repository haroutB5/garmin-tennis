import Toybox.Lang;
import Toybox.Test;

// The LineCall message format (source/PhoneLink.mc, module Call).
(:test)
function callParsesAFullMessage(logger as Logger) as Boolean {
    var c = Call.parse({"t" => "call", "c" => "FAULT", "s" => 2, "m" => 12, "n" => 7, "w" => 1700000000, "x" => 0});
    Test.assert(c != null);
    var a = c as Array<Number>;
    Test.assertEqual(a[0], Call.FAULT);
    Test.assertEqual(a[1], 2);
    Test.assertEqual(a[2], 12);
    Test.assertEqual(a[3], 7);
    Test.assertEqual(a[4], 1700000000);
    Test.assertEqual(a[5], 0);
    return true;
}

(:test)
function callKindsAndDefaults(logger as Logger) as Boolean {
    var kinds = ["IN", "OUT", "FAULT", "DOUBLE_FAULT", "CLOSE"] as Array<String>;
    var want = [Call.IN, Call.OUT, Call.FAULT, Call.DOUBLE_FAULT, Call.CLOSE] as Array<Number>;
    for (var i = 0; i < kinds.size(); i++) {
        var c = Call.parse({"t" => "call", "c" => kinds[i]}) as Array<Number>;
        Test.assertEqual(c[0], want[i]);
        Test.assertEqual(c[1], 0);    // no serve number: rally
        Test.assertEqual(c[3], -1);   // no sequence
        Test.assertEqual(c[4], 0);    // no stamp
    }
    // A test call, a Long margin, an impossible serve number.
    var t = Call.parse({"t" => "call", "c" => "OUT", "x" => 1, "m" => 5l, "s" => 9}) as Array<Number>;
    Test.assertEqual(t[5], 1);
    Test.assertEqual(t[2], 5);
    Test.assertEqual(t[1], 0);
    return true;
}

(:test)
function callRejectsOtherMessages(logger as Logger) as Boolean {
    Test.assert(Call.parse(null) == null);
    Test.assert(Call.parse("OUT") == null);
    Test.assert(Call.parse([1, 2]) == null);
    Test.assert(Call.parse({"t" => "ping"}) == null);
    Test.assert(Call.parse({"c" => "OUT"}) == null);
    Test.assert(Call.parse({"t" => "call", "c" => "LET"}) == null);
    Test.assert(Call.parse({"t" => "call", "c" => 1}) == null);
    return true;
}

(:test)
function callStaleAndWords(logger as Logger) as Boolean {
    Test.assert(!Call.isStale(0, 1700000000));            // no stamp: shown
    Test.assert(!Call.isStale(1700000000, 1700000005));   // 5 s old: shown
    Test.assert(!Call.isStale(1700000003, 1700000000));   // phone clock ahead: shown
    Test.assert(Call.isStale(1700000000, 1700000021));    // queued while the app was closed: dropped
    Test.assertEqual(Call.detail(Call.OUT, 34), "34 cm out");
    Test.assertEqual(Call.detail(Call.IN, -15), "15 cm in");
    Test.assertEqual(Call.detail(Call.CLOSE, 2), "too close to call");
    Test.assertEqual(Call.word(Call.DOUBLE_FAULT), "DOUBLE FAULT");
    Test.assert(Call.serveLabel(0) == null);
    Test.assertEqual(Call.serveLabel(2), "2nd serve");
    Test.assertEqual(Call.bg(Call.CLOSE), Call.AMBER_BG);
    Test.assertEqual(Call.bg(Call.FAULT), Call.RED_BG);
    return true;
}
