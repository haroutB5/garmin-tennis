import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

// The replay of a ball near a line (0.8.0, NearBall.mc). First the flight as LineCall measured
// it: seen from the phone's end of the court, the ball comes in along its measured path, lands,
// and the camera goes straight above the mark, to scale, with the word and the distance. Then the
// camera's own pictures, filling the screen, in slow motion, and at last the one at the touch,
// closer, with the line's edges and the mark drawn over it, for the player to judge.
//
// The pictures may still be coming: the one at the touch comes first and is shown as soon as it
// is here. Up is always away from the phone, in the drawing and in the pictures.
module NV {
    const DRAWN = 0;
    const PASS = 1;
    const STILL = 2;

    // The drawn flight: seconds before the ball moves, how much slower it is, then from the touch
    // on: when the camera leaves for above, how long that takes, and how long it is looked at.
    const HOLD = 0.3;
    const SLOW = 2.0;
    const LEAVE = 0.35;
    const RISE = 0.7;
    const REST = 1.5;
    // Points along the way the ball came (a shape has 64 at most, two for each of these).
    const TRAIL = 18;
    const FRAME_MS = 50;
    const TOP_H = 2.5;         // height of the camera above the mark, m
    const FENCE = 60.0;        // where the fence stands behind the far end, m from the net
    const NEAREST = 0.4;       // nothing nearer to the eye than this is drawn, m
    // "From above" the mark and the line's paint get this part of the screen.
    const USE_W = 0.62;
    const USE_H = 0.40;

    // The camera's pictures: a picture is shown this many times its own time.
    const TIMES = 24;
    const LEAST_MS = 120;
    const MOST_MS = 320;
    const TOUCH_MS = 450;
    const ZOOM_S = 0.45;
    // The still is shown bare this long before the lines are drawn over it.
    const BARE = 1.1;
    const FADE = 0.3;
    // A still with nothing touched this long plays the slow motion that has come meanwhile.
    const LOOK = 2.5;
    // With nothing touched this long it closes: the score screen has to be there for the next point.
    const IDLE_MS = 75000;
    // A new call closes it when nothing was touched for this long: play has gone on.
    const PLAY_MS = 20000;
    // The sides of the screen that go one picture back and on.
    const SIDE = 0.3;
}

// The camera of the drawn flight. It always looks straight up the court, so a line across the court is level on the
// screen and how far away a place is depends on its y alone: far less to work out than in CCProj, which a watch
// needs to draw it smoothly.
class NVEye extends CCProj {
    // On the ground: distance = (y - _cy) * _fy + _e, and it is seen focal * ((y - _cy) * _fz + _g) / distance below the middle.
    hidden var _e as Float = 0.0;
    hidden var _g as Float = 0.0;
    // The part of the ground that is seen, a little more than the screen: from _y0 to _y1.
    hidden var _y0 as Float = 0.0;
    hidden var _y1 as Float = 0.0;

    function initialize() {
        CCProj.initialize();
    }

    function look(cam as Array<Float>, width as Float, height as Float) as Void {
        set(cam, width, height);
        _e = -cz * _fz;
        _g = cz * _fy;
        _y0 = groundAt(0.55 * height);
        _y1 = groundAt(-0.55 * height);
    }

    // The ground's y that is seen v dots below the middle; NV.FENCE when that is above the horizon.
    hidden function groundAt(v as Float) as Float {
        var n = v * _fy - focal * _fz;
        if (n < 0.01) {
            return NV.FENCE;
        }
        return CC.minf(_cy + cz * (v * _fz + focal * _fy) / n, NV.FENCE);
    }

    // How far down the screen something at y and height z is.
    function level(y as Float, z as Float) as Float {
        var dy = y - _cy;
        var dz = z - cz;
        return h / 2 - focal * (dy * _vy + dz * _vz) / CC.maxf(dy * _fy + dz * _fz, 0.01);
    }

    // A rectangle on the ground, in the colour that is set, at least about a dot wide however far away it is.
    function bar(dc as Dc, x0 as Float, x1 as Float, y0 as Float, y1 as Float) as Void {
        if (y0 < _y0) {
            y0 = _y0;
        }
        if (y1 > _y1) {
            y1 = _y1;
        }
        if (y1 <= y0) {
            return;
        }
        y0 -= _cy;
        y1 -= _cy;
        x0 -= _cx;
        x1 -= _cx;
        var k0 = focal / (y0 * _fy + _e);
        var k1 = focal / (y1 * _fy + _e);
        var mx = w / 2;
        var v0 = h / 2 + (y0 * _fz + _g) * k0;
        var v1 = h / 2 + (y1 * _fz + _g) * k1;
        var a0 = mx + x0 * k0;
        var b0 = mx + x1 * k0;
        var a1 = mx + x0 * k1;
        var b1 = mx + x1 * k1;
        if (b1 - a1 < 1.3) {
            a1 = (a1 + b1) / 2 - 0.65;
            b1 = a1 + 1.3;
            if (b0 - a0 < 1.3) {
                a0 = (a0 + b0) / 2 - 0.65;
                b0 = a0 + 1.3;
            }
        }
        if (v0 - v1 < 1.3) {
            v0 = (v0 + v1) / 2 + 0.65;
            v1 = v0 - 1.3;
        }
        var l = -20.0;
        var r = w + 20.0;
        if ((a0 > r && a1 > r) || (b0 < l && b1 < l)) {
            return;
        }
        if (a0 >= l && a1 >= l && b0 <= r && b1 <= r) {
            dc.fillPolygon([[a0, v0], [a1, v1], [b1, v1], [b0, v0]]);
            return;
        }
        var q = [] as Array<Graphics.Point2D>;
        side(q, a0, v0, a1, v1, l, r);
        side(q, b1, v1, b0, v0, l, r);
        dc.fillPolygon(q);
    }

