import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;
import Toybox.Time;

// Close call replays (source/CloseCall.mc). The records are LineCall's own
// (as the phone sends them): every verdict, near and far.
(:test)
module CCFix {
    const IN_NEAR = [1, 0, 0, 0, 0, -1000, 17000, -118850, 165, 610, -240, 70, 1100, 7254, 335, 0, 1765400123];
    const FAULT_NEAR = [1, 2, 2, 2, 0, -1000, 20450, -64000, 0, 1235, 350, 100, 1100, 9000, 335, 0, 1765400123];
    const OUT_FAR = [1, 1, 0, 1, 0, 1000, -12000, 118850, 275, 1385, 600, 160, 1100, 6000, 335, 0, 1765400123];
    const IN_FAR = [1, 0, 1, 1, 1000, 0, 41150, 75000, -330, 336, -400, 100, 1100, 12687, 335, 0, 1765400123];
    const CLOSE_NEAR = [1, 4, 1, 0, -1000, 0, -41150, -80000, 0, 945, 60, 200, 1100, 9000, 335, 0, 1765400123];
    const CLOSE_FAR = [1, 4, 0, 1, 0, 1000, 8000, 118850, 0, 2785, 1900, 4000, 1100, 9000, 335, 0, 1765400123];

    function msg(r as Array<Number>, n as Number, w as Number) as Dictionary {
        return {"t" => "cc", "r" => r, "n" => n, "w" => w};
    }

    function all() as Array<Array<Number>> {
        return [IN_NEAR, FAULT_NEAR, OUT_FAR, IN_FAR, CLOSE_NEAR, CLOSE_FAR] as Array<Array<Number>>;
    }

    function near(a as Float, b as Float, tol as Float) as Boolean {
        return (a - b).abs() <= tol;
    }
}

(:test)
function ccParsesLineCallsRecord(logger as Logger) as Boolean {
    var r = CC.parse(CCFix.msg(CCFix.FAULT_NEAR as Array<Number>, 3, 1765400124)) as Array<Number>;
    Test.assertEqual(r.size(), CC.SIZE);
    for (var i = 0; i < CC.SIZE; i++) {
        Test.assertEqual(r[i], (CCFix.FAULT_NEAR as Array<Number>)[i]);
    }
    // Longs (as some phones send) are fine.
    var l = [] as Array<Number or Long>;
    for (var i = 0; i < CC.SIZE; i++) {
        l.add((CCFix.IN_NEAR as Array<Number>)[i].toLong());
    }
    Test.assert(CC.parse({"t" => "cc", "r" => l}) != null);
    return true;
}

(:test)
function ccRejectsWhatItCannotDraw(logger as Logger) as Boolean {
    Test.assert(CC.parse(null) == null);
    Test.assert(CC.parse({"t" => "call", "c" => "OUT"}) == null);
    Test.assert(CC.parse({"t" => "cc"}) == null);
    Test.assert(CC.parse({"t" => "cc", "r" => [1, 2, 3]}) == null);
    Test.assert(CC.parse({"t" => "cc", "r" => "1,0,0"}) == null);
    // Another record version, an unknown kind, no direction out of the court, no error: not drawn.
    var cases = [[0, 2], [1, 7], [4, 0], [11, 0]] as Array<Array<Number>>;
    for (var k = 0; k < cases.size(); k++) {
        var r = (CCFix.IN_NEAR as Array<Number>).slice(0, null);
        r[cases[k][0]] = cases[k][1];
        if (cases[k][0] == 4) {
            r[5] = 0;
        }
        Test.assert(CC.parse(CCFix.msg(r, 1, 0)) == null);
    }
    var s = (CCFix.IN_NEAR as Array<Number>).slice(0, null);
    s[10] = 90000;   // 9 m from the line: not a close call
    Test.assert(CC.parse(CCFix.msg(s, 1, 0)) == null);
    var str = (CCFix.IN_NEAR as Array<Number>).slice(0, null) as Array;
    str[3] = "far";
    Test.assert(CC.parse({"t" => "cc", "r" => str}) == null);
    return true;
}

