import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// The close call replay on the watch: a lighter drawing of the phone's
// replay. The camera flies from behind the court to above the
// mark and down to the ground, looking across the line; the "CLOSE CALL" chip
// turns into the verdict with the mark's highlight (lime on the paint for IN,
// the red gap for OUT, none for too close to call: only its halo); then it
// ends "from above", to scale, the readout under it.
module CCReplay {
    // The phone's clock (CloseCallTiming), then the watch's "from above".
    const HOLD = 0.6;
    const ABOVE = 2.2;
    const GROUND = 3.6;
    const MARK_IN = 1.2;
    const MARK_FADE = 0.6;
    const VERDICT = 3.9;
    const HL_FADE = 0.35;
    const CHIP_IN = 0.2;
    const CHIP_FADE = 0.25;
    const TOP = 5.0;
    const TOP_FADE = 0.4;
    const END = 5.4;
    const FRAME_MS = 66;
    const ELL = 24;            // points of the mark's ellipse
    const HALO = 6;            // halo rings out to 2 sigma
    const FACES = ["RobotoCondensedBold", "RobotoBold", "RobotoRegular"];
}

// Vector fonts by pixel size, cached (Barlow Condensed is not on the watch).
var ccFonts as Dictionary<Number, Graphics.FontType> = {} as Dictionary<Number, Graphics.FontType>;

function ccFont(px as Number, fallback as Graphics.FontType) as Graphics.FontType {
    var f = ccFonts.get(px);
    if (f != null) {
        return f;
    }
    var v = null;
    if (Graphics has :getVectorFont) {
        v = Graphics.getVectorFont({:face => CCReplay.FACES as Array<String>, :size => px});
    }
    var r = v != null ? v as Graphics.FontType : fallback;
    ccFonts.put(px, r);
    return r;
}

// Drawing shared by the replay, the prompt and the list.
module CCDraw {
    const SKEW = 0.2126;   // tan 12 degrees: the chips lean as the phone's
    // True while the replay draws: it fills with alpha (setFill), which takes
    // precedence over setColor, so every colour change sets the fill too.
    var tools as Boolean = false;