    // One slanted side of it, from (xa, ya) to (xb, yb), cut at the sides of the screen.
    hidden function side(q as Array<Graphics.Point2D>, xa as Float, ya as Float, xb as Float, yb as Float, l as Float, r as Float) as Void {
        q.add([CC.clampf(xa, l, r), ya]);
        var dx = xb - xa;
        for (var i = 0; i < 2; i++) {
            // The side it starts from first.
            var e = (i == 0) == (dx > 0) ? l : r;
            if ((xa < e) != (xb < e)) {
                q.add([e, ya + (yb - ya) * (e - xa) / dx]);
            }
        }
        q.add([CC.clampf(xb, l, r), yb]);
    }

    // A shape on the ground (x, y, x, y ...) as screen points; null when nothing of it can be seen.
    function shape(q as Array<Float>) as Array<Graphics.Point2D>? {
        var n = q.size() / 2;
        var out = new [n] as Array<Graphics.Point2D>;
        var mx = w / 2;
        var my = h / 2;
        var beyond = false;
        for (var i = 0; i < n; i++) {
            var y = q[2 * i + 1] - _cy;
            var d = y * _fy + _e;
            if (d < NV.NEAREST) {
                // Behind the eye or below it: as near as can be, far below the screen.
                d = NV.NEAREST;
                y = (NV.NEAREST - _e) / _fy;
            }
            var k = focal / d;
            var u = mx + (q[2 * i] - _cx) * k;
            var v = my + (y * _fz + _g) * k;
            if (u < -mx || u > 3 * mx || v < -my || v > 3 * my) {
                beyond = true;
            }
            out[i] = [u, v];
        }
        if (!beyond) {
            return out;
        }
        var s = new [2 * n] as Array<Float>;
        for (var i = 0; i < n; i++) {
            s[2 * i] = out[i][0].toFloat();
            s[2 * i + 1] = out[i][1].toFloat();
        }
        return CCProj.boxed(s, -mx, -my, 3 * mx, 3 * my);
    }

    // The net, standing, and the band along its top: 1.07 m high at the posts, 0.914 m in the middle. Null when the eye is
    // over it or past it.
    function net() as Array<Array<Graphics.Point2D> >? {
        var top = -_cy * _fy + (0.914 - cz) * _fz;
        if (-_cy * _fy + _e < NV.NEAREST || top < NV.NEAREST) {
            return null;
        }
        // No further than the screen's sides.
        var room = 0.6 * w * CC.maxf(top, -_cy * _fy + _e) / focal;
        var x0 = CC.maxf(-6.4, _cx - room);
        var x1 = CC.minf(6.4, _cx + room);
        if (x1 <= x0) {
            return null;
        }
        var x = (x0 < 0 && x1 > 0 ? [x0, 0.0, x1] : [x0, x1]) as Array<Float>;
        var n = x.size();
        var body = new [2 * n] as Array<Graphics.Point2D>;
        var band = new [2 * n] as Array<Graphics.Point2D>;
        for (var i = 0; i < n; i++) {
            var z = 0.914 + 0.156 * x[i].abs() / 6.4;
            body[i] = at(x[i], z);
            body[2 * n - 1 - i] = at(x[i], 0.0);
            band[i] = body[i];
            band[2 * n - 1 - i] = at(x[i], z - 0.08);
        }
        return [body, band] as Array<Array<Graphics.Point2D> >;
    }

    // A place in the net's plane.
    hidden function at(x as Float, z as Float) as Graphics.Point2D {
        var dz = z - cz;
        var k = focal / (dz * _fz - _cy * _fy);
        return [w / 2 + (x - _cx) * k, h / 2 - (dz * _vz - _cy * _vy) * k] as Graphics.Point2D;
    }

    // Where the ball went, as one shape a ball wide at most (pieces would show where they overlap): the places of
    // way (seconds, x, y, height ...) that lie before now, then b, where it is; all of way when b is null.
    // thin: it begins as nothing.
    function ribbon(dc as Dc, way as Array<Float>, now as Float, b as Array<Float>?, thin as Boolean) as Void {
        var n = way.size() / 4;
        var x = [] as Array<Float>;
        var y = [] as Array<Float>;
        var r = [] as Array<Float>;
        var mx = w / 2;
        var my = h / 2;
        for (var i = 0; i < n; i++) {
            var j = 4 * i;
            var last = b != null && way[j] >= now;
            var wx = last ? (b as Array<Float>)[0] : way[j + 1];
            var dy = (last ? (b as Array<Float>)[1] : way[j + 2]) - _cy;
            var dz = (last ? (b as Array<Float>)[2] : way[j + 3]) - cz;
            var d = dy * _fy + dz * _fz;
            if (d > NV.NEAREST) {
                var k = focal / d;
                var u = mx + (wx - _cx) * k;
                var v = my - (dy * _vy + dz * _vz) * k;
                if (u > -w && u < 2 * w && v > -h && v < 2 * h) {
                    k *= 0.022;
                    x.add(u);
                    y.add(v);
                    r.add((k < 1.0 ? 1.0 : (k > 7.0 ? 7.0 : k)) * (thin && i < 4 ? i / 4.0 : 1.0));
                }
            }
            if (last) {
                break;
            }
        }
        n = x.size();
        if (n < 2) {
            return;
        }
        var pts = new [2 * n] as Array<Graphics.Point2D>;
        var nx = 0.0;
        var ny = 0.0;
        for (var i = 0; i < n; i++) {
            var u = x[i];
            var v = y[i];
            var q = r[i];
            var j = i > 0 ? i - 1 : 0;
            var k = i < n - 1 ? i + 1 : i;
            var dx = x[k] - x[j];
            var dy = y[k] - y[j];
            var l = Math.sqrt(dx * dx + dy * dy).toFloat();
            if (l > 0.01) {
                nx = -dy / l * q;
                ny = dx / l * q;
            }
            pts[i] = [u + nx, v + ny];
            pts[2 * n - 1 - i] = [u - nx, v - ny];
        }
        dc.fillPolygon(pts);
    }
}

