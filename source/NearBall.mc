import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.StringUtil;
import Toybox.System;

// Balls near a line, from LineCall 0.6.0 (0.8.0): the last one can be looked at
// again on the watch, as it was measured and as the camera saw it.
//
// LineCall sends one message for each ball that landed near a line, called or not:
//   t  "nb"
//   b  the ball: one Number, the same when it is sent again (its call was taken back)
//   r  the 17 Numbers of a close call record (CloseCall.mc); kind 5 = LineCall called nothing
//   f  its flight, 25 Numbers (left out when there is none), in the line's own frame (along
//      the line, straight out over it; from the record's foot):
//        0 ms known before the touch   1 ms on the ground   2 ms known after it
//        3, 4 where it touched, 5, 6 where it left the ground (along, out; 1/10 mm)
//        7..15   before the touch: along, out, height x t, then x t^2, then x t^3 (mm, seconds, t < 0)
//        16..24  after it left the ground, the same (t > 0 from there)
//   h  the word: OUT, FAULT, IN, CLOSE, NOT CALLED     d  the distance: "18 cm past"
//   l  the line: "right sideline"    i  a note, if one is needed    k  km/h
//   n, w  sequence number and phone clock, as a call
// then the camera's pictures of it in pieces, when nothing more urgent is waiting:
//   t  "np"
//   b  the ball      c  how many records there are in all (0: there are no pictures of this ball)
//   i  the first record of this piece, j how many, d the records as base64 text
//
// A record (all numbers big end first; places in 1/16 dot from the top left corner of the
// first dot; the phone's side is watch/WatchPictures.kt in linecall-android, change both together):
//   head     u8 1, u8 format (1), u8 squares a side, u8 zoom x 16, u8 pictures before the touch, u8 after it,
//            u16 camera dots a dot x 256, s16 x 2 the ball, u16 its width, s16 paint cm x 10 (-32768: not known),
//            s16 x 4 the line's outer edge (two points), s16 x 4 its inner edge, u8 n, s16 x 2n the mark's outline
//   court    u8 2, u8 x, u8 y, u8 n (squares from there to the right), modes (2 bits each, first in the low bits), data
//   picture  u8 3, s8 number from the touch, s16 time from it in 1/10 ms, u8 n, n x (u16 x<<11 | y<<6 | mode<<4, data)
// A square is 4 x 4 dots of RGB565. Mode 0: one colour. 1: two colours, then 2 bits a dot (a byte a
// row, left dot low): the first, the second, a third of the way, two thirds. 2: four colours, then
// 2 bits a dot. 3: sixteen colours. The court is what stands still (without the ball); a picture
// holds only the squares that differ from it.
//
// The phone only sends and the watch never answers: messages crossing each other can freeze
// a watch app. Nothing here judges: the words, the distance and the error are the phone's.
module NB {
    const SIZE = 25;
    const FORMAT = 1;
    // Kept in Storage, newest first; what came of the pictures of the newest few stays in memory.
    const KEEP = 8;
    const KEEP_PICS = 3;
    const K_STORE = "nbs";
    // The score screen's button is large this long after a new ball.
    const NEW_MS = 20000;
    // A message older than this is only kept (the watch app was closed).
    const FRESH_S = 60;
    // Pictures that have not begun to come by then are not waited for.
    const WAIT_MS = 90000;
    // Bytes of a square by its mode, and the watch's steps it takes to draw one (measured in the simulator, with squares
    // that have a new colour at every dot). A Venu 3 stops an app that takes more than 240,000 steps at one go.
    const BYTES = [2, 8, 12, 32];
    const COST = [270, 1060, 1040, 1520];
    // Steps of drawing pictures at one go: with a message and on the score screen, and between two frames of a replay.
    const STEPS = 80000;
    const STEPS_FRAME = 30000;

