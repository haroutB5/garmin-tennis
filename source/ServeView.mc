import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// "Who serves first?" after the format is chosen (and before a Next match).
// The halves match the scoring screen: tap the top half (THEM) or the bottom
// half (ME). COIN TOSS in the middle flips a coin that lands on HEADS or
// TAILS (short buzz); the players settle between them what that means, then
// "Who serves?" asks again with the same halves (one tap starts the match)
// and a RE-TOSS button. BACK from any coin screen returns to the picker.
class ServeView extends WatchUi.View {
    const FLIP_MS = 1300;       // coin in the air
    const SHOW_MS = 1200;       // landed coin shown big before "Who serves?"
    const FRAME_MS = 50;        // the shortest timer the watch allows

    hidden function band1(h as Number) as Number {
        return (h * 0.097).toNumber();
    }

    hidden function band2(h as Number) as Number {
        return (h * 0.172).toNumber();
    }

    const M_PICK = 0;           // halves + COIN TOSS
    const M_FLIP = 1;           // coin in the air
    const M_LANDED = 2;         // coin landed, HEADS / TAILS shown big
    const M_CHOOSE = 3;         // "Who serves?": halves + result + RE-TOSS

    const HEADS = 0;
    const TAILS = 1;

    // null: a new match from the setup screen; else the next match of this activity.
    var next as MatchController?;
    hidden var _mode as Number = 0;
    hidden var _toss as Number = -1;    // coin result (HEADS / TAILS)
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
        } else if (_mode == M_CHOOSE) {
            drawChooser(dc);
        } else {
            drawCoinScreen(dc);
        }
        phoneLink().draw(dc);   // a LineCall call on top (PhoneLink.mc)
    }

    hidden function drawPicker(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var b1 = band1(h);
        dc.setColor(Ui.OPP_BG, Ui.BG);
        dc.fillRectangle(0, 0, w, cy - b1);
        dc.setColor(Ui.ME_BG, Ui.BG);
        dc.fillRectangle(0, cy + b1, w, h - cy - b1);

        var fonts = [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        Ui.text(dc, cx, (h * 0.13).toNumber(), "WHO SERVES FIRST?", Ui.TEXT, fonts);

        var big = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM] as Array<Graphics.FontType>;
        var yOpp = (h * 0.30).toNumber();
        drawSide(dc, cx, yOpp, "THEM", Ui.OPP_C, big);
        drawSide(dc, cx, h - yOpp, "ME", Ui.ME_C, big);

        var bh = b1 * 2 - (h * 0.044).toNumber();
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

        var yRes = (h * 0.64).toNumber();
        if (_mode == M_FLIP) {
            Ui.text(dc, cx, yRes, "Flipping...", Ui.DIM, [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
            return;
        }
        Ui.text(dc, cx, yRes, faceName(_toss), faceColor(_toss),
                [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL] as Array<Graphics.FontType>);
        Ui.text(dc, cx, (h * 0.80).toNumber(), "Next: who serves?", Ui.DIM,
                [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    // "Who serves?" after the coin: the same halves as the picker (top THEM,
    // bottom ME, one tap starts the match), the result in the middle band
    // (small coin + HEADS / TAILS) and RE-TOSS under it.
    hidden function drawChooser(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var b2 = band2(h);
        dc.setColor(Ui.OPP_BG, Ui.BG);
        dc.fillRectangle(0, 0, w, cy - b2);
        dc.setColor(Ui.ME_BG, Ui.BG);
        dc.fillRectangle(0, cy + b2, w, h - cy - b2);

        Ui.text(dc, cx, (h * 0.115).toNumber(), "WHO SERVES?", Ui.TEXT,
                [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
        var big = (h >= 420)
            ? ([Graphics.FONT_LARGE, Graphics.FONT_MEDIUM] as Array<Graphics.FontType>)
            : ([Graphics.FONT_MEDIUM, Graphics.FONT_SMALL] as Array<Graphics.FontType>);
        var yOpp = (h * 0.24).toNumber();
        drawSide(dc, cx, yOpp, "THEM", Ui.OPP_C, big);
        drawSide(dc, cx, h - yOpp, "ME", Ui.ME_C, big);

        // Result row: coin then the word, centred as a group.
        var yr = cy - (h * 0.070).toNumber();
        var cr = (h * 0.053).toNumber();
        var gap = (h * 0.026).toNumber();
        var name = faceName(_toss);
        var room = Ui.roomAt(dc, yr - cr, yr + cr) - 2 * cr - gap;
        var f = Ui.fontFor(dc, name, [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>, room);
        var tw = dc.getTextWidthInPixels(name, f);
        var x0 = cx - (2 * cr + gap + tw) / 2;
        drawCoin(dc, x0 + cr, yr, cr, cr, _toss);
        dc.setColor(faceColor(_toss), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 + 2 * cr + gap + tw / 2, yr, f, name, Ui.CV);

        var bh = (h * 0.101).toNumber();
        var by = cy + (h * 0.031).toNumber();
        var rc = Ui.pill(dc, cx, by, bh, "RE-TOSS", Ui.TEXT, false,
                         [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>,
                         (w * 0.40).toNumber());
        _rects.add([rc[0], rc[1] - 6, rc[2], rc[3] + 12] as Array<Number>);
        _ids.add(:retoss);
    }

    function faceName(f as Number) as String {
        return f == HEADS ? "HEADS" : "TAILS";
    }

    // Gold heads, silver tails: neither the ME cyan nor the THEM orange, the
    // coin does not pick a side by itself.
    function faceColor(f as Number) as Number {
        return f == HEADS ? 0xFFC531 : 0xC9D1D9;
    }

    // Coin seen edge-on to face-on (sx: half width, r: half height): rim,
    // face in the side's colour with an inner ring, and its letter (H / T)
    // once the face is wide enough to read it.
    hidden function drawCoin(dc as Dc, x as Number, y as Number, sx as Number, r as Number, side as Number) as Void {
        var rim = side == HEADS ? 0xA87400 : 0x6E7781;
        var ink = side == HEADS ? 0x4A3200 : 0x23292F;
        var edge = r > 40 ? 6 : 3;
        dc.setColor(rim, rim);
        dc.fillEllipse(x, y, sx, r);
        var fx = sx - edge;
        if (fx > 1) {
            var col = faceColor(side);
            dc.setColor(col, col);
            dc.fillEllipse(x, y, fx, r - edge);
        }
        if (fx > 10 && r > 40) {
            dc.setColor(rim, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawEllipse(x, y, fx - 6, r - edge - 6);
            dc.setPenWidth(1);
        }
        var letter = side == HEADS ? "H" : "T";
        var fonts = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        var pad = r > 40 ? 16 : 6;
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getTextWidthInPixels(letter, fonts[i]) <= 2 * fx - pad
                && Ui.glyphHalf(dc, fonts[i]) * 2 <= 2 * (r - edge) - pad) {
                dc.setColor(ink, Graphics.COLOR_TRANSPARENT);
                dc.drawText(x, y, fonts[i], letter, Ui.CV);
                break;
            }
        }
    }

    // ---- input ---------------------------------------------------------------

    // Picker or "Who serves?" tap on a half: OPP / ME; -1 the middle band;
    // -2 when no half is showing.
    function zone(y as Number) as Number {
        if (_done || (_mode != M_PICK && _mode != M_CHOOSE)) {
            return -2;
        }
        var sh = System.getDeviceSettings().screenHeight;
        var band = _mode == M_PICK ? band1(sh) : band2(sh);
        var cy = sh / 2;
        if (y < cy - band) {
            return Tennis.OPP;
        }
        if (y > cy + band) {
            return Tennis.ME;
        }
        return -1;
    }

    function isFlipping() as Boolean {
        return _mode == M_FLIP;
    }

    function isLanded() as Boolean {
        return _mode == M_LANDED;
    }

    function isChoosing() as Boolean {
        return _mode == M_CHOOSE;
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
        _toss = Math.rand() % 2 == 0 ? HEADS : TAILS;
        _turns = 8 + Math.rand() % 2;
        _t0 = System.getTimer();
        _mode = M_FLIP;
        restartTimer();
        WatchUi.requestUpdate();
    }

    function frame() as Void {
        var dt = System.getTimer() - _t0;
        if (_mode == M_FLIP && dt >= FLIP_MS) {
            _mode = M_LANDED;
            _t0 = System.getTimer();
            if (Attention has :vibrate) {
                try {
                    Attention.vibrate([new Attention.VibeProfile(70, 120)] as Array<Attention.VibeProfile>);
                } catch (e) {
                }
            }
            // Nothing moves while the result shows: one wake-up to go on.
            stopTimer();
            var t = new Timer.Timer();
            t.start(method(:frame), SHOW_MS, false);
            _timer = t;
        } else if (_mode == M_LANDED) {
            showChooser();
            return;
        }
        WatchUi.requestUpdate();
    }

    // Landed coin -> "Who serves?" (after SHOW_MS, or at once on a tap).
    function showChooser() as Void {
        if (_mode == M_LANDED) {
            stopTimer();
            _mode = M_CHOOSE;
            WatchUi.requestUpdate();
        }
    }

    // BACK from the coin: to the picker.
    function backToPicker() as Void {
        stopTimer();
        _mode = M_PICK;
        _toss = -1;
        WatchUi.requestUpdate();
    }

    hidden function restartTimer() as Void {
        stopTimer();
        var t = new Timer.Timer();
        t.start(method(:frame), FRAME_MS, true);
        _timer = t;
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
        // LineCall auto scoring: a fresh start, and say which end it thinks I'm at.
        var auto = phoneLink().auto;
        auto.newMatch();
        if (msg == null && auto.isOn()) {
            msg = auto.base == Auto.NEAR ? "Auto: camera end" : "Auto: far end";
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
        // A LineCall call on screen: the first tap only hides it.
        if (phoneLink().consumeTapAt(evt)) {
            return true;
        }
        var xy = evt.getCoordinates();
        if (_v.isFlipping()) {
            return true;
        }
        if (_v.isLanded()) {
            _v.showChooser();
            return true;
        }
        if (_v.isChoosing() && _v.hit(xy[0], xy[1]) == :retoss) {
            _v.toss();
            return true;
        }
        var z = _v.zone(xy[1]);
        if (z == -1 && _v.isPicking()) {
            _v.toss();
        } else if (z >= 0) {
            _v.start(z, null);
        }
        return true;
    }

    // START key on the landed coin: straight on to "Who serves?".
    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
            if (phoneLink().promptKey()) {
                return true;
            }
            _v.showChooser();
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
        if (phoneLink().promptBack()) {
            return true;
        }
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