class NearView extends ReplayView {
    hidden var _b as NearBall;
    hidden var _phase as Number = NV.DRAWN;
    hidden var _k as Number = 0;
    // When picture _k was put on the screen.
    hidden var _kAt as Number = 0;
    hidden var _z as Float = 1.0;
    hidden var _paused as Boolean = false;
    // Goes on by itself until something is touched; the slow motion was shown once.
    hidden var _auto as Boolean = true;
    hidden var _seen as Boolean = false;
    hidden var _fixed as Boolean = false;
    // The drawn part: when the ball touches, and the end.
    hidden var _t1 as Float = NV.HOLD;
    hidden var _end as Float = 0.0;
    // Three camera poses: over the court, behind the mark, above it.
    hidden var _far as Array<Float> = [] as Array<Float>;
    hidden var _near as Array<Float> = [] as Array<Float>;
    hidden var _top as Array<Float> = [] as Array<Float>;
    hidden var _e as NVEye = new NVEye();
    // The ball's way to where it touched, and on from where it left the ground.
    hidden var _in as Array<Float> = [] as Array<Float>;
    hidden var _out as Array<Float> = [] as Array<Float>;

    function initialize(b as NearBall) {
        ReplayView.initialize(b.rec);
        _b = b;
        setUp(b);
    }

    function ball() as NearBall {
        return _b;
    }

    function onShow() as Void {
        NB.open = _b;
        ReplayView.onShow();
    }

    function onHide() as Void {
        ReplayView.onHide();
        if (NB.open == _b) {
            NB.open = null;
            NB.tidy();
        }
    }

    // Another ball in this view.
    function show(b as NearBall) as Void {
        _b = b;
        NB.open = b;
        NB.tidy();
        _s = new CCScene(b.rec);
        prepare();
        setUp(b);
        restart();
    }

    hidden function setUp(b as NearBall) as Void {
        var f = b.flight;
        _t1 = NV.HOLD + (f != null ? f[0] / 1000.0 * NV.SLOW : 0.3);
        _end = _t1 + NV.LEAVE + NV.RISE + NV.REST;
        var s = _s;
        var mx = s.worldX(s.markA, s.markB);
        var my = s.worldY(s.markA, s.markB);
        _far = [0.3 * mx, -21.0, 8.0, 0.3 * mx, -4.0, 0.0, 46.0] as Array<Float>;
        _near = [mx, my - 2.6, 1.7, mx, my + 0.4, 0.0, 44.0] as Array<Float>;
        // Above: the mark and the paint beside it, and some of the halo when it was too close to call.
        var along = Math.sqrt(s.semiAlong * s.semiAlong * s.dA * s.dA + s.semiAcross * s.semiAcross * s.dB * s.dB).toFloat();
        var more = 0.02 + (s.unsure ? CC.minf(2 * s.sigma, 0.25) : 0.0);
        var a0 = CC.minf(s.markA - along, s.nearA - s.semiAcross) - more;
        var a1 = CC.maxf(s.markA + along, s.nearA + s.semiAcross) + more;
        var b0 = CC.minf(s.nearB, -CC.LW) - more;
        var b1 = CC.maxf(s.nearB + s.spanOut, 0.0) + more;
        var q = s.toWorld([a0, b0, a1, b0, a1, b1, a0, b1] as Array<Float>);
        var x0 = q[0];
        var x1 = q[0];
        var y0 = q[1];
        var y1 = q[1];
        for (var i = 2; i < 8; i += 2) {
            x0 = CC.minf(x0, q[i]);
            x1 = CC.maxf(x1, q[i]);
            y0 = CC.minf(y0, q[i + 1]);
            y1 = CC.maxf(y1, q[i + 1]);
        }
        var span = CC.maxf(CC.SPAN, CC.maxf((x1 - x0) / NV.USE_W, (y1 - y0) / NV.USE_H));
        if (f != null) {
            _in = way(f, -f[0] / 1000.0, 0.0);
            _out = way(f, f[1] / 1000.0, (f[1] + f[2]) / 1000.0);
        }
        var fov = Math.toDegrees(2 * Math.atan(span / 2 / NV.TOP_H)).toFloat();
        _top = [(x0 + x1) / 2, (y0 + y1) / 2 - 0.02, NV.TOP_H, (x0 + x1) / 2, (y0 + y1) / 2, 0.0, fov] as Array<Float>;
    }

    // From the beginning: the flight, then the pictures.
    function restart() as Void {
        _auto = true;
        _seen = false;
        _fixed = false;
        frozen = null;
        touch();
        begin(NV.DRAWN);
    }

    // The simulator's screenshots: this moment of a phase (seconds; for the slow motion the picture).
    function fix(phase as Number, v as Float) as Void {
        begin(phase);
        _fixed = true;
        frozen = v;
        if (phase == NV.PASS) {
            _k = v.toNumber();
        }
        WatchUi.requestUpdate();
    }

    hidden function begin(phase as Number) as Void {
        var p = _b.pics;
        _phase = phase;
        _paused = false;
        _coveredAt = 0;
        _t0 = System.getTimer();
        if (phase == NV.PASS && p != null) {
            _k = p.lo;
            _kAt = _t0;
            _z = 1.0;
            _seen = true;
        } else if (phase == NV.STILL) {
            _k = 0;
        }
        light();
        startTimer(NV.FRAME_MS);
        WatchUi.requestUpdate();
    }

