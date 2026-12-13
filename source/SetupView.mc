import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// First screen: match setup, drawn for the round display. Rows show only the
// options that apply to the chosen format; tap a row to change it. START
// (button or the green pill) goes on to "Who serves first?".
class SetupView extends WatchUi.View {
    // Hit areas, rebuilt on every draw: [x, y, w, h] and the row id.
    hidden var _rects as Array<Array<Number> > = [] as Array<Array<Number> >;
    hidden var _ids as Array<Symbol> = [] as Array<Symbol>;

    function initialize() {
        View.initialize();
    }

    static function rows() as Array<Symbol> {
        var fmt = Prefs.format();
        var out = [:format] as Array<Symbol>;
        if (fmt == Tennis.FMT_BO3 || fmt == Tennis.FMT_BO5) {
            out.add(:final);
        }
        if (Prefs.isSetFormat(fmt)) {
            out.add(:deuce);
        }
        return out;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        dc.setColor(Ui.TEXT, Ui.BG);
        dc.clear();
        _rects = [] as Array<Array<Number> >;
        _ids = [] as Array<Symbol>;

        Ui.text(dc, cx, (h * 0.115).toNumber(), "RALLY TALLY", Ui.BALL,
                [Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);

        var ids = rows();
        var n = ids.size();
        var areaTop = (h * 0.19).toNumber();
        var areaBot = (h * 0.71).toNumber();
        var rowH = (h * 0.172).toNumber();
        var y0 = areaTop + (areaBot - areaTop - n * rowH) / 2;
        var fmt = Prefs.format();
        for (var i = 0; i < n; i++) {
            var id = ids[i];
            var label;
            var value;
            if (id == :format) {
                label = "FORMAT";
                value = Prefs.formatLabel(fmt);
            } else if (id == :final) {
                label = "DECIDING SET";
                value = Prefs.finalLabel(Prefs.finalSet());
            } else {
                label = "DEUCE RULE";
                value = Prefs.deuceLabel(Prefs.deuce());
            }
            var top = y0 + i * rowH;
            var yc = top + rowH / 2;
            if (i > 0) {
                dc.setColor(Ui.LINE, Graphics.COLOR_TRANSPARENT);
                var half = Ui.roomAt(dc, top, top) / 2 - 20;
                dc.drawLine(cx - half, top, cx + half, top);
            }
            Ui.text(dc, cx, yc - 16, label, Ui.DIM, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
            Ui.text(dc, cx, yc + 15, value, Ui.TEXT,
                    [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>);
            var rw = Ui.roomAt(dc, top, top + rowH);
            _rects.add([cx - rw / 2, top, rw, rowH] as Array<Number>);
            _ids.add(id);
        }

        // Start pill
        var bh = (h * 0.145).toNumber();
        var by = (h * 0.74).toNumber();
        var r = Ui.pill(dc, cx, by, bh, "START", Ui.BALL, true,
                        [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>, (w * 0.50).toNumber());
        _rects.add([r[0] - 10, by - 6, r[2] + 20, bh + 12] as Array<Number>);
        _ids.add(:start);

        var ver = WatchUi.loadResource(Rez.Strings.AppVersion) as String;
        Ui.text(dc, cx, (h * 0.935).toNumber(), "v" + ver, Ui.LINE, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
        phoneLink().draw(dc);   // a LineCall call on top (PhoneLink.mc)
    }

    function hit(x as Number, y as Number) as Symbol? {
        for (var i = 0; i < _rects.size(); i++) {
            if (Ui.inRect(x, y, _rects[i])) {
                return _ids[i];
            }
        }
        return null;
    }
}

class SetupDelegate extends WatchUi.BehaviorDelegate {
    hidden var _v as SetupView;

    function initialize(v as SetupView) {
        BehaviorDelegate.initialize();
        _v = v;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        // A LineCall call on screen: the first tap only hides it.
        if (phoneLink().consumeTapAt(evt)) {
            return true;
        }
        var xy = evt.getCoordinates();
        var id = _v.hit(xy[0], xy[1]);
        if (id == :start) {
            goServe();
        } else if (id == :format) {
            var labels = [] as Array<String>;
            for (var i = 0; i < Tennis.FMT_COUNT; i++) {
                labels.add(Prefs.formatLabel(i));
            }
            pick("MATCH FORMAT", labels, null, Prefs.K_FORMAT, Prefs.format());
        } else if (id == :final) {
            pick("DECIDING SET", [Prefs.finalLabel(0), Prefs.finalLabel(1)] as Array<String>,
                 ["Tiebreak to 7 at 6-6", "First to 10, win by 2"] as Array<String>,
                 Prefs.K_FINAL, Prefs.finalSet());
        } else if (id == :deuce) {
            var labels = [] as Array<String>;
            var hints = [] as Array<String>;
            for (var i = 0; i < Tennis.DEUCE_COUNT; i++) {
                labels.add(Prefs.deuceLabel(i));
                hints.add(Prefs.deuceHint(i));
            }
            pick("DEUCE RULE", labels, hints, Prefs.K_DEUCE, Prefs.deuce());
        }
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
            if (phoneLink().promptKey()) {
                return true;
            }
            goServe();
            return true;
        }
        return false;
    }

    // Let taps and START through to onTap / onKey.
    function onSelect() as Boolean {
        return false;
    }

    function onBack() as Boolean {
        if (phoneLink().promptBack()) {
            return true;
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    // Hold BACK: the recent close calls from LineCall.
    function onMenu() as Boolean {
        openCloseCalls();
        return true;
    }

    hidden function pick(title as String, labels as Array<String>, hints as Array<String>?,
                         key as String, current as Number) as Void {
        var v = new ChoiceView(title, labels, hints, current);
        WatchUi.pushView(v, new ChoiceDelegate(v, key), WatchUi.SLIDE_LEFT);
    }

    hidden function goServe() as Void {
        var v = new ServeView(null);
        WatchUi.switchToView(v, new ServeDelegate(v), WatchUi.SLIDE_LEFT);
    }
}

function showSetup() as Void {
    var v = new SetupView();
    WatchUi.switchToView(v, new SetupDelegate(v), WatchUi.SLIDE_RIGHT);
}

// A short list of choices, all on one round screen (no scrolling, no clipped
// rows). The current choice is outlined; tap one to pick it, BACK to keep.
class ChoiceView extends WatchUi.View {
    hidden var _title as String;
    hidden var _labels as Array<String>;
    hidden var _hints as Array<String>?;
    hidden var _current as Number;
    hidden var _rects as Array<Array<Number> > = [] as Array<Array<Number> >;

    function initialize(title as String, labels as Array<String>, hints as Array<String>?, current as Number) {
        View.initialize();
        _title = title;
        _labels = labels;
        _hints = hints;
        _current = current;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        dc.setColor(Ui.TEXT, Ui.BG);
        dc.clear();
        _rects = [] as Array<Array<Number> >;

        Ui.text(dc, cx, (h * 0.13).toNumber(), _title, Ui.DIM, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);

        var n = _labels.size();
        var hints = _hints;
        var areaTop = (h * 0.20).toNumber();
        // Stop high enough that the last row is not squeezed by the round edge.
        var areaBot = (h * 0.87).toNumber();
        var rowH = (areaBot - areaTop) / n;
        var maxH = (h * (hints != null ? 0.19 : 0.15)).toNumber();
        if (rowH > maxH) {
            rowH = maxH;
        }
        var y0 = areaTop + (areaBot - areaTop - n * rowH) / 2;
        var fonts = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>;
        var hf = Graphics.FONT_XTINY;
        var dy = (rowH * 0.21).toNumber();
        for (var i = 0; i < n; i++) {
            var top = y0 + i * rowH;
            var yc = top + rowH / 2;
            var bt = top + 3;
            var bh = rowH - 6;
            var rad = 16;
            // The selection box is sized from the measured text (the watch's own
            // font metrics), so the label never touches or crosses its edge.
            var room = Ui.roomAt(dc, bt, bt + bh);
            var lf = fonts[fonts.size() - 1];
            for (var k = 0; k < fonts.size(); k++) {
                if (dc.getTextWidthInPixels(_labels[i], fonts[k]) <= Ui.labelRoom(dc, room, bh, rad, fonts[k]) - 8) {
                    lf = fonts[k];
                    break;
                }
            }
            var cw = dc.getTextWidthInPixels(_labels[i], lf);
            if (hints != null) {
                var hw = dc.getTextWidthInPixels(hints[i], hf);
                if (hw > cw) {
                    cw = hw;
                }
            }
            var bw = cw + (room - Ui.labelRoom(dc, room, bh, rad, lf)) + 16;
            if (bw > room) {
                bw = room;
            }
            if (i == _current) {
                dc.setColor(Ui.BTN_BG, Ui.BTN_BG);
                dc.fillRoundedRectangle(cx - bw / 2, bt, bw, bh, rad);
                dc.setColor(Ui.BALL, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(3);
                dc.drawRoundedRectangle(cx - bw / 2, bt, bw, bh, rad);
                dc.setPenWidth(1);
            }
            var col = i == _current ? Ui.BALL : Ui.TEXT;
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            if (hints != null) {
                dc.drawText(cx, yc - dy, lf, _labels[i], Ui.CV);
                dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
                dc.drawText(cx, yc + dy + 1, hf, hints[i], Ui.CV);
            } else {
                dc.drawText(cx, yc, lf, _labels[i], Ui.CV);
            }
            // Tap target: the whole row width.
            _rects.add([cx - room / 2, top, room, rowH] as Array<Number>);
        }
        phoneLink().draw(dc);   // a LineCall call on top (PhoneLink.mc)
    }

    function hit(x as Number, y as Number) as Number {
        for (var i = 0; i < _rects.size(); i++) {
            if (Ui.inRect(x, y, _rects[i])) {
                return i;
            }
        }
        return -1;
    }
}

class ChoiceDelegate extends WatchUi.BehaviorDelegate {
    hidden var _v as ChoiceView;
    hidden var _key as String;

    function initialize(v as ChoiceView, key as String) {
        BehaviorDelegate.initialize();
        _v = v;
        _key = key;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        // A LineCall call on screen: the first tap only hides it.
        if (phoneLink().consumeTapAt(evt)) {
            return true;
        }
        var xy = evt.getCoordinates();
        var i = _v.hit(xy[0], xy[1]);
        if (i >= 0) {
            Prefs.put(_key, i);
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        }
        return true;
    }

    function onSelect() as Boolean {
        return false;
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}
