import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Main scoring screen. Top half = opponent (THEM), bottom half = me; a tap on
// a half scores for that player. Each half: games (set formats) | big points,
// and on the right a top-down court (them at the top, me at the bottom) with
// the server behind their baseline and the service box the serve must land in.
// The middle band (a dead zone for taps) has completed sets | match time | the
// replay button once LineCall sent a ball near a line, and the footer heart
// rate and the time of day.
class ScoreView extends WatchUi.View {
    hidden var _c as MatchController;
    hidden var _timer as Timer.Timer? = null;
    hidden var _fxTimer as Timer.Timer? = null;
    hidden var _big as Graphics.FontType? = null;
    hidden var _mid as Graphics.FontType? = null;
    hidden var _sml as Graphics.FontType? = null;
    hidden var _flashSide as Number = -1;
    hidden var _flashUntil as Number = 0;
    hidden var _toast as String? = null;
    hidden var _toastUntil as Number = 0;

    function initialize(c as MatchController) {
        View.initialize();
        _c = c;
    }

    function onLayout(dc as Dc) as Void {
        var h = dc.getHeight();
        if (Graphics has :getVectorFont) {
            var faces = ["RobotoCondensedBold", "RobotoBold", "RobotoRegular", "YantramanavRegular"] as Array<String>;
            var f = Graphics.getVectorFont({
                :face => faces,
                :size => (h * 0.33).toNumber()
            });
            if (f != null) {
                _big = f;
            }
            // Smaller sizes for labels too wide for the column (AD, 10+, Venu 3S).
            _mid = Graphics.getVectorFont({
                :face => faces,
                :size => (h * 0.27).toNumber()
            });
            _sml = Graphics.getVectorFont({
                :face => faces,
                :size => (h * 0.22).toNumber()
            });
        }
    }

    function onShow() as Void {
        phoneLink().scoreView = self;   // LineCall auto scoring scores only here
        phoneLink().under = self;       // ... and under a replay opened from here
        var t = new Timer.Timer();
        t.start(method(:tick), 1000, true);
        _timer = t;
        scheduleFx();
    }

    function onHide() as Void {
        phoneLink().scoreView = null;
        var t = _timer;
        if (t != null) {
            t.stop();
        }
        _timer = null;
        stopFxTimer();
    }

    function tick() as Void {
        simInjectTick();
        // Pictures of the last ball near a line that have come and are not drawn yet.
        var b = NB.last();
        var p = b != null ? b.pics : null;
        if (p != null && p.busy()) {
            p.work(NB.STEPS);
        }
        WatchUi.requestUpdate();
    }

    function fxTick() as Void {
        var now = System.getTimer();
        if (_flashSide >= 0 && (_flashUntil - now) <= 0) {
            _flashSide = -1;
        }
        if (_toast != null && (_toastUntil - now) <= 0) {
            _toast = null;
        }
        stopFxTimer();
        scheduleFx();
        WatchUi.requestUpdate();
    }

    hidden function stopFxTimer() as Void {
        var t = _fxTimer;
        if (t != null) {
            t.stop();
        }
        _fxTimer = null;
    }

    // Reuse a single one-shot timer for flash and toast expiry so total active
    // timers never exceed 2 (Connect IQ allows at most 3 per app).
    hidden function scheduleFx() as Void {
        stopFxTimer();
        var now = System.getTimer();
        var wait = -1;
        if (_flashSide >= 0) {
            var d = _flashUntil - now;
            if (d > 0) {
                wait = d + 20;
            } else {
                _flashSide = -1;
            }
        }
        if (_toast != null) {
            var d = _toastUntil - now;
            if (d > 0) {
                if (wait < 0 || d + 50 < wait) {
                    wait = d + 50;
                }
            } else {
                _toast = null;
            }
        }
        if (wait > 0) {
            if (wait < 50) {
                wait = 50;
            }
            var t = new Timer.Timer();
            t.start(method(:fxTick), wait, false);
            _fxTimer = t;
        }
    }