    function ink(dc as Dc, col as Number) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        if (tools) {
            dc.setFill(CC.argb(col, 1.0));
            dc.setStroke(CC.argb(col, 1.0));
        }
    }

    // The phone's chip: a parallelogram skewed -12 degrees with a bar down its left edge, centred at (x, y).
    // Returns its width.
    function chip(dc as Dc, x as Number, y as Number, text as String, f as Graphics.FontType, bg as Number,
                  ink as Number, bar as Number, maxW as Number) as Number {
        var tw = dc.getTextWidthInPixels(text, f);
        var fh = dc.getFontHeight(f);
        var ch = (fh * 0.92).toNumber();
        var pad = (fh * 0.42).toNumber();
        var w = tw + 2 * pad;
        if (w > maxW) {
            w = maxW;
        }
        var d = (ch * SKEW).toNumber();
        var x0 = x - w / 2;
        var x1 = x0 + w;
        var y0 = y - ch / 2;
        var y1 = y0 + ch;
        var bw = ch / 10 + 2;
        CCDraw.ink(dc, bg);
        dc.fillPolygon([[x0 + d, y0], [x1, y0], [x1 - d, y1], [x0, y1]]);
        CCDraw.ink(dc, bar);
        dc.fillPolygon([[x0 + d, y0], [x0 + d + bw, y0], [x0 + bw, y1], [x0, y1]]);
        CCDraw.ink(dc, ink);
        dc.drawText(x + d / 4, y, f, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        return w;
    }

    // The largest vector size (from px down) at which text fits in maxW.
    function fitPx(dc as Dc, text as String, px as Number, maxW as Number, fallback as Graphics.FontType) as Graphics.FontType {
        var p = px;
        while (p > 14) {
            var f = ccFont(p, fallback);
            if (dc.getTextWidthInPixels(text, f) <= maxW) {
                return f;
            }
            p -= 2;
        }
        return ccFont(p, fallback);
    }

    // The two-line readout in a dark pill, centred at (cx, y) (the first line's centre).
    function readout(dc as Dc, cx as Number, y as Number, h as Number, r as Array<Number>) as Void {
        words(dc, cx, y, h, CC.readMain(r), CC.readSub(r), CC.LIME);
    }

    function words(dc as Dc, cx as Number, y as Number, h as Number, main as String, sub as String, col as Number) as Void {
        var room = Ui.roomAt(dc, y - h / 30, y + (h * 0.09).toNumber());
        var fm = fitPx(dc, main, (h * 0.064).toNumber(), room - 24, Graphics.FONT_SMALL);
        var fs = fitPx(dc, sub, (h * 0.046).toNumber(), room - 24, Graphics.FONT_XTINY);
        var y2 = y + (dc.getFontHeight(fm) * 0.62 + dc.getFontHeight(fs) * 0.5).toNumber();
        var pw = dc.getTextWidthInPixels(main, fm);
        var sw = dc.getTextWidthInPixels(sub, fs);
        if (sw > pw) {
            pw = sw;
        }
        pw += 28;
        var top = y - (dc.getFontHeight(fm) * 0.55).toNumber();
        var bot = y2 + (dc.getFontHeight(fs) * 0.55).toNumber();
        CCDraw.ink(dc, CC.CHIP_INK);
        dc.fillRoundedRectangle(cx - pw / 2, top, pw, bot - top, 14);
        CCDraw.ink(dc, col);
        dc.drawText(cx, y, fm, main, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        CCDraw.ink(dc, CC.READ_INK);
        dc.drawText(cx, y2, fs, sub, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // The prompt's REPLAY button: lime pill with a play triangle. [x, y, w, h].
    function replayButton(w as Number, h as Number) as Array<Number> {
        var bw = (w * 0.52).toNumber();
        var bh = (h * 0.13).toNumber();
        return [(w - bw) / 2, (h * 0.665).toNumber(), bw, bh] as Array<Number>;
    }

    // The notification-style prompt: verdict chip, readout, REPLAY.
    function prompt(dc as Dc, r as Array<Number>) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var v = CC.verdict(r);
        dc.setColor(CC.STAGE, CC.STAGE);
        dc.clear();
        small(dc, cx, (h * 0.155).toNumber(), h, "LINECALL · CLOSE CALL");
        var yc = (h * 0.29).toNumber();
        var word = CC.word(v);
        var room = Ui.roomAt(dc, yc - h / 18, yc + h / 18);
        var cf = fitPx(dc, word, (h * 0.085).toNumber(), room - 70, Graphics.FONT_MEDIUM);
        chip(dc, cx, yc, word, cf, CC.color(v), CC.chipInk(v), CC.STAGE, room);
        var main = CC.readMain(r);
        var y1 = (h * 0.435).toNumber();
        var fm = fitPx(dc, main, (h * 0.07).toNumber(), Ui.roomAt(dc, y1 - 18, y1 + 18) - 10, Graphics.FONT_SMALL);
        CCDraw.ink(dc, CC.LIME);
        dc.drawText(cx, y1, fm, main, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var sub = CC.place(r);
        var t = CC.clock(r);
        if (t.length() > 0) {
            sub = sub + " · " + t;
        }
        var y2 = (h * 0.535).toNumber();
        var fs = fitPx(dc, sub, (h * 0.05).toNumber(), Ui.roomAt(dc, y2 - 14, y2 + 14) - 10, Graphics.FONT_XTINY);
        CCDraw.ink(dc, CC.READ_INK);
        dc.drawText(cx, y2, fs, sub, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        var b = replayButton(w, h);
        CCDraw.ink(dc, CC.LIME);
        dc.fillRoundedRectangle(b[0], b[1], b[2], b[3], b[3] / 2);
        var bf = ccFont((h * 0.06).toNumber(), Graphics.FONT_SMALL);
        var label = "REPLAY";
        var lw = dc.getTextWidthInPixels(label, bf);
        var tri = b[3] / 3;
        var gx = cx - (lw + tri + 12) / 2;
        var by = b[1] + b[3] / 2;
        CCDraw.ink(dc, CC.STAGE);
        dc.fillPolygon([[gx, by - tri / 2], [gx + tri, by], [gx, by + tri / 2]]);
        dc.drawText(gx + tri + 12, by, bf, label, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        small(dc, cx, (h * 0.86).toNumber(), h, "START = REPLAY");
    }

    // A small grey caption, fitted inside the round edge.
    function small(dc as Dc, cx as Number, y as Number, h as Number, s as String) as Void {
        var f = fitPx(dc, s, (h * 0.048).toNumber(), Ui.roomAt(dc, y - h / 40, y + h / 40) - 24, Graphics.FONT_XTINY);
        CCDraw.ink(dc, CC.READ_INK);
        dc.drawText(cx, y, f, s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class ReplayView extends WatchUi.View {
    hidden var _s as CCScene;
    hidden var _p as CCProj = new CCProj();
    hidden var _t0 as Number = 0;
    hidden var _timer as Timer.Timer? = null;
    hidden var _fast as Boolean = false;
    // Since when a call has covered the replay, 0 when none does.
    hidden var _coveredAt as Number = 0;
    // When it was last touched (or opened).
    hidden var _touched as Number = 0;
    // Simulator screenshots: draw this moment (seconds) instead of the clock.
    var frozen as Float? = null;

    // The shapes are fixed for a record: built once (world for the flight; screen
    // points for the view from above), so a frame only projects and fills.
    hidden var _ellW as Array<Float> = [] as Array<Float>;
    hidden var _halosW as Array<Array<Float> > = [] as Array<Array<Float> >;
    hidden var _hlW as Array<Float>? = null;
    hidden var _above as Array = [];
    hidden var _aboveW as Number = 0;

    function initialize(r as Array<Number>) {
        View.initialize();
        _s = new CCScene(r);
        prepare();
    }

    hidden function prepare() as Void {
        var s = _s;
        _ellW = s.toWorld(s.ellipseLocal(CCReplay.ELL, 0.0));
        _halosW = [] as Array<Array<Float> >;
        for (var j = CCReplay.HALO; j >= 1; j--) {
            _halosW.add(s.toWorld(s.ellipseLocal(CCReplay.ELL, s.sigma * 2 * j / CCReplay.HALO)));
        }
        _hlW = null;
        if (s.highlight == CC.H_OVERLAP) {
            _hlW = s.toWorld(ccClipBand(s.ellipseLocal(CCReplay.ELL, 0.0), -CC.LW, 0.0));
        } else if (s.highlight == CC.H_GAP) {
            _hlW = s.toWorld(s.gapLocal());
        }
        _above = [];
        _aboveW = 0;
    }

    function onShow() as Void {
        phoneLink().replay = self;
        restart();
    }

    function onHide() as Void {
        stopTimer();
        if (phoneLink().replay == self) {
            phoneLink().replay = null;
        }
    }

    // Another record in this view (the newest close call, or the simulator).
    function play(r as Array<Number>, at as Float?) as Void {
        _s = new CCScene(r);
        prepare();
        frozen = at;
        restart();
    }

    function restart() as Void {
        touch();
        _t0 = _touched;
        _coveredAt = 0;
        startTimer(CCReplay.FRAME_MS);
        WatchUi.requestUpdate();
    }

    // A call from LineCall covers the replay while it shows: play has gone on, so it is seen at once. The replay stands
    // still under it and goes on from there.
    hidden function covered() as Boolean {
        var on = phoneLink().active();
        var at = System.getTimer();
        if (!on && _coveredAt != 0) {
            later(at - _coveredAt);
            _coveredAt = 0;
        } else if (on && _coveredAt == 0) {
            _coveredAt = at;
        }
        return on;
    }

    // A tap or a button while a call covers the replay only hides that. True when it did.
    function hidesCall() as Boolean {
        if (!phoneLink().consumeTap()) {
            return false;
        }
        touch();
        return true;
    }

    // All that is measured from a moment starts ms later.
    hidden function later(ms as Number) as Void {
        _t0 += ms;
    }

    function ended() as Boolean {
        return frozen == null && now() >= CCReplay.END;
    }

    // Something was touched.
    hidden function touch() as Void {
        _touched = System.getTimer();
    }

    // How long nothing was touched, ms.
    function idleMs() as Number {
        return System.getTimer() - _touched;
    }

    // Straight to the end ("from above").
    function skip() as Void {
        touch();
        _t0 = System.getTimer() - (CCReplay.END * 1000).toNumber() - 1;
        WatchUi.requestUpdate();
    }

    hidden function now() as Float {
        var f = frozen;
        if (f != null) {
            return f;
        }
        return (System.getTimer() - _t0) / 1000.0;
    }

    hidden function startTimer(ms as Number) as Void {
        stopTimer();
        var t = new Timer.Timer();
        try {
            t.start(method(:tick), ms, true);
            _timer = t;
            _fast = ms < 1000;
        } catch (e) {
            _timer = null;
        }
    }

    hidden function stopTimer() as Void {
        var t = _timer;
        if (t != null) {
            t.stop();
        }
        _timer = null;
    }

    // Frames while it plays; after the end a slow tick that draws nothing new
    // (it feeds the simulator's injected messages only).
    function tick() as Void {
        if (covered()) {
            simInjectTick();
            return;
        }
        if (_fast && frozen == null) {
            WatchUi.requestUpdate();
            if (now() > CCReplay.END + 0.1) {
                startTimer(1000);
            }
        } else if (_fast) {
            startTimer(1000);
            WatchUi.requestUpdate();
        }
        simInjectTick();
    }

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
        var top = CC.ramp(t, CCReplay.TOP, CCReplay.TOP_FADE);
        if (top < 1.0) {
            draw3d(dc, w, h, t);
        }
        if (top > 0.0) {
            drawAbove(dc, w, h, top);
        }
        drawChip(dc, w, h, t);
        var ra = CC.ramp(t, CCReplay.VERDICT, 0.3);
        if (ra > 0.5) {
            CCDraw.readout(dc, w / 2, (h * 0.79).toNumber(), h, _s.rec);
        }
        if (ended()) {
            CCDraw.small(dc, w / 2, (h * 0.925).toNumber(), h, "TAP = AGAIN");
        }
        // A close call's prompt is not drawn over a replay (it buzzes, and
        // shows when the replay closes, while it is fresh).
        CCDraw.tools = false;
    }

    // ---- the flight ---------------------------------------------------------------

    hidden function draw3d(dc as Dc, w as Number, h as Number, t as Float) as Void {
        stage(dc, w, h, _s.cameraAt(t));
        footprint(dc, w, CC.ramp(t, CCReplay.MARK_IN, CCReplay.MARK_FADE), CC.ramp(t, CCReplay.VERDICT, CCReplay.HL_FADE));
    }

    // The court as a camera (its place, what it looks at, field of view) sees it.
    hidden function stage(dc as Dc, w as Number, h as Number, cam as Array<Float>) as Void {
        var s = _s;
        _p.set(cam, w.toFloat(), h.toFloat());
        // Sky: dark at the top, lighter toward the horizon.
        var bands = 6;
        for (var i = 0; i < bands; i++) {
            fillA(dc, mix(CC.SKY_TOP, CC.SKY_LOW, i / (bands - 1.0)), 1.0);
            var y0 = (h * 0.6 * i / bands).toNumber();
            dc.fillRectangle(0, y0, w, i == bands - 1 ? h - y0 : (h * 0.6 / bands).toNumber() + 1);
        }
        // A dark fence round the surround (the backdrop at ground level).
        fence(dc, 0.0, 3.5, CC.FENCE);
        fence(dc, 3.25, 3.5, CC.RAIL);
        rect(dc, -40.0, 40.0, -60.0, 60.0, CC.SURROUND, 1.0);
        rect(dc, -5.485, 5.485, -11.885, 11.885, CC.COURT, 1.0);
        var L = s.lines;
        for (var i = 0; i < L.size(); i += 4) {
            line(dc, L[i], L[i + 1], L[i + 2], L[i + 3]);
        }
        rect(dc, -6.4, 6.4, -0.03, 0.03, CC.NET, 1.0);
    }

    // The footprint: the soft halo out to 2 sigma, then the mark (show, 0..1), and what decides it (hl, 0..1).
    hidden function footprint(dc as Dc, w as Number, show as Float, hl as Float) as Void {
        var s = _s;
        var p = _p;
        if (show > 0) {
            for (var j = 0; j < _halosW.size(); j++) {
                world(dc, _halosW[j], CC.MARK, 0.07 * show);
            }
            world(dc, _ellW, CC.MARK, (s.unsure ? 0.4 : 0.72) * show);
        }
        if (hl > 0) {
            var col = s.verdict == CC.V_IN ? CC.LIME : (s.verdict == CC.V_NONE ? CC.INK5 : CC.RED);
            var q = _hlW;
            if (q != null) {
                world(dc, q, col, (s.highlight == CC.H_OVERLAP ? 0.95 : 0.9) * hl);
            }
            if (s.highlight != CC.H_NONE) {
                var pts = p.poly(_ellW, null);
                if (pts != null) {
                    outline(dc, pts, col, hl, w > 300 ? 3 : 2);
                }
            }
        }
    }

    hidden function fence(dc as Dc, z0 as Float, z1 as Float, col as Number) as Void {
        var c = [-40.0, 60.0, 40.0, 60.0, 40.0, -60.0, -40.0, -60.0] as Array<Float>;
        var zs = [z0, z0, z1, z1] as Array<Float>;
        for (var i = 0; i < 4; i++) {
            var j = (i + 1) % 4;
            var q = [c[2 * i], c[2 * i + 1], c[2 * j], c[2 * j + 1], c[2 * j], c[2 * j + 1], c[2 * i], c[2 * i + 1]] as Array<Float>;
            var pts = _p.poly(q, zs);
            if (pts != null) {
                CCDraw.ink(dc, col);
                dc.fillPolygon(pts);
            }
        }
    }

    hidden function rect(dc as Dc, x0 as Float, x1 as Float, y0 as Float, y1 as Float, col as Number, a as Float) as Void {
        var pts = _p.poly([x0, y0, x1, y0, x1, y1, x0, y1] as Array<Float>, null);
        if (pts != null) {
            fillA(dc, col, a);
            dc.fillPolygon(pts);
        }
    }

    // A painted line, at least about a pixel wide however far it is (the overview).
    hidden function line(dc as Dc, x0 as Float, x1 as Float, y0 as Float, y1 as Float) as Void {
        var p = _p;
        var wx = x1 - x0;
        var wy = y1 - y0;
        var far;
        if (wx < wy) {
            far = CC.maxf(p.depth((x0 + x1) / 2, y0), p.depth((x0 + x1) / 2, y1));
            var need = 1.3 * far / p.focal;
            if (wx < need) {
                var m = (x0 + x1) / 2;
                x0 = m - need / 2;
                x1 = m + need / 2;
            }
        } else {
            far = CC.maxf(p.depth(x0, (y0 + y1) / 2), p.depth(x1, (y0 + y1) / 2));
            var need = 1.3 * far / p.focal;
            if (wy < need) {
                var m = (y0 + y1) / 2;
                y0 = m - need / 2;
                y1 = m + need / 2;
            }
        }
        rect(dc, x0, x1, y0, y1, CC.LINE, 1.0);
    }

    // A ground polygon (world x, y flat).
    hidden function world(dc as Dc, q as Array<Float>, col as Number, a as Float) as Void {
        if (q.size() < 6 || a <= 0) {
            return;
        }
        var pts = _p.poly(q, null);
        if (pts != null) {
            fillA(dc, col, a);
            dc.fillPolygon(pts);
        }
    }

    hidden function outline(dc as Dc, pts as Array<Graphics.Point2D>, col as Number, a as Float, pen as Number) as Void {
        strokeA(dc, col, a);
        dc.setPenWidth(pen);
        var n = pts.size();
        for (var i = 0; i < n; i++) {
            var p0 = pts[i];
            var p1 = pts[(i + 1) % n];
            dc.drawLine(p0[0], p0[1], p1[0], p1[1]);
        }
        dc.setPenWidth(1);
    }

    // ---- from above, to scale ----------------------------------------------------------

    hidden function drawAbove(dc as Dc, w as Number, h as Number, al as Float) as Void {
        var s = _s;
        if (_aboveW != w) {
            buildAbove(w, h);
        }
        fillA(dc, CC.SURROUND, al);
        dc.fillRectangle(0, 0, w, h);
        var A = _above;
        for (var i = 0; i < A.size(); i += 3) {
            var pts = A[i] as Array<Graphics.Point2D>;
            if (A[i + 2] < 0) {
                outline(dc, pts, A[i + 1] as Number, al, 3);
            } else {
                fillA(dc, A[i + 1] as Number, (A[i + 2] as Float) * al);
                dc.fillPolygon(pts);
            }
        }
        var label = s.spanM > CC.SPAN + 1e-4 ? "FROM ABOVE · TO SCALE · " + CC.cm(s.spanM * 100) + " CM ACROSS" : "FROM ABOVE · TO SCALE";
        if (al >= 1.0) {
            var y = (h * 0.315).toNumber();
            var f = CCDraw.fitPx(dc, label, (h * 0.04).toNumber(), Ui.roomAt(dc, y - 10, y + 10) - 8, Graphics.FONT_XTINY);
            CCDraw.ink(dc, CC.INK5);
            dc.drawText(w / 2, y, f, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // The view from above as screen polygons, once per record: [points, colour, alpha (-1 = outline)]...
    hidden function buildAbove(w as Number, h as Number) as Void {
        var s = _s;
        var k = w / s.spanM;
        var ccx = w / 2 - (s.minA + s.maxA) / 2 * k;
        var ccy = h * 0.535 + (s.minB + s.maxB) / 2 * k;
        var A = [];
        aboveWorld(A, [-5.485, -11.885, 5.485, -11.885, 5.485, 11.885, -5.485, 11.885] as Array<Float>, ccx, ccy, k, w, h, CC.COURT, 1.0);
        var L = s.lines;
        for (var i = 0; i < L.size(); i += 4) {
            aboveWorld(A, [L[i], L[i + 2], L[i + 1], L[i + 2], L[i + 1], L[i + 3], L[i], L[i + 3]] as Array<Float>, ccx, ccy, k, w, h, CC.LINE, 1.0);
        }
        if (s.unsure) {
            for (var j = CCReplay.HALO; j >= 1; j--) {
                aboveAdd(A, s.ellipseLocal(CCReplay.ELL, s.sigma * 2 * j / CCReplay.HALO), ccx, ccy, k, w, h, CC.MARK, 0.1);
            }
        }
        var ell = s.ellipseLocal(CCReplay.ELL, 0.0);
        aboveAdd(A, ell, ccx, ccy, k, w, h, CC.MARK, s.unsure ? 0.45 : 0.8);
        if (s.highlight == CC.H_OVERLAP) {
            aboveAdd(A, ccClipBand(ell, -CC.LW, 0.0), ccx, ccy, k, w, h, CC.LIME, 1.0);
        } else if (s.highlight == CC.H_GAP) {
            aboveAdd(A, s.gapLocal(), ccx, ccy, k, w, h, CC.RED, 1.0);
        }
        if (s.highlight != CC.H_NONE) {
            aboveAdd(A, ell, ccx, ccy, k, w, h, s.verdict == CC.V_IN ? CC.LIME : CC.RED, -1.0);
        }
        _above = A;
        _aboveW = w;
    }

    hidden function aboveWorld(A as Array, q as Array<Float>, ccx as Float, ccy as Float, k as Float, w as Number, h as Number, col as Number, a as Float) as Void {
        var s = _s;
        for (var i = 0; i < q.size(); i += 2) {
            var x = q[i];
            var y = q[i + 1];
            q[i] = s.localA(x, y);
            q[i + 1] = s.localB(x, y);
        }
        aboveAdd(A, q, ccx, ccy, k, w, h, col, a);
    }

    hidden function aboveAdd(A as Array, q as Array<Float>, ccx as Float, ccy as Float, k as Float, w as Number, h as Number, col as Number, a as Float) as Void {
        if (q.size() < 6) {
            return;
        }
        var p = new [q.size()] as Array<Float>;
        for (var i = 0; i < q.size(); i += 2) {
            p[i] = ccx + q[i] * k;
            p[i + 1] = ccy - q[i + 1] * k;
        }
        var pts = CCProj.boxed(p, -w / 2.0, -h / 2.0, w * 1.5, h * 1.5);
        if (pts != null) {
            A.add(pts);
            A.add(col);
            A.add(a);
        }
    }

    // ---- the chip ---------------------------------------------------------------------

    hidden function drawChip(dc as Dc, w as Number, h as Number, t as Float) as Void {
        if (t < CCReplay.CHIP_IN) {
            return;
        }
        var y = (h * 0.2).toNumber();
        var room = Ui.roomAt(dc, y - h / 20, y + h / 20);
        var v = _s.verdict;
        if (t < CCReplay.VERDICT + CCReplay.CHIP_FADE / 2) {
            var f = CCDraw.fitPx(dc, "CLOSE CALL", (h * 0.07).toNumber(), room - 60, Graphics.FONT_SMALL);
            CCDraw.chip(dc, w / 2, y, "CLOSE CALL", f, CC.CHIP_INK, CC.INK5, CC.LIME, room);
        } else {
            var word = CC.word(v);
            var f = CCDraw.fitPx(dc, word, (h * 0.075).toNumber(), room - 60, Graphics.FONT_SMALL);
            CCDraw.chip(dc, w / 2, y, word, f, CC.color(v), CC.chipInk(v), CC.STAGE, room);
        }
    }

    // ---- colour tools -------------------------------------------------------------------

    hidden function fillA(dc as Dc, col as Number, a as Float) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        if (dc has :setFill) {
            dc.setFill(CC.argb(col, a));
        }
    }

    hidden function strokeA(dc as Dc, col as Number, a as Float) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        if (dc has :setStroke) {
            dc.setStroke(CC.argb(col, a));
        }
    }

    hidden function mix(a as Number, b as Number, u as Float) as Number {
        var r = (((a >> 16) & 0xFF) * (1 - u) + ((b >> 16) & 0xFF) * u).toNumber();
        var g = (((a >> 8) & 0xFF) * (1 - u) + ((b >> 8) & 0xFF) * u).toNumber();
        var bl = ((a & 0xFF) * (1 - u) + (b & 0xFF) * u).toNumber();
        return (r << 16) | (g << 8) | bl;
    }
}

// Input on the replay: a tap skips to the end, or plays it again from the end;
// START plays it again; BACK closes it. While a call covers it, each only hides that.
class ReplayDelegate extends WatchUi.BehaviorDelegate {
    hidden var _v as ReplayView;

    function initialize(v as ReplayView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        if (_v.hidesCall()) {
            return true;
        }
        if (_v.ended() || _v.frozen != null) {
            _v.frozen = null;
            _v.restart();
        } else {
            _v.skip();
        }
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
            if (!_v.hidesCall()) {
                _v.frozen = null;
                _v.restart();
            }
            return true;
        }
        return false;
    }

    function onSelect() as Boolean {
        return false;
    }

    function onBack() as Boolean {
        if (!_v.hidesCall()) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
        return true;
    }
}

// ---- Recent close calls --------------------------------------------------------------

// Open the list (match menu, or hold BACK on the setup screen): the balls near a line LineCall 0.6.0
// sends, and close calls that came without one (an older LineCall).
function openCloseCalls() as Void {
    var near = NB.list();
    var all = CC.recent();
    var list = [] as Array<Array<Number>>;
    for (var i = 0; i < all.size(); i++) {
        if (NB.ofRecord(all[i]) == null) {
            list.add(all[i]);
        }
    }
    var h = System.getDeviceSettings().screenHeight;
    var m = new WatchUi.CustomMenu((h * 0.2).toNumber(), CC.STAGE, {
        :title => new CCTitle(near.size() > 0 ? "NEAR A LINE" : "CLOSE CALLS"),
        :titleItemHeight => (h * 0.22).toNumber()
    });
    if (list.size() == 0 && near.size() == 0) {
        m.addItem(new CCItem(:none, null, null));
    }
    // Newest first: both lists are.
    var i = 0;
    var j = 0;
    while (i < near.size() || j < list.size()) {
        if (j >= list.size() || (i < near.size() && near[i].rec[16] >= list[j][16])) {
            m.addItem(new CCItem(i + j, near[i].rec, near[i]));
            i++;
        } else {
            m.addItem(new CCItem(i + j, list[j], null));
            j++;
        }
    }
    WatchUi.pushView(m, new CCMenuDelegate(), WatchUi.SLIDE_UP);
}

class CCTitle extends WatchUi.Drawable {
    hidden var _t as String;

    function initialize(t as String) {
        Drawable.initialize({});
        _t = t;
    }

    function draw(dc as Dc) as Void {
        dc.setColor(CC.STAGE, CC.STAGE);
        dc.clear();
        var y = (dc.getHeight() * 0.62).toNumber();
        CCDraw.ink(dc, CC.INK5);
        dc.drawText(dc.getWidth() / 2, y, ccFont((System.getDeviceSettings().screenHeight * 0.06).toNumber(), Graphics.FONT_SMALL),
                    _t, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

// One kept close call, or ball near a line: the verdict chip and the distance, then where and when.
class CCItem extends WatchUi.CustomMenuItem {
    var rec as Array<Number>?;
    var ball as NearBall?;

    function initialize(id as Object, r as Array<Number>?, b as NearBall?) {
        CustomMenuItem.initialize(id, {});
        rec = r;
        ball = b;
    }

    function draw(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var sh = System.getDeviceSettings().screenHeight;
        var cx = w / 2;
        var cy = h / 2;
        var focus = isFocused();
        dc.setColor(focus ? CC.CHIP_INK : CC.STAGE, focus ? CC.CHIP_INK : CC.STAGE);
        dc.clear();
        var r = rec;
        if (r == null) {
            CCDraw.ink(dc, CC.INK5);
            dc.drawText(cx, cy - h / 7, ccFont((sh * 0.05).toNumber(), Graphics.FONT_TINY), "No close calls yet",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            CCDraw.ink(dc, CC.READ_INK);
            dc.drawText(cx, cy + h / 5, ccFont((sh * 0.04).toNumber(), Graphics.FONT_XTINY), "LineCall sends them here",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var b = ball;
        var v = CC.verdict(r);
        var word = v == CC.V_CLOSE ? "CLOSE" : (b != null ? b.word : CC.word(v));
        var cf = ccFont((sh * 0.048).toNumber(), Graphics.FONT_TINY);
        var main = b != null ? b.dist : CC.readMain(r);
        var y1 = cy - h / 7;
        var mf = CCDraw.fitPx(dc, main, (sh * 0.052).toNumber(),
                              w - 40 - dc.getTextWidthInPixels(word, cf) - dc.getFontHeight(cf), Graphics.FONT_TINY);
        var cwid = dc.getTextWidthInPixels(word, cf) + (dc.getFontHeight(cf) * 0.84).toNumber();
        var mw = dc.getTextWidthInPixels(main, mf);
        var gap = 12;
        var x0 = cx - (cwid + gap + mw) / 2;
        CCDraw.chip(dc, x0 + cwid / 2, y1, word, cf, CC.color(v), CC.chipInk(v), CC.STAGE, cwid);
        CCDraw.ink(dc, CC.LIME);
        dc.drawText(x0 + cwid + gap, y1, mf, main, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        var sub = b != null ? b.line : CC.place(r);
        var t = CC.clock(r);
        if (t.length() > 0) {
            sub = sub + " · " + t;
        }
        CCDraw.ink(dc, CC.READ_INK);
        dc.drawText(cx, cy + h / 5, ccFont((sh * 0.04).toNumber(), Graphics.FONT_XTINY), sub,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class CCMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var r = (item as CCItem).rec;
        if (r == null) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return;
        }
        // In a match the replay opens over the score screen, not over this list: LineCall's points are scored only there
        // (and under a replay), and a replay that closes by itself must not leave the list in the way.
        if (phoneLink().under != null) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        }
        var b = (item as CCItem).ball;
        if (b != null) {
            phoneLink().openNear(b);
        } else {
            phoneLink().openReplay(r, null);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
