import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;
import Toybox.Time;

// Balls near a line (source/NearBall.mc). The ball and its pictures are LineCall's own drawn test ball,
// as the phone sends it (test/NearFix.mc, written by tools/sim/near-data.py).
(:test)
module NearT {
    function ball() as NearBall {
        return NB.parse(NearFix.nearBall(0)) as NearBall;
    }

    // The ball under another number, seconds later.
    function other(id as Number) as NearBall {
        var d = NearFix.nearBall(0);
        d.put("b", id);
        var r = d.get("r") as Array<Number>;
        r[16] = r[16] + 60 * id;
        return NB.parse(d) as NearBall;
    }

    function piece(j as Number, id as Number) as Dictionary {
        var p = NearFix.nearPieces(0)[j] as Array;
        return {"t" => "np", "b" => id, "c" => p[2], "i" => p[0], "j" => p[1], "d" => p[3], "n" => j, "w" => 0};
    }

    function count() as Number {
        return NearFix.nearPieces(0).size();
    }

    // Draws all that has come, as the score screen does it, a step at a time.
    function draw(p as NearPics) as Number {
        var goes = 0;
        while (p.busy()) {
            var was = p.drawn;
            p.work(NB.STEPS);
            goes++;
            // Never more at one go than a watch allows, whatever kind the squares are of.
            Test.assert((p.drawn - was) * NB.COST[0] <= NB.STEPS + NB.COST[0]);
            Test.assert(goes < 100);
        }
        return goes;
    }
}

// The pictures with a look inside.
(:test)
class NearPicsT extends NearPics {
    function initialize(n as Number) {
        NearPics.initialize(n);
    }

    // The squares of picture k that are its own.
    function own(k as Number) as Number {
        var r = _pic.get(k) as Number;
        return (_bytes[r] as ByteArray)[_place[r] + 4];
    }
}

// The replay with a look inside.
(:test)
class NearViewT extends NearView {
    function initialize(b as NearBall) {
        NearView.initialize(b);
    }

    function scene() as CCScene {
        return _s;
    }

    function under() as Boolean {
        return covered();
    }

    // Seconds into the part that plays.
    function playAt() as Float {
        return now();
    }

    // As if it was last touched ms ago.
    function touchedFor(ms as Number) as Void {
        _touched = System.getTimer() - ms;
    }

    // As if the call that covers it had come ms earlier.
    function since(ms as Number) as Void {
        _coveredAt -= ms;
    }
}

(:test)
class PhoneLinkT extends PhoneLink {
    function initialize() {
        PhoneLink.initialize();
    }

    function closedFor(ms as Number) as Void {
        _closedAt = System.getTimer() - ms;
    }
}

(:test)
function nearReadsWhatLineCallSays(logger as Logger) as Boolean {
    var d = NearFix.nearBall(0);
    Test.assert(NB.isNear(d));
    Test.assert(NB.isNear({"t" => "np"}));
    Test.assert(!NB.isNear({"t" => "cc"}));
    Test.assert(!NB.isNear(null));
    Test.assert(!NB.isNear("nb"));
    var b = NB.parse(d) as NearBall;
    Test.assertEqual(b.word, "OUT");
    Test.assertEqual(b.dist, "3 cm past");
    Test.assertEqual(b.line, "right sideline");
    Test.assertEqual(b.note as String, "drawn test ball");
    Test.assertEqual(b.kmh, 84);
    Test.assertEqual(b.error(), "±1 cm");
    Test.assert(!b.rough());
    Test.assertEqual((b.flight as Array<Number>).size(), NB.SIZE);
    // As some phones send numbers.
    d.put("b", 77l);
    d.put("k", 84l);
    Test.assertEqual((NB.parse(d) as NearBall).id, 77);
    // A flight it cannot draw: the ball is shown without one.
    var f = d.get("f") as Array;
    f[0] = 90000;
    Test.assert((NB.parse(d) as NearBall).flight == null);
    d.remove("f");
    d.remove("i");
    d.remove("k");
    b = NB.parse(d) as NearBall;
    Test.assert(b.flight == null && b.note == null && b.kmh == 0);
    return true;
}

