import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// "Who serves first?" after the format is chosen (and before a Next match).
// The halves match the scoring screen: tap the top half (THEM) or the bottom
// half (ME); the coin in the middle picks at random and shows the result.
class ServeView extends WatchUi.View {
    const BAND = 44;            // half height of the coin-toss band

    // null: a new match from the setup screen; else the next match of this activity.
    var next as MatchController?;
    hidden var _toss as Number = -1;   // coin-toss result while it is shown
    hidden var _done as Boolean = false;

    function initialize(c as MatchController?) {
        View.initialize();
        next = c;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        dc.setColor(Ui.TEXT, Ui.BG);
        dc.clear();

        var dimOpp = _toss == Tennis.ME;
        var dimMe = _toss == Tennis.OPP;
        dc.setColor(dimOpp ? 0x1A1A1A : Ui.OPP_BG, Ui.BG);
        dc.fillRectangle(0, 0, w, cy - BAND);
        dc.setColor(dimMe ? 0x1A1A1A : Ui.ME_BG, Ui.BG);
        dc.fillRectangle(0, cy + BAND, w, h - cy - BAND);

        var fonts = [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        Ui.text(dc, cx, (h * 0.13).toNumber(), "WHO SERVES FIRST?", Ui.TEXT, fonts);

        var big = [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM] as Array<Graphics.FontType>;
        var yOpp = (h * 0.30).toNumber();
        var yMe = h - yOpp;
        drawSide(dc, cx, yOpp, "THEM", dimOpp ? Ui.LINE : Ui.OPP_C, big, _toss == Tennis.OPP);
        drawSide(dc, cx, yMe, "ME", dimMe ? Ui.LINE : Ui.ME_C, big, _toss == Tennis.ME);

        // Coin toss pill in the middle band
        var label = _toss < 0 ? "COIN TOSS" : (_toss == Tennis.ME ? "YOU SERVE" : "THEY SERVE");
        var bw = (w * 0.56).toNumber();
        var bh = BAND * 2 - 20;
        Ui.button(dc, cx - bw / 2, cy - bh / 2, bw, bh, label, Ui.BALL, _toss >= 0);

        var sub = Prefs.formatShort(Prefs.format());
        if (Prefs.isSetFormat(Prefs.format())) {
            sub += " · " + Prefs.deuceLabel(Prefs.deuce());
        }
        if (next != null) {
            sub = "Next match";
        }
        Ui.text(dc, cx, h - (h * 0.13).toNumber(), sub, Ui.DIM, fonts);
    }

    hidden function drawSide(dc as Dc, cx as Number, y as Number, name as String, col as Number,
                             fonts as Array<Graphics.FontType>, won as Boolean) as Void {
        var f = Ui.fitFont(dc, cx, y, name, fonts);
        var tw = dc.getTextWidthInPixels(name, f);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 22, y, f, name, Ui.CV);
        // Ball in front of the name, as on the scoring screen.
        Ui.ball(dc, cx + 22 - tw / 2 - 30, y, 16);
        if (won) {
            dc.setColor(Ui.BALL, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(3);
            dc.drawRoundedRectangle(cx - tw / 2 - 40, y - 40, tw + 104, 80, 20);
            dc.setPenWidth(1);
        }
    }

    // Tap: OPP / ME / coin (-1); -2 while a toss result is showing.
    function zone(y as Number) as Number {
        if (_toss >= 0 || _done) {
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

    function busy() as Boolean {
        return _toss >= 0 || _done;
    }

    function toss() as Void {
        Math.srand(System.getTimer());
        _toss = Math.rand() % 2 == 0 ? Tennis.ME : Tennis.OPP;
        WatchUi.requestUpdate();
        var t = new Timer.Timer();
        t.start(method(:afterToss), 1600, false);
    }

    function afterToss() as Void {
        var who = _toss;
        start(who, who == Tennis.ME ? "Coin toss: you serve" : "Coin toss: they serve");
    }

    function start(first as Number, msg as String?) as Void {
        if (_done) {
            return;
        }
        _done = true;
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
        var z = _v.zone(evt.getCoordinates()[1]);
        if (z == -1) {
            _v.toss();
        } else if (z >= 0) {
            _v.start(z, null);
        }
        return true;
    }

    function onSelect() as Boolean {
        return false;
    }

    // BACK: to the setup screen, or to the summary when choosing for a next match.
    function onBack() as Boolean {
        if (_v.busy()) {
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