    hidden function later(ms as Number) as Void {
        _t0 += ms;
        _kAt += ms;
    }

    // The screen stays on while it plays (the watch allows about a minute at a time).
    hidden function light() as Void {
        if (Attention has :backlight) {
            try {
                Attention.backlight(true);
            } catch (e) {
            }
        }
    }

    // The slow motion can be shown: pictures before or after the touch, and all of the court.
    hidden function movie() as Boolean {
        var p = _b.pics;
        return p != null && p.still() && p.whole() && (p.lo < 0 || p.hi > 0);
    }

    // ---- what comes next -----------------------------------------------------------

    hidden function step() as Void {
        var t = now();
        if (_phase == NV.DRAWN) {
            if (_auto && t >= _end && _b.still()) {
                _z = 1.0;
                begin(movie() && !_b.coming() ? NV.PASS : NV.STILL);
            }
        } else if (_phase == NV.PASS) {
            var p = _b.pics;
            if (!_paused && p != null && System.getTimer() - _kAt >= showMs(p, _k)) {
                if (_k >= p.hi) {
                    begin(NV.STILL);
                } else {
                    _k++;
                    _kAt = System.getTimer();
                }
            }
        } else if (_auto && !_seen && t > NV.LOOK && movie() && !_b.coming()) {
            begin(NV.PASS);
        }
    }

    // How long picture k stays, ms.
    hidden function showMs(p as NearPics, k as Number) as Number {
        if (k == 0) {
            return NV.TOUCH_MS;
        }
        var ms = ((k < p.hi ? p.time(k + 1) - p.time(k) : p.time(k) - p.time(k - 1)) * 1000 * NV.TIMES).toNumber();
        return ms < NV.LEAST_MS ? NV.LEAST_MS : (ms > NV.MOST_MS ? NV.MOST_MS : ms);
    }

    hidden function moving() as Boolean {
        if (_phase == NV.PASS) {
            return !_paused;
        }
        return now() < (_phase == NV.DRAWN ? _end : NV.BARE + NV.FADE) + 0.1;
    }

    function tick() as Void {
        var p = _b.pics;
        if (p != null && p.busy()) {
            p.work(NB.STEPS_FRAME);
        }
        if (!covered() && !_fixed) {
            step();
            var m = moving() || (p != null && p.busy());
            if (m || _fast || _b.coming()) {
                WatchUi.requestUpdate();
            }
            if (m != _fast) {
                startTimer(m ? NV.FRAME_MS : 1000);
            }
            if (!m && idleMs() > NV.IDLE_MS) {
                phoneLink().closeReplay(WatchUi.SLIDE_DOWN);
            }
        }
        simInjectTick();
    }

    // A piece of the pictures came (it is drawn between the frames), or new words: with a call taken back the colours
    // of the mark and its line are others too.
    function changed(words as Boolean) as Void {
        if (words) {
            _s = new CCScene(_b.rec);
            prepare();
            setUp(_b);
        }
        if (!_fast) {
            startTimer(NV.FRAME_MS);
        }
        WatchUi.requestUpdate();
    }

    function ended() as Boolean {
        return _phase == NV.STILL || (_phase == NV.DRAWN && now() >= _end);
    }

    // ---- input ---------------------------------------------------------------------

    function tap(x as Number, w as Number) as Void {
        touch();
        light();
        if (_fixed) {
            restart();
            return;
        }
        if (_phase == NV.DRAWN) {
            if (now() < _end) {
                // Straight to the pictures, or to the mark from above.
                if (_b.still()) {
                    _auto = true;
                    _z = 1.0;
                    begin(movie() ? NV.PASS : NV.STILL);
                } else {
                    _t0 = System.getTimer() - (_end * 1000).toNumber() - 1;
                    WatchUi.requestUpdate();
                }
            } else {
                restart();
            }
            return;
        }
        _auto = false;
        var p = _b.pics;
        if (x < w * NV.SIDE) {
            move(p, -1);
        } else if (x > w * (1 - NV.SIDE)) {
            move(p, 1);
        } else if (_phase == NV.PASS) {
            _paused = !_paused;
            _kAt = System.getTimer();
            startTimer(NV.FRAME_MS);
            WatchUi.requestUpdate();
        } else if (movie()) {
            begin(NV.PASS);
        } else {
            restart();
        }
    }

    // One picture back or on, and stay there, as close as it is.
    hidden function move(p as NearPics?, by as Number) as Void {
        if (p == null) {
            return;
        }
        var k = _k + by;
        if (k < p.lo || k > p.hi) {
            return;
        }
        if (_phase == NV.STILL) {
            _z = p.zoom;
        }
        if (k == 0) {
            begin(NV.STILL);
            return;
        }
        _phase = NV.PASS;
        _paused = true;
        _k = k;
        startTimer(NV.FRAME_MS);
        WatchUi.requestUpdate();
    }

    // Between the drawing from above and the picture at the touch.
    function flip() as Void {
        touch();
        light();
        _auto = false;
        if (_phase != NV.DRAWN) {
            _phase = NV.DRAWN;
            _t0 = System.getTimer() - (_end * 1000).toNumber() - 1;
            startTimer(NV.FRAME_MS);
            WatchUi.requestUpdate();
        } else if (_b.still()) {
            _z = (_b.pics as NearPics).zoom;
            begin(NV.STILL);
        }
    }

    // ---- drawing -------------------------------------------------------------------

