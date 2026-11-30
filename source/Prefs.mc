import Toybox.Application;
import Toybox.Lang;

// Match setup choices, remembered between matches.
module Prefs {
    const K_FORMAT = "fmt";
    const K_DEUCE = "deuce";
    const K_FINAL = "final";
    const K_FIRST = "first";

    function get(key as String, dflt as Number) as Number {
        var v = null;
        try {
            v = Application.Storage.getValue(key);
        } catch (e) {
            v = null;
        }
        return (v instanceof Number) ? v as Number : dflt;
    }

    function put(key as String, v as Number) as Void {
        try {
            Application.Storage.setValue(key, v);
        } catch (e) {
            // storage full or unavailable: keep the in-memory default
        }
    }

    function format() as Number { return get(K_FORMAT, Tennis.FMT_BO3); }
    function deuce() as Number { return get(K_DEUCE, Tennis.DEUCE_AD); }
    function finalSet() as Number { return get(K_FINAL, Tennis.FINAL_FULL); }
    function first() as Number { return get(K_FIRST, Tennis.ME); }

    function isSetFormat(fmt as Number) as Boolean {
        return fmt == Tennis.FMT_BO3 || fmt == Tennis.FMT_BO5 || fmt == Tennis.FMT_UNLIMITED;
    }

    function formatLabel(fmt as Number) as String {
        return ["Best of 3 sets", "Best of 5 sets", "Unlimited sets", "Tiebreak to 7", "Tiebreak to 10"][fmt] as String;
    }

    function formatShort(fmt as Number) as String {
        return ["Best of 3", "Best of 5", "Unlimited", "TB to 7", "TB to 10"][fmt] as String;
    }

    function formatHint(fmt as Number) as String {
        return ["6-game sets, TB at 6-6", "6-game sets, TB at 6-6", "Play sets until you stop",
                "First to 7, win by 2", "First to 10, win by 2"][fmt] as String;
    }

    function deuceLabel(d as Number) as String {
        return ["Advantage", "Golden point", "Star point"][d] as String;
    }

    function deuceHint(d as Number) as String {
        return ["Win by 2 after 40-40", "40-40: next point wins", "2 advantages, then decider"][d] as String;
    }

    function finalLabel(f as Number) as String {
        return ["Full set", "Super tiebreak (10)"][f] as String;
    }

    function firstLabel(p as Number) as String {
        return p == Tennis.ME ? "Me" : "Opponent";
    }
}