    function flash(side as Number) as Void {
        _flashSide = side;
        _flashUntil = System.getTimer() + 300;
        scheduleFx();
        WatchUi.requestUpdate();
    }

    function toast(msg as String, ms as Number) as Void {
        _toast = msg;
        _toastUntil = System.getTimer() + ms;
        scheduleFx();
        WatchUi.requestUpdate();
    }

    // The court column's left edge; the middle band ends 12 px before it.
    hidden function courtLeft(w as Number) as Number {
        return (w * 0.778).toNumber() - (w * 0.23).toNumber() / 2;
    }

    // The ball whose replay a tap at (x, y) opens, null when it is not on the button.
    function replayAt(x as Number, y as Number) as NearBall? {
        var ds = System.getDeviceSettings();
        var w = ds.screenWidth;
        return NearButton.hit(x, y, w, ds.screenHeight, courtLeft(w) - 12) ? NB.last() : null;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var band = Ui.deadBand(h);
        var m = _c.match;
        var now = System.getTimer();

        dc.setColor(Ui.TEXT, Ui.BG);
        dc.clear();

        // Tap feedback: tint the half that just scored.
        if (_flashSide >= 0 && (_flashUntil - now) > 0) {
            dc.setColor(Ui.FLASH, Ui.FLASH);
            if (_flashSide == Tennis.OPP) {
                dc.fillRectangle(0, 0, w, cy - band);
            } else {
                dc.fillRectangle(0, cy + band, w, h - cy - band);
            }
        }

        var standalone = m.format == Tennis.FMT_TB7 || m.format == Tennis.FMT_TB10;
        var rowOpp = (h * 0.30).toNumber();
        var rowMe = h - rowOpp;

        drawHeader(dc, cx, (h * 0.11).toNumber(), m, standalone);

        // Court column on the right: tall enough to read at a glance, inside
        // the round edge (corners checked against the safe circle).
        var cw = (w * 0.23).toNumber();
        var ch = (h * 0.48).toNumber();
        var x0 = courtLeft(w);
        var y0 = cy - ch / 2;
        drawCourt(dc, x0, y0, cw, ch, h, m);

        // Points, big, centred between the games box and the court.
        var gx = (w * 0.21).toNumber();
        var boxSz = (h * 0.163).toNumber();
        var halfBox = boxSz / 2;
        var pad = (w * 0.048).toNumber();
        // Both rows share one size: step down when either label (15, 30, 40,
        // AD, 10+) would encroach on the box or court.
        var pl = gx + halfBox + pad;
        var pr = x0 - pad;
        var px = (gx + halfBox + x0) / 2;
        var lo = m.pointLabel(Tennis.OPP);
        var lm = m.pointLabel(Tennis.ME);
        var pf = _big;
        var maxPw = pr - pl;
        if (pf != null && _mid != null &&
            (dc.getTextWidthInPixels(lo, pf) > maxPw || dc.getTextWidthInPixels(lm, pf) > maxPw)) {
            pf = _mid;
        }
        if (pf != null && _sml != null &&
            (dc.getTextWidthInPixels(lo, pf) > maxPw || dc.getTextWidthInPixels(lm, pf) > maxPw)) {
            pf = _sml;
        }
        drawPoints(dc, px, rowOpp, lo, pf);
        drawPoints(dc, px, rowMe, lm, pf);

        // Left column: games of the current set in a coloured box, or just the
        // name in a standalone tiebreak (same place, same colours).
        if (standalone) {
            Ui.text(dc, gx, rowOpp, "THEM", Ui.OPP_C, [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
            Ui.text(dc, gx, rowMe, "ME", Ui.ME_C, [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
        } else {
            drawGames(dc, gx, rowOpp, boxSz, h, m.games[Tennis.OPP], "THEM", Ui.OPP_C, true);
            drawGames(dc, gx, rowMe, boxSz, h, m.games[Tennis.ME], "ME", Ui.ME_C, false);
        }

        // Centre band, left of the court: completed sets | match time
        var bandL = (w * 0.05).toNumber();
        var bandR = x0 - 12;
        dc.setColor(Ui.LINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(bandL, cy - band, bandR, cy - band);
        dc.drawLine(bandL, cy + band, bandR, cy + band);
        dc.setPenWidth(1);
        if (standalone) {
            dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText((w * 0.31).toNumber(), cy, Graphics.FONT_XTINY, "WIN BY 2",
                        Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            drawSets(dc, (w * 0.30).toNumber(), cy, m);
        }
        dc.setColor(_c.paused ? Ui.RED : Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        var timeL = (w * 0.31).toNumber();
        var timeStr = MatchController.fmtTime(_c.matchMs());
        var btn = NearButton.box(w, h, bandR);
        if (btn == null) {
            var tx = (timeL + bandR) / 2 + 6;
            var tf = Ui.fontFor(dc, timeStr,
                                [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>,
                                bandR - timeL - 8);
            dc.drawText(tx, cy, tf, timeStr, Ui.CV);
        } else {
            // The replay button at the right end; the match time beside it once the button is small.
            var room = btn[0] - timeL - 12;
            if (room > w / 8) {
                dc.drawText(timeL + 4 + room / 2, cy, CCDraw.fitPx(dc, timeStr, (h * 0.075).toNumber(), room, Graphics.FONT_XTINY),
                            timeStr, Ui.CV);
            }
            NearButton.draw(dc, w, h, bandR);
        }

        // Footer: heart rate and time of day (the match time is in the band).
        var foot = Ui.timeOfDay();
        if (_c.matchNo > 1) {
            foot = "M" + _c.matchNo.toString() + " · " + foot;
        }
        // LineCall auto scoring on (END? while the phone's ends disagree with the score).
        var auto = phoneLink().auto;
        if (auto.isOn()) {
            foot = (auto.doubt ? "END?" : "AUTO") + " · " + foot;
        }
        drawFooter(dc, cx, h - (h * 0.09).toNumber(), foot);

        var t = _toast;
        if (t != null && (_toastUntil - now) > 0) {
            var tw = dc.getTextWidthInPixels(t, Graphics.FONT_SMALL) + 40;
            dc.setColor(0x333333, 0x333333);
            dc.fillRoundedRectangle(cx - tw / 2, cy - 30, tw, 60, 14);
            dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cy, Graphics.FONT_SMALL, t, Ui.CV);
        }
        phoneLink().draw(dc);   // a LineCall call on top (PhoneLink.mc)
    }

    hidden function drawHeader(dc as Dc, cx as Number, y as Number, m as TennisMatch, standalone as Boolean) as Void {
        var txt;
        var col = Ui.DIM;
        if (_c.paused) {
            txt = "PAUSED";
            col = Ui.RED;
        } else if ((m.lastEvents & Tennis.EV_CHANGE_ENDS) != 0 && !m.over) {
            txt = "CHANGE ENDS";
            col = Ui.ALERT;
        } else if (m.isDecidingPoint()) {
            txt = m.deuceRule == Tennis.DEUCE_STAR ? "STAR POINT" : "GOLDEN POINT";
            col = Ui.ALERT;
        } else if (m.advantage() >= 0) {
            txt = m.advantage() == Tennis.ME ? "ADVANTAGE ME" : "ADVANTAGE THEM";
            col = m.advantage() == Tennis.ME ? Ui.ME_C : Ui.OPP_C;
        } else if (m.isDeuce()) {
            txt = m.deuceRule == Tennis.DEUCE_STAR ? "DEUCE " + m.deuceNumber().toString() + "/3" : "DEUCE";
            col = Ui.TEXT;
        } else if (m.inTb) {
            if (standalone) {
                txt = "TIEBREAK TO " + m.tbTarget.toString();
            } else if (m.isSuperTb()) {
                txt = "SUPER TIEBREAK";
            } else {
                txt = "TIEBREAK";
            }
            col = Ui.ALERT;
        } else {
            txt = "SET " + m.setNumber().toString();
        }
        Ui.text(dc, cx, y, txt as String, col,
                [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    hidden function drawPoints(dc as Dc, x as Number, y as Number, label as String, f as Graphics.FontType?) as Void {
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        if (f != null) {
            dc.drawText(x, y, f, label, Ui.CV);
        } else if (label.equals("AD")) {
            dc.drawText(x, y, Graphics.FONT_LARGE, label, Ui.CV);
        } else {
            dc.drawText(x, y, Graphics.FONT_NUMBER_THAI_HOT, label, Ui.CV);
        }
    }

    hidden function drawGames(dc as Dc, x as Number, y as Number, boxSz as Number, h as Number,
                              g as Number, who as String, col as Number, labelAbove as Boolean) as Void {
        var bw = boxSz;
        var bh = boxSz;
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRoundedRectangle(x - bw / 2, y - bh / 2, bw, bh, 12);
        dc.setPenWidth(1);
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        var nf = Graphics.FONT_NUMBER_MEDIUM;
        if (Ui.glyphHalf(dc, nf) * 2 > bh - 10) {
            nf = Graphics.FONT_NUMBER_MILD;
        }
        dc.drawText(x, y, nf, g.toString(), Ui.CV);
        // Name label outside the box, nudged inwards where the edge is close.
        var lOff = bh / 2 + (h * 0.037).toNumber();
        var ly = labelAbove ? y - lOff : y + lOff;
        Ui.text(dc, x + 10, ly, who, col, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    // Top-down court, net across the middle: them at the top, me at the
    // bottom. The server is a ball behind their baseline on the side they
    // serve from; the diagonal service box the serve must land in is filled.
    // The server's backcourt names the side (DEUCE / AD). On a golden or
    // star point the receiver picks: both their boxes are outlined, the ball
    // waits in the middle and the receiver's backcourt says PICK.
    hidden function drawCourt(dc as Dc, x0 as Number, y0 as Number, cw as Number, ch as Number,
                              h as Number, m as TennisMatch) as Void {
        var x1 = x0 + cw;
        var y1 = y0 + ch;
        var xm = x0 + cw / 2;
        var ym = y0 + ch / 2;
        var sd = (ch / 2) * 54 / 100;          // service line: 6.40 m of 11.885 m from the net
        var yst = ym - sd;
        var ysb = ym + sd;

        dc.setColor(0x0E2614, 0x0E2614);
        dc.fillRectangle(x0, y0, cw, ch);

        var cs = m.over ? null : m.courtServe();
        if (cs != null) {
            var srvTop = cs[0] == Tennis.OPP;
            var by0 = srvTop ? ym : yst;       // receiver's boxes: other half
            if (cs[3] == 1) {
                dc.setColor(Ui.ALERT, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(3);
                dc.drawRectangle(x0 + 3, by0 + 3, cw / 2 - 5, sd - 5);
                dc.drawRectangle(xm + 2, by0 + 3, cw / 2 - 5, sd - 5);
                dc.setPenWidth(1);
            } else {
                var bx = cs[2] == Tennis.COL_LEFT ? x0 : xm;
                dc.setColor(0x4E6600, 0x4E6600);
                dc.fillRectangle(bx, by0, cw / 2, sd);
                dc.setColor(Ui.BALL, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(3);
                dc.drawRectangle(bx + 1, by0 + 1, cw / 2 - 1, sd - 1);
                dc.setPenWidth(1);
            }
        }

        // Lines: sidelines, service lines, centre service line.
        dc.setColor(0x9A9A9A, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(x0, y0, x0, y1);
        dc.drawLine(x1, y0, x1, y1);
        dc.drawLine(x0, yst, x1, yst);
        dc.drawLine(x0, ysb, x1, ysb);
        dc.drawLine(xm, yst, xm, ysb);
        // Baselines in the players' colours (the halves you tap).
        dc.setPenWidth(3);
        dc.setColor(Ui.OPP_C, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x0, y0, x1 + 1, y0);
        dc.setColor(Ui.ME_C, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(x0, y1, x1 + 1, y1);
        // Net
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawLine(x0 - 6, ym, x1 + 6, ym);
        dc.setPenWidth(1);

        if (cs == null) {
            return;
        }
        var top = cs[0] == Tennis.OPP;
        var picks = cs[3] == 1;
        var q = cw / 4;
        var bxs = picks ? xm : (cs[1] == Tennis.COL_LEFT ? x0 + q : x1 - q);
        var br = (h * 0.024).toNumber();
        var bys = top ? y0 - br - 4 : y1 + br + 4;
        Ui.ball(dc, bxs, bys, br);
        var srvBack = top ? (y0 + yst) / 2 : (ysb + y1) / 2;
        var rcvBack = top ? (ysb + y1) / 2 : (y0 + yst) / 2;
        if (picks) {
            dc.setColor(Ui.ALERT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(xm, rcvBack, Graphics.FONT_XTINY, "PICK", Ui.CV);
        } else {
            dc.setColor(Ui.BALL, Graphics.COLOR_TRANSPARENT);
            dc.drawText(xm, srvBack, Graphics.FONT_XTINY, m.serveSide() == Tennis.SIDE_DEUCE ? "DEUCE" : "AD", Ui.CV);
        }
    }

    // Completed sets as small columns: opponent on top, me below (same as
    // the halves). The set winner's number is in their colour.
    hidden function drawSets(dc as Dc, xr as Number, cy as Number, m as TennisMatch) as Void {
        var h = m.history;
        if (h.size() == 0) {
            return;
        }
        var start = h.size() > 4 ? h.size() - 4 : 0;
        var x = xr;
        var f = Graphics.FONT_XTINY;
        for (var i = h.size() - 1; i >= start; i--) {
            var e = h[i];
            var top = e[1];
            var bot = e[0];
            var ts = top.toString();
            var bs = bot.toString();
            if (e[Tennis.H_KIND] == Tennis.KIND_MATCH_TB) {
                ts = e[Tennis.H_TB_OPP].toString();
                bs = e[Tennis.H_TB_ME].toString();
            }
            dc.setColor(top > bot ? Ui.OPP_C : Ui.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, cy - 15, f, ts, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(bot > top ? Ui.ME_C : Ui.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, cy + 15, f, bs, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            var wdt = dc.getTextWidthInPixels(ts.length() > bs.length() ? ts : bs, f);
            x -= wdt + 14;
        }
        // Caption when there is room (one or two sets).
        if (x - dc.getTextWidthInPixels("SETS", f) >= 24) {
            dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, cy, f, "SETS", Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Heart rate and time of day in one centred line (smaller font if needed).
    hidden function drawFooter(dc as Dc, cx as Number, y as Number, foot as String) as Void {
        var hr = _c.heartRate();
        var hs = hr != null ? hr.toString() : "--";
        var room = Ui.roomAt(dc, y - 14, y + 14);
        var f = Graphics.FONT_TINY;
        var hw = 22;
        var gap = 18;
        if (hw + 4 + dc.getTextWidthInPixels(hs, f) + gap + dc.getTextWidthInPixels(foot, f) > room) {
            f = Graphics.FONT_XTINY;
            hw = 18;
            gap = 12;
        }
        var w1 = dc.getTextWidthInPixels(hs, f);
        var w2 = dc.getTextWidthInPixels(foot, f);
        var x = cx - (hw + 4 + w1 + gap + w2) / 2;
        Ui.heart(dc, x + hw / 2, y, hw, Ui.RED);
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + hw + 4, y, f, hs, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + hw + 4 + w1 + gap, y, f, foot, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
