import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Main scoring screen. Top half = opponent (THEM), bottom half = me; a tap on
// a half scores for that player. Each half: games (set formats) | points | serve ball.
// The middle band (a dead zone for taps) has completed sets | match time | HR,
// and the footer shows the time of day.
class ScoreView extends WatchUi.View {
    hidden var _c as MatchController;
    hidden var _timer as Timer.Timer?;
    hidden var _big as Graphics.FontType? = null;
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
            var f = Graphics.getVectorFont({
                :face => ["RobotoCondensedBold", "RobotoBold", "RobotoRegular", "YantramanavRegular"],
                :size => (h * 0.33).toNumber()
            });
            if (f != null) {
                _big = f;
            }
        }
    }

    function onShow() as Void {
        var t = new Timer.Timer();
        t.start(method(:tick), 1000, true);
        _timer = t;
    }

    function onHide() as Void {
        var t = _timer;
        if (t != null) {
            t.stop();
        }
        _timer = null;
    }

    function tick() as Void {
        WatchUi.requestUpdate();
    }

    function flash(side as Number) as Void {
        _flashSide = side;
        _flashUntil = System.getTimer() + 300;
        WatchUi.requestUpdate();
        var t = new Timer.Timer();
        t.start(method(:tick), 320, false);
    }

    function toast(msg as String, ms as Number) as Void {
        _toast = msg;
        _toastUntil = System.getTimer() + ms;
        WatchUi.requestUpdate();
        var t = new Timer.Timer();
        t.start(method(:tick), ms + 50, false);
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var band = Ui.DEAD_BAND;
        var m = _c.match;
        var now = System.getTimer();

        dc.setColor(Ui.TEXT, Ui.BG);
        dc.clear();

        // Tap feedback: tint the half that just scored.
        if (_flashSide >= 0 && now < _flashUntil) {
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

        // Points, big
        var px = cx + (w * 0.04).toNumber();
        drawPoints(dc, px, rowOpp, m.pointLabel(Tennis.OPP));
        drawPoints(dc, px, rowMe, m.pointLabel(Tennis.ME));

        // Left column: games of the current set in a coloured box, or just the
        // name in a standalone tiebreak (same place, same colours).
        var gx = (w * 0.21).toNumber();
        if (standalone) {
            Ui.text(dc, gx, rowOpp, "THEM", Ui.OPP_C, [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
            Ui.text(dc, gx, rowMe, "ME", Ui.ME_C, [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);
        } else {
            drawGames(dc, gx, rowOpp, m.games[Tennis.OPP], "THEM", Ui.OPP_C, true);
            drawGames(dc, gx, rowMe, m.games[Tennis.ME], "ME", Ui.ME_C, false);
        }

        // The one serve indicator: ball beside the server's points, with the
        // court side they serve from (towards the centre line).
        if (!m.over) {
            drawServe(dc, (w * 0.83).toNumber(), m.server == Tennis.OPP ? rowOpp : rowMe, m.server == Tennis.OPP, m);
        }

        // Centre band: completed sets | match time | heart rate
        dc.setColor(Ui.LINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine((w * 0.05).toNumber(), cy - band, w - (w * 0.05).toNumber(), cy - band);
        dc.drawLine((w * 0.05).toNumber(), cy + band, w - (w * 0.05).toNumber(), cy + band);
        dc.setPenWidth(1);
        if (standalone) {
            dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText((w * 0.31).toNumber(), cy, Graphics.FONT_XTINY, "WIN BY 2",
                        Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            drawSets(dc, (w * 0.30).toNumber(), cy, m);
        }
        dc.setColor(_c.paused ? Ui.RED : Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, Graphics.FONT_SMALL, MatchController.fmtTime(_c.matchMs()), Ui.CV);
        drawHr(dc, (w * 0.71).toNumber(), cy);

        // Footer: time of day (the match time is in the band).
        var foot = Ui.timeOfDay();
        if (_c.matchNo > 1) {
            foot = "M" + _c.matchNo.toString() + " · " + foot;
        }
        Ui.text(dc, cx, h - (h * 0.09).toNumber(), foot, Ui.DIM,
                [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);

        var t = _toast;
        if (t != null && now < _toastUntil) {
            var tw = dc.getTextWidthInPixels(t, Graphics.FONT_SMALL) + 40;
            dc.setColor(0x333333, 0x333333);
            dc.fillRoundedRectangle(cx - tw / 2, cy - 30, tw, 60, 14);
            dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cy, Graphics.FONT_SMALL, t, Ui.CV);
        }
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

    hidden function drawPoints(dc as Dc, x as Number, y as Number, label as String) as Void {
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        var f = _big;
        if (f != null) {
            dc.drawText(x, y, f, label, Ui.CV);
        } else if (label.equals("AD")) {
            dc.drawText(x, y, Graphics.FONT_LARGE, label, Ui.CV);
        } else {
            dc.drawText(x, y, Graphics.FONT_NUMBER_THAI_HOT, label, Ui.CV);
        }
    }

    hidden function drawGames(dc as Dc, x as Number, y as Number, g as Number, who as String, col as Number, labelAbove as Boolean) as Void {
        var bw = 74;
        var bh = 74;
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRoundedRectangle(x - bw / 2, y - bh / 2, bw, bh, 12);
        dc.setPenWidth(1);
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Graphics.FONT_NUMBER_MEDIUM, g.toString(), Ui.CV);
        // Name label outside the box, nudged inwards where the edge is close.
        var ly = labelAbove ? y - bh / 2 - 17 : y + bh / 2 + 17;
        Ui.text(dc, x + 10, ly, who, col, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    // Server ball plus the side it is served from: DEUCE / AD side, or who
    // picks the side on a golden or star point (the receiver).
    hidden function drawServe(dc as Dc, x as Number, y as Number, top as Boolean, m as TennisMatch) as Void {
        Ui.ball(dc, x, y, 17);
        // One word on the centre-line side of the ball: the court side the
        // point is served from, or PICK when the receiver chooses (golden/star point).
        var lbl = m.isDecidingPoint() ? "PICK" : (m.serveSide() == Tennis.SIDE_DEUCE ? "DEUCE" : "AD");
        Ui.text(dc, x, top ? y + 36 : y - 36, lbl, Ui.BALL, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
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

    hidden function drawHr(dc as Dc, xl as Number, cy as Number) as Void {
        Ui.heart(dc, xl + 12, cy, 26, Ui.RED);
        var hr = _c.heartRate();
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(xl + 32, cy, Graphics.FONT_TINY, hr != null ? hr.toString() : "--",
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
