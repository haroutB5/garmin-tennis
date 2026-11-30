import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// "Who serves first?" after the format is chosen (and before a Next match).
// The halves match the scoring screen: tap the top half (THEM) or the bottom
// half (ME). COIN TOSS in the middle flips a coin (it spins up and lands on
// ME or THEM, with a short buzz); the result waits for START or RE-TOSS, so
// the match only begins when you say so. BACK from the result returns here.
class ServeView extends WatchUi.View {
    const BAND = 44;            // half height of the coin-toss band
    const FLIP_MS = 1300;       // coin in the air
    const FRAME_MS = 50;        // the shortest timer the watch allows

    const M_PICK = 0;           // halves + COIN TOSS
    const M_FLIP = 1;           // coin in the air
    const M_LANDED = 2;         // result + START / RE-TOSS

    // null: a new match from the setup screen; else the next match of this activity.
    var next as MatchController?;
    hidden var _mode as Number = 0;
    hidden var _toss as Number = -1;    // coin result (Tennis.ME / OPP)
    hidden var _turns as Number = 8;    // half turns in the air (parity decides the start face)
    hidden var _t0 as Number = 0;
    hidden var _timer as Timer.Timer?;
    hidden var _done as Boolean = false;
    hidden var _rects as Array<Array<Number> > = [] as Array<Array<Number> >;
    hidden var _ids as Array<Symbol> = [] as Array<Symbol>;

    function initialize(c as MatchController?) {
        View.initialize();
        next = c;
    }