    function onUpdate(dc as Dc) as Void {
        if (covered()) {
            phoneLink().draw(dc);
            return;
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var t = now();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        CCDraw.tools = dc has :setFill;
        if (_phase == NV.DRAWN) {
            drawFlight(dc, w, h, t);
        } else {
            drawPicture(dc, w, h, t);
        }
        CCDraw.tools = false;
    }

    hidden function between(a as Array<Float>, b as Array<Float>, u as Float) as Array<Float> {
        var out = new [7] as Array<Float>;
        for (var i = 0; i < 7; i++) {
            out[i] = a[i] + (b[i] - a[i]) * u;
        }
        return out;
    }

    // The ball's middle tr seconds from the touch, court metres (x, y, height).
    hidden function at(f as Array<Number>, tr as Float) as Array<Float> {
        var i = 7;
        var j = 3;
        var u = tr;
        if (tr > 0) {
            var on = f[1] / 1000.0;
            i = 16;
            j = 5;
            if (tr < on) {
                // On the ground, from where it touched to where it leaves.
                var q = tr / on;
                return [_s.worldX((f[3] + (f[5] - f[3]) * q) / 10000.0, (f[4] + (f[6] - f[4]) * q) / 10000.0),
                        _s.worldY((f[3] + (f[5] - f[3]) * q) / 10000.0, (f[4] + (f[6] - f[4]) * q) / 10000.0), 0.0335] as Array<Float>;
            }
            u = tr - on;
        }
        var u2 = u * u;
        var u3 = u2 * u;
        var a = f[j] / 10000.0 + (f[i] * u + f[i + 3] * u2 + f[i + 6] * u3) / 1000.0;
        var o = f[j + 1] / 10000.0 + (f[i + 1] * u + f[i + 4] * u2 + f[i + 7] * u3) / 1000.0;
        var z = 0.0335 + (f[i + 2] * u + f[i + 5] * u2 + f[i + 8] * u3) / 1000.0;
        return [_s.worldX(a, o), _s.worldY(a, o), z < 0.0335 ? 0.0335 : z] as Array<Float>;
    }

    hidden function drawFlight(dc as Dc, w as Number, h as Number, t as Float) as Void {
        var up = CC.ease(CC.ramp(t, _t1 + NV.LEAVE, NV.RISE));
        var cam;
        if (up > 0) {
            cam = between(_near, _top, up);
        } else {
            cam = between(_far, _near, CC.ease(CC.ramp(t, NV.HOLD / 2, _t1 - NV.HOLD / 2)));
        }
        _e.look(cam, w.toFloat(), h.toFloat());
        court(dc, w, h);
        mark(dc, w, CC.ramp(t, _t1, 0.15), CC.ramp(t, _t1 + NV.LEAVE + NV.RISE * 0.6, 0.25));
        var f = _b.flight;
        if (f != null && up < 1.0) {
            flight(dc, w, f, (t - _t1) / NV.SLOW, 1.0 - CC.minf(1.0, up * 2));
        }
        if (t < _t1 + 0.2) {
            // The line's name below, out of the ball's way.
            var y = (h * 0.8).toNumber();
            var s = _b.line.toUpper();
            var room = Ui.roomAt(dc, y - h / 20, y + h / 20);
            CCDraw.chip(dc, w / 2, y, s, CCDraw.fitPx(dc, s, (h * 0.062).toNumber(), room - 50, Graphics.FONT_TINY), CC.CHIP_INK, CC.INK5, CC.color(_s.verdict), room);
        } else {
            verdict(dc, w, h, (h * 0.17).toNumber(), (h * 0.08).toNumber());
        }
        if (up >= 1.0) {
            label(dc, w, h, (h * 0.268).toNumber(), (h * 0.038).toNumber(), "FROM ABOVE · TO SCALE", CC.INK5);
        }
        if (t > _t1 + NV.LEAVE) {
            readout(dc, w, h, (h * 0.765).toNumber(), false);
        }
        foot(dc, w, h, t);
    }

    // A few words on a dark pill.
    hidden function label(dc as Dc, w as Number, h as Number, y as Number, px as Number, s as String, col as Number) as Void {
        var f = CCDraw.fitPx(dc, s, px, Ui.roomAt(dc, y - h / 40, y + h / 40) - 30, Graphics.FONT_XTINY);
        var tw = dc.getTextWidthInPixels(s, f) + 24;
        var fh = dc.getFontHeight(f);
        fillA(dc, CC.CHIP_INK, 0.75);
        dc.fillRoundedRectangle(w / 2 - tw / 2, y - fh / 2, tw, fh, fh / 2);
        CCDraw.ink(dc, col);
        dc.drawText(w / 2, y, f, s, Ui.CV);
    }

    // Under the drawing: how the pictures are doing.
    hidden function foot(dc as Dc, w as Number, h as Number, t as Float) as Void {
        if (t < _end) {
            return;
        }
        var s = "TAP = AGAIN";
        if (!_b.still()) {
            if (_b.none) {
                s = "NO CLOSE-UP PICTURES";
            } else if (_b.coming()) {
                s = "PICTURES COMING " + (100 * _b.progress()).toNumber() + "%";
            }
        }
        label(dc, w, h, (h * 0.915).toNumber(), (h * 0.045).toNumber(), s, CC.INK5);
    }

    // The word in its colour, with "NOT CALLED" in grey.
    hidden function verdict(dc as Dc, w as Number, h as Number, y as Number, px as Number) as Void {
        var v = _s.verdict;
        var word = v == CC.V_CLOSE ? "TOO CLOSE TO CALL" : _b.word;
        var room = Ui.roomAt(dc, y - h / 24, y + h / 24);
        CCDraw.chip(dc, w / 2, y, word, CCDraw.fitPx(dc, word, px, room - 50, Graphics.FONT_SMALL), CC.color(v), CC.chipInk(v), CC.STAGE, room);
    }

    // The distance, and what else has to be said with it. Over the picture: the distance from the paint in it.
    hidden function readout(dc as Dc, w as Number, h as Number, y as Number, picture as Boolean) as Void {
        var b = _b;
        var main = b.dist;
        var sub;
        var n = b.note;
        var p = picture ? b.byPaint() : null;
        if (n != null) {
            main = main + " · " + b.line;
            sub = n;
        } else if (p != null) {
            sub = "by the paint: " + p;
        } else {
            sub = b.line + " · " + (b.rough() ? "rough, " : "") + b.error();
        }
        CCDraw.words(dc, w / 2, y, h, main, sub, CC.INK5);
    }

    // Sky, fence, court and net.
    hidden function court(dc as Dc, w as Number, h as Number) as Void {
        var e = _e;
        var top = e.level(NV.FENCE, 3.5);
        var foot = e.level(NV.FENCE, 0.0).toNumber();
        if (foot > 0) {
            // Dark at the top, lighter toward the fence.
            for (var i = 0; i < 6 && h * 0.1 * i < top; i++) {
                fillA(dc, mix(CC.SKY_TOP, CC.SKY_LOW, i / 5.0), 1.0);
                dc.fillRectangle(0, (h * 0.1 * i).toNumber(), w, h / 10 + 1);
            }
            fillA(dc, CC.FENCE, 1.0);
            dc.fillRectangle(0, top.toNumber(), w, foot - top.toNumber());
            fillA(dc, CC.RAIL, 1.0);
            dc.fillRectangle(0, top.toNumber(), w, 1 + ((foot - top) / 14).toNumber());
        } else {
            foot = 0;
        }
        fillA(dc, CC.SURROUND, 1.0);
        dc.fillRectangle(0, foot, w, h - foot);
        fillA(dc, CC.COURT, 1.0);
        e.bar(dc, -5.485, 5.485, -11.885, 11.885);
        fillA(dc, CC.LINE, 1.0);
        var l = _s.lines;
        for (var i = 0; i < l.size(); i += 4) {
            e.bar(dc, l[i], l[i + 1], l[i + 2], l[i + 3]);
        }
        fillA(dc, CC.NET, 1.0);
        e.bar(dc, -6.4, 6.4, -0.03, 0.03);
        var n = e.net();
        if (n != null) {
            fillA(dc, CC.NET, 0.5);
            dc.fillPolygon(n[0]);
            fillA(dc, CC.LINE, 0.9);
            dc.fillPolygon(n[1]);
        }
    }

    // The mark with the measurement's error round it (show, 0..1), and what decides it (hl, 0..1).
    hidden function mark(dc as Dc, w as Number, show as Float, hl as Float) as Void {
        var s = _s;
        if (show > 0) {
            for (var j = 0; j < _halosW.size(); j += 2) {
                fill(dc, _e.shape(_halosW[j]), CC.MARK, 0.13 * show);
            }
        }
        var own = show > 0 || hl > 0 ? _e.shape(_ellW) : null;
        if (show > 0) {
            fill(dc, own, CC.MARK, (s.unsure ? 0.4 : 0.72) * show);
        }
        if (hl > 0) {
            var col = s.verdict == CC.V_IN ? CC.LIME : (s.verdict == CC.V_NONE ? CC.INK5 : CC.RED);
            var q = _hlW;
            if (q != null && q.size() >= 6) {
                fill(dc, _e.shape(q), col, (s.highlight == CC.H_OVERLAP ? 0.95 : 0.9) * hl);
            }
            if (s.highlight != CC.H_NONE && own != null) {
                outline(dc, own, col, hl, w > 300 ? 3 : 2);
            }
        }
    }

    hidden function fill(dc as Dc, q as Array<Graphics.Point2D>?, col as Number, a as Float) as Void {
        if (q != null) {
            fillA(dc, col, a);
            dc.fillPolygon(q);
        }
    }

    // The ball and the way it came, tr seconds from the touch.
    hidden function flight(dc as Dc, w as Number, f as Array<Number>, tr as Float, al as Float) as Void {
        var from = -f[0] / 1000.0;
        var last = (f[1] + f[2]) / 1000.0;
        var now = tr < from ? from : (tr > last ? last : tr);
        if (al <= 0) {
            return;
        }
        var e = _e;
        var b = at(f, now);
        if (now > from) {
            fillA(dc, 0xF4FFA8, 0.55 * al);
            e.ribbon(dc, _in, now, now < 0 ? b : null, true);
            if (now > f[1] / 1000.0) {
                e.ribbon(dc, _out, now, b, false);
            }
        }
        if (tr > last) {
            return;
        }
        // Its shadow, straight below: where over the court it is.
        var g = e.point(b[0], b[1], 0.0);
        if (g != null) {
            var r = e.focal * 0.0335 / g[2];
            fillA(dc, CC.MARK, 0.55 * al);
            dc.fillEllipse(g[0], g[1], r < 2.5 ? 2.5 : r, r < 2.5 ? 1.5 : r * 0.55);
        }
        var c = e.point(b[0], b[1], b[2]);
        if (c != null) {
            var r = e.focal * 0.0335 / c[2];
            var big = r < 3.5 ? 3.5 : (r > w / 4 ? w / 4.0 : r);
            fillA(dc, 0x5F7000, al);
            dc.fillCircle(c[0], c[1], big + 1);
            fillA(dc, Ui.BALL, al);
            dc.fillCircle(c[0], c[1], big);
            if (big > 6) {
                fillA(dc, 0xF4FFA8, al);
                dc.fillCircle(c[0] - big * 0.3, c[1] - big * 0.35, big * 0.35);
            }
        }
    }

    // Places of the ball between two times (seconds from the touch), closer together near the touch, where the court is
    // near the eye: seconds, x, y, height, ... The last one is the end itself.
    hidden function way(f as Array<Number>, a as Float, b as Float) as Array<Float> {
        var n = NV.TRAIL;
        var out = new [4 * (n + 1)] as Array<Float>;
        for (var i = 0; i <= n; i++) {
            var u = i.toFloat() / n;
            var t = a < 0 ? a * (1 - u) * (1 - u) : a + (b - a) * u * u;
            var q = at(f, t);
            out[4 * i] = t;
            out[4 * i + 1] = q[0];
            out[4 * i + 2] = q[1];
            out[4 * i + 3] = q[2];
        }
        return out;
    }

    // ---- the camera's pictures -----------------------------------------------------

    hidden function drawPicture(dc as Dc, w as Number, h as Number, t as Float) as Void {
        dc.setColor(0x000000, 0x000000);
        dc.clear();
        var p = _b.pics;
        var bmp = p != null ? p.picture(_k) : null;
        if (p == null || bmp == null) {
            return;
        }
        var still = _phase == NV.STILL;
        var z = _z;
        if (still && z < p.zoom) {
            // Missing court round the edge: only the close view is whole.
            z = p.whole() ? z + (p.zoom - z) * CC.ease(CC.ramp(t, 0.0, NV.ZOOM_S)) : p.zoom;
        }
        // Screen dots for each dot of the picture, its middle in the middle. x and y are added after the scaling. The whole
        // picture goes out each time: a part of one (:bitmapX) is placed from the whole one's corner, in the simulator.
        var s = w * z / p.side;
        var off = w / 2.0 - p.side / 2.0 * s;
        var m = new Graphics.AffineTransform();
        m.setToScale(s, s);
        dc.drawBitmap2(off, off, bmp, {:transform => m, :filterMode => Graphics.FILTER_MODE_BILINEAR});
        if (still) {
            var al = CC.ramp(t, NV.BARE, NV.FADE);
            if (al > 0) {
                overlay(dc, w, p, s, off, al);
            }
        }
        verdict(dc, w, h, (h * 0.115).toNumber(), (h * 0.062).toNumber());
        if (still) {
            readout(dc, w, h, (h * 0.835).toNumber(), true);
        } else {
            when(dc, w, h, p);
        }
        if (_paused || still) {
            arrows(dc, w, h, p);
        }
        dots(dc, w, h, p);
    }

    // The line's edges and the mark, over the picture. The edges are left open beside the ball: nothing may cover the
    // place that is to be judged.
    hidden function overlay(dc as Dc, w as Number, p as NearPics, s as Float, off as Float, al as Float) as Void {
        edge(dc, w, p.inner, s, off, CC.INK5, 0.55 * al, 1, p);
        edge(dc, w, p.outer, s, off, CC.LIME, al, 2, p);
        var q = p.mark;
        var n = q.size() / 2;
        if (n < 3) {
            return;
        }
        var v = _s.verdict;
        strokeA(dc, v == CC.V_NONE ? CC.INK5 : CC.color(v), al);
        dc.setPenWidth(2);
        for (var i = 0; i < n; i++) {
            var j = (i + 1) % n;
            dc.drawLine(q[2 * i] * s + off, q[2 * i + 1] * s + off, q[2 * j] * s + off, q[2 * j + 1] * s + off);
        }
        dc.setPenWidth(1);
    }

    // A line through two points of the picture, as far as the round screen goes, open beside the ball.
    hidden function edge(dc as Dc, w as Number, e as Array<Float>, s as Float, off as Float, col as Number, al as Float, pen as Number, p as NearPics) as Void {
        var x0 = e[0] * s + off;
        var y0 = e[1] * s + off;
        var dx = e[2] * s + off - x0;
        var dy = e[3] * s + off - y0;
        var l = Math.sqrt(dx * dx + dy * dy).toFloat();
        if (l < 1) {
            return;
        }
        dx /= l;
        dy /= l;
        // Where it is nearest to the middle of the screen, and how far it goes from there to the edge of the screen.
        var c = w / 2.0;
        var m = (c - x0) * dx + (c - y0) * dy;
        var px = x0 + dx * m - c;
        var py = y0 + dy * m - c;
        var r = c + 2;
        var d = r * r - px * px - py * py;
        if (d <= 0) {
            return;
        }
        d = Math.sqrt(d).toFloat();
        strokeA(dc, col, al);
        dc.setPenWidth(pen);
        var b = (p.ballX * s + off - x0) * dx + (p.ballY * s + off - y0) * dy;
        var gap = 1.1 * p.ballPx * s;
        if (b - gap > m - d) {
            var to = CC.minf(b - gap, m + d);
            dc.drawLine(x0 + dx * (m - d), y0 + dy * (m - d), x0 + dx * to, y0 + dy * to);
        }
        if (b + gap < m + d) {
            var fr = CC.maxf(b + gap, m - d);
            dc.drawLine(x0 + dx * fr, y0 + dy * fr, x0 + dx * (m + d), y0 + dy * (m + d));
        }
        dc.setPenWidth(1);
    }

    // "TOUCH", or "16 ms before" under a picture that was not taken then. The one nearest to the touch is lime.
    hidden function when(dc as Dc, w as Number, h as Number, p as NearPics) as Void {
        var f = _b.flight;
        var s = NB.whenWords(p.time(_k) * 1000, f == null ? 0 : f[1]);
        label(dc, w, h, (h * 0.88).toNumber(), (h * 0.052).toNumber(), s, _k == 0 ? CC.LIME : CC.INK5);
    }

    // The sides that go one picture back and on.
    hidden function arrows(dc as Dc, w as Number, h as Number, p as NearPics) as Void {
        var a = w / 38;
        if (_k > p.lo) {
            arrow(dc, w / 26, h / 2, a);
        }
        if (_k < p.hi) {
            arrow(dc, w - w / 26, h / 2, -a);
        }
    }

    hidden function arrow(dc as Dc, x as Number, y as Number, a as Number) as Void {
        var tall = a < 0 ? -a : a;
        for (var i = 0; i < 2; i++) {
            // (White without transparency is 0xFFFFFFFF, which is COLOR_TRANSPARENT.)
            strokeA(dc, i == 0 ? CC.CHIP_INK : CC.INK5, 1.0);
            dc.setPenWidth(i == 0 ? 8 : 4);
            dc.drawLine(x + a, y - tall * 3 / 2, x, y);
            dc.drawLine(x, y, x + a, y + tall * 3 / 2);
        }
        dc.setPenWidth(1);
    }

    // One dot for each picture, the touch larger, the one on the screen lit.
    hidden function dots(dc as Dc, w as Number, h as Number, p as NearPics) as Void {
        var n = p.hi - p.lo;
        if (n < 1) {
            return;
        }
        var y = (h * 0.957).toNumber();
        var step = w / 50.0;
        var room = Ui.roomAt(dc, y, y + 4);
        if (step * n > room) {
            step = room.toFloat() / n;
        }
        var x = w / 2 - step * n / 2;
        for (var k = p.lo; k <= p.hi; k++) {
            fillA(dc, k == _k ? CC.LIME : 0xFFFFFF, k == _k ? 1.0 : 0.6);
            dc.fillCircle(x + step * (k - p.lo), y, k == 0 ? h / 90 : (k == _k ? h / 110 : h / 200));
        }
    }
}

// Tap: skip the drawing; on the pictures the left and right side go one picture back and on, the
// middle stops and plays. Swipe up or down: from above, or the picture. START: from the beginning. BACK closes.
// While a call covers it, each of them only hides that.
class NearDelegate extends WatchUi.BehaviorDelegate {
    hidden var _v as NearView;

