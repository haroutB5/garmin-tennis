import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// End-of-match summary. Tap or START: save / next match / discard.
// BACK: undo the last point (if the match was won) or return to scoring.
class SummaryView extends WatchUi.View {
    hidden var _c as MatchController;

    function initialize(c as MatchController) {
        View.initialize();
        _c = c;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var m = _c.match;
        var C = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        dc.setColor(0xFFFFFF, 0x000000);
        dc.clear();

        var title = "MATCH ENDED";
        var col = 0xAAAAAA;
        if (m.over) {
            title = m.winner == Tennis.ME ? "YOU WON" : "YOU LOST";
            col = m.winner == Tennis.ME ? 0x00E5FF : 0xFF9A3D;
        }
        dc.setColor(col, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.13).toNumber(), Graphics.FONT_MEDIUM, title, C);

        var score = m.scoreString();
        if (!m.over) {
            var cur = m.games[0].toString() + "-" + m.games[1].toString();
            if (m.inTb) {
                cur = "TB " + m.pts[0].toString() + "-" + m.pts[1].toString();
            }
            score = score.length() > 0 ? score + " " + cur : cur;
        }
        var sf = Graphics.FONT_LARGE;
        if (dc.getTextWidthInPixels(score, sf) > w * 0.86) {
            sf = Graphics.FONT_MEDIUM;
        }
        if (dc.getTextWidthInPixels(score, sf) > w * 0.86) {
            sf = Graphics.FONT_SMALL;
        }
        dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.27).toNumber(), sf, score, C);
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.36).toNumber(), Graphics.FONT_XTINY, "me first", C);

        // Durations
        dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.46).toNumber(), Graphics.FONT_SMALL, "Time " + MatchController.fmtTime(_c.matchMs()), C);
        var sets = "";
        var n = m.history.size();
        for (var i = 0; i < n && i < 5; i++) {
            sets += (i > 0 ? "  " : "") + "S" + (i + 1).toString() + " " + MatchController.fmtTime(_c.setDurationMs(i));
        }
        if (sets.length() > 0) {
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            var f = dc.getTextWidthInPixels(sets, Graphics.FONT_XTINY) > w * 0.8 ? Graphics.FONT_XTINY : Graphics.FONT_XTINY;
            dc.drawText(cx, (h * 0.545).toNumber(), f, sets, C);
        }

        // Serve / return points won
        dc.setColor(0xFFFFFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.64).toNumber(), Graphics.FONT_SMALL,
                    "Serve won " + ratio(m.myServeWon(), m.myServePlayed()), C);
        dc.drawText(cx, (h * 0.73).toNumber(), Graphics.FONT_SMALL,
                    "Return won " + ratio(m.myReturnWon(), m.myReturnPlayed()), C);

        dc.setColor(0xD7F02A, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.85).toNumber(), Graphics.FONT_XTINY, "Tap: save / next", C);
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, (h * 0.91).toNumber(), Graphics.FONT_XTINY, m.over ? "Back: undo point" : "Back: resume", C);
    }

    static function ratio(a as Number, b as Number) as String {
        if (b == 0) {
            return "0/0";
        }
        return a.toString() + "/" + b.toString() + " " + (a * 100 / b).toString() + "%";
    }
}

class SummaryDelegate extends WatchUi.BehaviorDelegate {
    hidden var _c as MatchController;

    function initialize(c as MatchController) {
        BehaviorDelegate.initialize();
        _c = c;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        openFinishMenu();
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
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
        if (_c.match.over) {
            _c.undo();
        }
        _c.resume();
        showScore(_c);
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

class FinishMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _c as MatchController;

    function initialize(c as MatchController) {
        Menu2InputDelegate.initialize();
        _c = c;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :save) {
            var ok = _c.save();
            backToSetup(ok ? "Saved" : "Not saved");
        } else if (id == :discard) {
            var d = new WatchUi.Menu2({:title => "Discard?"});
            d.addItem(new WatchUi.MenuItem("No, keep it", null, :no, null));
            d.addItem(new WatchUi.MenuItem("Yes, discard", "Activity is deleted", :yes, null));
            WatchUi.pushView(d, new DiscardMenuDelegate(_c), WatchUi.SLIDE_LEFT);
        } else if (id == :next) {
            _c.nextMatch();
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            showScore(_c);
        } else {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class DiscardMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _c as MatchController;

    function initialize(c as MatchController) {
        Menu2InputDelegate.initialize();
        _c = c;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :yes) {
            _c.discard();
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE); // this menu
            backToSetup("Discarded");                // finish menu + summary
        } else {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

// Close the finish menu and replace the summary with the setup screen.
function backToSetup(msg as String) as Void {
    getApp().controller = null;
    WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    var menu = new SetupMenu();
    WatchUi.switchToView(menu, new SetupMenuDelegate(menu), WatchUi.SLIDE_DOWN);
    if (WatchUi has :showToast) {
        WatchUi.showToast(msg, null);
    }
}