(:test)
function ccVerdictsAndHighlights(logger as Logger) as Boolean {
    var want = [[CC.V_IN, CC.H_OVERLAP], [CC.V_OUT, CC.H_GAP], [CC.V_OUT, CC.H_GAP], [CC.V_IN, CC.H_OVERLAP],
                [CC.V_CLOSE, CC.H_NONE], [CC.V_CLOSE, CC.H_NONE]] as Array<Array<Number>>;
    var all = CCFix.all();
    for (var i = 0; i < all.size(); i++) {
        var s = new CCScene(all[i]);
        Test.assertEqual(s.verdict, want[i][0]);
        Test.assertEqual(s.highlight, want[i][1]);
        Test.assertEqual(s.far, ((all[i][3] & 1) != 0));
    }
    // IN whose mark (17 cm long with its skid) stops short of the paint: an outline only.
    // OUT with no gap: an outline only.
    var inside = (CCFix.IN_NEAR as Array<Number>).slice(0, null);
    inside[10] = -2500;
    Test.assertEqual(new CCScene(inside).highlight, CC.H_IN_OUTLINE);
    var touch = (CCFix.FAULT_NEAR as Array<Number>).slice(0, null);
    touch[10] = -50;
    Test.assertEqual(new CCScene(touch).highlight, CC.H_OUT_OUTLINE);
    Test.assertEqual(CC.word(CC.V_CLOSE), "TOO CLOSE TO CALL");
    Test.assertEqual(CC.color(CC.V_IN), CC.LIME);
    Test.assertEqual(CC.color(CC.V_OUT), CC.RED);
    Test.assertEqual(CC.color(CC.V_CLOSE), CC.AMBER);
    return true;
}

// As on the phone: the mark's point nearest to good is exactly the judge's
// margin from the line's outer edge, and the gap reaches from the edge to it.
(:test)
function ccMarkSitsAtTheJudgesMargin(logger as Logger) as Boolean {
    var all = CCFix.all();
    for (var i = 0; i < all.size(); i++) {
        var s = new CCScene(all[i]);
        var e = s.ellipseLocal(360, 0.0);
        var minB = 1e9;
        for (var j = 1; j < e.size(); j += 2) {
            if (e[j] < minB) {
                minB = e[j];
            }
        }
        var m = all[i][10] / 10000.0;
        Test.assert(CCFix.near(minB, m, 0.0005));
        Test.assert(CCFix.near(s.nearB, m, 1e-6));
        Test.assert(CCFix.near(s.semiAcross, all[i][14] / 10000.0, 1e-6));
        // The foot is on the line's outer edge: b = 0 there, and the world point maps back.
        Test.assert(CCFix.near(s.localB(s.fx, s.fy), 0.0, 1e-5));
        Test.assert(CCFix.near(s.localA(s.worldX(0.3, -0.2), s.worldY(0.3, -0.2)), 0.3, 1e-4));
        Test.assert(CCFix.near(s.localB(s.worldX(0.3, -0.2), s.worldY(0.3, -0.2)), -0.2, 1e-4));
        if (s.highlight == CC.H_GAP) {
            var g = s.gapLocal();
            Test.assert(CCFix.near(g[1], 0.0, 1e-6));
            Test.assert(CCFix.near(g[5], m, 1e-6));
        }
        // "From above" holds the whole mark, the paint, and (too close) the halo.
        Test.assert(s.spanM >= CC.SPAN);
        Test.assert(s.minB <= -CC.LW && s.maxB >= s.nearB + s.spanOut);
    }
    // A far too-close call: its halo (2 sigma, at most 1.5 m) widens the view, to 3 m at most.
    Test.assert(CCFix.near(new CCScene(CCFix.CLOSE_FAR as Array<Number>).spanM, CC.SPAN_MAX, 1e-6));
    // The near one (sigma 2 cm): the halo fits, under 3 m.
    var cn = new CCScene(CCFix.CLOSE_NEAR as Array<Number>).spanM;
    Test.assert(cn > CC.SPAN && cn < 1.5);
    Test.assert(CCFix.near(new CCScene(CCFix.IN_NEAR as Array<Number>).spanM, CC.SPAN, 1e-6) || new CCScene(CCFix.IN_NEAR as Array<Number>).spanM > CC.SPAN);
    return true;
}

(:test)
function ccPaintBandClip(logger as Logger) as Boolean {
    // A 10 cm square straddling the paint (b -0.05 .. 0): what is on the paint is left.
    var q = ccClipBand([0.0, -0.08, 0.1, -0.08, 0.1, 0.02, 0.0, 0.02] as Array<Float>, -CC.LW, 0.0);
    var lo = 1.0;
    var hi = -1.0;
    for (var i = 1; i < q.size(); i += 2) {
        lo = q[i] < lo ? q[i] : lo;
        hi = q[i] > hi ? q[i] : hi;
    }
    Test.assert(CCFix.near(lo, -0.05, 1e-6) && CCFix.near(hi, 0.0, 1e-6));
    // Off the paint: nothing.
    Test.assertEqual(ccClipBand([0.0, 0.1, 0.1, 0.1, 0.1, 0.2] as Array<Float>, -CC.LW, 0.0).size(), 0);
    // The screen box clip: far outside -> null, inside -> as it was.
    Test.assert(CCProj.boxed([5000.0, 5000.0, 5100.0, 5000.0, 5100.0, 5100.0] as Array<Float>, 0.0, 0.0, 454.0, 454.0) == null);
    var p = CCProj.boxed([10.0, 10.0, 100.0, 10.0, 100.0, 100.0] as Array<Float>, 0.0, 0.0, 454.0, 454.0) as Array;
    Test.assertEqual(p.size(), 3);
    return true;
}