    function initialize(v as NearView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        if (!_v.hidesCall()) {
            _v.tap(evt.getCoordinates()[0], System.getDeviceSettings().screenWidth);
        }
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
            if (!_v.hidesCall()) {
                _v.restart();
            }
            return true;
        }
        return false;
    }

    function onSelect() as Boolean {
        return false;
    }

    function onNextPage() as Boolean {
        if (!_v.hidesCall()) {
            _v.flip();
        }
        return true;
    }

    function onPreviousPage() as Boolean {
        return onNextPage();
    }

    function onBack() as Boolean {
        if (!_v.hidesCall()) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
        return true;
    }
}

// The score screen's button: a large lime pill while the ball is new, then a round one. Its fill
// is how much of the pictures has come. [left, top, width, height] of what is drawn, null when there is no ball.
module NearButton {
    // It may be touched this far above and below the middle of the screen (of its height): beyond the band that
    // never scores, so that a finger that lands beside the button opens the replay and does not score a point.
    const REACH = 0.115;

    function isNew(b as NearBall) as Boolean {
        return b.cameAt != 0 && System.getTimer() - b.cameAt < NB.NEW_MS;
    }

    // right: the right end of the free part of the middle band.
    function box(w as Number, h as Number, right as Number) as Array<Number>? {
        var b = NB.last();
        if (b == null) {
            return null;
        }
        var tall = (h * 0.119).toNumber();
        var wide = isNew(b) ? (w * 0.325).toNumber() : tall;
        return [right - wide, h / 2 - tall / 2, wide, tall] as Array<Number>;
    }

