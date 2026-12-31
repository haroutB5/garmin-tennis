import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

// Input on the scoring screen (Venu 3: touch + START top-right + BACK bottom-right).
//   tap top half      -> point to opponent
//   tap bottom half   -> point to me
//   middle band       -> ignored (dead zone against sloppy taps), but for the REPLAY
//                        button in it: the last ball near a line (NearView.mc)
//   BACK / swipe right-> undo last point
//   START or hold BACK-> match menu (pause, end, ...)
class ScoreDelegate extends WatchUi.BehaviorDelegate {
    const DEBOUNCE_MS = 400;   // ignore a second tap this soon (double-tap, sweat smear)

    hidden var _c as MatchController;
    hidden var _v as ScoreView;
    hidden var _last as Number? = null;

    function initialize(c as MatchController, v as ScoreView) {
        BehaviorDelegate.initialize();
        _c = c;
        _v = v;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        if (phoneLink().justClosed()) {
            return true;
        }
        // A close call prompt: REPLAY plays it, a tap elsewhere only hides it (it does not score).
        if (phoneLink().promptTap(evt)) {
            return true;
        }
        // The replay button; not under a call that covers it. While paused as well.
        if (!phoneLink().active()) {
            var at = evt.getCoordinates();
            var near = _v.replayAt(at[0], at[1]);
            if (near != null) {
                phoneLink().openNear(near);
                return true;
            }
        }
        // A LineCall call on screen: the tap still scores and hides it.
        phoneLink().dismiss();
        var now = System.getTimer();
        var last = _last;
        if (last != null) {
            var dt = now - last;
            if (dt >= 0 && dt < DEBOUNCE_MS) {
                return true;
            }
        }
        if (_c.paused) {
            _v.toast("Paused: START", 1500);
            return true;
        }
        var xy = evt.getCoordinates();
        var sh = System.getDeviceSettings().screenHeight;
        var cy = sh / 2;
        var band = Ui.deadBand(sh);
        var y = xy[1];
        var who;
        if (y < cy - band) {
            who = Tennis.OPP;
        } else if (y > cy + band) {
            who = Tennis.ME;
        } else {
            return true;
        }
        _last = now;
        // LineCall auto scoring may have scored this point a moment ago.
        var act = phoneLink().auto.onManual(who, now, _c.match);
        if (act == Auto.TAP_SKIP) {
            _v.toast("Scored by LineCall", 1500);
            return true;
        } else if (act == Auto.TAP_SWAP) {
            _c.undo();
            _v.toast(who == Tennis.ME ? "Changed: ME" : "Changed: THEM", 1500);
        }
        var ev = _c.point(who);
        if ((ev & Tennis.EV_MATCH) != 0) {
            _c.pause();
            showSummary(_c);
        } else {
            _v.flash(who);
        }
        return true;
    }

    function onBack() as Boolean {
        if (phoneLink().justClosed() || phoneLink().promptBack()) {
            return true;
        }
        phoneLink().dismiss();
        if (!_c.undo()) {
            _v.toast("Nothing to undo", 1500);
        } else {
            _v.toast("Undone", 1500);
        }
        return true;
    }

    function onKey(evt as WatchUi.KeyEvent) as Boolean {
        if (evt.getKey() == WatchUi.KEY_ENTER) {
            if (phoneLink().justClosed() || phoneLink().promptKey()) {
                return true;
            }
            openMatchMenu(_c);
            return true;
        }
        return false;
    }

    function onMenu() as Boolean {
        openMatchMenu(_c);
        return true;
    }

    // A tap and the START button both arrive here first. Returning false lets
    // them through to onTap (with coordinates) and onKey (KEY_ENTER).
    function onSelect() as Boolean {
        return false;
    }
}

function showSummary(c as MatchController) as Void {
    phoneLink().under = null;
    var v = new SummaryView(c);
    WatchUi.switchToView(v, new SummaryDelegate(c, v), WatchUi.SLIDE_UP);
}

function showScore(c as MatchController) as Void {
    showScoreWith(c, null);
}