    var balls as Array<NearBall>? = null;
    // The ball whose replay is open.
    var open as NearBall? = null;
    // A square's colours are 16 bits: what the first and the second byte are of the 24 that a Dc takes.
    var high as Array<Number> = [] as Array<Number>;
    var low as Array<Number> = [] as Array<Number>;

    function isNear(data as Object?) as Boolean {
        if (data == null || !(data instanceof Dictionary)) {
            return false;
        }
        var t = ((data as Dictionary).get("t") as Object?);
        return t != null && t instanceof String && (t.equals("nb") || t.equals("np"));
    }

    function numbers(v as Object?, n as Number) as Array<Number>? {
        if (v == null || !(v instanceof Array) || (v as Array).size() < n) {
            return null;
        }
        var a = v as Array;
        var out = new [n] as Array<Number>;
        for (var i = 0; i < n; i++) {
            var x = CC.num(a[i] as Object?);
            if (x == null) {
                return null;
            }
            out[i] = x;
        }
        return out;
    }

    function string(v as Object?) as String? {
        return v != null && v instanceof String ? v : null;
    }

    // A message, or what was stored of one -> a ball, null when this build cannot show it.
    function parse(data as Object?) as NearBall? {
        if (data == null || !(data instanceof Dictionary)) {
            return null;
        }
        var d = data as Dictionary;
        var id = CC.num(d.get("b") as Object?);
        var r = numbers(d.get("r") as Object?, CC.SIZE);
        var word = string(d.get("h") as Object?);
        var dist = string(d.get("d") as Object?);
        var line = string(d.get("l") as Object?);
        if (id == null || r == null || !CC.drawable(r) || word == null || dist == null || line == null) {
            return null;
        }
        var f = numbers(d.get("f") as Object?, SIZE);
        if (f != null && (f[0] < 20 || f[0] > 5000 || f[1] < 0 || f[1] > 200 || f[2] < 0 || f[2] > 5000)) {
            f = null;
        }
        var k = CC.num(d.get("k") as Object?);
        return new NearBall(id, r, f, word, dist, line, string(d.get("i") as Object?), k == null ? 0 : k);
    }

    // The kept balls, newest first.
    function list() as Array<NearBall> {
        var l = balls;
        if (l != null) {
            return l;
        }
        l = [] as Array<NearBall>;
        var v = null;
        try {
            v = Application.Storage.getValue(K_STORE);
        } catch (e) {
            v = null;
        }
        if (v instanceof Array) {
            var a = v as Array;
            for (var i = 0; i < a.size() && l.size() < KEEP; i++) {
                var b = parse(a[i] as Object?);
                if (b != null) {
                    l.add(b);
                }
            }
        }
        balls = l;
        return l;
    }

    function last() as NearBall? {
        var l = list();
        return l.size() > 0 ? l[0] : null;
    }

    function byId(id as Number) as NearBall? {
        var l = list();
        for (var i = 0; i < l.size(); i++) {
            if (l[i].id == id) {
                return l[i];
            }
        }
        return null;
    }

    // The ball of a close call's record: the same line, place and moment.
    function ofRecord(r as Array<Number>) as NearBall? {
        var l = list();
        for (var i = 0; i < l.size(); i++) {
            var o = l[i].rec;
            if (o[2] == r[2] && CC.abs(o[6] - r[6]) <= 500 && CC.abs(o[7] - r[7]) <= 500 && CC.abs(o[16] - r[16]) <= 3) {
                return l[i];
            }
        }
        return null;
    }