    function hit(x as Number, y as Number, w as Number, h as Number, right as Number) as Boolean {
        var b = box(w, h, right);
        if (b == null) {
            return false;
        }
        var side = (w * 0.03).toNumber();
        return x >= b[0] - side && x <= b[0] + b[2] + side && (y - h / 2).abs() <= h * REACH;
    }

    function draw(dc as Dc, w as Number, h as Number, right as Number) as Void {
        var b = NB.last();
        var q = box(w, h, right);
        if (b == null || q == null) {
            return;
        }
        var fresh = isNew(b);
        var x = q[0];
        var y = q[1];
        var ww = q[2];
        var hh = q[3];
        var part = b.coming() ? b.progress() : 1.0;
        var mid = h / 2;
        // The dark pill is all of it, the bright one what is here.
        dc.setColor(0x7C8A2A, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, y, ww, hh, hh / 2);
        dc.setColor(CC.LIME, Graphics.COLOR_TRANSPARENT);
        if (part >= 1.0) {
            dc.fillRoundedRectangle(x, y, ww, hh, hh / 2);
        } else if (part > 0) {
            dc.setClip(x, y, (ww * part).toNumber() + 1, hh);
            dc.fillRoundedRectangle(x, y, ww, hh, hh / 2);
            dc.clearClip();
        }
        dc.setColor(CC.STAGE, Graphics.COLOR_TRANSPARENT);
        var tri = hh * 2 / 5;
        if (!fresh) {
            var cx = x + ww / 2 + tri / 8;
            dc.fillPolygon([[cx - tri / 2, mid - tri * 3 / 5], [cx + tri / 2, mid], [cx - tri / 2, mid + tri * 3 / 5]]);
            return;
        }
        var f = ccFont((h * 0.058).toNumber(), Graphics.FONT_TINY);
        var s = "REPLAY";
        var gap = w / 60;
        var tx = x + (ww - tri - gap - dc.getTextWidthInPixels(s, f)) / 2;
        dc.fillPolygon([[tx, mid - tri / 2], [tx + tri, mid], [tx, mid + tri / 2]]);
        dc.drawText(tx + tri + gap, mid, f, s, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