(:test)
function nearRefusesWhatItCannotDraw(logger as Logger) as Boolean {
    Test.assert(NB.parse(null) == null);
    Test.assert(NB.parse("nb") == null);
    Test.assert(NB.parse({"t" => "nb"}) == null);
    var must = ["b", "r", "h", "d", "l"] as Array<String>;
    for (var i = 0; i < must.size(); i++) {
        var d = NearFix.nearBall(0);
        d.remove(must[i]);
        Test.assert(NB.parse(d) == null);
        d.put(must[i], [] as Array);
        Test.assert(NB.parse(d) == null);
    }
    var d = NearFix.nearBall(0);
    var r = d.get("r") as Array;
    r[1] = 6;   // a kind this build does not know
    Test.assert(NB.parse(d) == null);
    return true;
}

// Kind 5, "the app called nothing", is a ball's only: an older message format never has it.
(:test)
function nearNotCalled(logger as Logger) as Boolean {
    var d = NearFix.nearBall(0);
    var r = d.get("r") as Array<Number>;
    r[1] = 5;
    d.put("h", "NOT CALLED");
    var b = NB.parse(d) as NearBall;
    Test.assertEqual(new CCScene(b.rec).verdict, CC.V_NONE);
    Test.assertEqual(new CCScene(b.rec).highlight, CC.H_PLAIN);
    Test.assert(CC.parse({"t" => "cc", "r" => r}) == null);
    r[1] = 1;
    Test.assertEqual(new CCScene(r).verdict, CC.V_OUT);
    Test.assert(CC.parse({"t" => "cc", "r" => r}) != null);
    return true;
}

(:test)
function nearKeepsTheLastFew(logger as Logger) as Boolean {
    NB.forgetAll();
    Test.assert(NB.last() == null);
    for (var i = 1; i <= NB.KEEP + 2; i++) {
        var b = NearT.other(i);
        b.pics = new NearPics(3);
        Test.assert(NB.keep(b));
    }
    var l = NB.list();
    Test.assertEqual(l.size(), NB.KEEP);
    Test.assertEqual(l[0].id, NB.KEEP + 2);
    Test.assertEqual(l[NB.KEEP - 1].id, 3);
    for (var i = 0; i < l.size(); i++) {
        Test.assertEqual(l[i].pics != null, i < NB.KEEP_PICS);
    }
    // Sent again, its call taken back: the same place, the same pictures, the new words.
    var d = NearFix.nearBall(0);
    d.put("b", l[1].id);
    d.put("h", "NOT CALLED");
    d.remove("f");
    Test.assert(!NB.keep(NB.parse(d) as NearBall));
    l = NB.list();
    Test.assertEqual(l.size(), NB.KEEP);
    Test.assertEqual(l[1].word, "NOT CALLED");
    Test.assert(l[1].pics != null && l[1].flight != null);
    // Closed and opened again: all of them are there, drawn; pictures are not kept.
    NB.balls = null;
    l = NB.list();
    Test.assertEqual(l.size(), NB.KEEP);
    Test.assertEqual(l[1].word, "NOT CALLED");
    Test.assertEqual(l[1].dist, "3 cm past");
    Test.assertEqual((l[1].flight as Array<Number>)[7], (NearT.ball().flight as Array<Number>)[7]);
    Test.assert(l[0].pics == null && !l[0].coming());
    NB.forgetAll();
    Test.assertEqual(NB.list().size(), 0);
    return true;
}

