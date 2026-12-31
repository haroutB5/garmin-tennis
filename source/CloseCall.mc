import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Close call replays from LineCall (0.7.0).
//
// LineCall sends each close call (one its phone keeps in its Close calls list)
// a moment after the call itself, as the phone replay's own record:
//   t  "cc"
//   r  17 Numbers (record version 1):
//        0 version (1)            1 kind: 0 IN, 1 OUT, 2 FAULT, 3 DOUBLE FAULT, 4 CLOSE
//        2 line: 0 baseline, 1 sideline, 2 service line, 3 centre line, 4 corner, 5 other
//        3 flags: 1 far half, 2 serve
//        4, 5   out of the court through the deciding edge, unit vector x 1000
//        6, 7   foot: the point on the line's OUTER edge nearest the mark, court metres x 10000
//        8, 9   mark centre along the line / out of the court from the foot (x 10000)
//        10     margin: ball edge to the line's outer edge, + out (metres x 10000)
//        11     one-sigma error toward the line (x 10000)
//        12     skid: first touch to where the ball left the court (x 10000)
//        13     direction of travel in the line frame, 1/100 degree (9000 = straight out)
//        14     ball radius (x 10000)     15 how far the line was moved by the judge (x 10000)
//        16     when, epoch seconds
//   n, w  sequence number and phone clock, as a call
//
// Court metres as LineCall: x across, y along the court, the phone's (near)
// half y < 0. The line frame: a along the line = (outY, -outX), b straight out
// of the court; b = 0 is the line's outer edge, the paint is -LW..0. Nothing
// here judges again: the verdict, margin and error are the phone's.
module CC {
    const SIZE = 17;
    const VERSION = 1;
    // Close calls kept for "Recent close calls" (Application.Storage).
    const KEEP = 5;
    const K_STORE = "ccs";
    // The prompt stays this long; a record older than FRESH_S is only kept.
    const PROMPT_MS = 8000;
    const FRESH_S = 60;

    const V_IN = 0;
    const V_OUT = 1;
    const V_CLOSE = 2;
    const V_NONE = 3;         // LineCall called nothing (0.8.0, kind 5: only in a near ball's record, NearBall.mc)

    const H_OVERLAP = 0;      // IN on the paint: the part on the paint in lime
    const H_IN_OUTLINE = 1;   // IN off the paint: a lime outline
    const H_GAP = 2;          // OUT: the gap from the line to the mark in red
    const H_OUT_OUTLINE = 3;  // OUT with no gap to show: a red outline
    const H_NONE = 4;         // too close to call: only the halo
    const H_PLAIN = 5;        // not called: a white outline

    const LW = 0.05;          // paint width, m
    const SPAN = 0.26;        // "from above": 26 cm across unless the mark needs more
    const SPAN_MAX = 3.0;     // ... and at most 3 m across when only the halo asks for more

    // LineCall's replay palette.
    const STAGE = 0x0B0F1A;
    const CHIP_INK = 0x141A26;
    const READ_INK = 0x9AA3B2;
    const INK5 = 0xF3F5F8;
    const LIME = 0xE4FF3C;
    const RED = 0xFF5A4E;
    const AMBER = 0xFFB23C;
    const GREY = 0xC3CAD6;
    const SURROUND = 0x1D3F73;
    const COURT = 0x2B65B5;
    const LINE = 0xEEF1F6;
    const NET = 0x0D1A33;
    const MARK = 0x080E1E;
    const FENCE = 0x0F1E3B;
    const RAIL = 0x2A4472;
    const SKY_TOP = 0x05070D;
    const SKY_LOW = 0x15243F;

    function num(v as Object?) as Number? {
        if (v instanceof Number) {
            return v;
        } else if (v instanceof Long) {
            return v.toNumber();
        }
        return null;
    }

    function abs(v as Number) as Number {
        return v < 0 ? -v : v;
    }