// The camera ends at ground level, inside the court, looking across the line at the mark.
(:test)
function ccCameraEndsLookingAcrossTheLine(logger as Logger) as Boolean {
    var all = CCFix.all();
    for (var i = 0; i < all.size(); i++) {
        var s = new CCScene(all[i]);
        var c0 = s.cameraAt(0.0);
        Test.assert(CCFix.near(c0[2], 9.5, 1e-4));
        // Behind the mark's half: the far half is seen from the far end.
        Test.assert(s.far ? c0[1] < 0 : c0[1] > 0);
        var g = s.cameraAt(CCReplay.GROUND);
        Test.assert(CCFix.near(g[2], 0.075, 1e-4));
        Test.assert(s.localB(g[0], g[1]) < 0.0);                     // inside the court
        Test.assert(CCFix.near(s.localA(g[3], g[4]), s.markA, 1e-3));  // aimed at the mark
        var p = new CCProj();
        p.set(g, 454.0, 454.0);
        Test.assert(p.depth(s.worldX(s.markA, s.markB), s.worldY(s.markA, s.markB)) > 0);
    }
    return true;
}

(:test)
function ccReadoutsAsThePhone(logger as Logger) as Boolean {
    Test.assertEqual(CC.readMain(CCFix.IN_NEAR as Array<Number>), "2.4 cm on the line");
    Test.assertEqual(CC.readSub(CCFix.IN_NEAR as Array<Number>), "±0.7 cm · near baseline");
    Test.assertEqual(CC.readMain(CCFix.FAULT_NEAR as Array<Number>), "3.5 cm out");
    Test.assertEqual(CC.place(CCFix.FAULT_NEAR as Array<Number>), "near service line · serve");
    Test.assertEqual(CC.readMain(CCFix.CLOSE_FAR as Array<Number>), "19 cm out");
    Test.assertEqual(CC.readSub(CCFix.CLOSE_FAR as Array<Number>), "±40 cm · far baseline, not sure");
    var inside = (CCFix.IN_NEAR as Array<Number>).slice(0, null);
    inside[10] = -1200;   // 12 cm: 6.7 cm ball + 5 cm paint, then 0.3 cm
    Test.assertEqual(CC.readMain(inside), "0.3 cm inside the line");
    Test.assertEqual(CC.kindWord(CCFix.FAULT_NEAR as Array<Number>), "FAULT");
    Test.assertEqual(CC.cm(12.4), "12");
    Test.assertEqual(CC.cm(-0.04), "0.0");
    return true;
}

(:test)
function ccKeepsTheLastFewNewestFirst(logger as Logger) as Boolean {
    CC.forgetAll();
    Test.assertEqual(CC.recent().size(), 0);
    var all = CCFix.all();
    for (var i = 0; i < all.size(); i++) {
        Test.assert(CC.remember(all[i]));
    }
    Test.assert(!CC.remember(all[5]));          // the same record again: kept once
    var l = CC.recent();
    Test.assertEqual(l.size(), CC.KEEP);
    Test.assert(CC.same(l[0], all[5]));         // newest first
    Test.assert(CC.same(l[CC.KEEP - 1], all[1])); // the oldest went
    CC.forgetAll();
    return true;
}

// The phone link: a fresh record prompts (behind a call on screen), a late one is only kept.
(:test)
function ccPhoneLinkPromptsAndKeeps(logger as Logger) as Boolean {
    CC.forgetAll();
    var now = Time.now().value();
    var l = new PhoneLink();
    l.handle(CCFix.msg(CCFix.CLOSE_NEAR as Array<Number>, 4, now - 600));   // queued 10 minutes ago
    Test.assert(!l.promptActive());
    Test.assertEqual(CC.recent().size(), 1);
    l.handle(CCFix.msg(CCFix.OUT_FAR as Array<Number>, 5, now));
    Test.assert(l.promptActive());
    Test.assertEqual(l.received, 2);
    l.handle(CCFix.msg(CCFix.OUT_FAR as Array<Number>, 5, now));            // delivered twice
    Test.assertEqual(l.received, 2);
    Test.assert(l.promptBack());
    Test.assert(!l.promptActive());
    // START on a prompt would open the replay; here only the newest is checked as kept.
    l.handle(CCFix.msg(CCFix.IN_FAR as Array<Number>, 7, now));
    Test.assert(l.promptActive());
    Test.assert(CC.same(CC.recent()[0], CCFix.IN_FAR as Array<Number>));
    Test.assert(l.promptBack());
    CC.forgetAll();
    return true;
}