    // A new ball goes before the ones that landed earlier: one that LineCall could not send at first may come after a
    // later one, and the button is for the last one played. A ball that is there keeps its place and pictures and
    // takes the new words. True when it is a new one.
    function keep(b as NearBall) as Boolean {
        var old = byId(b.id);
        if (old != null) {
            old.take(b);
            store();
            return false;
        }
        var l = [] as Array<NearBall>;
        var was = list();
        var i = 0;
        while (i < was.size() && was[i].rec[16] > b.rec[16]) {
            l.add(was[i]);
            i++;
        }
        if (l.size() >= KEEP) {
            return false;   // older than all that are kept
        }
        l.add(b);
        for (; i < was.size() && l.size() < KEEP; i++) {
            l.add(was[i]);
        }
        for (i = KEEP_PICS; i < l.size(); i++) {
            if (l[i] != open) {
                l[i].pics = null;
            }
        }
        balls = l;
        store();
        tidy();
        return true;
    }

    // Whether a ball's pictures are kept: the newest few, and the one that is being looked at.
    function wanted(b as NearBall) as Boolean {
        var l = list();
        for (var i = 0; i < l.size() && i < KEEP_PICS; i++) {
            if (l[i] == b) {
                return true;
            }
        }
        return b == open;
    }

    function store() as Void {
        var l = list();
        var out = [] as Array<Dictionary>;
        for (var i = 0; i < l.size(); i++) {
            out.add(l[i].stored());
        }
        try {
            Application.Storage.setValue(K_STORE, out as Application.Storage.ValueType);
        } catch (e) {
            // storage full: the balls are there until the app closes
        }
    }

    function forgetAll() as Void {
        balls = [] as Array<NearBall>;
        try {
            Application.Storage.deleteValue(K_STORE);
        } catch (e) {
        }
    }

    // One piece of a ball's pictures. The ball it is of when it brought something, else null.
    function piece(d as Dictionary) as NearBall? {
        var id = CC.num(d.get("b") as Object?);
        var total = CC.num(d.get("c") as Object?);
        var b = id != null ? byId(id) : null;
        if (b == null || total == null) {
            return null;
        }
        if (total <= 0) {
            b.none = true;
            return b;
        }
        if (!wanted(b)) {
            return null;
        }
        var first = CC.num(d.get("i") as Object?);
        var n = CC.num(d.get("j") as Object?);
        var s = string(d.get("d") as Object?);
        if (first == null || n == null || s == null || total > 1000) {
            return null;
        }
        var bytes = null;
        try {
            bytes = StringUtil.convertEncodedString(s, {
                :fromRepresentation => StringUtil.REPRESENTATION_STRING_BASE64,
                :toRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY
            });
        } catch (e) {
        }
        if (!(bytes instanceof ByteArray)) {
            return null;
        }
        var p = b.pics;
        if (p == null || p.total != total) {
            // Nothing can be drawn before the head: a piece from the middle (the app was closed meanwhile) is no use.
            if (first != 0) {
                return null;
            }
            p = new NearPics(total);
            b.pics = p;
        }
        b.none = false;
        return p.add(first, n, bytes as ByteArray) ? b : null;
    }

    // Fills high and low, once.
    function colours() as Void {
        if (high.size() > 0) {
            return;
        }
        var h = new [256] as Array<Number>;
        var l = new [256] as Array<Number>;
        for (var i = 0; i < 256; i++) {
            h[i] = ((i & 0xF8) << 16) | ((i & 0xE0) << 11) | ((i & 7) << 13) | ((i & 6) << 7);
            l[i] = ((i & 0xE0) << 5) | ((i & 0x1F) << 3) | ((i & 0x1C) >> 2);
        }
        high = h;
        low = l;
    }

    // Bitmaps of all their pictures only for the newest ball and the one that is open: the others keep the one at the touch.
    function tidy() as Void {
        var l = list();
        for (var i = 1; i < l.size(); i++) {
            var p = l[i].pics;
            if (p != null && l[i] != open) {
                p.rest();
            }
        }
    }