    // A phone message -> its record (a fresh Array of SIZE Numbers), or null
    // when it is not a close call this build can draw.
    function parse(data as Object?) as Array<Number>? {
        if (data == null || !(data instanceof Dictionary)) {
            return null;
        }
        var d = data as Dictionary;
        var t = (d.get("t") as Object?);
        if (t == null || !(t instanceof String) || !t.equals("cc")) {
            return null;
        }
        var raw = (d.get("r") as Object?);
        if (raw == null || !(raw instanceof Array)) {
            return null;
        }
        var a = raw as Array;
        if (a.size() < SIZE) {
            return null;
        }
        var r = [] as Array<Number>;
        for (var i = 0; i < SIZE; i++) {
            var v = num(a[i] as Object?);
            if (v == null) {
                return null;
            }
            r.add(v);
        }
        return valid(r) ? r : null;
    }

    // As CloseCallRecord.valid (and fromArray) on the phone.
    function valid(r as Array<Number>) as Boolean {
        return r.size() >= SIZE && r[1] <= 4 && drawable(r);
    }

    // The same, or a near ball LineCall called nothing for (kind 5).
    function drawable(r as Array<Number>) as Boolean {
        if (r.size() < SIZE || r[0] != VERSION || r[1] < 0 || r[1] > 5) {
            return false;
        }
        var ox = r[4].toFloat();
        var oy = r[5].toFloat();
        var l = Math.sqrt(ox * ox + oy * oy);
        return l > 500 && l < 1500 && r[11] > 0 && r[14] > 0 && r[12] >= 0 && abs(r[10]) <= 50000
            && abs(r[6]) < 300000 && abs(r[7]) < 300000;
    }

    function verdict(r as Array<Number>) as Number {
        var k = r[1];
        return k == 0 ? V_IN : (k == 4 ? V_CLOSE : (k == 5 ? V_NONE : V_OUT));
    }

    // The chip's word, as the phone's (ZoomVerdict.word).
    function word(v as Number) as String {
        return v == V_IN ? "IN" : (v == V_OUT ? "OUT" : (v == V_NONE ? "NOT CALLED" : "TOO CLOSE TO CALL"));
    }

    // The kind the phone called (the list says FAULT where the chip says OUT).
    function kindWord(r as Array<Number>) as String {
        return ["IN", "OUT", "FAULT", "DOUBLE FAULT", "TOO CLOSE", "NOT CALLED"][r[1]] as String;
    }

    function color(v as Number) as Number {
        return v == V_IN ? LIME : (v == V_OUT ? RED : (v == V_NONE ? GREY : AMBER));
    }

    function chipInk(v as Number) as Number {
        return v == V_OUT ? 0xFFFFFF : STAGE;
    }

    function lineWord(id as Number) as String {
        if (id < 0 || id > 5) {
            id = 5;
        }
        return ["baseline", "sideline", "service line", "centre line", "corner", "line"][id] as String;
    }

    // cm as the phone writes them: one decimal under 10, whole above.
    function cm(v as Float) as String {
        var a = v < 0 ? -v : v;
        if (a < 9.95) {
            return a.format("%.1f");
        }
        return Math.round(a).toNumber().toString();
    }

    // The readout's lead: "2.4 cm on the line", "3.5 cm out", "6.0 cm inside the line".
    function readMain(r as Array<Number>) as String {
        var m = r[10] / 100.0;                 // cm
        var touch = 2 * r[14] / 100.0 + 100 * LW;
        if (m > 0) {
            return cm(m) + " cm out";
        } else if (-m <= touch) {
            return cm(-m) + " cm on the line";
        }
        return cm(-m - touch) + " cm inside the line";
    }

    // "±0.7 cm · near baseline" (", not sure" when too close to call).
    function readSub(r as Array<Number>) as String {
        var s = "±" + cm(r[11] / 100.0) + " cm · " + ((r[3] & 1) != 0 ? "far " : "near ") + lineWord(r[2]);
        return r[1] == 4 ? s + ", not sure" : s;
    }

    function place(r as Array<Number>) as String {
        return ((r[3] & 1) != 0 ? "far " : "near ") + lineWord(r[2]) + ((r[3] & 2) != 0 ? " · serve" : "");
    }

    // "14:32" for the record's time (local), "" when it has none.
    function clock(r as Array<Number>) as String {
        if (r[16] <= 0) {
            return "";
        }
        var i = Gregorian.info(new Time.Moment(r[16]), Time.FORMAT_SHORT);
        return i.hour.format("%02d") + ":" + i.min.format("%02d");
    }

    // ---- the kept list: newest first, at most KEEP --------------------------------

