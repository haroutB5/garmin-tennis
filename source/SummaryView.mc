import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// End-of-match summary: result, score board (THEM on top, ME below, as on the
// scoring screen), time and serve/return stats, then real buttons:
// Next match / Discard / Save. START opens the same choices as a menu.
// BACK undoes the last point (if the match was won) or returns to scoring.
class SummaryView extends WatchUi.View {
    hidden var _c as MatchController;
    hidden var _rects as Array<Array<Number> > = [] as Array<Array<Number> >;
    hidden var _ids as Array<Symbol> = [] as Array<Symbol>;

    function initialize(c as MatchController) {
        View.initialize();
        _c = c;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var m = _c.match;
        dc.setColor(Ui.TEXT, Ui.BG);
        dc.clear();
        _rects = [] as Array<Array<Number> >;
        _ids = [] as Array<Symbol>;

        var title = "MATCH ENDED";
        var col = Ui.DIM;
        if (m.over) {
            title = m.winner == Tennis.ME ? "YOU WON" : "YOU LOST";
            col = m.winner == Tennis.ME ? Ui.ME_C : Ui.OPP_C;
        }
        Ui.text(dc, cx, (h * 0.12).toNumber(), title, col,
                [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);

        drawBoard(dc, cx, (h * 0.225).toNumber(), (h * 0.325).toNumber(), m);

        // Stats: label | value
        var y = (h * 0.435).toNumber();
        var step = (h * 0.071).toNumber();
        stat(dc, cx, y, "TIME", MatchController.fmtTime(_c.matchMs()));
        stat(dc, cx, y + step, "SERVE WON", ratio(m.myServeWon(), m.myServePlayed()));
        stat(dc, cx, y + 2 * step, "RETURN WON", ratio(m.myReturnWon(), m.myReturnPlayed()));

        // Buttons
        var bh = (h * 0.115).toNumber();
        var topA = (h * 0.632).toNumber();
        var room = Ui.roomAt(dc, topA, topA + bh);
        var gap = 10;
        var bw = (room - gap) / 2;
        // Both buttons of the row in the same font.
        var row = [Ui.pillFont(dc, ["Next match", "Discard"] as Array<String>, bw, bh,
                               [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<Graphics.FontType>)]
                  as Array<Graphics.FontType>;
        addButton(dc, cx - gap / 2 - bw, topA, bw, bh, "Next match", Ui.TEXT, false, :next, row);
        addButton(dc, cx + gap / 2, topA, bw, bh, "Discard", Ui.RED, false, :discard, row);
        var topB = topA + bh + 10;
        var sw = Ui.roomAt(dc, topB, topB + bh) - 40;
        addButton(dc, cx - sw / 2, topB, sw, bh, _c.recording ? "Save" : "Done", Ui.BALL, true, :save,
                  [Graphics.FONT_SMALL, Graphics.FONT_TINY] as Array<Graphics.FontType>);

        Ui.text(dc, cx, topB + bh + (h * 0.048).toNumber(), m.over ? "BACK = undo" : "BACK = resume",
                Ui.DIM, [Graphics.FONT_XTINY] as Array<Graphics.FontType>);
        phoneLink().draw(dc);   // a LineCall call on top (PhoneLink.mc)
    }

    hidden function addButton(dc as Dc, x as Number, y as Number, w as Number, h as Number, label as String,
                              col as Number, filled as Boolean, id as Symbol,
                              fonts as Array<Graphics.FontType>) as Void {
        Ui.buttonIn(dc, x, y, w, h, label, col, filled, fonts);
        _rects.add([x, y - 4, w, h + 8] as Array<Number>);
        _ids.add(id);
    }

    function hit(x as Number, y as Number) as Symbol? {
        for (var i = 0; i < _rects.size(); i++) {
            if (Ui.inRect(x, y, _rects[i])) {
                return _ids[i];
            }
        }
        return null;
    }

    hidden function stat(dc as Dc, cx as Number, y as Number, label as String, value as String) as Void {
        dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx - 4, y, Graphics.FONT_XTINY, label, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Ui.TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx + 10, y, Graphics.FONT_TINY, value, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Score board: one column per set (games, or the points of a match
    // tiebreak). A 7-6 set shows the loser's tiebreak points small.
    hidden function drawBoard(dc as Dc, cx as Number, yOpp as Number, yMe as Number, m as TennisMatch) as Void {
        var cols = [] as Array<Array<Number> >;   // [me, opp, kind, tbMe, tbOpp]
        var hs = m.history;
        for (var i = 0; i < hs.size(); i++) {
            var e = hs[i];
            cols.add([e[0], e[1], e[Tennis.H_KIND], e[Tennis.H_TB_ME], e[Tennis.H_TB_OPP]] as Array<Number>);
        }
        if (!m.over && (m.games[0] + m.games[1] + m.pts[0] + m.pts[1]) > 0) {
            // Unfinished set (match ended from the menu): negative kind keeps both rows white.
            var standalone = m.format == Tennis.FMT_TB7 || m.format == Tennis.FMT_TB10;
            if (standalone || m.isSuperTb()) {
                cols.add([0, 0, -2, m.pts[0], m.pts[1]] as Array<Number>);
            } else {
                cols.add([m.games[0], m.games[1], -1, 0, 0] as Array<Number>);
            }
        }
        if (cols.size() > 5) {
            cols = cols.slice(cols.size() - 5, null);
        }
        var n = cols.size();
        var nf = Graphics.FONT_MEDIUM;
        var colW = n > 3 ? 50 : 62;
        var labelW = dc.getTextWidthInPixels("THEM", Graphics.FONT_XTINY) + 16;
        var cnt = n > 0 ? n : 1;
        var avail = Ui.roomAt(dc, yOpp - 22, yMe + 22);
        if (labelW + cnt * colW + 16 > avail && cnt > 0) {
            colW = (avail - labelW - 16) / cnt;
            if (colW < 42) {
                nf = Graphics.FONT_SMALL;
            }
        }
        var total = labelW + cnt * colW;
        var x0 = cx - total / 2;
        dc.setColor(Ui.OPP_C, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 + labelW - 16, yOpp, Graphics.FONT_XTINY, "THEM", Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Ui.ME_C, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x0 + labelW - 16, yMe, Graphics.FONT_XTINY, "ME", Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
        if (n == 0) {
            dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x0 + labelW + colW / 2, yOpp, nf, "0", Ui.CV);
            dc.drawText(x0 + labelW + colW / 2, yMe, nf, "0", Ui.CV);
            return;
        }
        for (var i = 0; i < n; i++) {
            var c = cols[i];
            var x = x0 + labelW + i * colW + colW / 2;
            var pm = c[0];
            var po = c[1];
            var kind = c[2];
            if (kind == Tennis.KIND_MATCH_TB || kind == -2) {
                pm = c[3];
                po = c[4];
            }
            var done = kind >= 0;
            dc.setColor(done && po > pm ? Ui.OPP_C : Ui.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, yOpp, nf, po.toString(), Ui.CV);
            dc.setColor(done && pm > po ? Ui.ME_C : Ui.TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, yMe, nf, pm.toString(), Ui.CV);
            dc.setColor(Ui.DIM, Graphics.COLOR_TRANSPARENT);
            if (kind == Tennis.KIND_SET_TB) {
                var loserIsMe = c[3] < c[4];
                var lo = loserIsMe ? c[3] : c[4];
                var ww = dc.getTextWidthInPixels("6", nf);
                dc.drawText(x + ww / 2 + 2, (loserIsMe ? yMe : yOpp) - 14, Graphics.FONT_XTINY, lo.toString(),
                            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }
    }

    static function ratio(a as Number, b as Number) as String {
        if (b == 0) {
            return "–";
        }
        return a.toString() + "/" + b.toString() + "  " + (a * 100 / b).toString() + "%";
    }
}

class SummaryDelegate extends WatchUi.BehaviorDelegate {
    hidden var _c as MatchController;
    hidden var _v as SummaryView;

    function initialize(c as MatchController, v as SummaryView) {
        BehaviorDelegate.initialize();
        _c = c;
        _v = v;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        // A LineCall call on screen: the first tap only hides it.
        if (phoneLink().consumeTapAt(evt)) {
            return true;
        }
        var xy = evt.getCoordinates();
        var id = _v.hit(xy[0], xy[1]);
        if (id != null) {
            finishAction(_c, id, false);
        }
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
            if (phoneLink().promptKey()) {
                return true;
            }
            openFinishMenu();
            return true;
        }
        return false;
    }

    // Let taps and START through to onTap / onKey.
    function onSelect() as Boolean {
        return false;
    }

    function onMenu() as Boolean {
        openFinishMenu();
        return true;
    }

    function onBack() as Boolean {
        if (phoneLink().promptBack()) {
            return true;
        }
        var wasOver = _c.match.over;
        if (wasOver) {
            _c.undo();
        }
        _c.resume();
        showScoreWith(_c, wasOver ? "Last point undone" : null);
        return true;
    }

    hidden function openFinishMenu() as Void {
        var m = new WatchUi.Menu2({:title => "Finish"});
        m.addItem(new WatchUi.MenuItem("Save", _c.recording ? "Save to Garmin Connect" : "Not recording", :save, null));
        m.addItem(new WatchUi.MenuItem("Next match", "Same activity, new lap", :next, null));
        m.addItem(new WatchUi.MenuItem("Discard", "Delete this activity", :discard, null));
        m.addItem(new WatchUi.MenuItem("Back", null, :back, null));
        WatchUi.pushView(m, new FinishMenuDelegate(_c), WatchUi.SLIDE_UP);
    }
}

// Save / Next match / Discard, from the summary buttons (fromMenu false) or
// the START menu on top of the summary (fromMenu true: that menu is popped first).
function finishAction(c as MatchController, id as Symbol, fromMenu as Boolean) as Void {
    if (id == :save) {
        var wasRec = c.recording;
        var ok = c.save();
        if (fromMenu) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        }
        backToSetup(wasRec ? (ok ? "Saved" : "Not saved") : "Done");
    } else if (id == :discard) {
        var d = new WatchUi.Menu2({:title => "Discard?"});
        d.addItem(new WatchUi.MenuItem("No, keep it", null, :no, null));
        d.addItem(new WatchUi.MenuItem("Yes, discard", "Activity is deleted", :yes, null));
        WatchUi.pushView(d, new DiscardMenuDelegate(c, fromMenu), WatchUi.SLIDE_LEFT);
    } else if (id == :next) {
        if (fromMenu) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        }
        var v = new ServeView(c);
        WatchUi.switchToView(v, new ServeDelegate(v), WatchUi.SLIDE_LEFT);
    } else if (fromMenu) {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class FinishMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _c as MatchController;

    function initialize(c as MatchController) {
        Menu2InputDelegate.initialize();
        _c = c;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        finishAction(_c, item.getId() as Symbol, true);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class DiscardMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _c as MatchController;
    hidden var _overMenu as Boolean;   // a finish menu sits between this and the summary

    function initialize(c as MatchController, overMenu as Boolean) {
        Menu2InputDelegate.initialize();
        _c = c;
        _overMenu = overMenu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :yes) {
            _c.discard();
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);     // this menu
            if (_overMenu) {
                WatchUi.popView(WatchUi.SLIDE_IMMEDIATE); // the finish menu
            }
            backToSetup("Discarded");
        } else {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

// Replace the summary with the setup screen.
function backToSetup(msg as String) as Void {
    getApp().controller = null;
    showSetup();
    if (WatchUi has :showToast) {
        WatchUi.showToast(msg, null);
    }
}