    // The distance in the phone's words (core/LineZoom.kt ZoomGap, WatchBall.distance): cm from the line's outer edge to
    // the mark's inner end (+ past it), slide = how much further out its other end is.
    function gapWords(cm as Float, slide as Float) as String {
        if (cm > 0) {
            return cmWords(cm) + " past";
        }
        var span = 200 * 0.0335 + 100 * CC.LW;
        var near = -cm;
        var outer = near - slide;
        if (outer > span) {
            return cmWords(outer - span) + " inside";
        }
        var on = near <= span ? near : (outer >= 0 ? outer : span);
        return on < 0.5 ? "just touches" : "touches by " + cmWords(on);
    }

    // The same for the centre line when it is not known which box a serve was for: there is no side to be in or out by.
    function fromWords(cm as Float) as String {
        return cm > 0 ? cmWords(cm) + " from" : "on the line";
    }

    // When a picture was taken, ms from the touch. The ball was on the ground for some ms: a picture taken then (1 ms either
    // side) shows the touch. The one nearest to it can be half the time between two pictures off, and a fast ball does
    // 10 cm in 4 ms.
    function whenWords(ms as Float, ground as Number) as String {
        if (ms > -1 && ms < ground + 1) {
            return "TOUCH";
        }
        var n = Math.round(ms < 0 ? -ms : ms).toNumber();
        return n + (ms < 0 ? " ms before" : " ms after");
    }

    function cmWords(cm as Float) as String {
        var n = Math.round(cm < 0 ? -cm : cm).toNumber();
        return n == 0 ? "under 1 cm" : n + " cm";
    }
}

// One ball near a line: what the phone said of it, and its pictures as far as they have come.
class NearBall {
    var id as Number;
    var rec as Array<Number>;
    var flight as Array<Number>?;
    var word as String;
    var dist as String;
    var line as String;
    var note as String?;
    var kmh as Number;
    var pics as NearPics? = null;
    // The phone said there are no pictures of it.
    var none as Boolean = false;
    // When it came (System.getTimer), 0 for one read back from Storage.
    var cameAt as Number = 0;

    function initialize(i as Number, r as Array<Number>, f as Array<Number>?, w as String, d as String, l as String, n as String?, k as Number) {
        id = i;
        rec = r;
        flight = f;
        word = w;
        dist = d;
        line = l;
        note = n;
        kmh = k;
    }

    // The same ball sent again: its words may have changed.
    function take(b as NearBall) as Void {
        rec = b.rec;
        if (b.flight != null) {
            flight = b.flight;
        }
        word = b.word;
        dist = b.dist;
        line = b.line;
        note = b.note;
        kmh = b.kmh;
    }

    function stored() as Dictionary {
        var d = {"b" => id, "r" => rec, "h" => word, "d" => dist, "l" => line, "k" => kmh};
        var f = flight;
        if (f != null) {
            d.put("f", f);
        }
        var n = note;
        if (n != null) {
            d.put("i", n);
        }
        return d;
    }

    // The far end is measured with a few dots only.
    function rough() as Boolean {
        return (rec[3] & 1) != 0 || rec[11] >= 1500;
    }

    // "±2 cm" as the phone writes it: one decimal under 1.
    function error() as String {
        var s = rec[11] / 100.0;
        return "±" + (s < 0.95 ? (s < 0.1 ? 0.1 : s).format("%.1f") : s.format("%.0f")) + " cm";
    }

    // It could be in or out by this line. Not by the centre line when the phone did not know which box a serve was for.
    function sided() as Boolean {
        return !dist.equals("on the line") && dist.find(" from") == null;
    }

    // The still at the touch can be shown.
    function still() as Boolean {
        var p = pics;
        return p != null && p.still();
    }

    // How much of the pictures is here, 0..1.
    function progress() as Float {
        var p = pics;
        return p == null ? 0.0 : p.progress();
    }

    // Pictures are on their way, or should be, or have come and are being drawn.
    function coming() as Boolean {
        var p = pics;
        if (none) {
            return false;
        }
        if (p != null) {
            return p.busy() || (p.upTo < p.total && System.getTimer() - p.lastAt < NB.WAIT_MS);
        }
        return cameAt != 0 && System.getTimer() - cameAt < NB.WAIT_MS;
    }