// The last ball PLAYED is the one the button is for: one that comes late (the watch was away, its pictures had to wait)
// goes behind those that landed after it.
(:test)
function nearInTheOrderTheyLanded(logger as Logger) as Boolean {
    NB.forgetAll();
    var ids = [5, 8, 6, 7] as Array<Number>;
    for (var i = 0; i < ids.size(); i++) {
        Test.assert(NB.keep(NearT.other(ids[i])));
    }
    Test.assertEqual((NB.last() as NearBall).id, 8);
    var l = NB.list();
    for (var i = 0; i < 4; i++) {
        Test.assertEqual(l[i].id, 8 - i);
    }
    // In the same second: the one that came last.
    var d = NearFix.nearBall(0);
    d.put("b", 80);
    var r = d.get("r") as Array<Number>;
    r[16] = l[0].rec[16];
    Test.assert(NB.keep(NB.parse(d) as NearBall));
    Test.assertEqual((NB.last() as NearBall).id, 80);
    // Older than all that are kept: not taken, and nothing goes for it.
    for (var i = 9; NB.list().size() < NB.KEEP; i++) {
        NB.keep(NearT.other(i));
    }
    var last = NB.list()[NB.KEEP - 1].id;
    Test.assert(!NB.keep(NearT.other(1)));
    Test.assert(NB.byId(1) == null);
    Test.assertEqual(NB.list()[NB.KEEP - 1].id, last);
    NB.forgetAll();
    return true;
}

// Pictures are kept for the newest few and for the ball that is being looked at; those of others are not taken.
(:test)
function nearPicturesOfTheOpenBall(logger as Logger) as Boolean {
    NB.forgetAll();
    var a = NearT.other(1);
    NB.keep(a);
    Test.assert(NB.piece(NearT.piece(0, 1)) == a);
    NB.open = a;
    for (var i = 2; i <= NB.KEEP_PICS + 2; i++) {
        NB.keep(NearT.other(i));
    }
    Test.assert(a.pics != null);
    Test.assert(NB.wanted(a));
    Test.assert(NB.piece(NearT.piece(1, 1)) == a);
    // One further down that nobody looks at.
    Test.assert(!NB.wanted(NB.byId(2) as NearBall));
    Test.assert(NB.piece(NearT.piece(0, 2)) == null);
    Test.assert((NB.byId(2) as NearBall).pics == null);
    // Closed: with the next ball they go too.
    NB.open = null;
    NB.keep(NearT.other(20));
    Test.assert(a.pics == null);
    NB.forgetAll();
    return true;
}

// Its call taken back while the replay is open: the mark and its line take the colours of the new words, and the
// replay goes on where it is.
(:test)
function nearNewWordsInAnOpenReplay(logger as Logger) as Boolean {
    NB.forgetAll();
    var b = NearT.ball();
    NB.keep(b);
    var v = new NearViewT(b);
    v.restart();
    var was = v.scene();
    Test.assert(!was.unsure);
    var d = NearFix.nearBall(0);
    var r = d.get("r") as Array<Number>;
    r[1] = 4;   // too close to call
    d.put("h", "TOO CLOSE");
    Test.assert(!NB.keep(NB.parse(d) as NearBall));
    Test.assert(!v.scene().unsure);
    var t = v.playAt();
    v.changed(true);
    Test.assert(v.scene() != was && v.scene().unsure);
    Test.assert(v.playAt() >= t && v.playAt() < t + 1.0);
    // Pictures alone build nothing anew.
    was = v.scene();
    v.changed(false);
    Test.assert(v.scene() == was);
    v.onHide();
    NB.forgetAll();
    return true;
}

// A call covers an open replay while it shows; the replay stands still under it and goes on from there.
(:test)
function nearUnderACall(logger as Logger) as Boolean {
    NB.forgetAll();
    var b = NearT.ball();
    NB.keep(b);
    var v = new NearViewT(b);
    v.restart();
    Test.assert(!v.under());
    var l = phoneLink();
    l.handle({"t" => "call", "c" => "OUT", "m" => 30});
    Test.assert(l.active());
    var t = v.playAt();
    Test.assert(v.under());
    v.since(3000);
    // Hidden by a tap: three seconds under it do not count, and the tap says that somebody is looking.
    v.touchedFor(30000);
    Test.assert(v.idleMs() >= 30000);
    Test.assert(v.hidesCall());
    Test.assert(v.idleMs() < 1000);
    Test.assert(!l.active());
    Test.assert(!v.under());
    Test.assert(v.playAt() < t - 2.5);
    Test.assert(!v.hidesCall());
    v.onHide();
    NB.forgetAll();
    return true;
}

