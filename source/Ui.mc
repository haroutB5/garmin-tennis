import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

// Shared colours and round-screen helpers. Every text line and button is
// placed so it stays inside the round display (no clipping at the edge).
module Ui {
    const BG = 0x000000;
    const TEXT = 0xFFFFFF;
    const DIM = 0xAAAAAA;
    const LINE = 0x555555;
    const BALL = 0xD7F02A;    // serve marker / primary action
    const ME_C = 0x00E5FF;    // me (bottom half)
    const OPP_C = 0xFF9A3D;   // them (top half)
    const ALERT = 0xFFD400;
    const RED = 0xFF5050;
    const FLASH = 0x0A4A1A;
    const ME_BG = 0x003A44;   // tinted halves of the server picker
    const OPP_BG = 0x4A2400;
    const BTN_BG = 0x262626;

    const CV = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    const MARGIN = 14;        // px kept clear of the round edge

    // Scoring screen: px either side of the centre line that do not score
    // (32 px on Venu 3 454x454, 27 px on Venu 3S 390x390).
    function deadBand(h as Number) as Number {
        return (h * 0.0705).toNumber();
    }

    // Width available on the round screen for a strip between y0 and y1
    // (the narrower end counts), minus MARGIN on both sides.
    function roomAt(dc as Dc, y0 as Number, y1 as Number) as Number {
        var r = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var d0 = (y0 - cy).abs();
        var d1 = (y1 - cy).abs();
        var dy = d0 > d1 ? d0 : d1;
        if (dy >= r) {
            return 0;
        }
        var w = (2 * Math.sqrt(r * r - dy * dy)).toNumber() - 2 * MARGIN;
        return w > 0 ? w : 0;
    }

    // Vertical extent of the glyphs of a font drawn VCENTERed (the font box
    // includes leading; letters fill roughly the middle 70%).
    function glyphHalf(dc as Dc, f as Graphics.FontType) as Number {
        return (dc.getFontHeight(f) * 0.36).toNumber();
    }

    // True when text centred at (x, y) lies inside the round screen.
    function fits(dc as Dc, x as Number, y as Number, text as String, f as Graphics.FontType) as Boolean {
        var hw = dc.getTextWidthInPixels(text, f) / 2;
        var gh = glyphHalf(dc, f);
        return inside(dc, x - hw, y - gh) && inside(dc, x + hw, y - gh)
            && inside(dc, x - hw, y + gh) && inside(dc, x + hw, y + gh);
    }

    function inside(dc as Dc, x as Number, y as Number) as Boolean {
        var r = dc.getWidth() / 2 - MARGIN;
        var dx = x - dc.getWidth() / 2;
        var dy = y - dc.getHeight() / 2;
        return dx * dx + dy * dy <= r * r;
    }

    function rectInside(dc as Dc, x as Number, y as Number, w as Number, h as Number) as Boolean {
        return inside(dc, x, y) && inside(dc, x + w, y) && inside(dc, x, y + h) && inside(dc, x + w, y + h);
    }

    // First font in the list whose text fits centred at (x, y); the last one otherwise.
    function fitFont(dc as Dc, x as Number, y as Number, text as String,
                     fonts as Array<Graphics.FontType>) as Graphics.FontType {
        for (var i = 0; i < fonts.size(); i++) {
            if (fits(dc, x, y, text, fonts[i])) {
                return fonts[i];
            }
        }
        return fonts[fonts.size() - 1];
    }