    // The distance measured from the paint in the picture instead of from LineCall's own line; null when the
    // paint was not found, or when it says the same.
    function byPaint() as String? {
        var p = pics;
        var c = p != null ? p.paint : null;
        if (c == null) {
            return null;
        }
        var travel = Math.toRadians(rec[13] / 100.0);
        var slide = (rec[12] / 100.0 * Math.sin(travel)).toFloat();
        var cm = rec[10] / 100.0 - c;
        var s = sided() ? NB.gapWords(cm, slide < 0 ? -slide : slide) : NB.fromWords(cm);
        return s.equals(dist) ? null : s;
    }
}

// The camera's pictures of one ball. A watch stops an app whose code runs too long at one go, so what comes is only
// kept (add) and is drawn in small steps (work): first the court, as its squares come, then a bitmap of its own for
// each picture (the court with the picture's own squares over it), the one at the touch first. What is given out
// is always complete.
class NearPics {
    var total as Number;
    // Records that are here from the first one on without a gap.
    var upTo as Number = 0;
    // When the last piece came.
    var lastAt as Number = 0;

    // The head: dots a side (0: not here yet), how much closer the still goes, pictures each side of the touch.
    var side as Number = 0;
    var zoom as Float = 1.0;
    var before as Number = 0;
    var after as Number = 0;
    // Dots: the ball's place on the ground and its width; the line's outer and inner edge (two points each); the mark's outline.
    var ballX as Float = 0.0;
    var ballY as Float = 0.0;
    var ballPx as Float = 1.0;
    var outer as Array<Float> = [0.0, 0.0, 0.0, 0.0] as Array<Float>;
    var inner as Array<Float> = [0.0, 0.0, 0.0, 0.0] as Array<Float>;
    var mark as Array<Float> = [] as Array<Float>;
    // How far the paint lies from LineCall's line, cm (+ out); null when it was not found.
    var paint as Float? = null;

    // The first and last picture that can be shown, and how many squares were drawn for them.
    var lo as Number = 0;
    var hi as Number = 0;
    var drawn as Number = 0;

    // Where each record is: the bytes it came in, and its first one there.
    hidden var _bytes as Array<ByteArray?>;
    hidden var _place as Array<Number>;
    // The record of each picture, and the first one that is not of the picture at the touch: all of the court comes before it.
    hidden var _pic as Dictionary<Number, Number> = {} as Dictionary<Number, Number>;
    hidden var _others as Number = NONE;
    hidden var _court as Graphics.BufferedBitmap? = null;
    hidden var _bmp as Dictionary<Number, Graphics.BufferedBitmap> = {} as Dictionary<Number, Graphics.BufferedBitmap>;
    // The next record to draw. Court that came after the picture at the touch: that one is drawn once more at the end.
    hidden var _next as Number = 0;
    hidden var _more as Boolean = false;
    // There is no room for another bitmap.
    hidden var _full as Boolean = false;
    // The record in hand: where it is drawn, which it is, its bytes, the next square's place in them, where its modes
    // are (-1: with each square), squares done and in all, and where on the picture the next one goes.
    hidden var _on as Graphics.BufferedBitmap? = null;
    hidden var _r as Number = 0;
    hidden var _b as ByteArray = []b;
    hidden var _p as Number = 0;
    hidden var _m as Number = -1;
    hidden var _i as Number = 0;
    hidden var _n as Number = 0;
    hidden var _x as Number = 0;
    hidden var _y as Number = 0;

    const NONE = 10000;

    function initialize(n as Number) {
        total = n;
        _bytes = new [n] as Array<ByteArray?>;
        _place = new [n] as Array<Number>;
    }

    // The picture at the touch can be shown (its middle: all of the court may not be here yet).
    function still() as Boolean {
        return _bmp.hasKey(0);
    }