    function recent() as Array<Array<Number>> {
        var out = [] as Array<Array<Number>>;
        var v = null;
        try {
            v = Application.Storage.getValue(K_STORE);
        } catch (e) {
            v = null;
        }
        if (v instanceof Array) {
            var a = v as Array;
            for (var i = 0; i < a.size() && out.size() < KEEP; i++) {
                var r = a[i] as Object?;
                if (r instanceof Array && (r as Array).size() >= SIZE) {
                    var ok = true;
                    var rr = [] as Array<Number>;
                    for (var j = 0; j < SIZE; j++) {
                        var n = num((r as Array)[j] as Object?);
                        if (n == null) {
                            ok = false;
                            break;
                        }
                        rr.add(n);
                    }
                    if (ok && valid(rr)) {
                        out.add(rr);
                    }
                }
            }
        }
        return out;
    }

    function same(a as Array<Number>, b as Array<Number>) as Boolean {
        for (var i = 0; i < SIZE; i++) {
            if (a[i] != b[i]) {
                return false;
            }
        }
        return true;
    }

    // Keep r first in the list. False when it is already there (a retried send).
    function remember(r as Array<Number>) as Boolean {
        var list = recent();
        for (var i = 0; i < list.size(); i++) {
            if (same(list[i], r)) {
                return false;
            }
        }
        var out = [r] as Array<Array<Number>>;
        for (var i = 0; i < list.size() && out.size() < KEEP; i++) {
            out.add(list[i]);
        }
        try {
            Application.Storage.setValue(K_STORE, out as Application.Storage.ValueType);
        } catch (e) {
            // storage full: the prompt still works, the list misses it
        }
        return true;
    }

    function forgetAll() as Void {
        try {
            Application.Storage.deleteValue(K_STORE);
        } catch (e) {
        }
    }

    // ---- small float helpers -----------------------------------------------------

    function minf(a as Float, b as Float) as Float {
        return a < b ? a : b;
    }

    function maxf(a as Float, b as Float) as Float {
        return a > b ? a : b;
    }

    function clampf(v as Float, lo as Float, hi as Float) as Float {
        return v < lo ? lo : (v > hi ? hi : v);
    }

    function ramp(t as Float, from as Float, over as Float) as Float {
        return clampf((t - from) / over, 0.0, 1.0);
    }

    // easeInOutCubic.
    function ease(t as Float) as Float {
        if (t < 0.5) {
            return 4 * t * t * t;
        }
        var u = -2 * t + 2;
        return 1 - u * u * u / 2;
    }

    // 0xAARRGGBB for setFill / setStroke.
    function argb(rgb as Number, a as Float) as Number {
        var al = (clampf(a, 0.0, 1.0) * 255).toNumber();
        return (al << 24) | (rgb & 0xFFFFFF);
    }
}

// One close call ready to draw: the line frame, the mark and the camera, in Floats.
class CCScene {
    var rec as Array<Number>;
    var nx as Float;
    var ny as Float;
    var fx as Float;
    var fy as Float;
    var markA as Float;
    var markB as Float;
    var semiAlong as Float;
    var semiAcross as Float;
    var dA as Float;
    var dB as Float;
    var reach as Float;
    var nearA as Float;
    var nearB as Float;
    var spanOut as Float;
    var sigma as Float;
    var verdict as Number;
    var unsure as Boolean;
    var highlight as Number;
    var far as Boolean;
    // Painted lines, world rects (x0, x1, y0, y1) flat.
    var lines as Array<Float>;
    // The four camera poses (cx, cy, cz, tx, ty, tz, fov) x 4.
    var keys as Array<Float>;
    // What the "from above" view must show, line frame (m), and how wide it is.
    var minA as Float;
    var maxA as Float;
    var minB as Float;
    var maxB as Float;
    var spanM as Float;

    // The camera's key poses.
    const OVERVIEW_BACK = 17.0;
    const OVERVIEW_HEIGHT = 9.5;
    const OVERVIEW_AIM = 3.0;
    const GROUND_BACK = -0.30;
    const GROUND_HEIGHT = 0.075;
    const GROUND_AIM = 0.03;
    const HALO_CAP = 1.5;
    const PAD = 0.01;
    // "From above": CC.SPAN across unless the mark (and its halo) needs more;
    // the mark is fitted into USE_W x USE_H of the screen width.
    const USE_W = 0.62;
    const USE_H = 0.34;