// A replay that closed by itself: what was meant for it does not score a moment later.
(:test)
function nearJustClosed(logger as Logger) as Boolean {
    var l = new PhoneLinkT();
    Test.assert(!l.justClosed());
    l.closedFor(100);
    Test.assert(l.justClosed());
    l.closedFor(l.CLOSED_MS + 1);
    Test.assert(!l.justClosed());
    return true;
}

// A close call and the ball near a line that it was are one entry.
(:test)
function nearIsItsCloseCall(logger as Logger) as Boolean {
    NB.forgetAll();
    NB.keep(NearT.other(1));
    NB.keep(NearT.other(2));
    var r = NearT.other(1).rec.slice(0, null) as Array<Number>;
    r[6] += 40;
    r[16] += 1;
    Test.assertEqual((NB.ofRecord(r) as NearBall).id, 1);
    r[7] += 900;
    Test.assert(NB.ofRecord(r) == null);
    r[7] -= 900;
    r[2] = 0;
    Test.assert(NB.ofRecord(r) == null);
    r[2] = 1;
    r[16] += 30;
    Test.assert(NB.ofRecord(r) == null);
    NB.forgetAll();
    return true;
}

// The words LineCall has for a distance (WatchBallTest there has the same table).
(:test)
function nearDistancesInLineCallsWords(logger as Logger) as Boolean {
    Test.assertEqual(NB.gapWords(17.8, 0.6), "18 cm past");
    Test.assertEqual(NB.gapWords(0.3, 0.0), "under 1 cm past");
    Test.assertEqual(NB.gapWords(-0.2, 0.0), "just touches");
    Test.assertEqual(NB.gapWords(-3.2, 0.0), "touches by 3 cm");
    Test.assertEqual(NB.gapWords(-13.0, 0.0), "1 cm inside");
    Test.assertEqual(NB.gapWords(-20.0, 1.0), "7 cm inside");
    // Longer than the paint and the ball together, but one end still on it.
    Test.assertEqual(NB.gapWords(-12.0, 3.0), "touches by 9 cm");
    Test.assertEqual(NB.fromWords(6.2), "6 cm from");
    Test.assertEqual(NB.fromWords(0.2), "under 1 cm from");
    Test.assertEqual(NB.fromWords(-1.0), "on the line");
    return true;
}