    // It can be shown with all of the court: nothing is missing round the edge.
    function whole() as Boolean {
        return still() && !_more && (_next >= total || _next >= _others);
    }

    // Something that has come is not drawn yet.
    function busy() as Boolean {
        return !_full && (_on != null || _next < upTo || (_more && upTo >= total));
    }

    // Records that have come and those that are drawn, 0..1.
    function progress() as Float {
        return (upTo + _next) / (2.0 * total);
    }

    // Seconds of picture k from the touch.
    function time(k as Number) as Float {
        var r = _pic.get(k);
        return r == null ? 0.0 : s16(_bytes[r] as ByteArray, _place[r] + 2) / 10000.0;
    }

    // Picture k from the touch, side x side dots; null when it is not drawn yet.
    function picture(k as Number) as Graphics.BufferedBitmap? {
        return _bmp.get(k);
    }

    // Only the picture at the touch stays: the others are drawn again when this ball is looked at (work).
    function rest() as Void {
        _full = false;
        if (_next > _others) {
            var s = _bmp.get(0);
            _bmp = {} as Dictionary<Number, Graphics.BufferedBitmap>;
            if (s != null) {
                _bmp.put(0, s);
            }
            _on = null;
            _next = _others;
            range();
        }
    }

    // Records first .. first + n - 1. False when they cannot be read, or were all here.
    function add(first as Number, n as Number, b as ByteArray) as Boolean {
        var p = 0;
        var size = b.size();
        var news = false;
        for (var i = first; i < first + n && p < size; i++) {
            var next = end(b, p, size);
            if (i < 0 || i >= total || next < 0) {
                break;
            }
            if (_bytes[i] == null) {
                if (b[p] == 1) {
                    if (!readHead(b, p)) {
                        break;
                    }
                } else if (b[p] == 3) {
                    var k = b[p + 1] > 127 ? b[p + 1] - 256 : b[p + 1];
                    _pic.put(k, i);
                    if (k != 0 && i < _others) {
                        _others = i;
                    }
                }
                _bytes[i] = b;
                _place[i] = p;
                news = true;
            }
            p = next;
        }
        while (upTo < total && _bytes[upTo] != null) {
            upTo++;
        }
        if (news) {
            lastAt = System.getTimer();
        }
        return news;
    }

    // Where the record at b[p] ends, -1 when it cannot be read.
    hidden function end(b as ByteArray, p as Number, size as Number) as Number {
        var type = b[p];
        var bytes = NB.BYTES;
        if (type == 1) {
            if (p + 33 > size || b[p + 1] != NB.FORMAT) {
                return -1;
            }
            p += 33 + 4 * b[p + 32];
        } else if (side == 0) {
            return -1;
        } else if (type == 2) {
            if (p + 4 > size) {
                return -1;
            }
            var n = b[p + 3];
            var m = p + 4;
            p = m + (n + 3) / 4;
            if (p > size) {
                return -1;
            }
            for (var i = 0; i < n; i++) {
                p += bytes[(b[m + (i >> 2)] >> ((i & 3) << 1)) & 3];
            }
        } else if (type == 3) {
            if (p + 5 > size) {
                return -1;
            }
            var n = b[p + 4];
            p += 5;
            for (var i = 0; i < n; i++) {
                if (p + 2 > size) {
                    return -1;
                }
                p += 2 + bytes[(b[p + 1] >> 4) & 3];
            }
        } else {
            return -1;
        }
        return p > size ? -1 : p;
    }

    hidden function s16(b as ByteArray, p as Number) as Number {
        var v = (b[p] << 8) | b[p + 1];
        return v > 32767 ? v - 65536 : v;
    }