    function initialize(r as Array<Number>) {
        rec = r;
        var ox = r[4] / 1000.0;
        var oy = r[5] / 1000.0;
        var l = Math.sqrt(ox * ox + oy * oy).toFloat();
        nx = (ox / l).toFloat();
        ny = (oy / l).toFloat();
        fx = r[6] / 10000.0;
        fy = r[7] / 10000.0;
        markA = r[8] / 10000.0;
        var margin = r[10] / 10000.0;
        sigma = r[11] / 10000.0;
        var skid = r[12] / 10000.0;
        var trav = Math.toRadians(r[13] / 100.0);
        var ball = r[14] / 10000.0;
        var move = r[15] / 10000.0;
        semiAlong = ball + skid / 2;
        semiAcross = ball;
        dA = Math.cos(trav).toFloat();
        dB = Math.sin(trav).toFloat();
        reach = Math.sqrt(semiAlong * semiAlong * dB * dB + semiAcross * semiAcross * dA * dA).toFloat();
        markB = margin + reach;
        nearA = markA - dA * dB * (semiAlong * semiAlong - semiAcross * semiAcross) / CC.maxf(reach, 1e-9);
        nearB = margin;
        spanOut = 2 * reach;
        verdict = CC.verdict(r);
        unsure = verdict == CC.V_CLOSE;
        far = (r[3] & 1) != 0;
        var mCm = margin * 100;
        if (verdict == CC.V_CLOSE) {
            highlight = CC.H_NONE;
        } else if (verdict == CC.V_NONE) {
            highlight = CC.H_PLAIN;
        } else if (verdict == CC.V_IN) {
            highlight = (mCm < 0 && mCm + spanOut * 100 > -100 * CC.LW) ? CC.H_OVERLAP : CC.H_IN_OUTLINE;
        } else {
            highlight = margin > 0 ? CC.H_GAP : CC.H_OUT_OUTLINE;
        }
        lines = courtLines(move);

        var halo = unsure ? CC.minf(2 * sigma, HALO_CAP) : 0.0;
        var reachAlong = Math.sqrt(semiAlong * semiAlong * dA * dA + semiAcross * semiAcross * dB * dB).toFloat();
        minA = CC.minf(markA - reachAlong, nearA - semiAcross) - halo - PAD;
        maxA = CC.maxf(markA + reachAlong, nearA + semiAcross) + halo + PAD;
        minB = CC.minf(nearB, -CC.LW) - halo - PAD;
        maxB = CC.maxf(nearB + spanOut, 0.0) + halo + PAD;
        // The mark and the paint always fit the box; the halo (2 sigma, at most 1.5 m as on
        // the phone) may widen the view to SPAN_MAX at most and then runs off the round edge,
        // so a far, unsure call still shows its mark and line (not a dot in a 6 m view).
        var bare = CC.maxf((maxA - minA - 2 * halo) / USE_W, (maxB - minB - 2 * halo) / USE_H);
        var full = CC.maxf((maxA - minA) / USE_W, (maxB - minB) / USE_H);
        spanM = CC.maxf(CC.SPAN, CC.maxf(bare, CC.minf(full, CC.SPAN_MAX)));

        var h = far ? 1.0 : -1.0;
        var back = CC.minf(0.0, nearB + spanOut);
        keys = [
            0.0, -h * OVERVIEW_BACK, OVERVIEW_HEIGHT, 0.0, h * OVERVIEW_AIM, 0.0, 48.0,
            0.0, -h * OVERVIEW_BACK, OVERVIEW_HEIGHT, 0.0, h * OVERVIEW_AIM, 0.0, 48.0,
            worldX(markA - 0.8, markB - 3.0), worldY(markA - 0.8, markB - 3.0), 1.6,
            worldX(markA, markB - 0.05), worldY(markA, markB - 0.05), 0.0, 42.0,
            worldX(markA - 0.06, back + GROUND_BACK), worldY(markA - 0.06, back + GROUND_BACK), GROUND_HEIGHT,
            worldX(markA, back + GROUND_AIM), worldY(markA, back + GROUND_AIM), 0.0, 34.0
        ] as Array<Float>;
    }