// Score screen, optionally with a message shown for 2.5 s (e.g. the coin toss).
function showScoreWith(c as MatchController, msg as String?) as Void {
    var v = new ScoreView(c);
    WatchUi.switchToView(v, new ScoreDelegate(c, v), WatchUi.SLIDE_DOWN);
    if (msg != null) {
        v.toast(msg, 2500);
    }
}

// "OUT · 18 cm past" for the match menu.
function nearLabel(b as NearBall) as String {
    return b.word + " · " + b.dist;
}

// The match menu's "Close calls" line: the newest, or none yet.
function closeCallsLabel() as String {
    var l = CC.recent();
    if (l.size() == 0) {
        return "None yet";
    }
    var r = l[0];
    var t = CC.clock(r);
    return "Last: " + CC.kindWord(r) + (t.length() > 0 ? " " + t : "");
}

function openMatchMenu(c as MatchController) as Void {
    var m = new WatchUi.Menu2({:title => "Match"});
    m.addItem(new WatchUi.MenuItem(c.paused ? "Resume" : "Pause", c.paused ? "Timer is stopped" : "Stop the timer", :pause, null));
    // The last ball near a line, as the score screen's button.
    var near = NB.last();
    if (near != null) {
        m.addItem(new WatchUi.MenuItem("Replay near line", nearLabel(near), :near, null));
    }
    m.addItem(new WatchUi.MenuItem("End match", c.match.scoreString().length() > 0 ? c.match.scoreString() : "Show summary", :end, null));
    if (c.match.pointCount == 0) {
        m.addItem(new WatchUi.MenuItem("Swap server", c.match.server == Tennis.ME ? "Them to serve first" : "Me to serve first", :swap, null));
    }
    m.addItem(new WatchUi.MenuItem("LineCall scoring", Auto.endLabel(phoneLink().auto.myEnd(c.match)), :auto, null));
    if (near != null) {
        m.addItem(new WatchUi.MenuItem("Balls near a line", "The last " + NB.KEEP, :closecalls, null));
    } else {
        m.addItem(new WatchUi.MenuItem("Close calls", closeCallsLabel(), :closecalls, null));
    }
    m.addItem(new WatchUi.MenuItem("Back to score", null, :back, null));
    WatchUi.pushView(m, new MatchMenuDelegate(c), WatchUi.SLIDE_UP);
}

class MatchMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _c as MatchController;

    function initialize(c as MatchController) {
        Menu2InputDelegate.initialize();
        _c = c;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :pause) {
            if (_c.paused) {
                _c.resume();
            } else {
                _c.pause();
            }
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :end) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _c.pause();
            showSummary(_c);
        } else if (id == :swap) {
            _c.swapFirstServer();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :near) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            var b = NB.last();
            if (b != null) {
                phoneLink().openNear(b);
            }
        } else if (id == :closecalls) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            openCloseCalls();
        } else if (id == :auto) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            var v = new ChoiceView("LINECALL SCORING", ["Off", "Camera end", "Far end"] as Array<String>,
                                   ["Tap every point yourself", "The phone is behind me now", "The phone is across the net"] as Array<String>,
                                   phoneLink().auto.myEnd(_c.match));
            WatchUi.pushView(v, new AutoEndDelegate(v, _c), WatchUi.SLIDE_LEFT);
        } else {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        }
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

// Match menu > LineCall scoring: where I stand now (Auto.OFF / NEAR / FAR are
// the rows 0, 1, 2). AutoScore.mc turns it into the end at the match start.
class AutoEndDelegate extends WatchUi.BehaviorDelegate {
    hidden var _v as ChoiceView;
    hidden var _c as MatchController;

    function initialize(v as ChoiceView, c as MatchController) {
        BehaviorDelegate.initialize();
        _v = v;
        _c = c;
    }

    function onTap(evt as WatchUi.ClickEvent) as Boolean {
        if (phoneLink().consumeTapAt(evt)) {
            return true;
        }
        var xy = evt.getCoordinates();
        var i = _v.hit(xy[0], xy[1]);
        if (i >= 0) {
            phoneLink().setAutoNow(i, _c.match);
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