    hidden function readHead(b as ByteArray, p as Number) as Boolean {
        var sq = b[p + 2];
        if (sq < 4 || sq > 32) {
            return false;
        }
        zoom = b[p + 3] / 16.0;
        if (zoom < 1.0) {
            zoom = 1.0;
        }
        before = b[p + 4];
        after = b[p + 5];
        ballX = s16(b, p + 8) / 16.0;
        ballY = s16(b, p + 10) / 16.0;
        ballPx = s16(b, p + 12) / 16.0;
        var c = s16(b, p + 14);
        paint = c == -32768 ? null : c / 10.0;
        for (var i = 0; i < 4; i++) {
            outer[i] = s16(b, p + 16 + 2 * i) / 16.0;
            inner[i] = s16(b, p + 24 + 2 * i) / 16.0;
        }
        var n = 2 * b[p + 32];
        mark = new [n] as Array<Float>;
        for (var i = 0; i < n; i++) {
            mark[i] = s16(b, p + 33 + 2 * i) / 16.0;
        }
        try {
            _court = canvas(4 * sq);
        } catch (e) {
            return false;   // no room for pictures: the drawn replay is still there
        }
        NB.colours();
        side = 4 * sq;
        return true;
    }

    // An offscreen bitmap, held so that the graphics pool cannot drop it.
    hidden function canvas(n as Number) as Graphics.BufferedBitmap {
        var r = Graphics.createBufferedBitmap({:width => n, :height => n}).get() as Graphics.BufferedBitmap;
        var dc = r.getDc();
        dc.setColor(0x000000, 0x000000);
        dc.clear();
        return r;
    }

    // Draws what has come and is not drawn yet, for about this many of the watch's steps, and stops there. True when
    // there is more to do.
    function work(steps as Number) as Boolean {
        while (steps > 0) {
            if (_on == null && !begin()) {
                return false;
            }
            steps = squares(steps - 200);
        }
        return busy();
    }

    // Takes the next record in hand, in the order they were sent. False when there is none.
    hidden function begin() as Boolean {
        if (_full) {
            return false;
        }
        while (_next < upTo) {
            var b = _bytes[_next] as ByteArray;
            var p = _place[_next];
            if (b[p] == 2) {
                _r = _next;
                _b = b;
                _x = 4 * b[p + 1];
                _y = 4 * b[p + 2];
                _n = b[p + 3];
                _i = 0;
                _m = p + 4;
                _p = _m + (_n + 3) / 4;
                _on = _court;
                return true;
            } else if (b[p] == 3) {
                return onto(_more && b[p + 1] != 0 ? _pic.get(0) as Number : _next);
            }
            _next++;
        }
        return _more && upTo >= total && onto(_pic.get(0) as Number);
    }

    // Record r is a picture: its squares go over the court as it is now, in a bitmap of their own.
    hidden function onto(r as Number) as Boolean {
        var to;
        try {
            to = canvas(side);
        } catch (e) {
            _full = true;
            return false;
        }
        to.getDc().drawBitmap(0, 0, _court as Graphics.BufferedBitmap);
        var b = _bytes[r] as ByteArray;
        var p = _place[r];
        _r = r;
        _b = b;
        _n = b[p + 4];
        _i = 0;
        _m = -1;
        _p = p + 5;
        _on = to;
        return true;
    }

    // All squares of the record in hand are drawn.
    hidden function done() as Void {
        var to = _on as Graphics.BufferedBitmap;
        _on = null;
        if (_r == _next) {
            _next++;
        }
        if (_m >= 0) {
            _more = still();
            return;
        }
        var k = _b[_place[_r] + 1];
        if (k == 0) {
            _more = false;
        }
        _bmp.put(k > 127 ? k - 256 : k, to);
        range();
    }

    hidden function range() as Void {
        lo = 0;
        hi = 0;
        while (lo > -before && _bmp.hasKey(lo - 1)) {
            lo--;
        }
        while (hi < after && _bmp.hasKey(hi + 1)) {
            hi++;
        }
    }