    function worldX(a as Float, b as Float) as Float {
        return fx + a * ny + b * nx;
    }

    function worldY(a as Float, b as Float) as Float {
        return fy - a * nx + b * ny;
    }

    function localA(x as Float, y as Float) as Float {
        return (x - fx) * ny - (y - fy) * nx;
    }

    function localB(x as Float, y as Float) as Float {
        return (x - fx) * nx + (y - fy) * ny;
    }

    // n points of the mark's ellipse grown by grow (m), line frame (a, b) flat.
    function ellipseLocal(n as Number, grow as Float) as Array<Float> {
        var out = new [2 * n] as Array<Float>;
        var la = semiAlong + grow;
        var ac = semiAcross + grow;
        for (var i = 0; i < n; i++) {
            var p = i * 2 * Math.PI / n;
            var c = Math.cos(p).toFloat();
            var s = Math.sin(p).toFloat();
            out[2 * i] = markA + la * c * dA - ac * s * dB;
            out[2 * i + 1] = markB + la * c * dB + ac * s * dA;
        }
        return out;
    }

    // Line frame points -> world (in place, returns the same array).
    function toWorld(p as Array<Float>) as Array<Float> {
        for (var i = 0; i < p.size(); i += 2) {
            var a = p[i];
            var b = p[i + 1];
            p[i] = worldX(a, b);
            p[i + 1] = worldY(a, b);
        }
        return p;
    }

    // The OUT highlight: from the line's outer edge to the mark's nearest point, a ball wide (line frame).
    function gapLocal() as Array<Float> {
        var b1 = CC.maxf(0.0, nearB);
        return [nearA - semiAcross, 0.0, nearA + semiAcross, 0.0, nearA + semiAcross, b1, nearA - semiAcross, b1] as Array<Float>;
    }

    // The camera at t seconds: overview, held, above the mark, at ground level (eased).
    function cameraAt(t as Float) as Array<Float> {
        var i;
        var t0;
        var t1;
        if (t <= CCReplay.HOLD) {
            i = 0; t0 = 0.0; t1 = CCReplay.HOLD;
        } else if (t <= CCReplay.ABOVE) {
            i = 1; t0 = CCReplay.HOLD; t1 = CCReplay.ABOVE;
        } else {
            i = 2; t0 = CCReplay.ABOVE; t1 = CCReplay.GROUND;
        }
        var u = CC.ease(CC.clampf((t - t0) / (t1 - t0), 0.0, 1.0));
        var out = new [7] as Array<Float>;
        for (var j = 0; j < 7; j++) {
            var a = keys[7 * i + j];
            out[j] = a + (keys[7 * (i + 1) + j] - a) * u;
        }
        return out;
    }

    // The court's painted lines, the deciding line's edge moved by the record's field 15.
    hidden function courtLines(move as Float) as Array<Float> {
        var hl = 11.885;
        var hd = 5.485;
        var hs = 4.115;
        var sl = 6.40;
        var w = CC.LW;
        var c = 0.025;
        var r = [
            -hd, hd, -hl, -hl + w, -hd, hd, hl - w, hl,
            -hd, -hd + w, -hl, hl, hd - w, hd, -hl, hl,
            -hs, -hs + w, -hl, hl, hs - w, hs, -hl, hl,
            -hs, hs, -sl, -sl + w, -hs, hs, sl - w, sl,
            -c, c, -sl, sl,
            -c, c, -hl, -hl + 0.1, -c, c, hl - 0.1, hl
        ] as Array<Float>;
        if (move != 0.0 && (nx == 0.0 || ny == 0.0)) {
            for (var i = 0; i < r.size() / 4; i++) {
                var o = 4 * i;
                var hit;
                if (ny > 0) {
                    hit = (r[o + 3] - (fy - move)).abs() < 1e-3 && fx >= r[o] && fx <= r[o + 1];
                } else if (ny < 0) {
                    hit = (r[o + 2] - (fy + move)).abs() < 1e-3 && fx >= r[o] && fx <= r[o + 1];
                } else if (nx > 0) {
                    hit = (r[o + 1] - (fx - move)).abs() < 1e-3 && fy >= r[o + 2] && fy <= r[o + 3];
                } else {
                    hit = (r[o] - (fx + move)).abs() < 1e-3 && fy >= r[o + 2] && fy <= r[o + 3];
                }
                if (!hit) {
                    continue;
                }
                if (ny != 0.0) {
                    r[o + 2] += ny * move;
                    r[o + 3] += ny * move;
                } else {
                    r[o] += nx * move;
                    r[o + 1] += nx * move;
                }
            }
        }
        return r;
    }
}