(:test)
function nearPicturesComeInPieces(logger as Logger) as Boolean {
    NB.forgetAll();
    var b = NearT.ball();
    NB.keep(b);
    var n = NearT.count();
    var p = new NearPicsT(NearT.piece(0, b.id).get("c") as Number);
    b.pics = p;
    Test.assert(!b.still());
    var stillAt = 0;
    var goes = 0;
    var was = 0.0;
    for (var j = 0; j < n; j++) {
        var still = b.still();
        Test.assert(NB.piece(NearT.piece(j, b.id)) == b);
        // It has come, but nothing is shown before it is drawn.
        Test.assert(p.busy() && b.coming());
        Test.assertEqual(b.still(), still);
        goes += NearT.draw(p);
        Test.assert(b.progress() > was);
        was = b.progress();
        if (stillAt == 0 && b.still()) {
            stillAt = j + 1;
            // The middle of the court, and the ball on it: the rest of the court comes after it.
            Test.assert(!p.whole());
        }
    }
    logger.debug("the still is there after " + stillAt + " of " + n + " pieces; " + p.drawn + " squares in " + goes + " goes");
    Test.assertEqual(p.upTo, p.total);
    Test.assert(!b.coming());
    Test.assertEqual(b.progress(), 1.0);
    Test.assert(stillAt >= 1 && stillAt <= 2);
    Test.assert(p.whole());
    Test.assertEqual(p.side, 128);
    Test.assertEqual(p.lo, -p.before);
    Test.assertEqual(p.hi, p.after);
    Test.assert(p.before >= 4 && p.after >= 4);
    // 120 pictures a second, in order.
    var own = 0;
    for (var k = p.lo; k <= p.hi; k++) {
        Test.assert((p.time(k) - k / 120.0).abs() < 0.0002);
        Test.assert(p.own(k) > (k.abs() < 3 ? 4 : 0));
        own += p.own(k);
        Test.assertEqual((p.picture(k) as Graphics.BufferedBitmap).getWidth(), 128);
    }
    Test.assert(p.picture(p.lo - 1) == null && p.picture(p.hi + 1) == null);
    // Every square of the court a round screen shows, once; the picture at the touch twice (with all of the court at last).
    var round = 0;
    for (var y = 0; y < 32; y++) {
        for (var x = 0; x < 32; x++) {
            var dx = (4 * x + 2 - 64).abs() - 2;
            var dy = (4 * y + 2 - 64).abs() - 2;
            if (dx * dx + dy * dy < 64 * 64) {
                round++;
            }
        }
    }
    Test.assertEqual(p.drawn, round + own + p.own(0));
    // The ball is near the middle, the line's edges run through the picture, the mark is a ball wide.
    Test.assert((p.ballX - 64).abs() < 20 && (p.ballY - 64).abs() < 20);
    Test.assert(p.ballPx > 8 && p.ballPx < 11);
    Test.assertEqual(p.mark.size(), 32);
    Test.assert((p.mark[0] - p.mark[16]).abs() > 0.8 * p.ballPx);
    Test.assert(p.paint == null && b.byPaint() == null);
    NB.forgetAll();
    return true;
}

// Bitmaps of every picture only for the newest ball and the one that is open; the others draw them again when they are opened.
(:test)
function nearPicturesOfOlderBalls(logger as Logger) as Boolean {
    NB.forgetAll();
    var b = NearT.ball();
    NB.keep(b);
    for (var j = 0; j < NearT.count(); j++) {
        NB.piece(NearT.piece(j, b.id));
    }
    var p = b.pics as NearPics;
    NearT.draw(p);
    var hi = p.hi;
    var was = p.drawn;
    NB.open = b;
    NB.keep(NearT.other(2));
    Test.assertEqual(p.hi, hi);
    Test.assert(!p.busy());
    NB.open = null;
    NB.tidy();
    Test.assert(p.still() && p.whole() && p.picture(1) == null);
    Test.assertEqual(p.hi, 0);
    Test.assertEqual(p.lo, 0);
    Test.assert(p.busy());
    NearT.draw(p);
    Test.assertEqual(p.hi, hi);
    Test.assert(p.picture(hi) != null && p.picture(p.lo) != null);
    // Neither the court nor the picture at the touch was drawn again.
    Test.assert(p.drawn - was < was / 2);
    Test.assertEqual(b.progress(), 1.0);
    NB.forgetAll();
    return true;
}