    // Draw text centred at (x, y) in the largest listed font that fits.
    function text(dc as Dc, x as Number, y as Number, s as String, col as Number,
                  fonts as Array<Graphics.FontType>) as Void {
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, fitFont(dc, x, y, s, fonts), s, CV);
    }

    // Rounded button with a centred label. filled: solid background, else outline.
    function button(dc as Dc, x as Number, y as Number, w as Number, h as Number, label as String,
                    col as Number, filled as Boolean) as Void {
        buttonIn(dc, x, y, w, h, label, col, filled,
                 [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
    }

    const PAD = 14;           // px between a label and the edge of its box (inside the curve)

    // Width a label may use inside a rounded box w x h with corner radius r:
    // the curved ends eat into the glyph rows, then PAD on both sides.
    function labelRoom(dc as Dc, w as Number, h as Number, r as Number, f as Graphics.FontType) as Number {
        var g = glyphHalf(dc, f) + 2;
        var inset = 0;
        var dy = h / 2 - r;          // straight part of the side above/below the centre
        if (g > dy && r > 0) {
            var e = g - dy;
            if (e > r) {
                e = r;
            }
            inset = r - Math.sqrt(r * r - e * e).toNumber();
        }
        return w - 2 * (inset + PAD);
    }

    // Largest listed font in which s fits in maxW; the smallest one otherwise.
    function fontFor(dc as Dc, s as String, fonts as Array<Graphics.FontType>, maxW as Number) as Graphics.FontType {
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getTextWidthInPixels(s, fonts[i]) <= maxW) {
                return fonts[i];
            }
        }
        return fonts[fonts.size() - 1];
    }

    // Largest listed font whose label fits a w x h pill (all listed labels when
    // several buttons share a row and should share a font).
    function pillFont(dc as Dc, labels as Array<String>, w as Number, h as Number,
                      fonts as Array<Graphics.FontType>) as Graphics.FontType {
        for (var i = 0; i < fonts.size(); i++) {
            var ok = true;
            for (var j = 0; j < labels.size(); j++) {
                if (dc.getTextWidthInPixels(labels[j], fonts[i]) > labelRoom(dc, w, h, h / 2, fonts[i])) {
                    ok = false;
                }
            }
            if (ok) {
                return fonts[i];
            }
        }
        return fonts[fonts.size() - 1];
    }

    // Same, choosing the label font from the given list (largest that fits).
    function buttonIn(dc as Dc, x as Number, y as Number, w as Number, h as Number, label as String,
                      col as Number, filled as Boolean, fonts as Array<Graphics.FontType>) as Void {
        if (filled) {
            dc.setColor(col, col);
            dc.fillRoundedRectangle(x, y, w, h, h / 2);
            dc.setColor(BG, Graphics.COLOR_TRANSPARENT);
        } else {
            dc.setColor(BTN_BG, BTN_BG);
            dc.fillRoundedRectangle(x, y, w, h, h / 2);
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(3);
            dc.drawRoundedRectangle(x, y, w, h, h / 2);
            dc.setPenWidth(1);
            dc.setColor(TEXT, Graphics.COLOR_TRANSPARENT);
        }
        var f = pillFont(dc, [label] as Array<String>, w, h, fonts);
        dc.drawText(x + w / 2, y + h / 2, f, label, CV);
    }

    // Pill centred at cx whose width follows its label: label width plus the
    // curved ends and PAD, at least minW, and never wider than the round
    // screen allows at that height (the font shrinks first). Returns [x, y, w, h].
    function pill(dc as Dc, cx as Number, y as Number, h as Number, label as String, col as Number,
                  filled as Boolean, fonts as Array<Graphics.FontType>, minW as Number) as Array<Number> {
        var room = roomAt(dc, y, y + h);
        var f = fonts[fonts.size() - 1];
        for (var i = 0; i < fonts.size(); i++) {
            if (dc.getTextWidthInPixels(label, fonts[i]) <= labelRoom(dc, room, h, h / 2, fonts[i])) {
                f = fonts[i];
                break;
            }
        }
        var tw = dc.getTextWidthInPixels(label, f);
        var w = tw + (room - labelRoom(dc, room, h, h / 2, f)) + 16;   // + 8 px spare a side
        if (w < minW) {
            w = minW;
        }
        if (w > room) {
            w = room;
        }
        buttonIn(dc, cx - w / 2, y, w, h, label, col, filled, [f] as Array<Graphics.FontType>);
        return [cx - w / 2, y, w, h] as Array<Number>;
    }

    // Tennis ball: filled circle with two seams.
    function ball(dc as Dc, x as Number, y as Number, r as Number) as Void {
        dc.setColor(BALL, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r);
        dc.setColor(0x7A8C00, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawArc(x - r - r / 2, y, r, Graphics.ARC_COUNTER_CLOCKWISE, -40, 40);
        dc.drawArc(x + r + r / 2, y, r, Graphics.ARC_COUNTER_CLOCKWISE, 140, 220);
        dc.setPenWidth(1);
    }

    function heart(dc as Dc, x as Number, y as Number, s as Number, col as Number) as Void {
        var r = s / 4;
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - r, y - r / 2, r);
        dc.fillCircle(x + r, y - r / 2, r);
        dc.fillPolygon([[x - 2 * r, y - r / 4], [x + 2 * r, y - r / 4], [x, y + (r * 8) / 5]]);
    }

    // Time of day in the watch's 12/24 h setting.
    function timeOfDay() as String {
        var ct = System.getClockTime();
        var h = ct.hour;
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        return h.toString() + ":" + ct.min.format("%02d");
    }

    function inRect(x as Number, y as Number, r as Array<Number>) as Boolean {
        return x >= r[0] && x <= r[0] + r[2] && y >= r[1] && y <= r[1] + r[3];
    }
}