// The camera's projection onto the screen with near-plane clipping (the
// phone's GroundProjector), then a clip to a box round the screen so no
// polygon point is far off it.
class CCProj {
    const NEAR = 0.02;
    var w as Float = 454.0;
    var h as Float = 454.0;
    var focal as Float = 1.0;
    var cz as Float = 1.0;
    hidden var _cx as Float = 0.0;
    hidden var _cy as Float = 0.0;
    hidden var _fx as Float = 0.0;
    hidden var _fy as Float = 1.0;
    hidden var _fz as Float = 0.0;
    hidden var _rx as Float = 1.0;
    hidden var _ry as Float = 0.0;
    hidden var _vx as Float = 0.0;
    hidden var _vy as Float = 0.0;
    hidden var _vz as Float = 1.0;

    function initialize() {
    }

    function set(c as Array<Float>, width as Float, height as Float) as Void {
        w = width;
        h = height;
        _cx = c[0];
        _cy = c[1];
        cz = c[2];
        var ax = c[3] - c[0];
        var ay = c[4] - c[1];
        var az = c[5] - c[2];
        var l = Math.sqrt(ax * ax + ay * ay + az * az).toFloat();
        _fx = ax / l;
        _fy = ay / l;
        _fz = az / l;
        var rl = Math.sqrt(_fx * _fx + _fy * _fy).toFloat();
        _rx = _fy / rl;
        _ry = -_fx / rl;
        _vx = _ry * _fz;
        _vy = -_rx * _fz;
        _vz = _rx * _fy - _ry * _fx;
        focal = ((height / 2) / Math.tan(Math.toRadians(c[6] / 2))).toFloat();
    }

    // Distance from the camera to a ground point, along the view.
    function depth(x as Float, y as Float) as Float {
        return (x - _cx) * _fx + (y - _cy) * _fy - cz * _fz;
    }

    // One world point -> [x, y] on the screen and its distance along the view, null when it is behind the camera.
    function point(x as Float, y as Float, z as Float) as Array<Float>? {
        var dx = x - _cx;
        var dy = y - _cy;
        var dz = z - cz;
        var d = dx * _fx + dy * _fy + dz * _fz;
        if (d < 0.05) {
            return null;
        }
        return [w / 2 + focal * (dx * _rx + dy * _ry) / d, h / 2 - focal * (dx * _vx + dy * _vy + dz * _vz) / d, d] as Array<Float>;
    }

    // A world polygon (x, y flat) at height z (or a wall when zs is given per point) -> screen
    // points, near-clipped and boxed, or null when nothing of it is in front.
    function poly(p as Array<Float>, zs as Array<Float>?) as Array<Graphics.Point2D>? {
        var n = p.size() / 2;
        var cam = new [3 * n] as Array<Float>;
        for (var i = 0; i < n; i++) {
            var dx = p[2 * i] - _cx;
            var dy = p[2 * i + 1] - _cy;
            var dz = (zs != null ? zs[i] : 0.0) - cz;
            cam[3 * i] = dx * _rx + dy * _ry;
            cam[3 * i + 1] = dx * _vx + dy * _vy + dz * _vz;
            cam[3 * i + 2] = dx * _fx + dy * _fy + dz * _fz;
        }
        var s = [] as Array<Float>;
        for (var i = 0; i < n; i++) {
            var j = i + 1 == n ? 0 : i + 1;
            var az = cam[3 * i + 2];
            var bz = cam[3 * j + 2];
            var ain = az > NEAR;
            var bin = bz > NEAR;
            if (ain) {
                s.add(w / 2 + focal * cam[3 * i] / az);
                s.add(h / 2 - focal * cam[3 * i + 1] / az);
            }
            if (ain != bin) {
                var t = (NEAR - az) / (bz - az);
                s.add(w / 2 + focal * (cam[3 * i] + (cam[3 * j] - cam[3 * i]) * t) / NEAR);
                s.add(h / 2 - focal * (cam[3 * i + 1] + (cam[3 * j + 1] - cam[3 * i + 1]) * t) / NEAR);
            }
        }
        return CCProj.boxed(s, -w / 2, -h / 2, w * 1.5, h * 1.5);
    }