    // The next squares of the record in hand, for about this many steps. Returns how many steps are left.
    hidden function squares(steps as Number) as Number {
        var dc = (_on as Graphics.BufferedBitmap).getDc();
        var none = Graphics.COLOR_TRANSPARENT;
        var cost = NB.COST;
        var high = NB.high;
        var low = NB.low;
        var b = _b;
        var p = _p;
        var m = _m;
        var i = _i;
        var n = _n;
        var x = _x;
        var y = _y;
        var c = [0, 0, 0, 0] as Array<Number>;
        while (i < n && steps > 0) {
            var mode;
            if (m < 0) {
                var h = (b[p] << 8) | b[p + 1];
                x = (h >> 11) << 2;
                y = ((h >> 6) & 31) << 2;
                mode = (h >> 4) & 3;
                p += 2;
            } else {
                mode = (b[m + (i >> 2)] >> ((i & 3) << 1)) & 3;
            }
            steps -= cost[mode];
            if (mode == 3) {
                for (var j = 0; j < 16; j++) {
                    dc.setColor(high[b[p]] | low[b[p + 1]], none);
                    dc.drawPoint(x + (j & 3), y + (j >> 2));
                    p += 2;
                }
            } else {
                // The first colour over all of it, then the dots that have another.
                dc.setColor(high[b[p]] | low[b[p + 1]], none);
                dc.fillRectangle(x, y, 4, 4);
                if (mode == 0) {
                    p += 2;
                } else {
                    c[1] = high[b[p + 2]] | low[b[p + 3]];
                    if (mode == 2) {
                        c[2] = high[b[p + 4]] | low[b[p + 5]];
                        c[3] = high[b[p + 6]] | low[b[p + 7]];
                        p += 8;
                    } else {
                        // Between the two, in the screen's own 5, 6 and 5 bits, to the nearest.
                        var v = (b[p] << 8) | b[p + 1];
                        var u = (b[p + 2] << 8) | b[p + 3];
                        var r0 = v >> 11;
                        var g0 = (v >> 5) & 63;
                        var b0 = v & 31;
                        var r1 = u >> 11;
                        var g1 = (u >> 5) & 63;
                        var b1 = u & 31;
                        v = ((2 * r0 + r1 + 1) / 3 << 11) | ((2 * g0 + g1 + 1) / 3 << 5) | ((2 * b0 + b1 + 1) / 3);
                        u = ((r0 + 2 * r1 + 1) / 3 << 11) | ((g0 + 2 * g1 + 1) / 3 << 5) | ((b0 + 2 * b1 + 1) / 3);
                        c[2] = high[v >> 8] | low[v & 255];
                        c[3] = high[u >> 8] | low[u & 255];
                        p += 4;
                    }
                    var pen = 0;
                    for (var yy = y; yy < y + 4; yy++) {
                        var row = b[p];
                        p++;
                        if (row == 0) {
                            continue;
                        }
                        var k = row & 3;
                        if (k != 0) {
                            if (k != pen) {
                                pen = k;
                                dc.setColor(c[k], none);
                            }
                            dc.drawPoint(x, yy);
                        }
                        k = (row >> 2) & 3;
                        if (k != 0) {
                            if (k != pen) {
                                pen = k;
                                dc.setColor(c[k], none);
                            }
                            dc.drawPoint(x + 1, yy);
                        }
                        k = (row >> 4) & 3;
                        if (k != 0) {
                            if (k != pen) {
                                pen = k;
                                dc.setColor(c[k], none);
                            }
                            dc.drawPoint(x + 2, yy);
                        }
                        k = row >> 6;
                        if (k != 0) {
                            if (k != pen) {
                                pen = k;
                                dc.setColor(c[k], none);
                            }
                            dc.drawPoint(x + 3, yy);
                        }
                    }
                }
            }
            // The court's next square is to the right; a picture's says where it is.
            x += 4;
            i++;
        }
        drawn += i - _i;
        _p = p;
        _i = i;
        _x = x;
        _y = y;
        if (i >= n) {
            done();
        }
        return steps;
    }
}