(:test)
function nearPiecesThatAreNoUse(logger as Logger) as Boolean {
    NB.forgetAll();
    var b = NearT.ball();
    // A ball it does not know.
    Test.assert(NB.piece(NearT.piece(0, b.id)) == null);
    NB.keep(b);
    // From the middle: the head is missing.
    Test.assert(NB.piece(NearT.piece(1, b.id)) == null);
    Test.assert(b.pics == null);
    // Twice.
    Test.assert(NB.piece(NearT.piece(0, b.id)) == b);
    var p = b.pics as NearPics;
    var at = p.upTo;
    var drawn = p.drawn;
    Test.assert(NB.piece(NearT.piece(0, b.id)) == null);
    Test.assertEqual(p.upTo, at);
    Test.assertEqual(p.drawn, drawn);
    // One missing in between: what comes after it waits.
    Test.assert(NB.piece(NearT.piece(2, b.id)) == b);
    Test.assertEqual(p.upTo, at);
    Test.assert(NB.piece(NearT.piece(1, b.id)) == b);
    var d = NearT.piece(2, b.id);
    Test.assertEqual(p.upTo, (d.get("i") as Number) + (d.get("j") as Number));
    // Broken: no text, no base64, cut short.
    d = NearT.piece(3, b.id);
    var s = d.get("d") as String;
    d.put("d", 5);
    Test.assert(NB.piece(d) == null);
    d.put("d", "");
    Test.assert(NB.piece(d) == null);
    d.put("d", s.substring(0, 40));
    NB.piece(d);
    Test.assert(p.upTo < p.total);
    // There are none.
    d = {"t" => "np", "b" => b.id, "c" => 0, "i" => 0, "j" => 0, "d" => ""} as Dictionary;
    Test.assert(NB.piece(d) == b);
    Test.assert(b.none && !b.coming());
    NB.forgetAll();
    return true;
}

// By the paint in the picture: said when it is not what LineCall's own line says.
(:test)
function nearByThePaint(logger as Logger) as Boolean {
    var b = NearT.ball();
    var p = new NearPics(3);
    b.pics = p;
    Test.assert(b.byPaint() == null);
    p.paint = 0.3;
    Test.assert(b.byPaint() == null);
    p.paint = -2.1;   // the paint lies further in: the ball is further past it
    Test.assertEqual(b.byPaint() as String, "5 cm past");
    p.paint = 4.2;
    Test.assertEqual(b.byPaint() as String, "touches by 1 cm");
    Test.assert(b.sided());
    // The centre line, and the phone did not know which box the serve was for: no side to be past.
    b.dist = "3 cm from";
    Test.assert(!b.sided());
    Test.assertEqual(b.byPaint() as String, "on the line");
    p.paint = -2.1;
    Test.assertEqual(b.byPaint() as String, "5 cm from");
    b.dist = "on the line";
    Test.assert(!b.sided());
    return true;
}

// Under a picture: the touch is only said of one that was taken while the ball was on the ground.
(:test)
function nearWhenAPictureWasTaken(logger as Logger) as Boolean {
    Test.assertEqual(NB.whenWords(0.0, 0), "TOUCH");
    Test.assertEqual(NB.whenWords(-0.9, 0), "TOUCH");
    Test.assertEqual(NB.whenWords(0.9, 0), "TOUCH");
    Test.assertEqual(NB.whenWords(-1.0, 0), "1 ms before");
    Test.assertEqual(NB.whenWords(-3.9, 5), "4 ms before");
    Test.assertEqual(NB.whenWords(4.1, 0), "4 ms after");
    Test.assertEqual(NB.whenWords(4.1, 5), "TOUCH");
    Test.assertEqual(NB.whenWords(6.2, 5), "6 ms after");
    Test.assertEqual(NB.whenWords(-16.4, 5), "16 ms before");
    return true;
}

// A phone message to the score screen's button, and the button itself.
(:test)
function nearButton(logger as Logger) as Boolean {
    NB.forgetAll();
    var w = 454;
    Test.assert(NearButton.box(w, w, 289) == null);
    Test.assert(!NearButton.hit(260, 227, w, w, 289));
    var l = new PhoneLink();
    var d = NearFix.nearBall(0);
    d.put("w", Time.now().value());
    l.handle(d);
    Test.assert(!l.promptActive());        // no prompt, no buzz: only the button
    Test.assert(!l.active());
    var b = NB.last() as NearBall;
    Test.assert(NearButton.isNew(b));
    var big = NearButton.box(w, w, 289) as Array<Number>;
    Test.assertEqual(big[0] + big[2], 289);
    Test.assert(big[2] > 140 && big[3] >= 54);
    Test.assert(NearButton.hit(150, 227, w, w, 289));
    b.cameAt = 0;
    var small = NearButton.box(w, w, 289) as Array<Number>;
    Test.assertEqual(small[2], small[3]);
    Test.assertEqual(small[0] + small[2], 289);
    Test.assert(!NearButton.hit(150, 227, w, w, 289));
    Test.assert(NearButton.hit(262, 227, w, w, 289));
    Test.assert(NearButton.hit(262, 227 + 50, w, w, 289));
    Test.assert(!NearButton.hit(262, 227 + 54, w, w, 289));
    Test.assert(!NearButton.hit(262, 227 - 54, w, w, 289));
    // Its pictures, through the same door.
    l.handle(NearT.piece(0, b.id));
    Test.assert(b.pics != null);
    NB.forgetAll();
    return true;
}

