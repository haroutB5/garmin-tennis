import Toybox.Lang;
import Toybox.WatchUi;

// First screen: match setup. Each row shows its current choice; tap to change.
class SetupMenu extends WatchUi.Menu2 {
    function initialize() {
        Menu2.initialize({:title => "Rally Tally"});
        addItem(new WatchUi.MenuItem("Start match", "", :start, null));
        addItem(new WatchUi.MenuItem("Format", "", :format, null));
        addItem(new WatchUi.MenuItem("Deciding set", "", :final, null));
        addItem(new WatchUi.MenuItem("Deuce rule", "", :deuce, null));
        addItem(new WatchUi.MenuItem("First server", "", :first, null));
        refresh();
    }

    function refresh() as Void {
        var fmt = Prefs.format();
        var sets = Prefs.isSetFormat(fmt);
        var bestOf = fmt == Tennis.FMT_BO3 || fmt == Tennis.FMT_BO5;
        var summary = Prefs.formatShort(fmt);
        if (sets) {
            summary += " · " + Prefs.deuceLabel(Prefs.deuce());
        }
        setSub(0, summary);
        setSub(1, Prefs.formatLabel(fmt));
        setSub(2, bestOf ? Prefs.finalLabel(Prefs.finalSet()) : "n/a for this format");
        setSub(3, sets ? Prefs.deuceLabel(Prefs.deuce()) : "n/a in a tiebreak");
        setSub(4, Prefs.firstLabel(Prefs.first()));
    }

    hidden function setSub(i as Number, s as String) as Void {
        var it = getItem(i);
        if (it != null) {
            it.setSubLabel(s);
        }
    }
}

class SetupMenuDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _menu as SetupMenu;

    function initialize(menu as SetupMenu) {
        Menu2InputDelegate.initialize();
        _menu = menu;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :start) {
            startMatch();
        } else if (id == :format) {
            var labels = [] as Array<String>;
            var hints = [] as Array<String>;
            for (var i = 0; i < Tennis.FMT_COUNT; i++) {
                labels.add(Prefs.formatLabel(i));
                hints.add(Prefs.formatHint(i));
            }
            pick("Match format", labels, hints, Prefs.K_FORMAT, Prefs.format());
        } else if (id == :final) {
            if (Prefs.format() == Tennis.FMT_BO3 || Prefs.format() == Tennis.FMT_BO5) {
                pick("Deciding set", ["Full set", "Super tiebreak"] as Array<String>,
                     ["TB to 7 at 6-6", "First to 10, win by 2"] as Array<String>,
                     Prefs.K_FINAL, Prefs.finalSet());
            }
        } else if (id == :deuce) {
            if (Prefs.isSetFormat(Prefs.format())) {
                var labels = [] as Array<String>;
                var hints = [] as Array<String>;
                for (var i = 0; i < Tennis.DEUCE_COUNT; i++) {
                    labels.add(Prefs.deuceLabel(i));
                    hints.add(Prefs.deuceHint(i));
                }
                pick("Deuce rule", labels, hints, Prefs.K_DEUCE, Prefs.deuce());
            }
        } else if (id == :first) {
            pick("First server", ["Me", "Opponent"] as Array<String>,
                 ["I serve first", "They serve first"] as Array<String>,
                 Prefs.K_FIRST, Prefs.first());
        }
    }

    hidden function pick(title as String, labels as Array<String>, hints as Array<String>,
                         key as String, current as Number) as Void {
        var m = new WatchUi.Menu2({:title => title, :focus => current});
        for (var i = 0; i < labels.size(); i++) {
            m.addItem(new WatchUi.MenuItem(labels[i], hints[i], i, null));
        }
        WatchUi.pushView(m, new PickDelegate(key, _menu), WatchUi.SLIDE_LEFT);
    }

    hidden function startMatch() as Void {
        var c = new MatchController(Prefs.format(), Prefs.deuce(), Prefs.finalSet(), Prefs.first());
        getApp().controller = c;
        c.startRecording();
        var v = new ScoreView(c);
        WatchUi.switchToView(v, new ScoreDelegate(c, v), WatchUi.SLIDE_LEFT);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class PickDelegate extends WatchUi.Menu2InputDelegate {
    hidden var _key as String;
    hidden var _parent as SetupMenu;

    function initialize(key as String, parent as SetupMenu) {
        Menu2InputDelegate.initialize();
        _key = key;
        _parent = parent;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        Prefs.put(_key, item.getId() as Number);
        _parent.refresh();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