    function onHide() as Void {
        stopTimer();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Ui.TEXT, Ui.BG);
        dc.clear();
        _rects = [] as Array<Array<Number> >;
        _ids = [] as Array<Symbol>;
        if (_mode == M_PICK) {
            drawPicker(dc);
        } else {
            drawCoinScreen(dc);
        }
    }

    hidden function drawPicker(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        dc.setColor(Ui.OPP_BG, Ui.BG);
        dc.fillRectangle(0, 0, w, cy - BAND);
        dc.setColor(Ui.ME_BG, Ui.BG);
        dc.fillRectangle(0, cy + BAND, w, h - cy - BAND);

        var fonts = [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        Ui.text(dc, cx, (h * 0.13).toNumber(), "WHO SERVES FIRST?", Ui.TEXT, fonts);

        var big = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM] as Array<Graphics.FontType>;
        var yOpp = (h * 0.30).toNumber();
        drawSide(dc, cx, yOpp, "THEM", Ui.OPP_C, big);
        drawSide(dc, cx, h - yOpp, "ME", Ui.ME_C, big);

        var bh = BAND * 2 - 20;
        Ui.pill(dc, cx, cy - bh / 2, bh, "COIN TOSS", Ui.BALL, false,
                [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>,
                (w * 0.56).toNumber());

        var sub = Prefs.formatShort(Prefs.format());
        if (Prefs.isSetFormat(Prefs.format())) {
            sub += " · " + Prefs.deuceLabel(Prefs.deuce());
        }
        if (next != null) {
            sub = "Next match";
        }
        var ys = h - (h * 0.14).toNumber();
        if (!Ui.fits(dc, cx, ys, sub, Graphics.FONT_XTINY)) {
            sub = Prefs.formatShort(Prefs.format());
        }
        Ui.text(dc, cx, ys, sub, Ui.DIM, fonts);
    }

    hidden function drawSide(dc as Dc, cx as Number, y as Number, name as String, col as Number,
                             fonts as Array<Graphics.FontType>) as Void {
        var f = Ui.fitFont(dc, cx, y, name, fonts);
        var tw = dc.getTextWidthInPixels(name, f);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 22, y, f, name, Ui.CV);
        // Ball in front of the name, as on the scoring screen.
        Ui.ball(dc, cx + 22 - tw / 2 - 30, y, 16);
    }

    // The coin in the air (spinning about its horizontal axis: its width
    // follows |cos|, it rises and falls on a sine arc) or landed with the result.
    hidden function drawCoinScreen(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        Ui.text(dc, cx, (h * 0.13).toNumber(), "COIN TOSS", Ui.DIM,
                [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);

        var r = (h * 0.13).toNumber();
        var base = (h * 0.40).toNumber();
        var t = 1.0;
        if (_mode == M_FLIP) {
            t = (System.getTimer() - _t0).toFloat() / FLIP_MS;
            if (t > 1.0) {
                t = 1.0;
            }
        }
        var lift = ((h * 0.065) * Math.sin(Math.PI * t)).toNumber();
        var c = Math.cos(Math.PI * _turns * t);
        // Face showing: the result when cos > 0 at the end (even turns), so
        // pick the start face from the parity.
        var even = _turns % 2 == 0;
        var face = (c >= 0) == even ? _toss : 1 - _toss;
        var sx = (c.abs() * r).toNumber();
        if (sx < 3) {
            sx = 3;
        }
        // Shadow on the ground: smaller while the coin is high.
        var sh = r - lift / 2;
        dc.setColor(0x262626, 0x262626);
        dc.fillEllipse(cx, base + r + 12, sh, 6);
        drawCoin(dc, cx, base - lift, sx, r, face);

        var yRes = (h * 0.60).toNumber();
        if (_mode == M_FLIP) {
            Ui.text(dc, cx, yRes, "Flipping...", Ui.DIM, [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
            return;
        }
        Ui.text(dc, cx, yRes, _toss == Tennis.ME ? "YOU SERVE" : "THEY SERVE",
                _toss == Tennis.ME ? Ui.ME_C : Ui.OPP_C,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL] as Array<Graphics.FontType>);

        // START | RE-TOSS, same font, widths from the measured labels.
        var bh = (h * 0.13).toNumber();
        var by = (h * 0.685).toNumber();
        var gap = 12;
        var room = Ui.roomAt(dc, by, by + bh);
        var bw = (room - gap) / 2;
        var f = Ui.pillFont(dc, ["START", "RE-TOSS"] as Array<String>, bw, bh,
                            [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
        var fa = [f] as Array<Graphics.FontType>;
        Ui.buttonIn(dc, cx - gap / 2 - bw, by, bw, bh, "START", Ui.BALL, true, fa);
        Ui.buttonIn(dc, cx + gap / 2, by, bw, bh, "RE-TOSS", Ui.TEXT, false, fa);
        _rects.add([cx - gap / 2 - bw, by - 6, bw, bh + 12] as Array<Number>);
        _ids.add(:start);
        _rects.add([cx + gap / 2, by - 6, bw, bh + 12] as Array<Number>);
        _ids.add(:retoss);

        Ui.text(dc, cx, (h * 0.895).toNumber(), "BACK = choose", Ui.DIM, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    // Coin seen edge-on to face-on: gold rim, coloured face (cyan ME / orange
    // THEM) and the name once it is wide enough to read.
    hidden function drawCoin(dc as Dc, x as Number, y as Number, sx as Number, r as Number, who as Number) as Void {
        dc.setColor(0xB8860B, 0xB8860B);
        dc.fillEllipse(x, y, sx, r);
        var fx = sx - 6;
        if (fx > 1) {
            var col = who == Tennis.ME ? Ui.ME_C : Ui.OPP_C;
            dc.setColor(col, col);
            dc.fillEllipse(x, y, fx, r - 6);
        }
        // The name only where it fits inside the face (narrow while edge-on).
        var name = who == Tennis.ME ? "ME" : "THEM";
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getTextWidthInPixels(name, fonts[i]) <= 2 * fx - 18) {
                dc.setColor(Ui.BG, Graphics.COLOR_TRANSPARENT);
                dc.drawText(x, y, fonts[i], name, Ui.CV);
                break;
            }
        }
    }

    // ---- input ---------------------------------------------------------------

    // Picker tap: OPP / ME / coin (-1); -2 when not on the picker.
    function zone(y as Number) as Number {
        if (_mode != M_PICK || _done) {
            return -2;
        }
        var cy = System.getDeviceSettings().screenHeight / 2;
        if (y < cy - BAND) {
            return Tennis.OPP;
        }
        if (y > cy + BAND) {
            return Tennis.ME;
        }
        return -1;
    }

    function isLanded() as Boolean {
        return _mode == M_LANDED;
    }

    function isPicking() as Boolean {
        return _mode == M_PICK;
    }

    function hit(x as Number, y as Number) as Symbol? {
        for (var i = 0; i < _rects.size(); i++) {
            if (Ui.inRect(x, y, _rects[i])) {
                return _ids[i];
            }
        }
        return null;
    }

    function busy() as Boolean {
        return _done;
    }

    function toss() as Void {
        if (_done || _mode == M_FLIP) {
            return;
        }
        Math.srand(System.getTimer());
        _toss = Math.rand() % 2 == 0 ? Tennis.ME : Tennis.OPP;
        _turns = 8 + Math.rand() % 2;
        _t0 = System.getTimer();
        _mode = M_FLIP;
        stopTimer();
        var t = new Timer.Timer();
        t.start(method(:frame), FRAME_MS, true);
        _timer = t;
        WatchUi.requestUpdate();
    }

    function frame() as Void {
        if (_mode == M_FLIP && System.getTimer() - _t0 >= FLIP_MS) {
            stopTimer();
            _mode = M_LANDED;
            if (Attention has :vibrate) {
                try {
                    Attention.vibrate([new Attention.VibeProfile(70, 120)] as Array<Attention.VibeProfile>);
                } catch (e) {
                }
            }
        }
        WatchUi.requestUpdate();
    }

    // BACK from the coin screen: to the picker.
    function backToPicker() as Void {
        stopTimer();
        _mode = M_PICK;
        _toss = -1;
        WatchUi.requestUpdate();
    }

    function startTossed() as Void {
        if (_mode == M_LANDED) {
            start(_toss, _toss == Tennis.ME ? "Coin toss: you serve" : "Coin toss: they serve");
        }
    }

    hidden function stopTimer() as Void {
        var t = _timer;
        if (t != null) {
            t.stop();
        }
        _timer = null;
    }

    function start(first as Number, msg as String?) as Void {
        if (_done) {
            return;
        }
        _done = true;
        stopTimer();
        var c = next;
        if (c == null) {
            c = new MatchController(Prefs.format(), Prefs.deuce(), Prefs.finalSet(), first);
            getApp().controller = c;
            c.startRecording();
        } else {
            c.nextMatch(first);
        }
        showScoreWith(c, msg);
    }
}

class ServeDelegate extends WatchUi.BehaviorDelegate {
    hidden var _v as ServeView;

    function initialize(v as ServeView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        var xy = evt.getCoordinates();
        if (_v.isLanded()) {
            var id = _v.hit(xy[0], xy[1]);
            if (id == :start) {
                _v.startTossed();
            } else if (id == :retoss) {
                _v.toss();
            }
            return true;
        }
        var z = _v.zone(xy[1]);
        if (z == -1) {
            _v.toss();
        } else if (z >= 0) {
            _v.start(z, null);
        }
        return true;
    }

    // START key on the result: begin with the tossed server.
    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
            _v.startTossed();
            return true;
        }
        return false;
    }

    function onSelect() as Boolean {
        return false;
    }

    // BACK: from the coin to the picker; from the picker to the setup screen,
    // or to the summary when choosing for a next match.
    function onBack() as Boolean {
        if (_v.busy()) {
            return true;
        }
        if (!_v.isPicking()) {
            _v.backToPicker();
            return true;
        }
        var c = _v.next;
        if (c != null) {
            showSummary(c);
        } else {
            showSetup();
        }
        return true;
    }
}