(:test)
function nearColours(logger as Logger) as Boolean {
    NB.colours();
    var from = [0x0000, 0xFFFF, 0xF800, 0x07E0, 0x001F, 0x8410, 0x39C7] as Array<Number>;
    var to = [0x000000, 0xFFFFFF, 0xFF0000, 0x00FF00, 0x0000FF, 0x848284, 0x393839] as Array<Number>;
    for (var i = 0; i < from.size(); i++) {
        Test.assertEqual(NB.high[from[i] >> 8] | NB.low[from[i] & 255], to[i]);
    }
    return true;
}

// The drawn flight's light camera sees the court as the close call replay's does.
(:test)
function nearEyeSeesTheCourt(logger as Logger) as Boolean {
    var poses = [
        [1.2, -21.0, 8.0, 1.2, -4.0, 0.0, 46.0],
        [4.1, -10.8, 1.7, 4.1, -7.8, 0.0, 44.0],
        [4.1, -8.22, 2.5, 4.1, -8.2, 0.0, 20.0],
        [-3.0, 3.8, 1.7, -3.0, 6.8, 0.0, 44.0]] as Array<Array<Float> >;
    var spots = [4.1, -8.2, 3.9, -7.9, 4.4, -8.5, 3.6, -7.6] as Array<Float>;
    for (var i = 0; i < 4; i++) {
        var a = new CCProj();
        var e = new NVEye();
        a.set(poses[i], 454.0, 454.0);
        e.look(poses[i], 454.0, 454.0);
        var q = i < 3 ? spots : [-3.0, 6.4, -2.0, 8.0, -4.0, 9.0, -3.3, 11.9] as Array<Float>;
        var s = e.shape(q) as Array<Graphics.Point2D>;
        Test.assertEqual(s.size(), 4);
        for (var j = 0; j < 4; j++) {
            var p = a.point(q[2 * j], q[2 * j + 1], 0.0) as Array<Float>;
            Test.assert((p[0] - s[j][0]).abs() < 0.05);
            Test.assert((p[1] - s[j][1]).abs() < 0.05);
        }
        // The fence's foot, seen or far above the screen.
        var foot = a.point(0.0, NV.FENCE, 0.0) as Array<Float>;
        Test.assert((foot[1] - e.level(NV.FENCE, 0.0)).abs() < 0.05 * CC.maxf(1.0, foot[1].abs() / 100));
        // The net: in front of the first two, under or behind the others.
        var n = e.net();
        Test.assertEqual(n != null, i < 3);
        if (n != null && i < 2) {
            var m = a.point(0.0, 0.0, 0.914) as Array<Float>;
            var got = n[0][1];
            Test.assert(i == 1 || (got[0] - m[0]).abs() < 0.1 && (got[1] - m[1]).abs() < 0.1);
        }
    }
    // What lies wholly behind the eye is nowhere.
    var e = new NVEye();
    e.look(poses[3], 454.0, 454.0);
    var s = e.shape([-3.0, -5.0, -2.0, -5.0, -2.5, -6.0] as Array<Float>);
    Test.assert(s == null || (s[0][1] > 454 && s[1][1] > 454 && s[2][1] > 454));
    return true;
}