    // Sutherland-Hodgman against the box x0..x1, y0..y1: screen points, null under 3.
    static function boxed(s as Array<Float>, x0 as Float, y0 as Float, x1 as Float, y1 as Float) as Array<Graphics.Point2D>? {
        // Most shapes sit wholly inside (or wholly off one side): no clipping then.
        var m = s.size();
        if (m < 6) {
            return null;
        }
        var lx = s[0];
        var hx = lx;
        var ly = s[1];
        var hy = ly;
        for (var i = 2; i < m; i += 2) {
            var x = s[i];
            var y = s[i + 1];
            if (x < lx) { lx = x; } else if (x > hx) { hx = x; }
            if (y < ly) { ly = y; } else if (y > hy) { hy = y; }
        }
        if (hx < x0 || lx > x1 || hy < y0 || ly > y1) {
            return null;
        }
        if (lx < x0 || hx > x1 || ly < y0 || hy > y1) {
            s = clipBox(s, x0, y0, x1, y1);
        }
        if (s.size() < 6) {
            return null;
        }
        var n = s.size() / 2;
        if (n > 64) {
            n = 64;
        }
        var pts = new [n] as Array<Graphics.Point2D>;
        for (var i = 0; i < n; i++) {
            pts[i] = [s[2 * i], s[2 * i + 1]] as Graphics.Point2D;
        }
        return pts;
    }

    static function clipBox(s as Array<Float>, x0 as Float, y0 as Float, x1 as Float, y1 as Float) as Array<Float> {
        for (var e = 0; e < 4 && s.size() >= 6; e++) {
            var o = [] as Array<Float>;
            var n = s.size() / 2;
            for (var i = 0; i < n; i++) {
                var j = i + 1 == n ? 0 : i + 1;
                var ax = s[2 * i];
                var ay = s[2 * i + 1];
                var bx = s[2 * j];
                var by = s[2 * j + 1];
                var da = edge(e, ax, ay, x0, y0, x1, y1);
                var db = edge(e, bx, by, x0, y0, x1, y1);
                if (da >= 0) {
                    o.add(ax);
                    o.add(ay);
                }
                if ((da >= 0) != (db >= 0)) {
                    var t = da / (da - db);
                    o.add(ax + (bx - ax) * t);
                    o.add(ay + (by - ay) * t);
                }
            }
            s = o;
        }
        return s;
    }

    // Signed distance inside edge e (0 left, 1 right, 2 top, 3 bottom).
    static function edge(e as Number, x as Float, y as Float, x0 as Float, y0 as Float, x1 as Float, y1 as Float) as Float {
        if (e == 0) {
            return x - x0;
        } else if (e == 1) {
            return x1 - x;
        } else if (e == 2) {
            return y - y0;
        }
        return y1 - y;
    }
}

// Clip a line-frame polygon (a, b flat) to b0 <= b <= b1: the part of the mark on the paint.
function ccClipBand(p as Array<Float>, b0 as Float, b1 as Float) as Array<Float> {
    var s = p;
    for (var e = 0; e < 2 && s.size() >= 6; e++) {
        var o = [] as Array<Float>;
        var n = s.size() / 2;
        for (var i = 0; i < n; i++) {
            var j = i + 1 == n ? 0 : i + 1;
            var da = e == 0 ? s[2 * i + 1] - b0 : b1 - s[2 * i + 1];
            var db = e == 0 ? s[2 * j + 1] - b0 : b1 - s[2 * j + 1];
            if (da >= 0) {
                o.add(s[2 * i]);
                o.add(s[2 * i + 1]);
            }
            if ((da >= 0) != (db >= 0)) {
                var t = da / (da - db);
                o.add(s[2 * i] + (s[2 * j] - s[2 * i]) * t);
                o.add(s[2 * i + 1] + (s[2 * j + 1] - s[2 * i + 1]) * t);
            }
        }
        s = o;
    }
    return s;
}
