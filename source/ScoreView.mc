import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

// Main scoring screen. Top half = opponent, bottom half = me (the mini court
// in the middle is drawn the same way round: I play from the bottom).
class ScoreView extends WatchUi.View {
    const C_BG = 0x000000;
    const C_TEXT = 0xFFFFFF;
    const C_DIM = 0xAAAAAA;
    const C_LINE = 0x555555;
    const C_BALL = 0xD7F02A;   // server marker
    const C_ME = 0x00E5FF;
    const C_OPP = 0xFF9A3D;
    const C_ALERT = 0xFFD400;
    const C_FLASH = 0x0A4A1A;
    const C_PAUSE = 0xFF4040;

    hidden var _c as MatchController;
    hidden var _timer as Timer.Timer?;
    hidden var _big as Graphics.FontType? = null;
    hidden var _bigIsVector as Boolean = false;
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
                _bigIsVector = true;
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

    function toast(msg as String) as Void {
        _toast = msg;
        _toastUntil = System.getTimer() + 1500;
        WatchUi.requestUpdate();
        var t = new Timer.Timer();
        t.start(method(:tick), 1550, false);
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var m = _c.match;
        var now = System.getTimer();

        dc.setColor(C_TEXT, C_BG);
        dc.clear();

        // Tap feedback: tint the half that just scored.
        if (_flashSide >= 0 && now < _flashUntil) {
            dc.setColor(C_FLASH, C_FLASH);
            if (_flashSide == Tennis.OPP) {
                dc.fillRectangle(0, 0, w, cy - 32);
            } else {
                dc.fillRectangle(0, cy + 32, w, h - cy - 32);
            }
        }

        var standalone = m.format == Tennis.FMT_TB7 || m.format == Tennis.FMT_TB10;
        var rowOpp = (h * 0.30).toNumber();
        var rowMe = h - rowOpp;

        drawHeader(dc, cx, (h * 0.1).toNumber(), m, standalone);

        // Points
        drawPoints(dc, cx + (w * 0.04).toNumber(), rowOpp, m.pointLabel(Tennis.OPP));
        drawPoints(dc, cx + (w * 0.04).toNumber(), rowMe, m.pointLabel(Tennis.ME));

        // Games in the current set (or the target in a standalone tiebreak)
        var gx = (w * 0.21).toNumber();
        if (!standalone) {
            drawGames(dc, gx, rowOpp, m.games[Tennis.OPP], "THEM", C_OPP, true);
            drawGames(dc, gx, rowMe, m.games[Tennis.ME], "ME", C_ME, false);
        } else {
            dc.setColor(C_OPP, Graphics.COLOR_TRANSPARENT);
            dc.drawText(gx, rowOpp, Graphics.FONT_SMALL, "THEM", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(C_ME, Graphics.COLOR_TRANSPARENT);
            dc.drawText(gx, rowMe, Graphics.FONT_SMALL, "ME", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Server ball next to the server's score
        var bx = (w * 0.86).toNumber();
        var br = (w * 0.032).toNumber();
        if (!m.over) {
            dc.setColor(C_BALL, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(bx, m.server == Tennis.OPP ? rowOpp : rowMe, br);
        }

        // Centre band: completed sets | mini court | set clock + HR
        dc.setColor(C_LINE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine((w * 0.06).toNumber(), cy - 32, w - (w * 0.06).toNumber(), cy - 32);
        dc.drawLine((w * 0.06).toNumber(), cy + 32, w - (w * 0.06).toNumber(), cy + 32);
        dc.setPenWidth(1);
        drawSets(dc, (w * 0.31).toNumber(), cy, m);
        drawCourt(dc, cx, cy, m);
        drawClocks(dc, (w * 0.73).toNumber(), cy);

        // Footer: match clock
        dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
        var foot = MatchController.fmtTime(_c.matchMs());
        if (_c.matchNo > 1) {
            foot = "M" + _c.matchNo.toString() + "  " + foot;
        }
        dc.drawText(cx, h - (h * 0.085).toNumber(), Graphics.FONT_SMALL, foot,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var t = _toast;
        if (t != null && now < _toastUntil) {
            var tw = dc.getTextWidthInPixels(t, Graphics.FONT_MEDIUM) + 40;
            dc.setColor(0x333333, 0x333333);
            dc.fillRoundedRectangle(cx - tw / 2, cy - 30, tw, 60, 14);
            dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, cy, Graphics.FONT_MEDIUM, t, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden function drawHeader(dc as Dc, cx as Number, y as Number, m as TennisMatch, standalone as Boolean) as Void {
        var txt;
        var col = C_DIM;
        if (_c.paused) {
            txt = "PAUSED";
            col = C_PAUSE;
        } else if ((m.lastEvents & Tennis.EV_CHANGE_ENDS) != 0 && !m.over) {
            txt = "CHANGE ENDS";
            col = C_ALERT;
        } else if (m.isDecidingPoint()) {
            txt = m.deuceRule == Tennis.DEUCE_STAR ? "STAR POINT" : "GOLDEN POINT";
            col = C_ALERT;
        } else if (m.advantage() >= 0) {
            txt = m.advantage() == Tennis.ME ? "ADVANTAGE ME" : "ADVANTAGE THEM";
            col = m.advantage() == Tennis.ME ? C_ME : C_OPP;
        } else if (m.isDeuce()) {
            txt = m.deuceRule == Tennis.DEUCE_STAR ? "DEUCE " + m.deuceNumber().toString() + "/3" : "DEUCE";
            col = C_TEXT;
        } else if (m.inTb) {
            if (standalone) {
                txt = "TIEBREAK TO " + m.tbTarget.toString();
            } else if (m.isSuperTb()) {
                txt = "SUPER TIEBREAK";
            } else {
                txt = "TIEBREAK";
            }
            col = C_ALERT;
        } else {
            txt = "SET " + m.setNumber().toString();
        }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        // Round screen: the text must fit the chord at the top of its line.
        var r = dc.getWidth() / 2;
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontDefinition>;
        var font = Graphics.FONT_XTINY;
        for (var i = 0; i < fonts.size(); i++) {
            var top = y - dc.getFontHeight(fonts[i]) / 2;
            var dy = r - top;
            var room = dy < r ? 2 * Math.sqrt(r * r - dy * dy) - 24 : 0;
            if (dc.getTextWidthInPixels(txt as String, fonts[i]) <= room) {
                font = fonts[i];
                break;
            }
        }
        dc.drawText(cx, y, font, txt as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    hidden function drawPoints(dc as Dc, x as Number, y as Number, label as String) as Void {
        dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
        var f = _big;
        if (f != null) {
            dc.drawText(x, y, f, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else if (label.equals("AD")) {
            dc.drawText(x, y, Graphics.FONT_LARGE, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.drawText(x, y, Graphics.FONT_NUMBER_THAI_HOT, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    hidden function drawGames(dc as Dc, x as Number, y as Number, g as Number, who as String, col as Number, labelAbove as Boolean) as Void {
        var bw = 74;
        var bh = 74;
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRoundedRectangle(x - bw / 2, y - bh / 2, bw, bh, 12);
        dc.setPenWidth(1);
        dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, Graphics.FONT_NUMBER_MEDIUM, g.toString(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        // Label nudged inwards: the screen edge is close at the top-left.
        var ly = labelAbove ? y - bh / 2 - 16 : y + bh / 2 + 16;
        dc.drawText(x + 12, ly, Graphics.FONT_XTINY, who, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Completed sets as a two-row mini scoreboard: opponent on top, me below.
    hidden function drawSets(dc as Dc, xr as Number, cy as Number, m as TennisMatch) as Void {
        var h = m.history;
        if (h.size() == 0) {
            dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
            var t = m.format == Tennis.FMT_TB7 || m.format == Tennis.FMT_TB10 ? "WIN BY 2" : "SETS 0-0";
            dc.drawText(xr, cy, Graphics.FONT_XTINY, t, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var start = h.size() > 4 ? h.size() - 4 : 0;
        var x = xr;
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
            dc.setColor(top > bot ? C_OPP : C_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, cy - 14, Graphics.FONT_XTINY, ts, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(bot > top ? C_ME : C_DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, cy + 14, Graphics.FONT_XTINY, bs, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            var wdt = dc.getTextWidthInPixels(ts.length() > bs.length() ? ts : bs, Graphics.FONT_XTINY);
            x -= wdt + 10;
        }
    }

    // Mini court, net across the middle. Ball = server's position; the
    // cross-court service box they serve into is filled.
    hidden function drawCourt(dc as Dc, cx as Number, cy as Number, m as TennisMatch) as Void {
        var hw = 22;          // half width
        var hh = 27;          // half length
        var svc = 15;         // service line distance from the net
        var l = cx - hw;
        var r = cx + hw;
        var t = cy - hh;
        var b = cy + hh;

        if (!m.over) {
            var deciding = m.isDecidingPoint();
            var side = m.serveSide();
            // Server's "right" is screen-right for me (bottom), screen-left for them (top).
            var meServes = m.server == Tennis.ME;
            var serverOnScreenRight = meServes ? (side == Tennis.SIDE_DEUCE) : (side == Tennis.SIDE_AD);
            // Target box: opposite half, cross-court.
            var boxTop = meServes ? cy - svc : cy;
            var boxLeft = serverOnScreenRight ? l : cx;
            dc.setColor(0x6B7A12, 0x6B7A12);
            if (deciding) {
                // Receiver chooses the side: highlight both boxes.
                dc.fillRectangle(l, boxTop, hw * 2, svc);
            } else {
                dc.fillRectangle(boxLeft, boxTop, hw, svc);
            }
            dc.setColor(C_BALL, Graphics.COLOR_TRANSPARENT);
            var sx = serverOnScreenRight ? cx + hw / 2 : cx - hw / 2;
            var sy = meServes ? b + 1 : t - 1;
            if (deciding) {
                sx = cx;
            }
            dc.fillCircle(sx, sy, 6);
        }

        dc.setColor(C_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawRectangle(l, t, hw * 2 + 1, hh * 2 + 1);
        dc.drawLine(l - 4, cy, r + 5, cy);                // net
        dc.setPenWidth(1);
        dc.drawLine(l, cy - svc, r, cy - svc);           // service lines
        dc.drawLine(l, cy + svc, r, cy + svc);
        dc.drawLine(cx, cy - svc, cx, cy + svc);         // centre service line
    }

    hidden function drawClocks(dc as Dc, xl as Number, cy as Number) as Void {
        dc.setColor(C_DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(xl, cy - 14, Graphics.FONT_XTINY, MatchController.fmtTime(_c.setMs()),
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        var hr = _c.heartRate();
        dc.setColor(0xFF5050, Graphics.COLOR_TRANSPARENT);
        dc.drawText(xl, cy + 14, Graphics.FONT_XTINY, hr != null ? "HR " + hr.toString() : "HR --",
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
